#!/usr/bin/bash
set -euo pipefail

project_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source_root=$(cd "$project_dir/.." && pwd)
x86_dir="$source_root/x86/SetupLowCodeMno"
arm_dir="$source_root/arm/SetupLowCodeMno"

cmp -s "$x86_dir/i18n.sh" "$arm_dir/i18n.sh"
bash -n "$x86_dir/i18n.sh"

for lang in pt-BR en es; do
    cmp -s "$x86_dir/i18n/${lang}.lang" "$arm_dir/i18n/${lang}.lang"
    bash -n "$x86_dir/i18n/${lang}.lang"
done

python3 -B - "$x86_dir/i18n" <<'PY'
import pathlib, re, sys
root = pathlib.Path(sys.argv[1])
key_rx = re.compile(r"^_mno_tr\s+'([^']+)'", re.M)
keys = {}
for lang in ("pt-BR", "en", "es"):
    found = key_rx.findall((root / f"{lang}.lang").read_text(encoding="utf-8"))
    assert len(found) == len(set(found)), f"duplicate keys in {lang}.lang"
    keys[lang] = set(found)
for lang in ("en", "es"):
    missing = sorted(keys["pt-BR"] - keys[lang])
    extra = sorted(keys[lang] - keys["pt-BR"])
    assert not missing, f"missing keys in {lang}.lang: {missing}"
    assert not extra, f"extra keys in {lang}.lang: {extra}"
print(f"I18N_KEY_PARITY_OK keys={len(keys['pt-BR'])}")
PY

test_dir=$(mktemp -d)
trap 'rm -rf "$test_dir"' EXIT

export SETUPMNO_LANG_FILE="$test_dir/cfg/language"
export SETUPMNO_ENV_FILE="$test_dir/control/environment.json"
export SETUPMNO_CONTROL_LANG_FILE="$test_dir/ssh/setupmno_language.json"
export SETUPMNO_I18N_DIR="$x86_dir/i18n"
unset SETUPMNO_LANG || true

mkdir -p "$test_dir/control" "$test_dir/ssh"
printf '{"schemaVersion":1,"plan":"pro","installationType":"CLOUDFLARE_TUNNEL","fleetMode":"disabled"}\n' >"$SETUPMNO_ENV_FILE"

bash -n "$project_dir/terminal-menu.sh"

python3 -B - "$project_dir/web/i18n" <<'PY'
import json, pathlib, sys
root = pathlib.Path(sys.argv[1])
assert (root.parent / "i18n.js").is_file(), "missing web/i18n.js"
cats = {lang: json.loads((root / f"{lang}.json").read_text(encoding="utf-8")) for lang in ("pt-BR", "en", "es")}
assert set(cats["pt-BR"]) == set(cats["en"]) == set(cats["es"]), "web i18n JSON key parity mismatch"
print(f"WEB_I18N_PARITY_OK keys={len(cats['pt-BR'])}")
PY

# shellcheck disable=SC1091
source "$x86_dir/i18n.sh"

[ "$(setupmno_lang_normalize "1")" = "pt-BR" ]
[ "$(setupmno_lang_normalize "en_US")" = "en" ]
[ "$(setupmno_lang_normalize "ES-419")" = "es" ]
if setupmno_lang_normalize "fr" >/dev/null 2>&1; then
    printf 'ERRO: idioma inválido aceito.\n' >&2
    exit 1
fi

setupmno_lang_set en
[ "$(cat "$SETUPMNO_LANG_FILE")" = "en" ]
[ "$(jq -r '.language' "$SETUPMNO_ENV_FILE")" = "en" ]
[ "$(jq -r '.language' "$SETUPMNO_CONTROL_LANG_FILE")" = "en" ]
[ "$(setupmno_t common.back)" = "Back to Main Menu" ]

setupmno_lang_set es
[ "$(cat "$SETUPMNO_LANG_FILE")" = "es" ]
[ "$(jq -r '.language' "$SETUPMNO_ENV_FILE")" = "es" ]
[ "$(jq -r '.language' "$SETUPMNO_CONTROL_LANG_FILE")" = "es" ]
[ "$(setupmno_t common.back)" = "Volver al Menú Principal" ]

# Simular troca mais recente feita no Control Center (mtime maior em setupmno_language.json)
sleep 1
printf '{"language":"en","updatedAt":"2026-12-07T12:00:00Z"}\n' >"$SETUPMNO_CONTROL_LANG_FILE"
unset SETUPMNO_LANG || true
[ "$(setupmno_lang_detect)" = "en" ]

ln -s "$test_dir/outside" "$test_dir/cfg/bad-link"
SETUPMNO_LANG_FILE="$test_dir/cfg/bad-link"
if setupmno_lang_set pt-BR 2>/dev/null; then
    printf 'ERRO: symlink foi aceito para gravação de idioma.\n' >&2
    exit 1
fi

printf 'I18N_TESTS_OK langs=3 parity=1 atomic_sync=1 bidirectional_mtime=1\n'
