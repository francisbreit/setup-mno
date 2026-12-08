#!/usr/bin/env bash
# ==============================================================================
# SETUP MNO VAULT — COFRE CRIPTOGRAFADO LOCAL (AES-256-CBC + PBKDF2)
# E INTEGRAÇÃO NATIVA COM DOCKER SWARM SECRETS
# ==============================================================================
# Uso como biblioteca: source /root/SetupLowCodeMno/setupmno_vault.sh
# Uso como CLI:        bash /root/SetupLowCodeMno/setupmno_vault.sh --status

if [ "${BASH_SOURCE[0]}" != "${0}" ]; then
    : "${SETUPMNO_VAULT_SOURCED:=1}"
else
    set -euo pipefail
fi

_setupmno_vault_dir() {
    printf '%s\n' "${SETUPMNO_VAULT_DIR:-/root/.setupmno_vault}"
}

_setupmno_vault_key_file() {
    printf '%s/master.key\n' "$(_setupmno_vault_dir)"
}

_setupmno_vault_secrets_dir() {
    printf '%s/secrets\n' "$(_setupmno_vault_dir)"
}

_setupmno_vault_valid_key() {
    local key="${1:-}"
    [ -n "$key" ] && [ "${#key}" -le 64 ] || return 1
    case "$key" in
        *[!a-zA-Z0-9_.-]*|.*|*..*)
            case "$key" in
                *..*|/*|.*|*[!a-zA-Z0-9_.-]*) return 1 ;;
            esac
            ;;
    esac
    return 0
}

_setupmno_vault_assert_not_symlink() {
    local target="$1"
    if [ -L "$target" ]; then
        printf 'ERRO_VAULT: caminho inseguro (symlink proibido): %s\n' "$target" >&2
        return 1
    fi
}

setupmno_vault_init() {
    local vdir kfile sdir tmp_key
    command -v openssl >/dev/null 2>&1 || {
        printf 'ERRO_VAULT: openssl é obrigatório para inicializar o cofre.\n' >&2
        return 1
    }
    vdir=$(_setupmno_vault_dir)
    kfile=$(_setupmno_vault_key_file)
    sdir=$(_setupmno_vault_secrets_dir)

    _setupmno_vault_assert_not_symlink "$vdir" || return 1
    mkdir -p "$vdir" "$sdir" || return 1
    _setupmno_vault_assert_not_symlink "$vdir" || return 1
    _setupmno_vault_assert_not_symlink "$sdir" || return 1
    chmod 700 "$vdir" "$sdir" || return 1

    _setupmno_vault_assert_not_symlink "$kfile" || return 1
    if [ ! -f "$kfile" ]; then
        tmp_key=$(mktemp "$vdir/.master.key.XXXXXX") || return 1
        chmod 600 "$tmp_key" || { rm -f "$tmp_key"; return 1; }
        (umask 077 && openssl rand -hex 32 > "$tmp_key") || { rm -f "$tmp_key"; return 1; }
        [ -s "$tmp_key" ] || { rm -f "$tmp_key"; return 1; }
        mv -f "$tmp_key" "$kfile" || { rm -f "$tmp_key"; return 1; }
    fi
    chmod 600 "$kfile" || return 1
    return 0
}

setupmno_vault_has() {
    local key="$1" sdir enc_file
    _setupmno_vault_valid_key "$key" || return 1
    sdir=$(_setupmno_vault_secrets_dir)
    enc_file="$sdir/${key}.enc"
    [ -f "$enc_file" ] && [ ! -L "$enc_file" ] && [ -s "$enc_file" ]
}

setupmno_vault_set() {
    local key="$1" kfile sdir enc_file tmp_enc
    _setupmno_vault_valid_key "$key" || {
        printf 'ERRO_VAULT: nome de chave inválido: %s\n' "$key" >&2
        return 1
    }
    setupmno_vault_init || return 1
    kfile=$(_setupmno_vault_key_file)
    sdir=$(_setupmno_vault_secrets_dir)
    enc_file="$sdir/${key}.enc"
    _setupmno_vault_assert_not_symlink "$enc_file" || return 1

    tmp_enc=$(mktemp "$sdir/.${key}.tmp.XXXXXX") || return 1
    chmod 600 "$tmp_enc" || { rm -f "$tmp_enc"; return 1; }
    if ! openssl enc -aes-256-cbc -pbkdf2 -iter 100000 -salt \
        -pass "file:$kfile" -out "$tmp_enc"; then
        rm -f "$tmp_enc"
        return 1
    fi
    [ -s "$tmp_enc" ] || { rm -f "$tmp_enc"; return 1; }
    chmod 600 "$tmp_enc" || { rm -f "$tmp_enc"; return 1; }
    mv -f "$tmp_enc" "$enc_file" || { rm -f "$tmp_enc"; return 1; }
    return 0
}

setupmno_vault_get() {
    local key="$1" kfile sdir enc_file
    _setupmno_vault_valid_key "$key" || return 1
    kfile=$(_setupmno_vault_key_file)
    sdir=$(_setupmno_vault_secrets_dir)
    enc_file="$sdir/${key}.enc"

    [ -f "$kfile" ] && [ ! -L "$kfile" ] || return 1
    [ -f "$enc_file" ] && [ ! -L "$enc_file" ] || return 1

    openssl enc -d -aes-256-cbc -pbkdf2 -iter 100000 \
        -pass "file:$kfile" -in "$enc_file" 2>/dev/null
}

setupmno_vault_delete() {
    local key="$1" sdir enc_file
    _setupmno_vault_valid_key "$key" || return 1
    sdir=$(_setupmno_vault_secrets_dir)
    enc_file="$sdir/${key}.enc"
    [ -e "$enc_file" ] || return 0
    _setupmno_vault_assert_not_symlink "$enc_file" || return 1
    if command -v shred >/dev/null 2>&1; then
        shred -u "$enc_file" 2>/dev/null || rm -f "$enc_file"
    else
        rm -f "$enc_file"
    fi
}

setupmno_vault_export_docker_secret() {
    local secret_name="$1" vault_key="$2" mode="${3:-}"
    command -v docker >/dev/null 2>&1 || return 1
    setupmno_vault_has "$vault_key" || return 1

    if docker secret inspect "$secret_name" >/dev/null 2>&1; then
        [ "$mode" = "--recreate" ] || return 0
        docker secret rm "$secret_name" >/dev/null 2>&1 || return 1
    fi

    setupmno_vault_get "$vault_key" | tr -d '\r' | docker secret create "$secret_name" - >/dev/null
}

_setupmno_vault_kv_extract() {
    local target_key="$1"
    awk -v k="$target_key" '
        index($0, k "=") == 1 {
            print substr($0, length(k) + 2)
            exit
        }
    '
}

setupmno_vault_save_portainer() {
    local domain="${1:-}" user="${2:-}" password="${3:-}"
    [ -n "$domain" ] && [ -n "$user" ] && [ -n "$password" ] || return 1
    printf 'PORTAINER_DOMAIN=%s\nPORTAINER_USER=%s\nPORTAINER_PASSWORD=%s\n' \
        "$domain" "$user" "$password" | setupmno_vault_set "portainer"
}

_setupmno_vault_import_legacy_portainer() {
    local legacy_file="${1:-${SETUPMNO_CONTROL_PORTAINER_CREDENTIALS:-${HOME:-/root}/dados_portainer/dados_portainer}}"
    local domain user password
    [ -f "$legacy_file" ] && [ ! -L "$legacy_file" ] || return 1
    domain=$(awk -F: '/^Dominio do portainer:/ {sub(/^[^:]*:[[:space:]]*/, ""); sub(/[[:space:]]+$/, ""); print; exit}' "$legacy_file")
    user=$(awk -F: '/^Usuario:/ {sub(/^[^:]*:[[:space:]]*/, ""); sub(/[[:space:]]+$/, ""); print; exit}' "$legacy_file")
    password=$(awk -F: '/^Senha:/ {sub(/^[^:]*:[[:space:]]*/, ""); sub(/[[:space:]]+$/, ""); print; exit}' "$legacy_file")
    [ -n "$domain" ] && [ -n "$user" ] && [ -n "$password" ] || return 1
    setupmno_vault_save_portainer "$domain" "$user" "$password"
}

