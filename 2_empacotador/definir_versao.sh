#!/usr/bin/env bash
# ==============================================================================
# HELPER DE CORTE DE RELEASE — ATUALIZA A VERSÃO CANÔNICA DO SETUP MNO
# ==============================================================================
set -euo pipefail

BASE_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
NEW_VERSION="${1:-}"

if ! [[ "$NEW_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    printf 'Uso: %s <MAJOR.MINOR.PATCH> (ex.: 7.50.1)\n' "$0" >&2
    exit 2
fi

VERSION_SCRIPT_FILES=(
    "$BASE_DIR/install.sh"
    "$BASE_DIR/1_codigo_fonte/setup-mno-open.sh"
    "$BASE_DIR/1_codigo_fonte/setup-mno.sh"
    "$BASE_DIR/1_codigo_fonte/setup-mno-oracle.sh"
    "$BASE_DIR/1_codigo_fonte/x86/SetupLowCodeMno/install.sh"
    "$BASE_DIR/1_codigo_fonte/arm/SetupLowCodeMno/install.sh"
    "$BASE_DIR/1_codigo_fonte/x86/start_full.sh"
    "$BASE_DIR/1_codigo_fonte/arm/start_arm_full.sh"
    "$BASE_DIR/1_codigo_fonte/distribuicao_livre/start_full.sh"
    "$BASE_DIR/1_codigo_fonte/distribuicao_livre/start_arm_full.sh"
)

for target in "${VERSION_SCRIPT_FILES[@]}"; do
    [ -f "$target" ] || {
        printf 'ERRO: arquivo de versão ausente: %s\n' "$target" >&2
        exit 1
    }
    python3 - "$target" "$NEW_VERSION" <<'PY'
import pathlib, re, sys
path = pathlib.Path(sys.argv[1])
ver = sys.argv[2]
text = path.read_text(encoding="utf-8")
updated, count = re.subn(r'^VERSIONSETUP="[0-9]+\.[0-9]+\.[0-9]+"', f'VERSIONSETUP="{ver}"', text, count=1, flags=re.MULTILINE)
if count != 1:
    raise SystemExit(f"ERRO: VERSIONSETUP não encontrado em {path}")
path.write_text(updated, encoding="utf-8")
PY
done

FERRAMENTAS="$BASE_DIR/1_codigo_fonte/ferramentas.html"
[ -f "$FERRAMENTAS" ] || {
    printf 'ERRO: ferramentas.html ausente.\n' >&2
    exit 1
}
python3 - "$FERRAMENTAS" "$NEW_VERSION" <<'PY'
import pathlib, re, sys
path = pathlib.Path(sys.argv[1])
ver = sys.argv[2]
text = path.read_text(encoding="utf-8")
text, c1 = re.subn(r'Versão [0-9]+\.[0-9]+\.[0-9]+', f'Versão {ver}', text, count=1)
text, c2 = re.subn(r'Setup MNO v[0-9]+\.[0-9]+\.[0-9]+', f'Setup MNO v{ver}', text, count=1)
if c1 != 1 or c2 != 1:
    raise SystemExit(f"ERRO: marcadores de versão não encontrados em {path} (c1={c1}, c2={c2})")
path.write_text(text, encoding="utf-8")
PY

KNOWLEDGE_ROOT="$BASE_DIR/1_codigo_fonte/setupmno-knowledge"
knowledge_count=$(python3 - "$KNOWLEDGE_ROOT" "$NEW_VERSION" <<'PY'
import pathlib, re, sys
root = pathlib.Path(sys.argv[1])
ver = sys.argv[2]
targets = []
for sub in ("registry/governance.json", "registry/setups.json", "evals/dataset.json"):
    p = root / sub
    if p.exists():
        targets.append(p)
for pattern in ("blueprints/*/blueprint.json", "blueprints/*/knowledge.md", "infra/**/*.md", "setups/*/overview.md"):
    targets.extend(sorted(root.glob(pattern)))
updated_count = 0
pattern = re.compile(r'("setupVersion"\s*:\s*")([0-9]+\.[0-9]+\.[0-9]+)(")')
for path in targets:
    text = path.read_text(encoding="utf-8")
    new_text, count = pattern.subn(rf'\g<1>{ver}\g<3>', text)
    if count > 0 and new_text != text:
        path.write_text(new_text, encoding="utf-8")
        updated_count += 1
print(updated_count)
PY
)

cmp -s "$BASE_DIR/install.sh" "$BASE_DIR/1_codigo_fonte/setup-mno-open.sh" || {
    printf 'ERRO: /install.sh divergiu de 1_codigo_fonte/setup-mno-open.sh.\n' >&2
    exit 1
}

printf 'VERSION_BUMP_OK version=%s updated_scripts=%d html=updated knowledge_files=%s\n' \
    "$NEW_VERSION" "${#VERSION_SCRIPT_FILES[@]}" "$knowledge_count"
