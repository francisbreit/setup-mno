#!/usr/bin/env bash
set -euo pipefail

project_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source_root=$(cd "$project_dir/.." && pwd)
x86_vault="$source_root/x86/SetupLowCodeMno/setupmno_vault.sh"
arm_vault="$source_root/arm/SetupLowCodeMno/setupmno_vault.sh"

[ -f "$x86_vault" ] && [ -f "$arm_vault" ] || {
    printf 'ERRO: setupmno_vault.sh ausente em x86 ou arm.\n' >&2
    exit 1
}
cmp -s "$x86_vault" "$arm_vault" || {
    printf 'ERRO: divergência entre x86/setupmno_vault.sh e arm/setupmno_vault.sh.\n' >&2
    exit 1
}
bash -n "$x86_vault"

test_dir=$(mktemp -d)
trap 'rm -rf "$test_dir"' EXIT
export SETUPMNO_VAULT_DIR="$test_dir/vault"

. "$x86_vault"

# 1. Inicialização, chave mestra e permissões estritas (0700 / 0600)
setupmno_vault_init
[ "$(stat -c '%a' "$SETUPMNO_VAULT_DIR")" = "700" ]
[ "$(stat -c '%a' "$SETUPMNO_VAULT_DIR/secrets")" = "700" ]
[ "$(stat -c '%a' "$SETUPMNO_VAULT_DIR/master.key")" = "600" ]

# 2. Criptografia AES-256-CBC + PBKDF2 e round-trip
printf 'SuperSenha@MNO#2026' | setupmno_vault_set "postgres_password"
setupmno_vault_has "postgres_password"
enc_file="$SETUPMNO_VAULT_DIR/secrets/postgres_password.enc"
[ "$(stat -c '%a' "$enc_file")" = "600" ]
if grep -Fq 'SuperSenha@MNO#2026' "$enc_file"; then
    printf 'ERRO: segredo encontrado em texto claro dentro do arquivo .enc!\n' >&2
    exit 1
fi
dec=$(setupmno_vault_get "postgres_password")
[ "$dec" = "SuperSenha@MNO#2026" ]

# 3. Bloqueio de path traversal e symlinks
if printf 'bad' | setupmno_vault_set "../escape" 2>/dev/null; then
    printf 'ERRO: vault aceitou nome com path traversal!\n' >&2
    exit 1
fi
ln -s /etc/passwd "$SETUPMNO_VAULT_DIR/secrets/evil_link.enc"
if printf 'bad' | setupmno_vault_set "evil_link" 2>/dev/null; then
    printf 'ERRO: vault sobrescreveu symlink!\n' >&2
    exit 1
fi
if setupmno_vault_get "evil_link" 2>/dev/null; then
    printf 'ERRO: vault leu arquivo através de symlink!\n' >&2
    exit 1
fi

# 4. Migração automática de credenciais legadas e endurecimento de permissões
legacy_port_dir="$test_dir/dados_portainer"
legacy_pgb_dir="$test_dir/etc_pgbouncer"
mkdir -p "$legacy_port_dir" "$legacy_pgb_dir"
chmod 755 "$legacy_port_dir" "$legacy_pgb_dir"
cat > "$legacy_port_dir/dados_portainer" <<'EOF'
[ PORTAINER ]

Dominio do portainer: portainer.exemplo.local

Usuario: adminmno

Senha: LegacyPassword999
EOF
chmod 644 "$legacy_port_dir/dados_portainer"
printf 'password=pgpass\n' > "$legacy_pgb_dir/pgbouncer.ini"
printf '"postgres" "md5abc"\n' > "$legacy_pgb_dir/userlist.txt"
chmod 644 "$legacy_pgb_dir/pgbouncer.ini" "$legacy_pgb_dir/userlist.txt"

