#!/usr/bin/bash
# ==============================================================================
# Setup MNO - Motor Multilíngue (PT-BR / EN / ES) para Scripts Bash/Whiptail
# ==============================================================================

SETUPMNO_LANG_FILE="${SETUPMNO_LANG_FILE:-/root/.setupmno_config/language}"
SETUPMNO_CONTROL_LANG_FILE="${SETUPMNO_CONTROL_LANG_FILE:-/root/.ssh/setupmno_language.json}"
SETUPMNO_ENV_FILE="${SETUPMNO_ENV_FILE:-/root/SetupLowCodeMno/.control/environment.json}"

declare -gA SETUPMNO_I18N_FALLBACK 2>/dev/null || declare -A SETUPMNO_I18N_FALLBACK
declare -gA SETUPMNO_I18N_ACTIVE 2>/dev/null || declare -A SETUPMNO_I18N_ACTIVE
_SETUPMNO_I18N_FALLBACK_LOADED="${_SETUPMNO_I18N_FALLBACK_LOADED:-0}"
_SETUPMNO_I18N_ACTIVE_LANG="${_SETUPMNO_I18N_ACTIVE_LANG:-}"
_SETUPMNO_LANG_PINNED="${SETUPMNO_LANG:+1}"
_SETUPMNO_TR_TARGET="ACTIVE"

_mno_tr() {
    local key="$1" value="$2"
    if [ "$_SETUPMNO_TR_TARGET" = "FALLBACK" ]; then
        SETUPMNO_I18N_FALLBACK["$key"]="$value"
    else
        SETUPMNO_I18N_ACTIVE["$key"]="$value"
    fi
}

setupmno_lang_normalize() {
    local raw="${1:-}"
    raw=$(printf '%s' "$raw" | tr -d '\r\n[:space:]')
    case "${raw,,}" in
        pt|pt-br|pt_br|portugues|portuguese|1)
            printf 'pt-BR\n'
            return 0
            ;;
        en|en-us|en_us|en-gb|english|ingles|inglês|2)
            printf 'en\n'
            return 0
            ;;
        es|es-es|es_es|es-419|es-mx|es-ar|espanol|español|spanish|3)
            printf 'es\n'
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

setupmno_lang_resolve_dir() {
    local self_dir
    if [ -n "${SETUPMNO_I18N_DIR:-}" ] && [ -d "${SETUPMNO_I18N_DIR}" ]; then
        printf '%s\n' "$SETUPMNO_I18N_DIR"
        return 0
    fi
    self_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || true)
    if [ -n "$self_dir" ] && [ -d "$self_dir/i18n" ]; then
        printf '%s/i18n\n' "$self_dir"
        return 0
    fi
    if [ -d "/root/SetupLowCodeMno/i18n" ]; then
        printf '/root/SetupLowCodeMno/i18n\n'
        return 0
    fi
    return 1
}

setupmno_lang_detect() {
    local normalized="" best_lang="" best_mtime=0 candidate_val="" candidate_mtime=0 fsize=0
    if [ -n "${SETUPMNO_LANG:-}" ]; then
        if normalized=$(setupmno_lang_normalize "$SETUPMNO_LANG"); then
            printf '%s\n' "$normalized"
            return 0
        fi
    fi
    if [ -f "$SETUPMNO_LANG_FILE" ] && [ ! -L "$SETUPMNO_LANG_FILE" ]; then
        fsize=$(stat -c '%s' "$SETUPMNO_LANG_FILE" 2>/dev/null || printf '999')
        if [ "$fsize" -gt 0 ] && [ "$fsize" -le 64 ]; then
            candidate_val=$(head -n 1 "$SETUPMNO_LANG_FILE" 2>/dev/null || true)
            if normalized=$(setupmno_lang_normalize "$candidate_val"); then
                best_lang="$normalized"
                best_mtime=$(stat -c '%Y' "$SETUPMNO_LANG_FILE" 2>/dev/null || printf '1')
            fi
        fi
    fi
    if [ -f "$SETUPMNO_CONTROL_LANG_FILE" ] && [ ! -L "$SETUPMNO_CONTROL_LANG_FILE" ] && command -v jq >/dev/null 2>&1; then
        fsize=$(stat -c '%s' "$SETUPMNO_CONTROL_LANG_FILE" 2>/dev/null || printf '999')
        if [ "$fsize" -gt 0 ] && [ "$fsize" -le 1024 ]; then
            candidate_val=$(jq -r '.language // empty' "$SETUPMNO_CONTROL_LANG_FILE" 2>/dev/null || true)
            if [ -n "$candidate_val" ] && normalized=$(setupmno_lang_normalize "$candidate_val"); then
                candidate_mtime=$(stat -c '%Y' "$SETUPMNO_CONTROL_LANG_FILE" 2>/dev/null || printf '1')
                if [ -z "$best_lang" ] || [ "$candidate_mtime" -ge "$best_mtime" ]; then
                    best_lang="$normalized"
                    best_mtime="$candidate_mtime"
                fi
            fi
        fi
    fi
    if [ -n "$best_lang" ]; then
        printf '%s\n' "$best_lang"
        return 0
    fi
    if [ -f "$SETUPMNO_ENV_FILE" ] && [ ! -L "$SETUPMNO_ENV_FILE" ] && command -v jq >/dev/null 2>&1; then
        candidate_val=$(jq -r '.language // empty' "$SETUPMNO_ENV_FILE" 2>/dev/null || true)
        if [ -n "$candidate_val" ] && normalized=$(setupmno_lang_normalize "$candidate_val"); then
            printf '%s\n' "$normalized"
            return 0
        fi
    fi
    printf 'pt-BR\n'
    return 0
}