setupmno_vault_get_portainer() {
    local field="$1" key_name payload
    case "$field" in
        dominio|domain) key_name="PORTAINER_DOMAIN" ;;
        usuario|user) key_name="PORTAINER_USER" ;;
        senha|password) key_name="PORTAINER_PASSWORD" ;;
        *) return 1 ;;
    esac

    if ! setupmno_vault_has "portainer"; then
        _setupmno_vault_import_legacy_portainer || return 1
    fi
    payload=$(setupmno_vault_get "portainer") || return 1
    printf '%s\n' "$payload" | _setupmno_vault_kv_extract "$key_name"
}

setupmno_vault_save_minio() {
    local vault_id="$1" user="$2" password="$3" public_url="$4" admin_url="$5"
    [ -n "$vault_id" ] && [ -n "$user" ] && [ -n "$password" ] || return 1
    printf 'MINIO_USER=%s\nMINIO_PASSWORD=%s\nMINIO_PUBLIC_URL=%s\nMINIO_ADMIN_URL=%s\n' \
        "$user" "$password" "$public_url" "$admin_url" | setupmno_vault_set "$vault_id"
}

setupmno_vault_save_file_blob() {
    local vault_key="$1" source_file="$2"
    [ -f "$source_file" ] && [ ! -L "$source_file" ] || return 1
    setupmno_vault_set "$vault_key" < "$source_file"
}