export SETUPMNO_LEGACY_PORTAINER_FILE="$legacy_port_dir/dados_portainer"
export SETUPMNO_LEGACY_MINIO_FILE="$test_dir/dados_minio/dados_minio"
export SETUPMNO_LEGACY_CLOUDFLARE_FILE="$test_dir/cloudflared_config/cloudflare_credentials"
export SETUPMNO_LEGACY_TRADITIONAL_FILE="$test_dir/tradicional_config/tradicional_credentials"
export SETUPMNO_LEGACY_DOMAINS_DIR="$test_dir/domains_creds"
export SETUPMNO_LEGACY_HOME_DIR="$test_dir/legacy_home"
export SETUPMNO_PGBOUNCER_DIR="$legacy_pgb_dir"
export SETUPMNO_VAULT_SCRIPT="$x86_vault"
mkdir -p "$test_dir/dados_minio" "$test_dir/cloudflared_config" "$test_dir/tradicional_config" "$SETUPMNO_LEGACY_DOMAINS_DIR" "$SETUPMNO_LEGACY_HOME_DIR"
chmod 755 "$test_dir/dados_minio" "$test_dir/cloudflared_config" "$test_dir/tradicional_config"
cat > "$SETUPMNO_LEGACY_CLOUDFLARE_FILE" <<'EOF'
CLOUDFLARE_API_TOKEN=cfut_LegacyTokenSecret1234567890
CLOUDFLARE_ACCOUNT_ID=acc1234567890
CLOUDFLARE_ZONE_ID=zone1234567890
CLOUDFLARE_ZONE_NAME=exemplo.local
TUNNEL_NAME=setupmno-primary-abc123
TUNNEL_ID=11111111-2222-3333-4444-555555555555
TUNNEL_OWNERSHIP=setupmno
[ -f /root/SetupLowCodeMno/cloudflare_app_guard.sh ] && . /root/SetupLowCodeMno/cloudflare_app_guard.sh
EOF
chmod 644 "$SETUPMNO_LEGACY_CLOUDFLARE_FILE"
cat > "$SETUPMNO_LEGACY_TRADITIONAL_FILE" <<'EOF'
nome_servidor=srv01.exemplo.local
criar_dns=1
CLOUDFLARE_API_TOKEN=cfut_LegacyTradToken987654321
CLOUDFLARE_ZONE_ID=zone987654
CLOUDFLARE_ACCOUNT_ID=acc987654
CLOUDFLARE_ZONE_NAME=exemplo.local
EOF
chmod 644 "$SETUPMNO_LEGACY_TRADITIONAL_FILE"
cat > "$SETUPMNO_LEGACY_MINIO_FILE" <<'EOF'
MINIO_USER: miniouser
MINIO_PASSWORD: LegacyMinioPassword777
MINIO_PUBLIC_URL: s3.exemplo.local
MINIO_ADMIN_URL: minio.exemplo.local
EOF
chmod 644 "$SETUPMNO_LEGACY_MINIO_FILE"
cat > "$SETUPMNO_LEGACY_HOME_DIR/postgres.yaml" <<'EOF'
services:
  postgres:
    environment:
      - POSTGRES_PASSWORD=PgYamlLegacyPass42
EOF
chmod 644 "$SETUPMNO_LEGACY_HOME_DIR/postgres.yaml"

setupmno_vault_delete "postgres_password"
migrated=$(setupmno_vault_migrate_legacy)
[ "$migrated" -eq 5 ]
[ "$(stat -c '%a' "$legacy_port_dir")" = "700" ]
[ "$(stat -c '%a' "$legacy_port_dir/dados_portainer")" = "600" ]
[ "$(stat -c '%a' "$test_dir/dados_minio")" = "700" ]
[ "$(stat -c '%a' "$SETUPMNO_LEGACY_MINIO_FILE")" = "600" ]
[ "$(stat -c '%a' "$test_dir/cloudflared_config")" = "700" ]
[ "$(stat -c '%a' "$SETUPMNO_LEGACY_CLOUDFLARE_FILE")" = "600" ]
[ "$(stat -c '%a' "$test_dir/tradicional_config")" = "700" ]
[ "$(stat -c '%a' "$SETUPMNO_LEGACY_TRADITIONAL_FILE")" = "600" ]
[ "$(stat -c '%a' "$SETUPMNO_LEGACY_HOME_DIR/postgres.yaml")" = "600" ]
[ "$(stat -c '%a' "$legacy_pgb_dir")" = "700" ]
[ "$(stat -c '%a' "$legacy_pgb_dir/pgbouncer.ini")" = "600" ]
[ "$(stat -c '%a' "$legacy_pgb_dir/userlist.txt")" = "600" ]

# Redação automática: senhas e tokens em texto claro não podem mais existir em disco
if grep -Fq 'LegacyPassword999' "$legacy_port_dir/dados_portainer"; then
    printf 'ERRO: senha do Portainer continuou em texto claro após --migrate!\n' >&2
    exit 1
fi
grep -Fq '[PROTEGIDO_NO_COFRE_AES256]' "$legacy_port_dir/dados_portainer"
if grep -Fq 'LegacyMinioPassword777' "$SETUPMNO_LEGACY_MINIO_FILE"; then
    printf 'ERRO: senha do MinIO continuou em texto claro após --migrate!\n' >&2
    exit 1
fi
grep -Fq '[PROTEGIDO_NO_COFRE_AES256]' "$SETUPMNO_LEGACY_MINIO_FILE"
if grep -Fq 'cfut_LegacyTokenSecret1234567890' "$SETUPMNO_LEGACY_CLOUDFLARE_FILE"; then
    printf 'ERRO: CLOUDFLARE_API_TOKEN continuou em texto claro em cloudflare_credentials!\n' >&2
    exit 1
