#!/usr/bin/env bash
# ==============================================================================
# SECURITY & BOUNDARY GATE TEST — FRONTEIRA GITHUB PÚBLICO VS PRIVADO
# ==============================================================================
set -euo pipefail

project_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source_root=$(cd "$project_dir/.." && pwd)
repo_root=$(cd "$source_root/.." && pwd)

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

fail() {
    printf 'SECURITY_GATE_FAIL: %s\n' "$1" >&2
    exit 1
}

# 1. Validar .gitignore contra vazamentos da fronteira privada
gitignore="$repo_root/.gitignore"
[ -f "$gitignore" ] || fail ".gitignore ausente na raiz do repositório."
for required_ignore in \
    '3_distribuicao/' \
    '3B_distribuicao_opensource/' \
    '*.key' \
    '*.pem' \
    '*.sec' \
    '*.agekey' \
    '*.priv' \
    '*.x.c' \
    '*.vault' \
    '.setupmno-private/' \
    'cloudflare_credentials' \
    'dados_portainer'
do
    grep -Fq -- "$required_ignore" "$gitignore" || fail ".gitignore não bloqueia '$required_ignore'."
done

# 2. Verificar ausência de artefatos privados ou chaves rastreadas no Git
if command -v git >/dev/null 2>&1 && git -C "$repo_root" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    tracked_forbidden=$(git -C "$repo_root" ls-files | grep -E '(^|/)(\.env(\..*)?$|.*\.(key|pem|p12|pfx|jks|keystore|sec|agekey|priv|x\.c|vault)$|credentials\..*|secrets\..*|dados_portainer|cloudflare_credentials|3_distribuicao/|3B_distribuicao_opensource/)' || true)
    [ -z "$tracked_forbidden" ] || fail "Arquivos sensíveis rastreados no Git: $tracked_forbidden"
fi

# 3. Scanner de segredos e chaves privadas em arquivos versionados
secret_scan_hits=$(grep -rnE \
    --exclude='security-boundary_test.sh' \
    --exclude='SECURITY.md' \
    --exclude-dir='.git' \
    --exclude-dir='3_distribuicao' \
    --exclude-dir='3A_distribuicao_livre' \
    --exclude-dir='3B_distribuicao_opensource' \
    --exclude-dir='backup' \
    '-----BEGIN ([A-Z0-9]+ )?PRIVATE KEY-----|AGE-SECRET-KEY-1[0-9A-Z]{20,}|ghp_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|AKIA[0-9A-Z]{16}' \
    "$repo_root/1_codigo_fonte" "$repo_root/2_empacotador" "$repo_root/.github" "$repo_root/install.sh" 2>/dev/null || true)
[ -z "$secret_scan_hits" ] || fail "Possível segredo/chave privada encontrado no código público: $secret_scan_hits"

# 4. Paridade estrita entre /install.sh e /1_codigo_fonte/setup-mno-open.sh + endurecimento TLS/download
bootstrap_open="$source_root/setup-mno-open.sh"
root_install="$repo_root/install.sh"
[ -f "$bootstrap_open" ] && [ -f "$root_install" ] || fail "setup-mno-open.sh ou install.sh ausente."
bash -n "$bootstrap_open"
bash -n "$root_install"
cmp -s "$bootstrap_open" "$root_install" || fail "/install.sh e /1_codigo_fonte/setup-mno-open.sh estão divergentes."

if grep -Ehv '^[[:space:]]*(#|echo[[:space:]])' "$bootstrap_open" "$repo_root/2_empacotador/"*.sh | grep -Eq 'curl[^|]*\|[[:space:]]*(tar|bash|sh)\b'; then
    fail "Encontrado pipe direto inseguro curl | tar/sh no bootstrap open-source ou empacotadores."