setupmno_i18n_load() {
    local requested="${1:-}" lang dir fallback_file active_file
    if [ -n "$requested" ]; then
        lang=$(setupmno_lang_normalize "$requested" || printf 'pt-BR')
        export SETUPMNO_LANG="$lang"
    elif [ "${_SETUPMNO_LANG_PINNED:-0}" = "1" ] && [ -n "${SETUPMNO_LANG:-}" ]; then
        lang=$(setupmno_lang_normalize "$SETUPMNO_LANG" || printf 'pt-BR')
    else
        unset SETUPMNO_LANG 2>/dev/null || true
        lang=$(setupmno_lang_detect)
        SETUPMNO_LANG="$lang"
    fi

    dir=$(setupmno_lang_resolve_dir 2>/dev/null || true)
    [ -n "$dir" ] || return 0

    fallback_file="$dir/pt-BR.lang"
    if [ "$_SETUPMNO_I18N_FALLBACK_LOADED" != "1" ] && [ -f "$fallback_file" ] && [ ! -L "$fallback_file" ]; then
        _SETUPMNO_TR_TARGET="FALLBACK"
        # shellcheck disable=SC1090
        source "$fallback_file"
        for pack in ctrl apps; do
            if [ -f "$dir/${pack}.pt-BR.lang" ] && [ ! -L "$dir/${pack}.pt-BR.lang" ]; then
                # shellcheck disable=SC1090
                source "$dir/${pack}.pt-BR.lang"
            fi
        done
        _SETUPMNO_I18N_FALLBACK_LOADED=1
    fi

    if [ "$_SETUPMNO_I18N_ACTIVE_LANG" != "$lang" ]; then
        SETUPMNO_I18N_ACTIVE=()
        active_file="$dir/${lang}.lang"
        if [ "$lang" != "pt-BR" ] && [ -f "$active_file" ] && [ ! -L "$active_file" ]; then
            _SETUPMNO_TR_TARGET="ACTIVE"
            # shellcheck disable=SC1090
            source "$active_file"
            for pack in ctrl apps; do
                if [ -f "$dir/${pack}.${lang}.lang" ] && [ ! -L "$dir/${pack}.${lang}.lang" ]; then
                    # shellcheck disable=SC1090
                    source "$dir/${pack}.${lang}.lang"
                fi
            done
        fi
        _SETUPMNO_I18N_ACTIVE_LANG="$lang"
    fi
}

