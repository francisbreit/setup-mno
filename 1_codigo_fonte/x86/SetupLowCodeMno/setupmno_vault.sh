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

SETUPMNO_VAULT_REDACTED="[PROTEGIDO_NO_COFRE_AES256]"

_setupmno_vault_is_placeholder() {
    local val="${1:-}"
    [ -z "$val" ] || [ "$val" = "$SETUPMNO_VAULT_REDACTED" ] || [ "$val" = "[PROTEGIDO NO COFRE AES-256]" ]
}

_setupmno_vault_import_legacy_portainer() {
    local legacy_file="${1:-${SETUPMNO_CONTROL_PORTAINER_CREDENTIALS:-${HOME:-/root}/dados_portainer/dados_portainer}}"
    local domain user password
    [ -f "$legacy_file" ] && [ ! -L "$legacy_file" ] || return 1
    domain=$(awk -F: '/^Dominio do portainer:/ {sub(/^[^:]*:[[:space:]]*/, ""); sub(/[[:space:]]+$/, ""); print; exit}' "$legacy_file")
    user=$(awk -F: '/^Usuario:/ {sub(/^[^:]*:[[:space:]]*/, ""); sub(/[[:space:]]+$/, ""); print; exit}' "$legacy_file")
    password=$(awk -F: '/^Senha:/ {sub(/^[^:]*:[[:space:]]*/, ""); sub(/[[:space:]]+$/, ""); print; exit}' "$legacy_file")
    [ -n "$domain" ] && [ -n "$user" ] || return 1
    ! _setupmno_vault_is_placeholder "$password" || return 1
    setupmno_vault_save_portainer "$domain" "$user" "$password"
}

setupmno_vault_redact_portainer_file() {
    local target_file="${1:-${HOME:-/root}/dados_portainer/dados_portainer}"
    local v_dom v_usr v_pwd tmp_file
    v_dom=$(setupmno_vault_get_portainer dominio 2>/dev/null || true)
    v_usr=$(setupmno_vault_get_portainer usuario 2>/dev/null || true)
    v_pwd=$(setupmno_vault_get_portainer senha 2>/dev/null || true)
    [ -n "$v_dom" ] && [ -n "$v_usr" ] && ! _setupmno_vault_is_placeholder "$v_pwd" || return 1

    mkdir -p "$(dirname "$target_file")" 2>/dev/null || return 1
    chmod 700 "$(dirname "$target_file")" 2>/dev/null || true
    tmp_file=$(mktemp "$(dirname "$target_file")/.dados_portainer.tmp.XXXXXX") || return 1
    chmod 600 "$tmp_file" || { rm -f "$tmp_file"; return 1; }
    cat > "$tmp_file" <<EOL
[ PORTAINER ]

Dominio do portainer: $v_dom

Usuario: $v_usr

Senha: $SETUPMNO_VAULT_REDACTED
EOL
    mv -f "$tmp_file" "$target_file" || { rm -f "$tmp_file"; return 1; }
    chmod 600 "$target_file" 2>/dev/null || true
}

setupmno_vault_load_portainer_env() {
    local d u p
    d=$(setupmno_vault_get_portainer dominio 2>/dev/null || true)
    u=$(setupmno_vault_get_portainer usuario 2>/dev/null || true)
    p=$(setupmno_vault_get_portainer senha 2>/dev/null || true)
    if [ -n "$d" ] && [ -n "$u" ] && ! _setupmno_vault_is_placeholder "$p"; then
        PORTAINER_URL="$d"
        ADMIN_USERNAME="$u"
        ADMIN_PASSWORD="$p"
        return 0
    fi
    return 1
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
    [ -n "$vault_id" ] && [ -n "$user" ] && ! _setupmno_vault_is_placeholder "$password" || return 1
    printf 'MINIO_USER=%s\nMINIO_PASSWORD=%s\nMINIO_PUBLIC_URL=%s\nMINIO_ADMIN_URL=%s\n' \
        "$user" "$password" "$public_url" "$admin_url" | setupmno_vault_set "$vault_id"
}