fi
grep -Fq -- "--proto '=https' --tlsv1.2" "$bootstrap_open" || fail "Bootstrap sem fixação TLS 1.2+ no download."
grep -Fq 'mktemp -d /tmp/setupmno_download.XXXXXX' "$bootstrap_open" || fail "Bootstrap sem diretório temporário seguro (mktemp)."
grep -Fq 'setupmno_vault_migrate_legacy' "$bootstrap_open" || fail "Bootstrap sem migração automática do Cofre ao atualizar."

# 5. Testes funcionais de segurança de arquivo (path traversal, symlink escape, zip traversal)
extract_function() {
    local fn_name="$1" script="$2"
    awk -v name="$fn_name" '
        $0 ~ "^" name "\\(\\)" { inside=1 }
        inside { print }
        inside && /^}/ { exit }
    ' "$script"
}

harness="$test_tmp/verify_helpers.sh"
{
    printf '#!/usr/bin/env bash\nset -euo pipefail\n'
    extract_function setupmno_verify_tar_entries "$bootstrap_open"
    extract_function setupmno_verify_zip_entries "$bootstrap_open"
    extract_function setupmno_verify_sha256_manifest "$bootstrap_open"
    extract_function setupmno_verify_ed25519_sig "$bootstrap_open"
} > "$harness"

# 5a. Tar válido com symlink relativo local deve PASSAR
mkdir -p "$test_tmp/tar_good/pkg"
printf 'echo ok\n' > "$test_tmp/tar_good/pkg/install.sh"
ln -s install.sh "$test_tmp/tar_good/pkg/install"
tar -czf "$test_tmp/good.tar.gz" -C "$test_tmp/tar_good" pkg
bash -c "source '$harness'; setupmno_verify_tar_entries '$test_tmp/good.tar.gz'" \
    || fail "Tar válido com symlink local foi rejeitado indevidamente."

# 5b. Tar malicioso com symlink escapando (/etc/passwd) deve FALHAR
mkdir -p "$test_tmp/tar_bad_sym/pkg"
ln -s /etc/passwd "$test_tmp/tar_bad_sym/pkg/evil"
tar -czf "$test_tmp/bad_sym.tar.gz" -C "$test_tmp/tar_bad_sym" pkg
if bash -c "source '$harness'; setupmno_verify_tar_entries '$test_tmp/bad_sym.tar.gz'"; then
    fail "Tar com symlink absoluto (/etc/passwd) NÃO foi bloqueado."
fi

# 5c. Tar malicioso com symlink traversal (../../etc/shadow) deve FALHAR
mkdir -p "$test_tmp/tar_bad_rel/pkg"
ln -s ../../etc/shadow "$test_tmp/tar_bad_rel/pkg/evil2"
tar -czf "$test_tmp/bad_rel.tar.gz" -C "$test_tmp/tar_bad_rel" pkg
if bash -c "source '$harness'; setupmno_verify_tar_entries '$test_tmp/bad_rel.tar.gz'"; then
    fail "Tar com symlink traversal (..) NÃO foi bloqueado."
fi

# 5d. Tar malicioso com path traversal literal (../escape.sh) deve FALHAR
python3 - "$test_tmp/bad_path.tar.gz" <<'PY'
import io, sys, tarfile
with tarfile.open(sys.argv[1], "w:gz") as tf:
    data = b"#!/bin/sh\necho pwn\n"
    info = tarfile.TarInfo("../escape.sh")
    info.size = len(data)
    tf.addfile(info, io.BytesIO(data))
PY
if bash -c "source '$harness'; setupmno_verify_tar_entries '$test_tmp/bad_path.tar.gz'"; then
    fail "Tar com path traversal (../escape.sh) NÃO foi bloqueado."
fi

# 5e. Zip malicioso com path traversal (../escape.sh) deve FALHAR
python3 - "$test_tmp/bad_path.zip" <<'PY'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1], "w") as zf:
    zf.writestr("../escape.sh", "echo pwn\n")