setupmno_lang_set() {
    local requested="${1:-}" lang dir tmp_file env_dir tmp_env
    lang=$(setupmno_lang_normalize "$requested") || return 1

    dir=$(dirname "$SETUPMNO_LANG_FILE")
    [ ! -L "$dir" ] || return 1
    mkdir -p "$dir" || return 1
    chmod 0755 "$dir" 2>/dev/null || true
    [ ! -L "$SETUPMNO_LANG_FILE" ] || return 1
    [ ! -e "$SETUPMNO_LANG_FILE" ] || [ -f "$SETUPMNO_LANG_FILE" ] || return 1

    tmp_file=$(mktemp "$dir/language.tmp.XXXXXX") || return 1
    chmod 0644 "$tmp_file" || { rm -f "$tmp_file"; return 1; }
    printf '%s\n' "$lang" >"$tmp_file" || { rm -f "$tmp_file"; return 1; }
    mv -f "$tmp_file" "$SETUPMNO_LANG_FILE" || { rm -f "$tmp_file"; return 1; }

    local ssh_dir tmp_ssh
    ssh_dir=$(dirname "$SETUPMNO_CONTROL_LANG_FILE")
    if [ -d "$ssh_dir" ] && [ ! -L "$ssh_dir" ] && [ ! -L "$SETUPMNO_CONTROL_LANG_FILE" ] && [ -w "$ssh_dir" ]; then
        tmp_ssh=$(mktemp "$ssh_dir/setupmno_language.tmp.XXXXXX" 2>/dev/null || true)
        if [ -n "$tmp_ssh" ]; then
            chmod 0644 "$tmp_ssh" 2>/dev/null || true
            printf '{"language":"%s"}\n' "$lang" >"$tmp_ssh" 2>/dev/null &&
                mv -f "$tmp_ssh" "$SETUPMNO_CONTROL_LANG_FILE" 2>/dev/null || rm -f "$tmp_ssh"
        fi
    fi

    if [ -f "$SETUPMNO_ENV_FILE" ] && [ ! -L "$SETUPMNO_ENV_FILE" ] && command -v jq >/dev/null 2>&1; then
        env_dir=$(dirname "$SETUPMNO_ENV_FILE")
        if jq -e '.schemaVersion == 1' "$SETUPMNO_ENV_FILE" >/dev/null 2>&1; then
            tmp_env=$(mktemp "$env_dir/environment.json.tmp.XXXXXX" 2>/dev/null || true)
            if [ -n "$tmp_env" ]; then
                chmod 0644 "$tmp_env" 2>/dev/null || true
                if jq --arg lang "$lang" '.language = $lang' "$SETUPMNO_ENV_FILE" >"$tmp_env" 2>/dev/null; then
                    mv -f "$tmp_env" "$SETUPMNO_ENV_FILE" 2>/dev/null || rm -f "$tmp_env"
                else
                    rm -f "$tmp_env"
                fi
            fi
        fi
    fi

    _SETUPMNO_I18N_ACTIVE_LANG=""
    _SETUPMNO_LANG_PINNED=0
    setupmno_i18n_load
    SETUPMNO_LANG="$lang"
}

setupmno_t() {
    local key="$1" template=""
    shift || true
    if [ "${SETUPMNO_MENU_COMPACT:-0}" = "1" ] && [[ "$key" == menu.*_desc ]]; then
        return 0
    fi
    if [ -n "${SETUPMNO_I18N_ACTIVE[$key]+x}" ]; then
        template="${SETUPMNO_I18N_ACTIVE[$key]}"
    elif [ -n "${SETUPMNO_I18N_FALLBACK[$key]+x}" ]; then
        template="${SETUPMNO_I18N_FALLBACK[$key]}"
    else
        template="$key"
    fi
    if [ "$#" -gt 0 ]; then
        # shellcheck disable=SC2059
        printf -- "$template" "$@"
    else
        printf '%s' "$template"
    fi
}

setupmno_lang_label() {
    case "$(setupmno_lang_detect)" in
        en) printf 'English (EN)\n' ;;
        es) printf 'Español (ES)\n' ;;
        *) printf 'Português - Brasil (PT-BR)\n' ;;
    esac
}

setupmno_change_language_menu() {
    local current choice new_lang=""
    current=$(setupmno_lang_label)
    if command -v whiptail >/dev/null 2>&1; then
        choice=$(whiptail \
            --title "IDIOMA / LANGUAGE / IDIOMA" \
            --menu "$(setupmno_t lang.menu_prompt "$current")" \
            16 74 4 \
            "pt-BR" "Português (Brasil)" \
            "en" "English" \
            "es" "Español" \
            "BACK" "$(setupmno_t common.back)" \
            3>&1 1>&2 2>&3) || return 0
        case "$choice" in
            pt-BR|en|es) new_lang="$choice" ;;
            *) return 0 ;;
        esac
    else
        printf '\n=== SETUP MNO — Idioma / Language / Idioma ===\n'
        printf '1) Português (Brasil)\n2) English\n3) Español\n0) %s\n' "$(setupmno_t common.back)"
        read -r -p "> " choice
        case "$choice" in
            1|pt-BR) new_lang="pt-BR" ;;
            2|en) new_lang="en" ;;
            3|es) new_lang="es" ;;
            *) return 0 ;;
        esac
    fi

    if setupmno_lang_set "$new_lang"; then
        if command -v whiptail >/dev/null 2>&1; then
            whiptail --title "$(setupmno_t lang.updated_title)" \
                --msgbox "$(setupmno_t lang.updated_msg "$(setupmno_lang_label)")" 11 72
        else
            printf '%s\n' "$(setupmno_t lang.updated_msg "$(setupmno_lang_label)")"
        fi
    else
        if command -v whiptail >/dev/null 2>&1; then
            whiptail --title "$(setupmno_t lang.error_title)" \
                --msgbox "$(setupmno_t lang.error_msg)" 10 68
        fi
    fi
}

setupmno_i18n_load "${SETUPMNO_LANG:-}"