_setupmno_vault_import_legacy_minio() {
    local legacy_file="${1:-${SETUPMNO_LEGACY_MINIO_FILE:-${HOME:-/root}/dados_minio/dados_minio}}"
    local u p pub adm
    [ -f "$legacy_file" ] && [ ! -L "$legacy_file" ] || return 1
    u=$(awk -F: '/^MINIO_USER:/ {sub(/^[^:]*:[[:space:]]*/, ""); sub(/[[:space:]]+$/, ""); print; exit}' "$legacy_file")
    p=$(awk -F: '/^MINIO_PASSWORD:/ {sub(/^[^:]*:[[:space:]]*/, ""); sub(/[[:space:]]+$/, ""); print; exit}' "$legacy_file")
    pub=$(awk -F: '/^MINIO_PUBLIC_URL:/ {sub(/^[^:]*:[[:space:]]*/, ""); sub(/[[:space:]]+$/, ""); print; exit}' "$legacy_file")
    adm=$(awk -F: '/^MINIO_ADMIN_URL:/ {sub(/^[^:]*:[[:space:]]*/, ""); sub(/[[:space:]]+$/, ""); print; exit}' "$legacy_file")
    [ -n "$u" ] && ! _setupmno_vault_is_placeholder "$p" || return 1
    setupmno_vault_save_minio "minio_legacy" "$u" "$p" "$pub" "$adm"
}

setupmno_vault_redact_minio_file() {
    local target_file="${1:-${HOME:-/root}/dados_minio/dados_minio}"
    local payload u p pub adm tmp_file
    payload=$(setupmno_vault_get "minio_legacy" 2>/dev/null || true)
    [ -n "$payload" ] || return 1
    u=$(printf '%s\n' "$payload" | _setupmno_vault_kv_extract "MINIO_USER")
    p=$(printf '%s\n' "$payload" | _setupmno_vault_kv_extract "MINIO_PASSWORD")
    pub=$(printf '%s\n' "$payload" | _setupmno_vault_kv_extract "MINIO_PUBLIC_URL")
    adm=$(printf '%s\n' "$payload" | _setupmno_vault_kv_extract "MINIO_ADMIN_URL")
    [ -n "$u" ] && ! _setupmno_vault_is_placeholder "$p" || return 1

    mkdir -p "$(dirname "$target_file")" 2>/dev/null || return 1
    chmod 700 "$(dirname "$target_file")" 2>/dev/null || true
    tmp_file=$(mktemp "$(dirname "$target_file")/.dados_minio.tmp.XXXXXX") || return 1
    chmod 600 "$tmp_file" || { rm -f "$tmp_file"; return 1; }
    {
        printf 'MINIO_USER: %s\n' "$u"
        printf 'MINIO_PASSWORD: %s\n' "$SETUPMNO_VAULT_REDACTED"
        printf 'MINIO_PUBLIC_URL: %s\n' "$pub"
        printf 'MINIO_ADMIN_URL: %s\n' "$adm"
    } > "$tmp_file"
    mv -f "$tmp_file" "$target_file" || { rm -f "$tmp_file"; return 1; }
    chmod 600 "$target_file" 2>/dev/null || true
}

setupmno_vault_load_minio_env() {
    local payload u p pub adm sdir latest_enc=""
    if setupmno_vault_has "minio_legacy"; then
        payload=$(setupmno_vault_get "minio_legacy" 2>/dev/null || true)
    else
        sdir=$(_setupmno_vault_secrets_dir)
        if [ -d "$sdir" ]; then
            latest_enc=$(ls -1t "$sdir"/minio_*.enc 2>/dev/null | head -n1 || true)
            if [ -n "$latest_enc" ]; then
                local kname
                kname=$(basename "$latest_enc" .enc)
                payload=$(setupmno_vault_get "$kname" 2>/dev/null || true)
            fi
        fi
    fi
    if [ -z "${payload:-}" ] && _setupmno_vault_import_legacy_minio; then
        payload=$(setupmno_vault_get "minio_legacy" 2>/dev/null || true)
    fi
    [ -n "${payload:-}" ] || return 1
    u=$(printf '%s\n' "$payload" | _setupmno_vault_kv_extract "MINIO_USER")
    p=$(printf '%s\n' "$payload" | _setupmno_vault_kv_extract "MINIO_PASSWORD")
    pub=$(printf '%s\n' "$payload" | _setupmno_vault_kv_extract "MINIO_PUBLIC_URL")
    adm=$(printf '%s\n' "$payload" | _setupmno_vault_kv_extract "MINIO_ADMIN_URL")
    [ -n "$u" ] && ! _setupmno_vault_is_placeholder "$p" || return 1
    MINIO_USER="$u"
    MINIO_PASSWORD="$p"
    [ -n "$pub" ] && MINIO_PUBLIC_URL="$pub"
    [ -n "$adm" ] && MINIO_ADMIN_URL="$adm"
    return 0
}

