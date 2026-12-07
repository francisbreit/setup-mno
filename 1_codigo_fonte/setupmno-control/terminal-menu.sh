#!/usr/bin/bash
set -Eeuo pipefail

# O ttyd pode encaminhar somente uma intenção fixa para este launcher. Nunca
# interpretamos o valor como comando, caminho ou argumento de shell.
intent="${1:-gateway}"
if [ "$#" -gt 1 ]; then
    printf 'Terminal Seguro: quantidade de argumentos inválida.\n' >&2
    exit 64
fi

case "$intent" in
    installer|settings|homologation|sre|strix|fleet|gateway) ;;
    *)
        printf 'Terminal Seguro: intenção recusada.\n' >&2
        exit 64
        ;;
esac

CONTROL_ENVIRONMENT_FILE="/root/SetupLowCodeMno/.control/environment.json"
if [ "${SETUPMNO_TERMINAL_AUTH_SMOKE_TEST:-0}" = "1" ]; then
    CONTROL_ENVIRONMENT_FILE="${SETUPMNO_TERMINAL_TEST_ENVIRONMENT_FILE:-$CONTROL_ENVIRONMENT_FILE}"
fi
[ -f "$CONTROL_ENVIRONMENT_FILE" ] && [ ! -L "$CONTROL_ENVIRONMENT_FILE" ] &&
    [ "$(stat -c '%s' "$CONTROL_ENVIRONMENT_FILE" 2>/dev/null || printf '0')" -le 4096 ] || {
    printf 'Terminal Seguro: estado de autorização indisponível.\n' >&2
    exit 77
}
CONTROL_INSTALLATION_TYPE=$(jq -er \
    'select(.schemaVersion == 1) | .installationType | select(. == "CLOUDFLARE_TUNNEL" or . == "TRADICIONAL")' \
    "$CONTROL_ENVIRONMENT_FILE") || {
    printf 'Terminal Seguro: tipo de instalação inválido.\n' >&2
    exit 77
}
CONTROL_PLAN=$(jq -er \
    'select(.schemaVersion == 1) | .plan | select(. == "pro-master" or . == "pro" or . == "free" or . == "free1" or . == "free2")' \
    "$CONTROL_ENVIRONMENT_FILE") || {
    printf 'Terminal Seguro: plano inválido.\n' >&2
    exit 77
}
[ "$CONTROL_INSTALLATION_TYPE" = "CLOUDFLARE_TUNNEL" ] || {
    printf 'Terminal Seguro: acesso remoto bloqueado em instalações TRADICIONAIS.\n' >&2
    exit 77
}
if [ "$intent" = "homologation" ] && [ "$CONTROL_PLAN" != "pro-master" ]; then
    printf 'Terminal Seguro: recurso exclusivo do plano PRO MASTER.\n' >&2
    exit 77
fi
if [ "$intent" = "fleet" ] && [ "$CONTROL_PLAN" != "pro" ] && [ "$CONTROL_PLAN" != "pro-master" ]; then
    printf 'Terminal Seguro: recurso exclusivo dos planos PRO e PRO MASTER.\n' >&2
    exit 77
fi
if [ "$intent" = "strix" ] && [ "$CONTROL_PLAN" != "pro" ] && [ "$CONTROL_PLAN" != "pro-master" ]; then
    printf 'Terminal Seguro: diagnóstico disponível nos planos PRO e PRO MASTER.\n' >&2
    exit 77
fi
if [ "${SETUPMNO_TERMINAL_AUTH_SMOKE_TEST:-0}" = "1" ]; then
    printf 'setupmno-terminal-authorized:%s:%s:%s\n' "$CONTROL_PLAN" "$CONTROL_INSTALLATION_TYPE" "$intent"
    exit 0
fi