fi
grep -Fq "CLOUDFLARE_API_TOKEN='[PROTEGIDO_NO_COFRE_AES256]'" "$SETUPMNO_LEGACY_CLOUDFLARE_FILE"
grep -Fq 'CLOUDFLARE_ZONE_ID=zone1234567890' "$SETUPMNO_LEGACY_CLOUDFLARE_FILE"
if grep -Fq 'cfut_LegacyTradToken987654321' "$SETUPMNO_LEGACY_TRADITIONAL_FILE"; then
    printf 'ERRO: CLOUDFLARE_API_TOKEN continuou em texto claro em tradicional_credentials!\n' >&2
    exit 1
fi
grep -Fq "CLOUDFLARE_API_TOKEN='[PROTEGIDO_NO_COFRE_AES256]'" "$SETUPMNO_LEGACY_TRADITIONAL_FILE"
[ "$(setupmno_vault_get "postgres_password")" = "PgYamlLegacyPass42" ]

# Source em subshell limpa restaura o token real automaticamente na memória do shell!
restored_cf_tok=$(bash -c "export SETUPMNO_VAULT_DIR='$SETUPMNO_VAULT_DIR' SETUPMNO_VAULT_SCRIPT='$x86_vault'; source '$SETUPMNO_LEGACY_CLOUDFLARE_FILE'; printf '%s|%s|%s' \"\$CLOUDFLARE_API_TOKEN\" \"\$CLOUDFLARE_ZONE_ID\" \"\$TUNNEL_ID\"")
[ "$restored_cf_tok" = "cfut_LegacyTokenSecret1234567890|zone1234567890|11111111-2222-3333-4444-555555555555" ]
restored_trad_tok=$(bash -c "export SETUPMNO_VAULT_DIR='$SETUPMNO_VAULT_DIR' SETUPMNO_VAULT_SCRIPT='$x86_vault'; source '$SETUPMNO_LEGACY_TRADITIONAL_FILE'; printf '%s|%s' \"\$CLOUDFLARE_API_TOKEN\" \"\$nome_servidor\"")
[ "$restored_trad_tok" = "cfut_LegacyTradToken987654321|srv01.exemplo.local" ]

# Idempotência: segunda execução de --migrate NÃO sobrescreve segredo com placeholder
migrated_second=$(setupmno_vault_migrate_legacy)
[ "$migrated_second" -eq 0 ]
restored_cf_tok_after=$(bash -c "export SETUPMNO_VAULT_DIR='$SETUPMNO_VAULT_DIR' SETUPMNO_VAULT_SCRIPT='$x86_vault'; source '$SETUPMNO_LEGACY_CLOUDFLARE_FILE'; printf '%s' \"\$CLOUDFLARE_API_TOKEN\"")
[ "$restored_cf_tok_after" = "cfut_LegacyTokenSecret1234567890" ]

[ "$(setupmno_vault_get_portainer dominio)" = "portainer.exemplo.local" ]
[ "$(setupmno_vault_get_portainer usuario)" = "adminmno" ]
[ "$(setupmno_vault_get_portainer senha)" = "LegacyPassword999" ]
setupmno_vault_load_portainer_env
[ "$PORTAINER_URL" = "portainer.exemplo.local" ]
[ "$ADMIN_USERNAME" = "adminmno" ]
[ "$ADMIN_PASSWORD" = "LegacyPassword999" ]
setupmno_vault_load_minio_env
[ "$MINIO_USER" = "miniouser" ]
[ "$MINIO_PASSWORD" = "LegacyMinioPassword777" ]

printf 'SuperSenha@MNO#2026' | setupmno_vault_set "postgres_password"

# 5. Exportação para Docker Secret via mock docker CLI (stdin, zero argumento plaintext)
mock_bin="$test_dir/bin"
mkdir -p "$mock_bin"
cat > "$mock_bin/docker" <<'EOF'
#!/usr/bin/env bash
if [ "$1" = "secret" ] && [ "$2" = "inspect" ]; then
    exit 1
fi
if [ "$1" = "secret" ] && [ "$2" = "create" ]; then
    cat > "${SETUPMNO_TEST_SECRET_CAPTURE:?}"
    printf 'secret_id_%s\n' "$3"
    exit 0
fi
exit 1
EOF
chmod +x "$mock_bin/docker"
export SETUPMNO_TEST_SECRET_CAPTURE="$test_dir/captured_secret.txt"
PATH="$mock_bin:$PATH" setupmno_vault_export_docker_secret "setupmno_postgres_password" "postgres_password"
[ "$(cat "$SETUPMNO_TEST_SECRET_CAPTURE")" = "SuperSenha@MNO#2026" ]

printf 'VAULT_TESTS_OK aes256_pbkdf2=ok permissions=0700_0600 traversal_symlink_blocked=ok migration=ok docker_secret_stdin=ok\n'
