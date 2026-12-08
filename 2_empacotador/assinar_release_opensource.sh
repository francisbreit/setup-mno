#!/usr/bin/env bash
# ==============================================================================
# ASSINADOR DE RELEASES OPEN-SOURCE (Ed25519 OFFLINE / ZERO CHAVE NO GITHUB)
# ==============================================================================
set -euo pipefail

BASE_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
DEFAULT_DIST_DIR="$BASE_DIR/3B_distribuicao_opensource"
DEFAULT_PUB_REPO="$BASE_DIR/1_codigo_fonte/setupmno-release.pub"
DEFAULT_PRIV_KEY="${SETUPMNO_RELEASE_SIGNING_KEY:-$HOME/.setupmno-private/setupmno-release.key}"

resolve_abs() {
    local target="$1"
    if command -v readlink >/dev/null 2>&1; then
        readlink -f "$target" 2>/dev/null || printf '%s\n' "$target"
    else
        printf '%s\n' "$target"
    fi
}

ensure_private_key_outside_repo() {
    local priv_path repo_abs priv_abs
    priv_path="$1"
    repo_abs=$(resolve_abs "$BASE_DIR")
    priv_abs=$(resolve_abs "$priv_path")
    case "$priv_abs" in
        "$repo_abs"/*|"$repo_abs")
            printf 'ERRO DE SEGURANÇA: chave privada NÃO pode ficar dentro do repositório Git (%s).\n' "$priv_abs" >&2
            printf 'Defina SETUPMNO_RELEASE_SIGNING_KEY fora do repositório (ex.: %s/.setupmno-private/setupmno-release.key).\n' "$HOME" >&2
            exit 1
            ;;
    esac
}

cmd_init_keys() {
    local priv_key="${1:-$DEFAULT_PRIV_KEY}"
    local pub_repo="${2:-$DEFAULT_PUB_REPO}"
    ensure_private_key_outside_repo "$priv_key"

    if [ -e "$priv_key" ]; then
        printf 'Chave privada já existe em %s (mantida sem sobrescrever).\n' "$priv_key"
    else
        mkdir -p "$(dirname "$priv_key")"
        chmod 700 "$(dirname "$priv_key")"
        openssl genpkey -algorithm Ed25519 -out "$priv_key"
        chmod 600 "$priv_key"
        printf '✅ Par Ed25519 gerado. Chave privada protegida fora do repo em: %s\n' "$priv_key"
    fi

    openssl pkey -in "$priv_key" -pubout -out "$pub_repo"
    chmod 644 "$pub_repo"
    printf '✅ Chave pública exportada para verificação pública: %s\n' "$pub_repo"
}

cmd_sign() {
    local dist_dir="${1:-$DEFAULT_DIST_DIR}"
    local priv_key="${SETUPMNO_RELEASE_SIGNING_KEY:-$DEFAULT_PRIV_KEY}"
    local manifest="$dist_dir/SHA256SUMS.txt"
    local signature="$dist_dir/SHA256SUMS.txt.sig"
    local pub_out="$dist_dir/setupmno-release.pub"

    ensure_private_key_outside_repo "$priv_key"
    [ -f "$priv_key" ] || {
        printf 'ERRO: chave privada não encontrada em %s. Execute --init-keys primeiro.\n' "$priv_key" >&2
        exit 1
    }
    [ -f "$manifest" ] || {
        printf 'ERRO: manifesto %s não encontrado.\n' "$manifest" >&2
        exit 1
    }

    openssl pkey -in "$priv_key" -pubout -out "$pub_out"
    chmod 644 "$pub_out"
    openssl pkeyutl -sign -rawin -inkey "$priv_key" -in "$manifest" -out "$signature"
    chmod 644 "$signature"
    openssl pkeyutl -verify -pubin -inkey "$pub_out" -rawin -in "$manifest" -sigfile "$signature" >/dev/null
    printf '✅ Release assinado e verificado (Ed25519): %s\n' "$signature"
}

cmd_verify() {
    local dist_dir="${1:-$DEFAULT_DIST_DIR}"
    local manifest="$dist_dir/SHA256SUMS.txt"
    local signature="$dist_dir/SHA256SUMS.txt.sig"
    local pub_key="$dist_dir/setupmno-release.pub"

    [ -f "$pub_key" ] || pub_key="$DEFAULT_PUB_REPO"
    [ -f "$manifest" ] || {
        printf 'ERRO: manifesto %s não encontrado.\n' "$manifest" >&2
        exit 1
    }

    (cd "$dist_dir" && sha256sum -c "SHA256SUMS.txt")

    if [ -f "$signature" ]; then
        [ -f "$pub_key" ] || {
            printf 'ERRO: assinatura encontrada (%s), mas chave pública ausente.\n' "$signature" >&2
            exit 1
        }
        openssl pkeyutl -verify -pubin -inkey "$pub_key" -rawin -in "$manifest" -sigfile "$signature" >/dev/null
        printf '✅ Assinatura Ed25519 VÁLIDA (%s).\n' "$signature"
    else
        printf 'ℹ️  Manifesto SHA256SUMS.txt válido (sem arquivo .sig neste diretório).\n'
    fi
}

case "${1:-}" in
    --init-keys)
        shift || true
        cmd_init_keys "$@"
        ;;
    --verify)
        shift || true
        cmd_verify "$@"
        ;;
    --help|-h)
        cat <<'EOF'
Uso:
  assinar_release_opensource.sh --init-keys [caminho_chave_privada] [caminho_chave_publica]
  assinar_release_opensource.sh [diretorio_distribuicao]
  assinar_release_opensource.sh --verify [diretorio_distribuicao]
EOF
        ;;
    *)
        cmd_sign "$@"
        ;;
esac