# O navegador é apenas um cliente do terminal. A sessão tmux permanece viva
# quando o WebSocket fecha, permitindo retomar uploads, pulls e instalações
# depois de uma nova autenticação. O socket dedicado evita colisão com tmux do
# host e o ttyd continua limitando o acesso a um único cliente por vez.
if [ -z "${TMUX:-}" ] && [ "${SETUPMNO_TMUX_CHILD:-0}" != "1" ]; then
    if [ "$intent" = "fleet" ]; then
        pending_fleet_task="/root/SetupLowCodeMno/.control/pending-fleet-clone.json"
        if [ ! -f "$pending_fleet_task" ] && command -v docker >/dev/null 2>&1; then
            audit_vol=$(docker volume ls --filter "name=audit_data" --format '{{.Name}}' 2>/dev/null | head -n 1 || true)
            if [ -n "$audit_vol" ]; then
                docker run --rm -v "${audit_vol}:/audit" alpine cat /audit/pending-fleet-clone.json 2>/dev/null > "$pending_fleet_task" || true
            fi
        fi
        if [ -s "$pending_fleet_task" ]; then
            tmux -L setupmno-control kill-session -t "setupmno-terminal-fleet" 2>/dev/null || true
        fi
    fi
    exec tmux -L setupmno-control new-session -A \
        -s "setupmno-terminal-$intent" \
        -e SETUPMNO_TMUX_CHILD=1 \
        /usr/local/bin/setupmno-terminal-menu "$intent"
fi

export TERM="${TERM:-xterm-256color}"
export NEWT_COLORS='
root=white,black
border=lightgray,black
title=yellow,black
roottext=white,black
window=white,black
shadow=black,black
textbox=white,black
acttextbox=black,yellow
entry=white,black
disentry=gray,black
button=white,black
actbutton=black,yellow
compactbutton=white,black
listbox=white,black
actlistbox=black,yellow
actsellistbox=black,yellow
checkbox=white,black
actcheckbox=black,yellow
helpline=lightgray,black
'

dialog_height() {
    local requested="$1" available
    available=$(tput lines 2>/dev/null || printf '24')
    available=$((available - 2))
    [ "$available" -ge 5 ] || available=5
    [ "$requested" -le "$available" ] || requested="$available"
    printf '%s' "$requested"
}

dialog_width() {
    local requested="$1" available
    available=$(tput cols 2>/dev/null || printf '80')
    available=$((available - 2))
    [ "$available" -ge 10 ] || available=10
    [ "$requested" -le "$available" ] || requested="$available"
    printf '%s' "$requested"
}

case "$intent" in
    installer)
        exec /root/SetupLowCodeMno/install
        ;;
    settings)
        export SETUPMNO_TERMINAL_MODE="direct"
        exec /usr/local/bin/setupmno-control-configure
        ;;
    homologation)
        exec /usr/bin/bash \
            /root/SetupLowCodeMno/.control/homologation-package/maintainer_console.sh
        ;;
    sre)
        exec /usr/bin/bash /root/SetupLowCodeMno/.control/sre-engine/run.sh
        ;;
    strix)
        exec /usr/bin/bash /opt/setupmno/strix-lab/wizard.sh
        ;;
    fleet)
        rm -f /root/SetupLowCodeMno/.control/pending-fleet-clone.json 2>/dev/null || true
        /usr/bin/bash /root/SetupLowCodeMno/fleet-clone.sh
        ;;
    gateway)
        ;;
esac

resolve_terminal_lang() {
    if [ -f /root/SetupLowCodeMno/i18n.sh ] && [ ! -L /root/SetupLowCodeMno/i18n.sh ]; then
        # shellcheck disable=SC1091
        source /root/SetupLowCodeMno/i18n.sh 2>/dev/null || true
        if declare -f setupmno_lang_detect >/dev/null 2>&1; then
            setupmno_lang_detect
            return 0
        fi
    fi
    printf 'pt-BR\n'
}

tm_tr() {
    local lang="$1" pt="$2" en="$3" es="$4"
    case "$lang" in
        en) printf '%s' "$en" ;;
        es) printf '%s' "$es" ;;
        *) printf '%s' "$pt" ;;
    esac
}

