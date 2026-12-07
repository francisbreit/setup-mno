#!/usr/bin/bash

install_heartbeat_pid=""

install_heartbeat_detect_lang() {
    local lang="" f=""
    if declare -F setupmno_lang_detect >/dev/null 2>&1; then
        lang=$(setupmno_lang_detect 2>/dev/null || true)
    elif [ -n "${SETUPMNO_LANG:-}" ]; then
        lang="${SETUPMNO_LANG}"
    else
        f="${SETUPMNO_LANG_FILE:-/root/.setupmno_config/language}"
        [ -f "$f" ] && [ ! -L "$f" ] && lang=$(head -n 1 "$f" 2>/dev/null || true)
    fi
    case "${lang,,}" in
        en*) printf 'en' ;;
        es*) printf 'es' ;;
        *) printf 'pt-BR' ;;
    esac
}

install_heartbeat_translate_msg() {
    local lang="$1" msg="$2"
    [ "$lang" = "pt-BR" ] && { printf '%s' "$msg"; return 0; }
    case "$lang:$msg" in
        en:"CONSTRUINDO O PAINEL WEB...") printf 'BUILDING CONTROL CENTER WEB PANEL...' ;;
        es:"CONSTRUINDO O PAINEL WEB...") printf 'CONSTRUYENDO EL PANEL WEB...' ;;
        en:"CONSTRUINDO O TERMINAL PROTEGIDO...") printf 'BUILDING SECURE TERMINAL...' ;;
        es:"CONSTRUINDO O TERMINAL PROTEGIDO...") printf 'CONSTRUYENDO EL TERMINAL SEGURO...' ;;
        en:"CONSTRUINDO O EXECUTOR ISOLADO SRE-6 BETA...") printf 'BUILDING ISOLATED SRE-6 BETA EXECUTOR...' ;;
        es:"CONSTRUINDO O EXECUTOR ISOLADO SRE-6 BETA...") printf 'CONSTRUYENDO EL EJECUTOR AISLADO SRE-6 BETA...' ;;
        en:"AGUARDANDO OS SERVIÇOS DO CONTROL CENTER...") printf 'WAITING FOR CONTROL CENTER SERVICES...' ;;
        es:"AGUARDANDO OS SERVIÇOS DO CONTROL CENTER...") printf 'ESPERANDO LOS SERVICIOS DEL CONTROL CENTER...' ;;
        *) printf '%s' "$msg" ;;
    esac
}

install_heartbeat_loop() {
    local percent="$1" raw_message="$2" started now elapsed frame=0 lang message elapsed_fmt
    local -a frames=('|' '/' '-' '\')
    trap - EXIT
    lang=$(install_heartbeat_detect_lang)
    message=$(install_heartbeat_translate_msg "$lang" "$raw_message")
    case "$lang" in
        en) elapsed_fmt='Processing for %02d:%02d' ;;
        es) elapsed_fmt='Procesando hace %02d:%02d' ;;
        *) elapsed_fmt='Processando há %02d:%02d' ;;
    esac
    printf -v started '%(%s)T' -1
    while :; do
        printf -v now '%(%s)T' -1
        elapsed=$((now - started))
        printf "XXX\n%s\n%s  [%s]  ${elapsed_fmt}\nXXX\n" \
            "$percent" "$message" "${frames[$frame]}" \
            "$((elapsed / 60))" "$((elapsed % 60))"
        frame=$(((frame + 1) % ${#frames[@]}))
        sleep 1
    done
}

start_install_heartbeat() {
    stop_install_heartbeat
    install_heartbeat_loop "$1" "$2" &
    install_heartbeat_pid=$!
}

stop_install_heartbeat() {
    if [ -n "$install_heartbeat_pid" ]; then
        kill "$install_heartbeat_pid" 2>/dev/null || true
        wait "$install_heartbeat_pid" 2>/dev/null || true
        install_heartbeat_pid=""
    fi
}