PY
if bash -c "source '$harness'; setupmno_verify_zip_entries '$test_tmp/bad_path.zip'"; then
    fail "Zip com path traversal (../escape.sh) NÃO foi bloqueado."
fi

# 6. Testes funcionais de assinatura Ed25519 offline e bloqueio de chave dentro do repo
signer="$repo_root/2_empacotador/assinar_release_opensource.sh"
[ -x "$signer" ] || fail "assinar_release_opensource.sh ausente ou não executável."
bash -n "$signer"

if SETUPMNO_RELEASE_SIGNING_KEY="$repo_root/fake_inside.key" "$signer" --init-keys "$repo_root/fake_inside.key" "$test_tmp/pub.key" 2>/dev/null; then
    rm -f "$repo_root/fake_inside.key"
    fail "assinar_release_opensource.sh aceitou gravar chave privada dentro do repositório!"
fi

ext_priv="$test_tmp/ext_keys/release.key"
ext_pub="$test_tmp/release.pub"
dist_mock="$test_tmp/dist_mock"
mkdir -p "$dist_mock"
printf 'hello setup mno\n' > "$dist_mock/install.sh"
(cd "$dist_mock" && sha256sum install.sh > SHA256SUMS.txt)

SETUPMNO_RELEASE_SIGNING_KEY="$ext_priv" "$signer" --init-keys "$ext_priv" "$ext_pub" >/dev/null
SETUPMNO_RELEASE_SIGNING_KEY="$ext_priv" "$signer" "$dist_mock" >/dev/null
"$signer" --verify "$dist_mock" >/dev/null || fail "Falha na verificação de assinatura Ed25519 válida."

# Adulterar payload deve invalidar verificação
printf 'tampered!\n' >> "$dist_mock/install.sh"
if "$signer" --verify "$dist_mock" >/dev/null 2>&1; then
    fail "Arquivo adulterado passou pela verificação SHA256SUMS.txt."
fi

# Restaurar arquivo e adulterar assinatura deve invalidar verificação
printf 'hello setup mno\n' > "$dist_mock/install.sh"
python3 - "$dist_mock/SHA256SUMS.txt.sig" <<'PY'
import pathlib, sys
p = pathlib.Path(sys.argv[1])
b = bytearray(p.read_bytes())
b[0] ^= 0xFF
p.write_bytes(bytes(b))
PY
if "$signer" --verify "$dist_mock" >/dev/null 2>&1; then
    fail "Assinatura Ed25519 adulterada passou pela verificação!"
fi