while true; do
    terminal_lang=$(resolve_terminal_lang)
    menu_height=$(dialog_height 17)
    menu_width=$(dialog_width 84)
    menu_rows=$((menu_height - 8))
    [ "$menu_rows" -ge 1 ] || menu_rows=1
    [ "$menu_rows" -le 6 ] || menu_rows=6
    menu_entries=(
        "INSTALLER" "$(tm_tr "$terminal_lang" "Abrir o Instalador Setup MNO" "Open Setup MNO Installer" "Abrir el Instalador Setup MNO")"
        "SETTINGS" "$(tm_tr "$terminal_lang" "Configurar conta e provedor do Control Center" "Configure Control Center account and AI provider" "Configurar cuenta y proveedor del Control Center")"
        "SRE" "$(tm_tr "$terminal_lang" "Analisar segurança do servidor e aplicações · BETA" "Analyze server and application security · BETA" "Analizar seguridad del servidor y aplicaciones · BETA")"
    )
    if [ "$CONTROL_PLAN" = "pro" ] || [ "$CONTROL_PLAN" = "pro-master" ]; then
        menu_entries+=("FLEET" "$(tm_tr "$terminal_lang" "Migrar, clonar ou backup na frota · PRO" "Migrate, clone, or backup across fleet · PRO" "Migrar, clonar o respaldar en la flota · PRO")")
    fi
    if [ "$CONTROL_PLAN" = "pro-master" ]; then
        menu_entries+=("HOMOLOGATION" "$(tm_tr "$terminal_lang" "Abrir a Central do Mantenedor · PRO MASTER" "Open Maintainer Console · PRO MASTER" "Abrir la Central del Mantenedor · PRO MASTER")")
    fi
    if [ "$CONTROL_PLAN" = "pro" ] || [ "$CONTROL_PLAN" = "pro-master" ]; then
        menu_entries+=("STRIX" "$(tm_tr "$terminal_lang" "Analisar pacote de código com Strix · BETA" "Analyze source bundle with Strix · BETA" "Analizar paquete de código con Strix · BETA")")
    fi
    menu_entries+=("EXIT" "$(tm_tr "$terminal_lang" "Encerrar esta sessão do terminal" "End this terminal session" "Finalizar esta sesión de terminal")")
    choice=$(whiptail --title "$(tm_tr "$terminal_lang" "SETUP MNO — TERMINAL SEGURO" "SETUP MNO — SECURE TERMINAL" "SETUP MNO — TERMINAL SEGURO")" --menu \
        "$(tm_tr "$terminal_lang" \
            "Escolha a operação. Configurações administrativas exigem nova confirmação da senha atual e nunca são executadas pelo painel web." \
            "Choose an operation. Administrative changes require re-entering your current password and are never executed by the web panel." \
            "Elige una operación. La configuración administrativa requiere confirmar la contraseña actual y nunca se ejecuta desde el panel web.")" \
        "$menu_height" "$menu_width" "$menu_rows" \
        "${menu_entries[@]}" \
        3>&1 1>&2 2>&3)
    status=$?
    [ "$status" -ne 0 ] && exit 0

    case "$choice" in
        INSTALLER)
            exec /root/SetupLowCodeMno/install
            ;;
        FLEET)
            /usr/bin/bash /root/SetupLowCodeMno/fleet-clone.sh
            ;;
        HOMOLOGATION)
            /usr/bin/bash \
                /root/SetupLowCodeMno/.control/homologation-package/maintainer_console.sh
            ;;
        SETTINGS)
            SETUPMNO_TERMINAL_MODE="gateway" \
                /usr/local/bin/setupmno-control-configure
            ;;
        SRE)
            /usr/bin/bash /root/SetupLowCodeMno/.control/sre-engine/run.sh
            ;;
        STRIX)
            /usr/bin/bash /opt/setupmno/strix-lab/wizard.sh
            ;;
        EXIT)
            exit 0
            ;;
    esac
done