setupmno_vault_save_file_blob() {
    local vault_key="$1" source_file="$2"
    [ -f "$source_file" ] && [ ! -L "$source_file" ] || return 1
    setupmno_vault_set "$vault_key" < "$source_file"
}

_setupmno_vault_extract_cf_token() {
    local line
    line=$(awk '/^CLOUDFLARE_API_TOKEN=/ {sub(/^CLOUDFLARE_API_TOKEN=/, ""); sub(/\r$/, ""); print; exit}')
    [ -n "$line" ] || return 1
    case "$line" in
        "'"*"'")
            line="${line#\'}"
            line="${line%\'}"
            ;;
        '"'*'"')
            line="${line#\"}"
            line="${line%\"}"
            ;;
        *)
            line=$(printf '%s' "$line" | sed 's/\\\([^a-zA-Z0-9_]\)/\1/g')
            ;;
    esac
    [ -n "$line" ] || return 1
    printf '%s' "$line"
}

setupmno_vault_save_cf_credentials() {
    local vault_key="${1:-cloudflare_credentials}" source_file="$2"
    local tok clean_payload
    [ -f "$source_file" ] && [ ! -L "$source_file" ] || return 1
    tok=$(_setupmno_vault_extract_cf_token < "$source_file" || true)
    ! _setupmno_vault_is_placeholder "$tok" || return 1
    clean_payload=$(grep -Ev '(setupmno_vault_load_cf_token|# Setup MNO Vault)' "$source_file" || true)
    [ -n "$clean_payload" ] || return 1
    printf '%s\n' "$clean_payload" | setupmno_vault_set "$vault_key"
}

setupmno_vault_load_cf_token() {
    local vault_key="${1:-cloudflare_credentials}"
    local payload tok
    setupmno_vault_has "$vault_key" || return 1
    payload=$(setupmno_vault_get "$vault_key" 2>/dev/null || true)
    [ -n "$payload" ] || return 1
    tok=$(printf '%s\n' "$payload" | _setupmno_vault_extract_cf_token || true)
    ! _setupmno_vault_is_placeholder "$tok" || return 1
    CLOUDFLARE_API_TOKEN="$tok"
    return 0
}

setupmno_vault_redact_cf_file() {
    local vault_key="${1:-cloudflare_credentials}"
    local target_file="${2:-/root/.cloudflared_config/cloudflare_credentials}"
    local payload tok tmp_file line guard_line="" has_token="false"
    _setupmno_vault_valid_key "$vault_key" || return 1
    [ -f "$target_file" ] && [ ! -L "$target_file" ] || return 1

    setupmno_vault_has "$vault_key" || return 1
    payload=$(setupmno_vault_get "$vault_key" 2>/dev/null || true)
    tok=$(printf '%s\n' "$payload" | _setupmno_vault_extract_cf_token || true)
    ! _setupmno_vault_is_placeholder "$tok" || return 1

    if grep -Fq "CLOUDFLARE_API_TOKEN='$SETUPMNO_VAULT_REDACTED'" "$target_file" 2>/dev/null && \
       grep -Fq "setupmno_vault_load_cf_token \"$vault_key\"" "$target_file" 2>/dev/null; then
        chmod 700 "$(dirname "$target_file")" 2>/dev/null || true
        chmod 600 "$target_file" 2>/dev/null || true
        return 0
    fi

    mkdir -p "$(dirname "$target_file")" 2>/dev/null || return 1
    chmod 700 "$(dirname "$target_file")" 2>/dev/null || true
    tmp_file=$(mktemp "$(dirname "$target_file")/.cf_cred.tmp.XXXXXX") || return 1
    chmod 600 "$tmp_file" || { rm -f "$tmp_file"; return 1; }

    while IFS= read -r line || [ -n "$line" ]; do
        case "$line" in
            CLOUDFLARE_API_TOKEN=*)
                printf "CLOUDFLARE_API_TOKEN='%s'\n" "$SETUPMNO_VAULT_REDACTED" >> "$tmp_file"
                has_token="true"
                ;;
            *setupmno_vault_load_cf_token*)
                ;;
            *cloudflare_app_guard.sh*)
                guard_line="$line"
                ;;
            *)
                printf '%s\n' "$line" >> "$tmp_file"
                ;;
        esac
    done < "$target_file"

    if [ "$has_token" != "true" ]; then
        rm -f "$tmp_file"
        return 1
    fi

    printf 'if ! declare -F setupmno_vault_load_cf_token >/dev/null 2>&1; then _smno_vs="${SETUPMNO_VAULT_SCRIPT:-/root/SetupLowCodeMno/setupmno_vault.sh}"; [ -f "$_smno_vs" ] && [ ! -L "$_smno_vs" ] && . "$_smno_vs" >/dev/null 2>&1 || true; unset _smno_vs; fi; declare -F setupmno_vault_load_cf_token >/dev/null 2>&1 && setupmno_vault_load_cf_token "%s" >/dev/null 2>&1 || true\n' \
        "$vault_key" >> "$tmp_file"

    if [ -n "$guard_line" ]; then
        printf '%s\n' "$guard_line" >> "$tmp_file"
    fi

    mv -f "$tmp_file" "$target_file" || { rm -f "$tmp_file"; return 1; }
    chmod 600 "$target_file" 2>/dev/null || true
}