# 7. Paridade estrita entre scripts x86 e ARM + sintaxe bash -n em todos os módulos
x86_dir="$source_root/x86/SetupLowCodeMno"
arm_dir="$source_root/arm/SetupLowCodeMno"
arch_diffs=0
for f in "$x86_dir"/*.sh; do
    base=$(basename "$f")
    arm_f="$arm_dir/$base"
    [ -f "$arm_f" ] || fail "Script $base existe em x86 mas está ausente em arm."
    bash -n "$f" || fail "Sintaxe Bash inválida em x86/$base"
    bash -n "$arm_f" || fail "Sintaxe Bash inválida em arm/$base"
    case "$base" in
        dockerswarm.sh|install.sh|waha.sh)
            arch_diffs=$((arch_diffs + 1))
            ;;
        *)
            cmp -s "$f" "$arm_f" || fail "Divergência x86 <-> ARM não permitida em $base"
            ;;
    esac
done
for f in "$arm_dir"/*.sh; do
    base=$(basename "$f")
    [ -f "$x86_dir/$base" ] || fail "Script $base existe em arm mas está ausente em x86."
done

# 7b. Blindagem Etapa 2 (Docker Secrets + Cofre Criptografado em x86 e ARM)
#     e Blindagem Etapa 3 (Fechamento de Portas Internas + Socket Proxy)
for arch_check in x86 arm; do
    ds="$source_root/$arch_check/SetupLowCodeMno/dockerswarm.sh"
    mn="$source_root/$arch_check/SetupLowCodeMno/minio.sh"
    dz="$source_root/$arch_check/SetupLowCodeMno/dozzle.sh"

    grep -Fq 'POSTGRES_PASSWORD_FILE=/run/secrets/postgres_password' "$ds" || fail "$arch_check/dockerswarm.sh sem POSTGRES_PASSWORD_FILE."
    ! grep -Fq 'POSTGRES_PASSWORD=$postgres_senha' "$ds" || fail "$arch_check/dockerswarm.sh ainda expõe POSTGRES_PASSWORD em env."
    ! grep -Fq 'postgres_senhapostgres' "$ds" || fail "$arch_check/dockerswarm.sh ainda contém bug \$postgres_senhapostgres."
    ! grep -Fq 'chmod 644 /etc/pgbouncer/*' "$ds" || fail "$arch_check/dockerswarm.sh ainda usa chmod 644 /etc/pgbouncer/*."
    ! grep -Fq 'DB_PASSWORD=$postgres_senha' "$ds" || fail "$arch_check/dockerswarm.sh ainda expõe DB_PASSWORD no PgBouncer."
    grep -Fq 'setupmno_pgbouncer_ini' "$ds" || fail "$arch_check/dockerswarm.sh sem Docker Secret setupmno_pgbouncer_ini."
    grep -Fq 'setupmno_vault_redact_portainer_file' "$ds" || fail "$arch_check/dockerswarm.sh sem redação de dados_portainer."
    grep -Fq 'setupmno_vault_redact_cf_file' "$ds" || fail "$arch_check/dockerswarm.sh sem redação automática de cloudflare_credentials/tradicional_credentials."
    grep -Fq 'setupmno_vault_load_cf_token' "$source_root/$arch_check/SetupLowCodeMno/setupmno_vault.sh" || fail "$arch_check/setupmno_vault.sh sem loader transparente setupmno_vault_load_cf_token."
    grep -Fq 'MINIO_ROOT_PASSWORD_FILE=/run/secrets/minio_root_password' "$mn" || fail "$arch_check/minio.sh sem MINIO_ROOT_PASSWORD_FILE."
    ! grep -Fq 'MINIO_ROOT_PASSWORD=$senhaminio' "$mn" || fail "$arch_check/minio.sh ainda expõe MINIO_ROOT_PASSWORD em env."
    for reader_file in "$source_root/$arch_check/SetupLowCodeMno/"*.sh; do
        rbase=$(basename "$reader_file")
        [ "$rbase" = "setupmno_vault.sh" ] && continue
        [ "$rbase" = "setupmno_control.sh" ] && continue
        # navidrome.sh preserva hash canônico selado pela evidência oficial 2026-08-14 até nova homologação
        [ "$rbase" = "navidrome.sh" ] && continue
        if grep -Fq 'ADMIN_PASSWORD=$(grep "Senha:"' "$reader_file" && ! grep -Eq 'setupmno_vault_(load_portainer_env|get_portainer)' "$reader_file"; then
            fail "$arch_check/$rbase lê dados_portainer sem suporte ao Cofre."
        fi
        if grep -Fq 'MINIO_PASSWORD=$(grep "MINIO_PASSWORD:"' "$reader_file" && ! grep -Eq 'setupmno_vault_(load_minio_env|save_minio)' "$reader_file"; then
            fail "$arch_check/$rbase lê dados_minio sem suporte ao Cofre."
        fi
    done

    ! grep -Eq '^[[:space:]]*-[[:space:]]*5432:5432' "$ds" || fail "$arch_check/dockerswarm.sh ainda publica porta 5432:5432 do PostgreSQL."
    grep -Fq -- '--providers.docker.endpoint=tcp://socket_proxy_socket-proxy:2375' "$ds" || fail "$arch_check/dockerswarm.sh sem endpoint Socket Proxy para Traefik."
    ! grep -Fq -- '--providers.docker.endpoint=unix:///var/run/docker.sock' "$ds" || fail "$arch_check/dockerswarm.sh ainda expõe docker.sock direto ao Traefik."
    grep -Fq 'docker network create --driver=overlay --internal' "$ds" || fail "$arch_check/dockerswarm.sh sem rede --internal para socket_proxy."
    ! grep -Fq '/var/run/docker.sock:/var/run/docker.sock"' "$dz" || fail "$arch_check/dozzle.sh ainda monta docker.sock em modo escrita."
    ! grep -Fq '4040:8080' "$dz" || fail "$arch_check/dozzle.sh ainda expõe porta 4040:8080."

    for closed_script_spec in \
        "odoo.sh:5434:5432" \
        "moodle.sh:3307:3306" \
        "rabbitmq.sh:5672:5672" \
        "chatwootorig_desbloq__evo2_rabbitmq_minio.sh:5672:5672" \
        "chatwooto_evo2_rabbitmq_minio.sh:5672:5672" \
        "qdrant.sh:6333:6333" \
        "chromadb.sh:8000:8000" \
        "neo4j.sh:7474:7474" \
        "memgraph.sh:7687:7687" \
        "redicommander.sh:8082:8081" \
        "weaviate.sh:8085:8080" \
        "cognee.sh:8001:8000" \
        "openclawpro.sh:6333:6333"
    do
        sfile="${closed_script_spec%%:*}"
        sport="${closed_script_spec#*:}"
        ! grep -Fq "$sport" "$source_root/$arch_check/SetupLowCodeMno/$sfile" || fail "$arch_check/$sfile ainda expõe porta interna $sport."
    done
done

# 7c. Consistência de versão e Política de Releases
x86_ver=$(sed -n 's/^VERSIONSETUP="\([^"]*\)"/\1/p' "$x86_dir/install.sh" | head -n1)
[ -n "$x86_ver" ] || fail "VERSIONSETUP ausente em x86/install.sh."
for ver_file in \
    "$bootstrap_open" \
    "$root_install" \
    "$source_root/arm/SetupLowCodeMno/install.sh" \
    "$source_root/x86/start_full.sh" \
    "$source_root/arm/start_arm_full.sh" \
    "$source_root/setup-mno.sh" \
    "$source_root/setup-mno-oracle.sh"
do
    v_found=$(sed -n 's/^VERSIONSETUP="\([^"]*\)"/\1/p' "$ver_file" | head -n1)
    [ "$v_found" = "$x86_ver" ] || fail "Versão divergente em $ver_file ($v_found != $x86_ver)."
done
[ -f "$repo_root/RELEASE_POLICY.md" ] || fail "RELEASE_POLICY.md ausente na raiz."
[ -f "$repo_root/CHANGELOG.md" ] || fail "CHANGELOG.md ausente na raiz."
[ -f "$repo_root/docs/releases/v${x86_ver}.md" ] || fail "Notas de release ausentes em docs/releases/v${x86_ver}.md."
grep -Fq "## [${x86_ver}]" "$repo_root/CHANGELOG.md" || fail "CHANGELOG.md sem entrada para versão ${x86_ver}."

# Verificar script de segurança existente (read-only) e empacotadores
bash -n "$repo_root/2_empacotador/gerar_distribuicao_opensource.sh"
bash -n "$repo_root/2_empacotador/gerar_distribuicao.sh"
bash -n "$repo_root/2_empacotador/definir_versao.sh"

printf 'SECURITY_BOUNDARY_GATE_OK tar_zip_guards=ok ed25519_offline=ok x86_arm_parity=ok secrets_vault=ok ports_socket_proxy=ok release_policy=ok version=%s arch_specific=%d\n' "$x86_ver" "$arch_diffs"