setupmno_vault_migrate_legacy() {
    local portainer_file="${SETUPMNO_LEGACY_PORTAINER_FILE:-${HOME:-/root}/dados_portainer/dados_portainer}"
    local minio_file="${SETUPMNO_LEGACY_MINIO_FILE:-${HOME:-/root}/dados_minio/dados_minio}"
    local cf_file="${SETUPMNO_LEGACY_CLOUDFLARE_FILE:-/root/.cloudflared_config/cloudflare_credentials}"
    local pgbouncer_dir="${SETUPMNO_PGBOUNCER_DIR:-/etc/pgbouncer}"
    local migrated=0

    setupmno_vault_init || return 1

    if [ -f "$portainer_file" ] && [ ! -L "$portainer_file" ]; then
        chmod 700 "$(dirname "$portainer_file")" 2>/dev/null || true
        chmod 600 "$portainer_file" 2>/dev/null || true
        if _setupmno_vault_import_legacy_portainer "$portainer_file"; then
            migrated=$((migrated + 1))
        fi
    fi

    if [ -f "$minio_file" ] && [ ! -L "$minio_file" ]; then
        chmod 700 "$(dirname "$minio_file")" 2>/dev/null || true
        chmod 600 "$minio_file" 2>/dev/null || true
        if setupmno_vault_save_file_blob "minio_legacy" "$minio_file"; then
            migrated=$((migrated + 1))
        fi
    fi

    if [ -f "$cf_file" ] && [ ! -L "$cf_file" ]; then
        chmod 700 "$(dirname "$cf_file")" 2>/dev/null || true
        chmod 600 "$cf_file" 2>/dev/null || true
        if setupmno_vault_save_file_blob "cloudflare_credentials" "$cf_file"; then
            migrated=$((migrated + 1))
        fi
    fi

    if [ -d "$pgbouncer_dir" ] && [ ! -L "$pgbouncer_dir" ]; then
        chmod 700 "$pgbouncer_dir" 2>/dev/null || true
        [ -f "$pgbouncer_dir/pgbouncer.ini" ] && chmod 600 "$pgbouncer_dir/pgbouncer.ini" 2>/dev/null || true
        [ -f "$pgbouncer_dir/userlist.txt" ] && chmod 600 "$pgbouncer_dir/userlist.txt" 2>/dev/null || true
    fi

    printf '%d\n' "$migrated"
}

setupmno_vault_status() {
    local vdir kfile sdir count=0 key_mode="absent" dir_mode="absent"
    vdir=$(_setupmno_vault_dir)
    kfile=$(_setupmno_vault_key_file)
    sdir=$(_setupmno_vault_secrets_dir)

    [ -d "$vdir" ] && dir_mode=$(stat -c '%a' "$vdir" 2>/dev/null || printf 'unknown')
    [ -f "$kfile" ] && key_mode=$(stat -c '%a' "$kfile" 2>/dev/null || printf 'unknown')
    if [ -d "$sdir" ]; then
        count=$(find "$sdir" -maxdepth 1 -type f -name '*.enc' 2>/dev/null | wc -l | awk '{print $1}')
    fi
    printf 'VAULT_STATUS dir=%s dir_mode=%s key_mode=%s encrypted_entries=%s\n' \
        "$vdir" "$dir_mode" "$key_mode" "$count"
}

if [ "${BASH_SOURCE[0]}" = "${0}" ]; then
    case "${1:-}" in
        --init)
            setupmno_vault_init
            setupmno_vault_status
            ;;
        --status)
            setupmno_vault_status
            ;;
        --migrate)
            count=$(setupmno_vault_migrate_legacy)
            printf 'VAULT_MIGRATED entries=%s\n' "$count"
            setupmno_vault_status
            ;;
        --set)
            [ -n "${2:-}" ] || { printf 'Uso: --set <chave> < arquivo\n' >&2; exit 2; }
            setupmno_vault_set "$2"
            ;;
        --has)
            [ -n "${2:-}" ] || exit 2
            setupmno_vault_has "$2"
            ;;
        --portainer-field)
            [ -n "${2:-}" ] || exit 2
            setupmno_vault_get_portainer "$2"
            ;;
        --export-secret)
            [ -n "${2:-}" ] && [ -n "${3:-}" ] || exit 2
            setupmno_vault_export_docker_secret "$2" "$3" "${4:-}"
            ;;
        --help|-h|"")
            cat <<'EOF'
Setup MNO Vault (AES-256-CBC + PBKDF2)
  --init                              Inicializa o cofre e a chave mestra (0700/0600)
  --status                            Mostra estado e permissões do cofre sem exibir segredos
  --migrate                           Importa credenciais legadas para o cofre e restringe permissões
  --set <chave>                       Criptografa conteúdo lido via stdin em <chave>.enc
  --has <chave>                       Retorna 0 se a entrada criptografada existir
  --portainer-field <dominio|usuario|senha>
                                      Lê campo do Portainer via cofre (com migração legada automática)
  --export-secret <docker_secret> <chave_vault> [--recreate]
                                      Cria Docker Swarm Secret via stdin sem expor senha em disco
EOF
            ;;
        *)
            printf 'Opção desconhecida: %s\n' "$1" >&2
            exit 2
            ;;
    esac
fi