setupmno_vault_migrate_legacy() {
    local portainer_file="${SETUPMNO_LEGACY_PORTAINER_FILE:-${HOME:-/root}/dados_portainer/dados_portainer}"
    local minio_file="${SETUPMNO_LEGACY_MINIO_FILE:-${HOME:-/root}/dados_minio/dados_minio}"
    local cf_file="${SETUPMNO_LEGACY_CLOUDFLARE_FILE:-/root/.cloudflared_config/cloudflare_credentials}"
    local trad_file="${SETUPMNO_LEGACY_TRADITIONAL_FILE:-/root/.tradicional_config/tradicional_credentials}"
    local domains_cred_dir="${SETUPMNO_LEGACY_DOMAINS_DIR:-/root/.setupmno/domains/credentials.d}"
    local pgbouncer_dir="${SETUPMNO_PGBOUNCER_DIR:-/etc/pgbouncer}"
    local home_dir="${SETUPMNO_LEGACY_HOME_DIR:-${HOME:-/root}}"
    local migrated=0 pg_pw=""

    setupmno_vault_init || return 1

    if [ -f "$portainer_file" ] && [ ! -L "$portainer_file" ]; then
        chmod 700 "$(dirname "$portainer_file")" 2>/dev/null || true
        chmod 600 "$portainer_file" 2>/dev/null || true
        if _setupmno_vault_import_legacy_portainer "$portainer_file"; then
            migrated=$((migrated + 1))
        fi
        if [ "${SETUPMNO_VAULT_KEEP_PLAINTEXT:-0}" != "1" ] && setupmno_vault_has "portainer"; then
            setupmno_vault_redact_portainer_file "$portainer_file" >/dev/null 2>&1 || true
        fi
    fi

    if [ -f "$minio_file" ] && [ ! -L "$minio_file" ]; then
        chmod 700 "$(dirname "$minio_file")" 2>/dev/null || true
        chmod 600 "$minio_file" 2>/dev/null || true
        if _setupmno_vault_import_legacy_minio "$minio_file"; then
            migrated=$((migrated + 1))
        fi
        if [ "${SETUPMNO_VAULT_KEEP_PLAINTEXT:-0}" != "1" ] && setupmno_vault_has "minio_legacy"; then
            setupmno_vault_redact_minio_file "$minio_file" >/dev/null 2>&1 || true
        fi
    fi

    if [ -f "$cf_file" ] && [ ! -L "$cf_file" ]; then
        chmod 700 "$(dirname "$cf_file")" 2>/dev/null || true
        chmod 600 "$cf_file" 2>/dev/null || true
        if setupmno_vault_save_cf_credentials "cloudflare_credentials" "$cf_file"; then
            migrated=$((migrated + 1))
        fi
        if [ "${SETUPMNO_VAULT_KEEP_PLAINTEXT:-0}" != "1" ] && setupmno_vault_has "cloudflare_credentials"; then
            setupmno_vault_redact_cf_file "cloudflare_credentials" "$cf_file" >/dev/null 2>&1 || true
        fi
    fi

    if [ -f "$trad_file" ] && [ ! -L "$trad_file" ]; then
        chmod 700 "$(dirname "$trad_file")" 2>/dev/null || true
        chmod 600 "$trad_file" 2>/dev/null || true
        if setupmno_vault_save_cf_credentials "tradicional_credentials" "$trad_file"; then
            migrated=$((migrated + 1))
        fi
        if [ "${SETUPMNO_VAULT_KEEP_PLAINTEXT:-0}" != "1" ] && setupmno_vault_has "tradicional_credentials"; then
            setupmno_vault_redact_cf_file "tradicional_credentials" "$trad_file" >/dev/null 2>&1 || true
        fi
    fi

    if [ -d "$domains_cred_dir" ] && [ ! -L "$domains_cred_dir" ]; then
        chmod 700 "$domains_cred_dir" 2>/dev/null || true
        for dcred in "$domains_cred_dir"/*.env; do
            [ -f "$dcred" ] && [ ! -L "$dcred" ] || continue
            chmod 600 "$dcred" 2>/dev/null || true
            local dkey
            dkey="cf_domain_$(basename "$dcred" .env | tr -c 'A-Za-z0-9_.-' '_')"
            dkey="${dkey:0:64}"
            if setupmno_vault_save_cf_credentials "$dkey" "$dcred"; then
                migrated=$((migrated + 1))
            fi
            if [ "${SETUPMNO_VAULT_KEEP_PLAINTEXT:-0}" != "1" ] && setupmno_vault_has "$dkey"; then
                setupmno_vault_redact_cf_file "$dkey" "$dcred" >/dev/null 2>&1 || true
            fi
        done
    fi

    if [ -f "$home_dir/postgres.yaml" ] && [ ! -L "$home_dir/postgres.yaml" ]; then
        chmod 600 "$home_dir/postgres.yaml" 2>/dev/null || true
        if ! setupmno_vault_has "postgres_password"; then
            pg_pw=$(sed -n 's/^[[:space:]]*-[[:space:]]*POSTGRES_PASSWORD=\(.*\)$/\1/p' "$home_dir/postgres.yaml" | head -n1 | tr -d '\r')
            if [ -n "$pg_pw" ]; then
                printf '%s' "$pg_pw" | setupmno_vault_set "postgres_password" && migrated=$((migrated + 1))
            fi
        fi
    fi

    for yml in "$home_dir"/*.yaml; do
        [ -f "$yml" ] && [ ! -L "$yml" ] && chmod 600 "$yml" 2>/dev/null || true
    done

    if [ -d "$pgbouncer_dir" ] && [ ! -L "$pgbouncer_dir" ]; then
        chmod 700 "$pgbouncer_dir" 2>/dev/null || true
        [ -f "$pgbouncer_dir/pgbouncer.ini" ] && chmod 600 "$pgbouncer_dir/pgbouncer.ini" 2>/dev/null || true
        [ -f "$pgbouncer_dir/userlist.txt" ] && chmod 600 "$pgbouncer_dir/userlist.txt" 2>/dev/null || true
    fi

    printf '%d\n' "$migrated"
}

setupmno_vault_check_legacy_stacks() {
    local issues=""
    command -v docker >/dev/null 2>&1 || return 0
    [ "$(docker info --format '{{.Swarm.LocalNodeState}}' 2>/dev/null || true)" = "active" ] || return 0

    if docker service inspect postgres_postgres >/dev/null 2>&1; then
        if docker service inspect -f '{{json .Endpoint.Ports}}' postgres_postgres 2>/dev/null | grep -q '"PublishedPort":5432'; then
            issues="${issues}postgres_port_5432,"
        fi
        if docker service inspect -f '{{json .Spec.TaskTemplate.ContainerSpec.Env}}' postgres_postgres 2>/dev/null | grep -q 'POSTGRES_PASSWORD='; then
            issues="${issues}postgres_env_password,"
        fi
    fi
    if docker service inspect traefik_traefik >/dev/null 2>&1; then
        if ! docker service ls -q --filter "name=socket_proxy_socket-proxy" 2>/dev/null | grep -q .; then
            issues="${issues}traefik_no_socket_proxy,"
        fi
    fi

    issues="${issues%,}"
    if [ -n "$issues" ]; then
        printf 'LEGACY_STACKS_DETECTED=%s\n' "$issues"
        return 10
    fi
    printf 'STACKS_HARDENED_OK\n'
    return 0
}

setupmno_vault_harden_stacks() {
    command -v docker >/dev/null 2>&1 || { printf 'ERRO: docker indisponível.\n' >&2; return 1; }
    [ "$(docker info --format '{{.Swarm.LocalNodeState}}' 2>/dev/null || true)" = "active" ] || {
        printf 'ERRO: Docker Swarm não está ativo.\n' >&2
        return 1
    }
    setupmno_vault_init || return 1

    # 1. Socket Proxy para Traefik (se Traefik existir e proxy estiver ausente)
    if docker service inspect traefik_traefik >/dev/null 2>&1 && ! docker service ls -q --filter "name=socket_proxy_socket-proxy" 2>/dev/null | grep -q .; then
        if ! docker network inspect socket_proxy >/dev/null 2>&1; then
            docker network create --driver=overlay --internal --opt encrypted socket_proxy >/dev/null 2>&1 || \
            docker network create --driver=overlay --internal socket_proxy >/dev/null 2>&1 || return 1
        fi
        local sp_yaml
        sp_yaml=$(mktemp /tmp/setupmno_sp.XXXXXX.yaml)
        chmod 600 "$sp_yaml"
        cat > "$sp_yaml" <<'EOL'
version: '3.7'
services:
  socket-proxy:
    image: ghcr.io/tecnativa/docker-socket-proxy:v0.4.2@sha256:1f3a6f303320723d199d2316a3e82b2e2685d86c275d5e3deeaf182573b47476
    environment:
      CONTAINERS: "1"
      SERVICES: "1"
      TASKS: "1"
      NETWORKS: "1"
      NODES: "1"
      INFO: "1"
      VERSION: "1"
      EVENTS: "1"
      POST: "0"
      EXEC: "0"
      SECRETS: "0"
      CONFIGS: "0"
      VOLUMES: "0"
      IMAGES: "0"
      BUILD: "0"
      COMMIT: "0"
      SYSTEM: "0"
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock:ro
    networks:
      - socket_proxy
    deploy:
      mode: replicated
      replicas: 1
      placement:
        constraints:
          - node.role == manager
      resources:
        limits:
          cpus: "0.25"
          memory: 128M
networks:
  socket_proxy:
    external: true
EOL
        docker stack deploy --prune -c "$sp_yaml" socket_proxy >/dev/null
        rm -f "$sp_yaml"
        for _w in $(seq 1 20); do
            _rep=$(docker service ls --filter "name=socket_proxy_socket-proxy" --format '{{.Replicas}}' 2>/dev/null | head -n1)
            [[ "$_rep" =~ ^[1-9][0-9]*/[1-9][0-9]*$ ]] && break
            sleep 2
        done
        docker service update --network-add socket_proxy traefik_traefik >/dev/null 2>&1 || true
        printf '✅ Socket Proxy implantado e anexado à rede do Traefik.\n'
    fi

    # 2. PostgreSQL: fechar porta 5432 e migrar para Docker Secret
    if docker service inspect postgres_postgres >/dev/null 2>&1; then
        local pg_env_pw=""
        pg_env_pw=$(docker service inspect -f '{{range .Spec.TaskTemplate.ContainerSpec.Env}}{{println .}}{{end}}' postgres_postgres 2>/dev/null | sed -n 's/^POSTGRES_PASSWORD=//p' | head -n1 || true)
        if [ -n "$pg_env_pw" ]; then
            printf '%s' "$pg_env_pw" | setupmno_vault_set "postgres_password"
        fi
        if setupmno_vault_has "postgres_password"; then
            setupmno_vault_export_docker_secret "setupmno_postgres_password" "postgres_password" || true
            local pg_args=()
            docker service inspect -f '{{json .Endpoint.Ports}}' postgres_postgres 2>/dev/null | grep -q '"PublishedPort":5432' && pg_args+=(--publish-rm 5432)
            docker service inspect -f '{{json .Spec.TaskTemplate.ContainerSpec.Secrets}}' postgres_postgres 2>/dev/null | grep -q 'setupmno_postgres_password' || pg_args+=(--secret-add source=setupmno_postgres_password,target=postgres_password)
            [ -n "$pg_env_pw" ] && pg_args+=(--env-add POSTGRES_PASSWORD_FILE=/run/secrets/postgres_password --env-rm POSTGRES_PASSWORD)
            if [ "${#pg_args[@]}" -gt 0 ]; then
                docker service update "${pg_args[@]}" postgres_postgres >/dev/null
                printf '✅ PostgreSQL blindado (porta 5432 fechada e Docker Secret aplicado).\n'
            fi
        fi
    fi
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
        --check-stacks)
            setupmno_vault_check_legacy_stacks
            ;;
        --harden-stacks)
            setupmno_vault_harden_stacks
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
  --migrate                           Importa credenciais legadas, redige senhas em claro e trava permissões
  --check-stacks                      Verifica se stacks Swarm legadas expõem porta 5432 ou docker.sock
  --harden-stacks                     Aplica Secrets, Socket Proxy e fechamento da porta 5432 em stacks existentes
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
