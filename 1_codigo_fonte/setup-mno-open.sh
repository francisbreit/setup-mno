#!/bin/bash
# ==============================================================================
# SETUP MNO OPEN-SOURCE - INSTALADOR OFICIAL EM BASH PURO (SEM SHC)
# Compatível com Debian, Ubuntu, Oracle Linux e WSL2 (x86_64 e aarch64)
# ==============================================================================
set -e

VERSIONSETUP="7.50.3"

# Cores
amarelo="\e[33m"
verde="\e[32m"
branco="\e[97m"
bege="\e[93m"
vermelho="\e[91m"
azul="\e[36m"
reset="\e[0m"

INSTALL_TYPE_FILE="/root/.cloudflared_config/installation_type"
TARGET_DIR="/root/SetupLowCodeMno"
SETUP_MNO_TMUX_SESSION_PREFIX="setup-mno"
SETUPMNO_LANG_FILE="${SETUPMNO_LANG_FILE:-/root/.setupmno_config/language}"
SETUPMNO_CONTROL_LANG_FILE="${SETUPMNO_CONTROL_LANG_FILE:-/root/.ssh/setupmno_language.json}"
SETUPMNO_LANG="${SETUPMNO_LANG:-}"
_SETUPMNO_BS_LANG_PINNED="${SETUPMNO_LANG:+1}"

# ------------------------------------------------------------------------------
# 0. MOTOR MULTILÍNGUE DE BOOTSTRAP (PT-BR / EN / ES)
# ------------------------------------------------------------------------------

setupmno_bs_normalize_lang() {
    local raw="${1:-}"
    raw=$(printf '%s' "$raw" | tr -d '\r\n[:space:]')
    case "${raw,,}" in
        pt|pt-br|pt_br|portugues|portuguese|1) printf 'pt-BR\n' ;;
        en|en-us|en_us|en-gb|english|ingles|inglês|2) printf 'en\n' ;;
        es|es-es|es_es|es-419|es-mx|es-ar|espanol|español|spanish|3) printf 'es\n' ;;
        *) return 1 ;;
    esac
}

setupmno_bs_save_lang() {
    local lang="$1" dir tmp_file
    lang=$(setupmno_bs_normalize_lang "$lang") || return 1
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
    SETUPMNO_LANG="$lang"
    export SETUPMNO_LANG
}

setupmno_bs_init_language() {
    local saved="" normalized="" choice=""
    if [ -n "$SETUPMNO_LANG" ] && normalized=$(setupmno_bs_normalize_lang "$SETUPMNO_LANG"); then
        SETUPMNO_LANG="$normalized"
        if [ ! -e "$SETUPMNO_LANG_FILE" ] && [ ! -L "$SETUPMNO_LANG_FILE" ]; then
            setupmno_bs_save_lang "$SETUPMNO_LANG" 2>/dev/null || true
        fi
        return 0
    fi

    local best_lang="" best_mtime=0 fsize=0 cand="" cand_mtime=0
    if [ -f "$SETUPMNO_LANG_FILE" ] && [ ! -L "$SETUPMNO_LANG_FILE" ]; then
        fsize=$(stat -c '%s' "$SETUPMNO_LANG_FILE" 2>/dev/null || printf '999')
        if [ "$fsize" -gt 0 ] && [ "$fsize" -le 64 ]; then
            saved=$(head -n 1 "$SETUPMNO_LANG_FILE" 2>/dev/null || true)
            if normalized=$(setupmno_bs_normalize_lang "$saved"); then
                best_lang="$normalized"
                best_mtime=$(stat -c '%Y' "$SETUPMNO_LANG_FILE" 2>/dev/null || printf '1')
            fi
        fi
    fi
    if [ -f "$SETUPMNO_CONTROL_LANG_FILE" ] && [ ! -L "$SETUPMNO_CONTROL_LANG_FILE" ] && command -v jq >/dev/null 2>&1; then
        fsize=$(stat -c '%s' "$SETUPMNO_CONTROL_LANG_FILE" 2>/dev/null || printf '999')
        if [ "$fsize" -gt 0 ] && [ "$fsize" -le 1024 ]; then
            cand=$(jq -r '.language // empty' "$SETUPMNO_CONTROL_LANG_FILE" 2>/dev/null || true)
            if [ -n "$cand" ] && normalized=$(setupmno_bs_normalize_lang "$cand"); then
                cand_mtime=$(stat -c '%Y' "$SETUPMNO_CONTROL_LANG_FILE" 2>/dev/null || printf '1')
                if [ -z "$best_lang" ] || [ "$cand_mtime" -ge "$best_mtime" ]; then
                    best_lang="$normalized"
                    best_mtime="$cand_mtime"
                fi
            fi
        fi
    fi
    if [ -n "$best_lang" ]; then
        SETUPMNO_LANG="$best_lang"
        return 0
    fi

    if [ "${SETUPMNO_NONINTERACTIVE_BOOTSTRAP:-0}" != "1" ] && { [ -t 0 ] || [ -e /dev/tty ]; }; then
        if command -v whiptail >/dev/null 2>&1; then
            choice=$(whiptail --title "SETUP MNO — Idioma / Language / Idioma" --menu \
                $'Selecione o idioma padrão:\nSelect your default language:\nSeleccione su idioma predeterminado:' \
                16 72 3 \
                "pt-BR" "Português (Brasil)" \
                "en" "English" \
                "es" "Español" \
                3>&1 1>&2 2>&3 </dev/tty) || choice="pt-BR"
        else
            clear >/dev/tty 2>/dev/null || true
            {
                echo "================================================================"
                echo "  SETUP MNO — Idioma / Language / Idioma"
                echo "================================================================"
                echo "  Selecione o idioma / Select language / Seleccione el idioma:"
                echo ""
                echo "  [1] Português (Brasil)  [Enter = Padrão / Default]"
                echo "  [2] English"
                echo "  [3] Español"
                echo "================================================================"
            } >/dev/tty
            while true; do
                printf '  Opcao / Option / Opcion [1-3] (default 1): ' >/dev/tty
                IFS= read -r choice </dev/tty || { choice="1"; break; }
                choice=$(printf '%s' "$choice" | tr -d '\r\n[:space:]')
                [ -n "$choice" ] || choice="1"
                if normalized=$(setupmno_bs_normalize_lang "$choice"); then
                    choice="$normalized"
                    break
                fi
                printf '  Opcao invalida / Invalid option / Opcion invalida. Use 1, 2 ou 3.\n' >/dev/tty
            done
        fi
        normalized=$(setupmno_bs_normalize_lang "$choice" 2>/dev/null || printf 'pt-BR')
        setupmno_bs_save_lang "$normalized" 2>/dev/null || {
            SETUPMNO_LANG="$normalized"
            export SETUPMNO_LANG
        }
    else
        SETUPMNO_LANG="pt-BR"
        export SETUPMNO_LANG
    fi
}

setupmno_bs_t() {
    local key="$1" lang="${SETUPMNO_LANG:-pt-BR}" tpl=""
    shift || true
    case "${lang}:${key}" in
        en:wsl_title) tpl='DOCKER DESKTOP UNAVAILABLE' ;;
        es:wsl_title) tpl='DOCKER DESKTOP NO DISPONIBLE' ;;
        *:wsl_title) tpl='DOCKER DESKTOP INDISPONÍVEL' ;;

        en:wsl_body) tpl=$'%s\n\nSetup MNO stopped before modifying the installation.\n\n1. Open Docker Desktop on Windows.\n2. Enable Use WSL 2 based engine.\n3. In Resources > WSL Integration, enable %s.\n4. Click Apply & Restart.\n5. Confirm in Ubuntu with: docker info\n6. Run Setup MNO again.\n\nDo not run docker swarm init manually.' ;;
        es:wsl_body) tpl=$'%s\n\nSetup MNO se detuvo antes de modificar la instalación.\n\n1. Abra Docker Desktop en Windows.\n2. Active Use WSL 2 based engine.\n3. En Resources > WSL Integration, active %s.\n4. Haga clic en Apply & Restart.\n5. Confirme en Ubuntu con: docker info\n6. Ejecute Setup MNO nuevamente.\n\nNo ejecute docker swarm init manualmente.' ;;
        *:wsl_body) tpl=$'%s\n\nO Setup MNO foi interrompido antes de alterar a instalação.\n\n1. Abra o Docker Desktop no Windows.\n2. Ative Use WSL 2 based engine.\n3. Em Resources > WSL Integration, ative %s.\n4. Clique em Apply & Restart.\n5. Confirme no Ubuntu com: docker info\n6. Execute novamente o Setup MNO.\n\nNão execute docker swarm init manualmente.' ;;

        en:wsl_no_client) tpl='Docker CLI is not available in this WSL2 distro. Integration may be disabled.' ;;
        es:wsl_no_client) tpl='El cliente Docker no está disponible en esta distro WSL2. La integración puede estar desactivada.' ;;
        *:wsl_no_client) tpl='O cliente Docker não está disponível nesta distribuição WSL2. A integração pode estar desativada.' ;;

        en:wsl_no_engine) tpl='Docker CLI exists, but the engine did not respond. Docker Desktop may be closed or starting up.' ;;
        es:wsl_no_engine) tpl='El cliente Docker existe, pero el motor no respondió. Docker Desktop puede estar cerrado o iniciándose.' ;;
        *:wsl_no_engine) tpl='O cliente Docker existe, mas o engine não respondeu. O Docker Desktop pode estar fechado ou inicializando.' ;;

        en:wsl_not_linux) tpl='Docker Desktop is not exposing a valid Linux engine. Select Linux Containers.' ;;
        es:wsl_not_linux) tpl='Docker Desktop no está exponiendo un motor Linux válido. Seleccione Linux Containers.' ;;
        *:wsl_not_linux) tpl='O Docker Desktop não está disponibilizando um engine Linux válido. Selecione Linux Containers.' ;;

        en:wsl_arch_bad) tpl='Docker engine architecture (%s) is incompatible with Ubuntu WSL2 (%s).' ;;
        es:wsl_arch_bad) tpl='La arquitectura del motor Docker (%s) es incompatible con Ubuntu WSL2 (%s).' ;;
        *:wsl_arch_bad) tpl='A arquitetura do engine Docker (%s) é incompatível com o Ubuntu WSL2 (%s).' ;;

        en:wsl_swarm_bad) tpl='Docker responded, but Swarm is in an inconsistent state (%s).' ;;
        es:wsl_swarm_bad) tpl='Docker respondió, pero Swarm está en un estado inconsistente (%s).' ;;
        *:wsl_swarm_bad) tpl='O Docker respondeu, mas o Swarm está em estado inconsistente (%s).' ;;

        en:wsl_ipv4) tpl='⚠️  WSL2 detected. Applying APT IPv4 network fix...' ;;
        es:wsl_ipv4) tpl='⚠️  WSL2 detectado. Aplicando ajuste de red IPv4 en APT...' ;;
        *:wsl_ipv4) tpl='⚠️  WSL2 detectado. Aplicando ajuste de rede no APT...' ;;

        en:wsl_ipv4_ok) tpl='✅ IPv4 fix applied successfully.' ;;
        es:wsl_ipv4_ok) tpl='✅ Ajuste IPv4 aplicado con éxito.' ;;
        *:wsl_ipv4_ok) tpl='✅ Fix IPv4 aplicado com sucesso.' ;;

        en:wsl_ipv4_set) tpl='✅ IPv4 fix was already configured.' ;;
        es:wsl_ipv4_set) tpl='✅ El ajuste IPv4 ya estaba configurado.' ;;
        *:wsl_ipv4_set) tpl='✅ Fix IPv4 já estava configurado.' ;;

        en:wsl_clock) tpl='⏳ Syncing WSL2 system clock with host (Clock Drift fix)...' ;;
        es:wsl_clock) tpl='⏳ Sincronizando reloj de WSL2 con el host (Clock Drift fix)...' ;;
        *:wsl_clock) tpl='⏳ Sincronizando relógio do WSL2 com o host (Clock Drift fix)...' ;;

        en:wsl_clock_hw) tpl='✅ System clock synchronized via hwclock.' ;;
        es:wsl_clock_hw) tpl='✅ Reloj del sistema sincronizado vía hwclock.' ;;
        *:wsl_clock_hw) tpl='✅ Relógio do sistema sincronizado via hwclock.' ;;

        en:wsl_clock_ntp_try) tpl='⚠️ hwclock failed: trying NTP synchronization...' ;;
        es:wsl_clock_ntp_try) tpl='⚠️ hwclock falló: intentando sincronización vía NTP...' ;;
        *:wsl_clock_ntp_try) tpl='⚠️ hwclock falhou: tentando sincronização via NTP...' ;;

        en:wsl_clock_ntp_ok) tpl='✅ Clock synchronized via NTP.' ;;
        es:wsl_clock_ntp_ok) tpl='✅ Reloj sincronizado vía NTP.' ;;
        *:wsl_clock_ntp_ok) tpl='✅ Relógio sincronizado via NTP.' ;;

        en:reinstall_ok) tpl='✅ Previous installation detected. Proceeding with reconfiguration/update...' ;;
        es:reinstall_ok) tpl='✅ Instalación previa detectada. Continuando con reconfiguración/actualización...' ;;
        *:reinstall_ok) tpl='✅ Instalação anterior detectada. Continuando com reconfiguração/atualização...' ;;

        en:clean_check) tpl='Checking whether server is clean...' ;;
        es:clean_check) tpl='Verificando si el servidor está limpio...' ;;
        *:clean_check) tpl='Verificando se o servidor está limpo...' ;;

        en:clean_wsl) tpl='⚠️ Windows (WSL) environment detected! Adapting safety checks...' ;;
        es:clean_wsl) tpl='⚠️ ¡Entorno Windows (WSL) detectado! Adaptando reglas de seguridad...' ;;
        *:clean_wsl) tpl='⚠️ Ambiente Windows (WSL) detectado! Adaptando regras de segurança...' ;;

        en:clean_docker) tpl='❌ Docker was found already installed on this system!' ;;
        es:clean_docker) tpl='❌ ¡Se encontró Docker ya instalado en el sistema!' ;;
        *:clean_docker) tpl='❌ Docker encontrado no sistema!' ;;

        en:clean_containers) tpl='❌ Running Docker containers were found!' ;;
        es:clean_containers) tpl='❌ ¡Se encontraron contenedores Docker en ejecución!' ;;
        *:clean_containers) tpl='❌ Containers Docker encontrados em execução!' ;;

        en:clean_pkgs) tpl='❌ Existing Docker packages were found!' ;;
        es:clean_pkgs) tpl='❌ ¡Se encontraron paquetes Docker instalados!' ;;
        *:clean_pkgs) tpl='❌ Pacotes Docker encontrados!' ;;

        en:clean_wsl_ok) tpl='✅ Windows Docker Desktop validated successfully.' ;;
        es:clean_wsl_ok) tpl='✅ Docker Desktop de Windows validado con éxito.' ;;
        *:clean_wsl_ok) tpl='✅ Docker Desktop do Windows validado com sucesso.' ;;

        en:clean_port_conflict) tpl='❌ Service %s is running and causes a port conflict!' ;;
        es:clean_port_conflict) tpl='❌ ¡El servicio %s está en ejecución y genera conflicto de puerto!' ;;
        *:clean_port_conflict) tpl='❌ Serviço %s está em execução e causando conflito de porta!' ;;

        en:clean_ok) tpl='✅ Server verified and approved for installation!' ;;
        es:clean_ok) tpl='✅ ¡Servidor verificado y aprobado para la instalación!' ;;
        *:clean_ok) tpl='✅ Servidor verificado e aprovado para instalação!' ;;

        en:distro_check) tpl='Checking Linux distribution...' ;;
        es:distro_check) tpl='Verificando distribución Linux...' ;;
        *:distro_check) tpl='Verificando distribuição...' ;;

        en:distro_deb_ok) tpl='✅ Debian %s detected - Recommended' ;;
        es:distro_deb_ok) tpl='✅ Debian %s detectado - Recomendado' ;;
        *:distro_deb_ok) tpl='✅ Debian %s detectado - Recomendado' ;;

        en:distro_deb_bad) tpl='❌ Unsupported Debian version: %s' ;;
        es:distro_deb_bad) tpl='❌ Versión de Debian no soportada: %s' ;;
        *:distro_deb_bad) tpl='❌ Versão do Debian não suportada: %s' ;;

        en:distro_deb_hint) tpl='⚠️  Only Debian 11, 12, or 13 are supported' ;;
        es:distro_deb_hint) tpl='⚠️  Solo Debian 11, 12 o 13 están soportados' ;;
        *:distro_deb_hint) tpl='⚠️  Apenas Debian 11, 12 ou 13 são suportados' ;;

        en:distro_ubu_ok) tpl='⚠️  Ubuntu %s detected — Supported distro!' ;;
        es:distro_ubu_ok) tpl='⚠️  Ubuntu %s detectado — ¡Distro soportada!' ;;
        *:distro_ubu_ok) tpl='⚠️  Ubuntu %s detectado — Distro Suportada!' ;;

        en:distro_ubu_bad) tpl='❌ Unsupported Ubuntu version: %s' ;;
        es:distro_ubu_bad) tpl='❌ Versión de Ubuntu no soportada: %s' ;;
        *:distro_ubu_bad) tpl='❌ Versão do Ubuntu não suportada: %s' ;;

        en:distro_ubu_hint) tpl='⚠️  Only Ubuntu 22.04, 24.04, and 26.04 are supported' ;;
        es:distro_ubu_hint) tpl='⚠️  Solo Ubuntu 22.04, 24.04 y 26.04 están soportados' ;;
        *:distro_ubu_hint) tpl='⚠️  Apenas Ubuntu 22.04, 24.04 e 26.04 são suportados' ;;

        en:distro_like_ok) tpl='✅ Compatible Debian/Ubuntu-based distro (%s %s).' ;;
        es:distro_like_ok) tpl='✅ Distribución compatible basada en Debian/Ubuntu (%s %s).' ;;
        *:distro_like_ok) tpl='✅ Distribuição base Debian/Ubuntu (%s %s) compatível.' ;;

        en:distro_bad) tpl='❌ Unsupported distribution: %s' ;;
        es:distro_bad) tpl='❌ Distribución no soportada: %s' ;;
        *:distro_bad) tpl='❌ Distribuição não suportada: %s' ;;

        en:distro_none) tpl='❌ Could not detect Linux distribution' ;;
        es:distro_none) tpl='❌ No se pudo detectar la distribución' ;;
        *:distro_none) tpl='❌ Não foi possível detectar a distribuição' ;;

        en:tmux_keep) tpl='⚠️  Current tmux session %s preserved.' ;;
        es:tmux_keep) tpl='⚠️  Sesión tmux actual %s preservada.' ;;
        *:tmux_keep) tpl='⚠️  Sessão tmux atual %s preservada.' ;;

        en:spinner_fail) tpl='Failed at: %s\nTechnical log: %s\n' ;;
        es:spinner_fail) tpl='Fallo en: %s\nLog técnico: %s\n' ;;
        *:spinner_fail) tpl='Falha em: %s\nLog técnico: %s\n' ;;

        en:sys_checks) tpl='Starting system checks...' ;;
        es:sys_checks) tpl='Iniciando verificaciones del sistema...' ;;
        *:sys_checks) tpl='Iniciando verificações do sistema...' ;;

        en:env_wsl) tpl='✅ Environment detected: Windows WSL2 + Docker Desktop' ;;
        es:env_wsl) tpl='✅ Entorno detectado: Windows WSL2 + Docker Desktop' ;;
        *:env_wsl) tpl='✅ Ambiente detectado: Windows WSL2 + Docker Desktop' ;;

        en:env_vps) tpl='✅ Environment detected: Dedicated Linux VPS' ;;
        es:env_vps) tpl='✅ Entorno detectado: Servidor VPS Linux Dedicado' ;;
        *:env_vps) tpl='✅ Ambiente detectado: Servidor VPS Linux Dedicado' ;;

        en:reconf_skip) tpl='✅ Reconfiguration mode detected. Skipping clean-server checks.' ;;
        es:reconf_skip) tpl='✅ Modo de reconfiguración detectado. Omitiendo verificación de servidor limpio.' ;;
        *:reconf_skip) tpl='✅ Modo de reconfiguração detectado. Ignorando verificações de servidor limpo.' ;;

        en:not_clean_title) tpl='❌ CRITICAL WARNING: SERVER IS NOT CLEAN!' ;;
        es:not_clean_title) tpl='❌ AVISO CRÍTICO: ¡EL SERVIDOR NO ESTÁ LIMPIO!' ;;
        *:not_clean_title) tpl='❌ AVISO CRÍTICO: SERVIDOR NÃO ESTÁ LIMPO!' ;;

        en:not_clean_1) tpl='This script requires a completely fresh server (fresh install).' ;;
        es:not_clean_1) tpl='Este script requiere un servidor totalmente limpio (instalación limpia).' ;;
        *:not_clean_1) tpl='Este script requer um servidor totalmente limpo (fresh install).' ;;

        en:not_clean_2) tpl='Existing apps or services were found that may conflict with the setup.' ;;
        es:not_clean_2) tpl='Se encontraron aplicaciones o servicios que pueden entrar en conflicto.' ;;
        *:not_clean_2) tpl='Foram encontradas aplicações ou serviços que podem conflitar com a instalação.' ;;

        en:not_clean_rec) tpl='🛑 RECOMMENDATIONS:' ;;
        es:not_clean_rec) tpl='🛑 RECOMENDACIONES:' ;;
        *:not_clean_rec) tpl='🛑 RECOMENDAÇÕES:' ;;

        en:not_clean_b1) tpl='• Reinstall with clean Debian 12 or Ubuntu' ;;
        es:not_clean_b1) tpl='• Formatee el servidor con Debian 12 o Ubuntu limpio' ;;
        *:not_clean_b1) tpl='• Formate o servidor com Debian 12 ou Ubuntu limpo' ;;

        en:not_clean_b2) tpl='• Make sure NO services are pre-installed' ;;
        es:not_clean_b2) tpl='• Asegúrese de que NINGÚN servicio esté instalado previamente' ;;
        *:not_clean_b2) tpl='• Certifique-se de que NENHUM serviço esteja instalado previamente' ;;

        en:not_clean_b3) tpl='• Completely remove Docker and any existing workloads' ;;
        es:not_clean_b3) tpl='• Elimine por completo Docker y cualquier otra aplicación' ;;
        *:not_clean_b3) tpl='• Remova completamente Docker e quaisquer outras aplicações' ;;

        en:not_clean_end) tpl='Installation aborted for safety.' ;;
        es:not_clean_end) tpl='La instalación será detenida por seguridad.' ;;
        *:not_clean_end) tpl='A instalação será interrompida por segurança.' ;;

        en:banner_distro) tpl='DISTRO DETECTED: %s - OK' ;;
        es:banner_distro) tpl='DISTRO DETECTADA: %s - OK' ;;
        *:banner_distro) tpl='DISTRO DETECTADA: %s - OK' ;;

        en:banner_reconf) tpl='RECONFIGURATION MODE DETECTED - OK' ;;
        es:banner_reconf) tpl='MODO DE RECONFIGURACIÓN DETECTADO - OK' ;;
        *:banner_reconf) tpl='MODO DE RECONFIGURAÇÃO DETECTADO - OK' ;;

        en:banner_updating) tpl='UPDATING/REINSTALLING SETUP MNO v%s (OPEN-SOURCE)!' ;;
        es:banner_updating) tpl='¡ACTUALIZANDO/REINSTALANDO SETUP MNO v%s (OPEN-SOURCE)!' ;;
        *:banner_updating) tpl='ATUALIZANDO/REINSTALANDO O SETUP MNO v%s (OPEN-SOURCE)!' ;;

        en:banner_clean) tpl='SERVER VERIFIED AND CLEAN - OK' ;;
        es:banner_clean) tpl='SERVIDOR VERIFICADO Y LIMPIO - OK' ;;
        *:banner_clean) tpl='SERVIDOR VERIFICADO E LIMPO - OK' ;;

        en:banner_starting) tpl='STARTING SETUP MNO v%s (OPEN-SOURCE) INSTALLATION!' ;;
        es:banner_starting) tpl='¡INICIANDO INSTALACIÓN DE SETUP MNO v%s (OPEN-SOURCE)!' ;;
        *:banner_starting) tpl='INICIANDO INSTALAÇÃO DO SETUP MNO v%s (OPEN-SOURCE)!' ;;

        en:req_min) tpl='MINIMUM REQUIREMENTS:' ;;
        es:req_min) tpl='REQUISITOS MÍNIMOS:' ;;
        *:req_min) tpl='REQUISITOS MÍNIMOS:' ;;

        en:req_rec) tpl='RECOMMENDED:' ;;
        es:req_rec) tpl='RECOMENDADOS:' ;;
        *:req_rec) tpl='REQUISITOS RECOMENDADOS:' ;;

        en:mode_label) tpl='MODE:' ;;
        es:mode_label) tpl='MODO:' ;;
        *:mode_label) tpl='MODO:' ;;

        en:mode_val) tpl='Pure Open-Source (No SHC / Transparent)' ;;
        es:mode_val) tpl='Open-Source Puro (Sin SHC / Transparente)' ;;
        *:mode_val) tpl='Open-Source Puro (Sem SHC / Transparente)' ;;

        en:support_label) tpl='SUPPORT:' ;;
        es:support_label) tpl='SOPORTE:' ;;
        *:support_label) tpl='SUPORTE:' ;;

        en:apt_sources_err) tpl='✗ Could not adjust APT sources.' ;;
        es:apt_sources_err) tpl='✗ No se pudieron ajustar las fuentes APT.' ;;
        *:apt_sources_err) tpl='✗ Não foi possível ajustar fontes do APT.' ;;

        en:apt_updating) tpl='Updating package lists...' ;;
        es:apt_updating) tpl='Actualizando lista de paquetes...' ;;
        *:apt_updating) tpl='Atualizando lista de pacotes...' ;;

        en:apt_installing) tpl='Installing required dependencies...' ;;
        es:apt_installing) tpl='Instalando dependencias obligatorias...' ;;
        *:apt_installing) tpl='Instalando dependências obrigatórias...' ;;

        en:arch_x86) tpl='✅ Architecture detected: 64-bit (x86_64/amd64)' ;;
        es:arch_x86) tpl='✅ Arquitectura detectada: 64 bits (x86_64/amd64)' ;;
        *:arch_x86) tpl='✅ Arquitetura detectada: 64 bits (x86_64/amd64)' ;;

        en:arch_arm) tpl='✅ Architecture detected: 64-bit ARM (aarch64/arm64)' ;;
        es:arch_arm) tpl='✅ Arquitectura detectada: 64 bits ARM (aarch64/arm64)' ;;
        *:arch_arm) tpl='✅ Arquitetura detectada: 64 bits ARM (aarch64/arm64)' ;;

        en:arch_bad) tpl='❌ Unsupported architecture: %s' ;;
        es:arch_bad) tpl='❌ Arquitectura no soportada: %s' ;;
        *:arch_bad) tpl='❌ Arquitetura não suportada: %s' ;;

        en:sync_local) tpl='📂 Syncing local SetupLowCodeMno folder...' ;;
        es:sync_local) tpl='📂 Sincronizando carpeta local SetupLowCodeMno...' ;;
        *:sync_local) tpl='📂 Sincronizando pasta local SetupLowCodeMno...' ;;

        en:sync_zip) tpl='📂 Using local SetupLowCodeMno.zip package...' ;;
        es:sync_zip) tpl='📂 Usando paquete local SetupLowCodeMno.zip...' ;;
        *:sync_zip) tpl='📂 Usando pacote local SetupLowCodeMno.zip...' ;;

        en:gh_updating) tpl='🔄 Existing installation detected in %s. Updating from GitHub (Open-Source)...' ;;
        es:gh_updating) tpl='🔄 Instalación existente detectada en %s. Actualizando desde GitHub (Open-Source)...' ;;
        *:gh_updating) tpl='🔄 Instalação existente detectada em %s. Atualizando a partir do GitHub (Open-Source)...' ;;

        en:gh_downloading) tpl='⬇️  Downloading official SetupLowCodeMno from GitHub (Open-Source)...' ;;
        es:gh_downloading) tpl='⬇️  Descargando SetupLowCodeMno oficial desde GitHub (Open-Source)...' ;;
        *:gh_downloading) tpl='⬇️  Baixando SetupLowCodeMno oficial do GitHub (Open-Source)...' ;;

        en:gh_ok) tpl='✅ Source code downloaded from GitHub successfully!' ;;
        es:gh_ok) tpl='✅ ¡Código fuente descargado desde GitHub con éxito!' ;;
        *:gh_ok) tpl='✅ Código-fonte baixado do GitHub com sucesso!' ;;

        en:gh_err) tpl='❌ Error downloading repository from GitHub.' ;;
        es:gh_err) tpl='❌ Error al descargar el repositorio desde GitHub.' ;;
        *:gh_err) tpl='❌ Erro ao baixar o repositório do GitHub.' ;;

        en:perms_cfg) tpl='⚙️  Configuring environment permissions...' ;;
        es:perms_cfg) tpl='⚙️  Configurando permisos del entorno...' ;;
        *:perms_cfg) tpl='⚙️  Configurando permissões do ambiente...' ;;

        en:ready_ok) tpl='✅ Setup MNO Open-Source prepared successfully!' ;;
        es:ready_ok) tpl='✅ ¡Setup MNO Open-Source preparado con éxito!' ;;
        *:ready_ok) tpl='✅ Setup MNO Open-Source preparado com sucesso!' ;;

        en:tar_unsafe_err) tpl='❌ Security error: downloaded archive contains unsafe paths or links. Aborting!' ;;
        es:tar_unsafe_err) tpl='❌ Error de seguridad: el archivo descargado contiene rutas o enlaces inseguros. ¡Abortando!' ;;
        *:tar_unsafe_err) tpl='❌ Erro de segurança: arquivo baixado contém caminhos ou links inseguros. Abortando!' ;;

        en:zip_unsafe_err) tpl='❌ Security error: local zip package contains unsafe paths. Aborting!' ;;
        es:zip_unsafe_err) tpl='❌ Error de seguridad: el paquete zip local contiene rutas inseguras. ¡Abortando!' ;;
        *:zip_unsafe_err) tpl='❌ Erro de segurança: pacote zip local contém caminhos inseguros. Abortando!' ;;

        en:sha_verify_ok) tpl='🔐 Package SHA-256 verified: %s' ;;
        es:sha_verify_ok) tpl='🔐 SHA-256 del paquete verificado: %s' ;;
        *:sha_verify_ok) tpl='🔐 SHA-256 do pacote verificado: %s' ;;

        en:sha_verify_err) tpl='❌ SHA-256 integrity verification failed for %s!' ;;
        es:sha_verify_err) tpl='❌ ¡Falló la verificación de integridad SHA-256 para %s!' ;;
        *:sha_verify_err) tpl='❌ Falha na verificação de integridade SHA-256 para %s!' ;;

        en:sig_verify_ok) tpl='🔏 Release Ed25519 signature verified.' ;;
        es:sig_verify_ok) tpl='🔏 Firma Ed25519 del release verificada.' ;;
        *:sig_verify_ok) tpl='🔏 Assinatura Ed25519 do release verificada.' ;;

        en:sig_verify_err) tpl='❌ Cryptographic signature verification failed! Aborting.' ;;
        es:sig_verify_err) tpl='❌ ¡Falló la verificación de firma criptográfica! Abortando.' ;;
        *:sig_verify_err) tpl='❌ Falha na verificação da assinatura criptográfica! Abortando.' ;;

        en:vault_migrating) tpl='🔐 Migrating host credentials to encrypted AES-256 Vault...' ;;
        es:vault_migrating) tpl='🔐 Migrando credenciales del servidor a la Bóveda Cifrada AES-256...' ;;
        *:vault_migrating) tpl='🔐 Migrando credenciais do servidor para o Cofre Criptografado AES-256...' ;;

        en:vault_migrated_ok) tpl='✅ Vault synchronized (%s entries migrated/protected, 0700/0600 permissions applied).' ;;
        es:vault_migrated_ok) tpl='✅ Bóveda sincronizada (%s entradas migradas/protegidas, permisos 0700/0600 aplicados).' ;;
        *:vault_migrated_ok) tpl='✅ Cofre sincronizado (%s registros migrados/protegidos, permissões 0700/0600 aplicadas).' ;;

        en:legacy_stacks_warn) tpl='⚠️ Legacy running Docker stacks detected (%s). Run: bash /root/SetupLowCodeMno/setupmno_vault.sh --harden-stacks' ;;
        es:legacy_stacks_warn) tpl='⚠️ Stacks Docker antiguas detectadas (%s). Ejecute: bash /root/SetupLowCodeMno/setupmno_vault.sh --harden-stacks' ;;
        *:legacy_stacks_warn) tpl='⚠️ Stacks Docker antigas detectadas (%s). Execute: bash /root/SetupLowCodeMno/setupmno_vault.sh --harden-stacks' ;;

        *) tpl="$key" ;;
    esac
    if [ "$#" -gt 0 ]; then
        # shellcheck disable=SC2059
        printf -- "$tpl" "$@"
    else
        printf '%s' "$tpl"
    fi
}

# ------------------------------------------------------------------------------
# 1. FUNÇÕES DE DETECÇÃO DE SISTEMA, DISTRO E VIRTUALIZAÇÃO
# ------------------------------------------------------------------------------

setupmno_is_wsl() {
    grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null ||
        grep -qi microsoft /proc/version 2>/dev/null
}

setupmno_normalize_arch() {
    case "$1" in
        x86_64|amd64) printf 'amd64\n' ;;
        aarch64|arm64) printf 'arm64\n' ;;
        *) return 1 ;;
    esac
}

setupmno_prepare_debian13_apt() {
    local root="${SETUPMNO_APT_ROOT:-}" os_release source_list keyring os_id os_version
    os_release="${root}/etc/os-release"
    source_list="${root}/etc/apt/sources.list.d/azlux.list"
    keyring="${root}/usr/share/keyrings/azlux-archive-keyring.gpg"
    [ -r "$os_release" ] || return 0
    os_id=$(sed -n 's/^ID=//p' "$os_release" | head -n1 | tr -d "\"'")
    os_version=$(sed -n 's/^VERSION_ID=//p' "$os_release" | head -n1 | tr -d "\"'")
    case "$os_id" in
        debian|ubuntu|linuxmint|pop|raspbian|armbian|kali) ;;
        *)
            local id_like
            id_like=$(sed -n 's/^ID_LIKE=//p' "$os_release" | head -n1 | tr -d "\"'" | tr '[:upper:]' '[:lower:]')
            case "$id_like" in
                *debian*|*ubuntu*) ;;
                *) return 0 ;;
            esac
            ;;
    esac
    [ ! -e "$source_list" ] || { [ -f "$source_list" ] && [ ! -L "$source_list" ]; } || return 1
    [ ! -e "$keyring" ] || { [ -f "$keyring" ] && [ ! -L "$keyring" ]; } || return 1
    if [ -f "$source_list" ]; then
        grep -Fq 'packages.azlux.fr/debian' "$source_list" || return 1
        rm -f -- "$source_list" || return 1
    fi
    [ ! -f "$keyring" ] || rm -f -- "$keyring"
}

setupmno_verify_tar_entries() {
    local tar_file="$1" entry line target
    [ -f "$tar_file" ] && [ -s "$tar_file" ] || return 1

    while IFS= read -r entry; do
        [ -n "$entry" ] || return 1
        case "$entry" in
            /*|*\\*) return 1 ;;
        esac
        case "/$entry/" in
            */../*) return 1 ;;
        esac
    done < <(tar -tzf "$tar_file" 2>/dev/null) || return 1

    while IFS= read -r line; do
        [ -n "$line" ] || continue
        case "$line" in
            [hbcps]*) return 1 ;;
            l*)
                case "$line" in
                    *" -> "*)
                        target="${line##* -> }"
                        case "$target" in
                            ""|/*|*/*|..|../*|*/..|.) return 1 ;;
                        esac
                        ;;
                    *) return 1 ;;
                esac
                ;;
        esac
    done < <(tar -tzvf "$tar_file" 2>/dev/null) || return 1

    return 0
}

setupmno_verify_zip_entries() {
    local zip_file="$1" entry
    [ -f "$zip_file" ] && [ -s "$zip_file" ] || return 1

    while IFS= read -r entry; do
        [ -n "$entry" ] || continue
        case "$entry" in
            /*|*\\*) return 1 ;;
        esac
        case "/$entry/" in
            */../*) return 1 ;;
        esac
    done < <(unzip -Z1 "$zip_file" 2>/dev/null) || return 1

    return 0
}

setupmno_verify_sha256_manifest() {
    local manifest_file="$1" rel_match="$2" actual_file="$3"
    local expected actual

    [ -f "$manifest_file" ] && [ -f "$actual_file" ] || return 1
    expected=$(awk -v target="$rel_match" '
        {
            f=$2
            sub(/^\.\//, "", f)
            t=target
            sub(/^\.\//, "", t)
            if (f == t) { print $1; exit }
        }
    ' "$manifest_file")
    [ -n "$expected" ] || return 1
    actual=$(sha256sum "$actual_file" 2>/dev/null | awk '{print $1}')
    [ -n "$actual" ] && [ "$actual" = "$expected" ]
}

setupmno_verify_ed25519_sig() {
    local data_file="$1" sig_file="$2" pub_file="$3"
    command -v openssl >/dev/null 2>&1 || return 1
    [ -f "$data_file" ] && [ -f "$sig_file" ] && [ -f "$pub_file" ] || return 1
    openssl pkeyutl -verify -pubin -inkey "$pub_file" -rawin -in "$data_file" -sigfile "$sig_file" >/dev/null 2>&1
}

setupmno_apt() {
    env \
        DEBIAN_FRONTEND=noninteractive \
        DEBCONF_NONINTERACTIVE_SEEN=true \
        NEEDRESTART_MODE=a \
        apt-get -y \
        -o DPkg::Lock::Timeout=300 \
        -o Dpkg::Options::=--force-confold \
        "$@"
}

setupmno_wsl_docker_alert() {
    local reason="$1" distro="${WSL_DISTRO_NAME:-Ubuntu}" message title
    title=$(setupmno_bs_t wsl_title)
    message=$(setupmno_bs_t wsl_body "$reason" "$distro")
    if command -v whiptail >/dev/null 2>&1; then
        whiptail --title "$title" --msgbox "$message" 22 82 1>&2
    elif command -v dialog >/dev/null 2>&1; then
        dialog --title "$title" --msgbox "$message" 22 82 1>&2
    else
        printf '\n%s\n%b\n' "$title" "$message" >&2
    fi
}

setupmno_docker_runtime_info() {
    if command -v timeout >/dev/null 2>&1; then
        timeout 15 docker info --format '{{.OSType}}|{{.Architecture}}|{{.Swarm.LocalNodeState}}|{{.ServerVersion}}' 2>/dev/null
    else
        docker info --format '{{.OSType}}|{{.Architecture}}|{{.Swarm.LocalNodeState}}|{{.ServerVersion}}' 2>/dev/null
    fi
}

setupmno_validate_wsl_docker() {
    local runtime_info docker_os docker_arch swarm_state server_version
    local host_arch normalized_docker_arch normalized_host_arch

    setupmno_is_wsl || return 0
    if ! command -v docker >/dev/null 2>&1; then
        setupmno_wsl_docker_alert "$(setupmno_bs_t wsl_no_client)"
        return 71
    fi
    if ! runtime_info=$(setupmno_docker_runtime_info); then
        setupmno_wsl_docker_alert "$(setupmno_bs_t wsl_no_engine)"
        return 72
    fi
    IFS='|' read -r docker_os docker_arch swarm_state server_version <<<"$runtime_info"
    if [ "$docker_os" != "linux" ] || [ -z "$server_version" ]; then
        setupmno_wsl_docker_alert "$(setupmno_bs_t wsl_not_linux)"
        return 73
    fi
    host_arch=$(uname -m 2>/dev/null) || host_arch=""
    normalized_host_arch=$(setupmno_normalize_arch "$host_arch") || normalized_host_arch=""
    normalized_docker_arch=$(setupmno_normalize_arch "$docker_arch") || normalized_docker_arch=""
    if [ -z "$normalized_host_arch" ] || [ "$normalized_host_arch" != "$normalized_docker_arch" ]; then
        setupmno_wsl_docker_alert "$(setupmno_bs_t wsl_arch_bad "${docker_arch:-?}" "${host_arch:-?}")"
        return 74
    fi
    case "$swarm_state" in
        active|inactive) return 0 ;;
        *)
            setupmno_wsl_docker_alert "$(setupmno_bs_t wsl_swarm_bad "${swarm_state:-?}")"
            return 75
            ;;
    esac
}

configure_wsl_ipv4() {
    if setupmno_is_wsl; then
        echo -e "${bege}$(setupmno_bs_t wsl_ipv4)${reset}"
        mkdir -p /etc/apt/apt.conf.d 2>/dev/null || true
        if [ ! -f /etc/apt/apt.conf.d/99force-ipv4 ] || ! grep -q 'Acquire::ForceIPv4 "true";' /etc/apt/apt.conf.d/99force-ipv4 2>/dev/null; then
            cat > /etc/apt/apt.conf.d/99force-ipv4 <<'EOF'
Acquire::ForceIPv4 "true";
EOF
            echo -e "${verde}$(setupmno_bs_t wsl_ipv4_ok)${reset}"
        else
            echo -e "${verde}$(setupmno_bs_t wsl_ipv4_set)${reset}"
        fi
        sleep 1
    fi
}

fix_wsl_clock() {
    if setupmno_is_wsl; then
        echo -e "${amarelo}$(setupmno_bs_t wsl_clock)${reset}"
        if hwclock -s 2>/dev/null; then
            echo -e "${verde}$(setupmno_bs_t wsl_clock_hw)${reset}"
        else
            echo -e "${bege}$(setupmno_bs_t wsl_clock_ntp_try)${reset}"
            if command -v ntpdate >/dev/null 2>&1; then
                ntpdate pool.ntp.org >/dev/null 2>&1 || true
                echo -e "${verde}$(setupmno_bs_t wsl_clock_ntp_ok)${reset}"
            fi
        fi
        sleep 1
    fi
}

# ------------------------------------------------------------------------------
# 2. FUNÇÕES DE DETECÇÃO DE INSTALAÇÃO ANTERIOR E SERVIDOR LIMPO
# ------------------------------------------------------------------------------

check_reinstallation() {
    if [ -f "$INSTALL_TYPE_FILE" ] || [ -f "$TARGET_DIR/install.sh" ]; then
        echo -e "${verde}$(setupmno_bs_t reinstall_ok)${reset}"
        sleep 2
        return 0
    fi
    return 1
}

check_clean_server() {
    echo -e "${amarelo}$(setupmno_bs_t clean_check)${reset}"
    sleep 1

    local is_wsl=0
    if setupmno_is_wsl; then
        is_wsl=1
        echo -e "${bege}$(setupmno_bs_t clean_wsl)${reset}"
        sleep 1
    fi

    if [ "$is_wsl" -eq 0 ]; then
        # 1. Verifica se Docker está instalado na VPS
        if command -v docker &> /dev/null; then
            echo -e "${vermelho}$(setupmno_bs_t clean_docker)${reset}"
            sleep 1
            return 1
        fi

        # 2. Verifica se há containers Docker em execução
        if docker ps &> /dev/null; then
            if [ $(docker ps -q | wc -l) -gt 0 ]; then
                echo -e "${vermelho}$(setupmno_bs_t clean_containers)${reset}"
                sleep 1
                return 1
            fi
        fi

        # 3. Verifica se há pacotes Docker instalados
        if dpkg -l 2>/dev/null | grep -q docker; then
            echo -e "${vermelho}$(setupmno_bs_t clean_pkgs)${reset}"
            sleep 1
            return 1
        fi
    else
        echo -e "${verde}$(setupmno_bs_t clean_wsl_ok)${reset}"
    fi

    # 4. Verifica se há serviços comuns que causam conflito de porta
    local conflicting_services=("nginx" "apache2" "mysql" "postgresql" "redis" "mongod")
    for service in "${conflicting_services[@]}"; do
        if systemctl is-active --quiet "$service" 2>/dev/null; then
            echo -e "${vermelho}$(setupmno_bs_t clean_port_conflict "$service")${reset}"
            return 1
        fi
    done

    echo -e "${verde}$(setupmno_bs_t clean_ok)${reset}"
    sleep 1
    return 0
}

check_distribution() {
    echo -e "${amarelo}$(setupmno_bs_t distro_check)${reset}"
    if [ -f /etc/os-release ]; then
        . /etc/os-release
        DISTRO=$ID
        VERSION=$VERSION_ID
        case "$DISTRO" in
            debian)
                if [ "$VERSION" = "11" ] || [ "$VERSION" = "12" ] || [ "$VERSION" = "13" ]; then
                    echo -e "${verde}$(setupmno_bs_t distro_deb_ok "$VERSION")${reset}"
                    sleep 1
                    return 0
                else
                    echo -e "${vermelho}$(setupmno_bs_t distro_deb_bad "$VERSION")${reset}"
                    echo -e "${amarelo}$(setupmno_bs_t distro_deb_hint)${reset}"
                    return 1
                fi
                ;;
            ubuntu)
                if [ "$VERSION" = "22.04" ] || [ "$VERSION" = "24.04" ] || [ "$VERSION" = "26.04" ]; then
                    echo -e "${bege}$(setupmno_bs_t distro_ubu_ok "$VERSION")${reset}"
                    sleep 1
                    return 0
                else
                    echo -e "${vermelho}$(setupmno_bs_t distro_ubu_bad "$VERSION")${reset}"
                    echo -e "${amarelo}$(setupmno_bs_t distro_ubu_hint)${reset}"
                    return 1
                fi
                ;;
            *)
                local id_like
                id_like=$(sed -n 's/^ID_LIKE=//p' /etc/os-release | head -n1 | tr -d "\"'" | tr '[:upper:]' '[:lower:]')
                case "$id_like" in
                    *debian*|*ubuntu*)
                        echo -e "${verde}$(setupmno_bs_t distro_like_ok "$DISTRO" "$VERSION")${reset}"
                        return 0
                        ;;
                    *)
                        echo -e "${vermelho}$(setupmno_bs_t distro_bad "$DISTRO")${reset}"
                        return 1
                        ;;
                esac
                ;;
        esac
    else
        echo -e "${vermelho}$(setupmno_bs_t distro_none)${reset}"
        return 1
    fi
}

setup_mno_cleanup_stale_runtime() {
    local current_session="" session="" file_path=""
    local removed_sessions=0 removed_files=0 runtime_uid
    runtime_uid=$(id -u)

    if command -v tmux >/dev/null 2>&1; then
        if [ -n "${TMUX:-}" ]; then
            current_session=$(tmux display-message -p '#S' 2>/dev/null || true)
        fi
        while IFS= read -r session; do
            case "$session" in
                "$SETUP_MNO_TMUX_SESSION_PREFIX"|"$SETUP_MNO_TMUX_SESSION_PREFIX"-*)
                    if [ "$session" = "$current_session" ]; then
                        echo -e "${amarelo}$(setupmno_bs_t tmux_keep "$session")${reset}"
                    elif tmux kill-session -t "$session" >/dev/null 2>&1; then
                        removed_sessions=$((removed_sessions + 1))
                    fi
                    ;;
            esac
        done < <(tmux list-sessions -F '#S' 2>/dev/null || true)
    fi

    if [ -d "/tmp" ]; then
        while IFS= read -r -d '' file_path; do
            if rm -f -- "$file_path"; then
                removed_files=$((removed_files + 1))
            fi
        done < <(find /tmp -maxdepth 1 -type f -user "$runtime_uid" \
            \( -name 'setupmno-*' \
               -o -name 'langfuse*-install.log' \
               -o -name 'langfuse*-error.log' \
               -o -name 'langfuse*-portainer.log' \) -print0 2>/dev/null)
    fi
}

spinner() {
    local pid=$1 delay=0.1 spinstr='|/-\'
    while kill -0 "$pid" 2>/dev/null; do
        local temp=${spinstr#?}
        printf " [%c]  " "$spinstr"
        local spinstr=$temp${spinstr%"$temp"}
        sleep $delay
        printf "\b\b\b\b\b\b"
    done
    printf "    \b\b\b\b"
}

execute_with_spinner() {
    local message="$1" pid status
    local log_file="${SETUPMNO_COMMAND_LOG:-/tmp/setup-mno-bootstrap.log}"
    shift
    echo -n -e "$branco$message $reset"
    "$@" >>"$log_file" 2>&1 &
    pid=$!
    spinner "$pid"
    wait "$pid"
    status=$?
    if [ "$status" -eq 0 ]; then
        echo -e "$verde✓$reset"
    else
        echo -e "$vermelho✗$reset"
        setupmno_bs_t spinner_fail "$message" "$log_file" >&2
        tail -n 20 "$log_file" >&2
    fi
    return "$status"
}

type_effect() {
    local text=$1
    for (( i=0; i<${#text}; i++ )); do
        echo -n "${text:$i:1}"
        sleep 0.02
    done
    echo ""
}

# ------------------------------------------------------------------------------
# 3. EXECUÇÃO PRINCIPAL DO BOOTSTRAP
# ------------------------------------------------------------------------------

# Garante execução como root
if [ "$EUID" -ne 0 ]; then
    echo -e "${vermelho}❌ Este script deve ser executado como root / Run as root / Ejecute como root!${reset}"
    echo -e "${amarelo}Use: sudo ./setup-mno.sh${reset}"
    exit 1
fi

setupmno_bs_init_language

echo -e "${amarelo}$(setupmno_bs_t sys_checks)${reset}"
sleep 1

# Validação de Ambiente (WSL2 ou Servidor VPS)
if setupmno_is_wsl; then
    echo -e "${verde}$(setupmno_bs_t env_wsl)${reset}"
    setupmno_validate_wsl_docker || exit $?
    configure_wsl_ipv4
    fix_wsl_clock
else
    echo -e "${verde}$(setupmno_bs_t env_vps)${reset}"
fi

# Checagem de reinstalação / servidor limpo
IS_REINSTALLATION=0
if check_reinstallation; then
    IS_REINSTALLATION=1
    echo -e "${verde}$(setupmno_bs_t reconf_skip)${reset}"
    sleep 1
else
    if ! check_distribution; then
        echo -e "${vermelho}$(setupmno_bs_t distro_bad "${DISTRO:-Linux}")${reset}"
        exit 1
    fi

    if ! check_clean_server; then
        echo -e "${vermelho}"
        echo "▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓"
        setupmno_bs_t not_clean_title; echo ""
        echo ""
        setupmno_bs_t not_clean_1; echo ""
        setupmno_bs_t not_clean_2; echo ""
        echo ""
        setupmno_bs_t not_clean_rec; echo ""
        setupmno_bs_t not_clean_b1; echo ""
        setupmno_bs_t not_clean_b2; echo ""
        setupmno_bs_t not_clean_b3; echo ""
        echo ""
        setupmno_bs_t not_clean_end; echo ""
        echo "▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓${reset}"
        exit 1
    fi
fi

# Banner oficial do Setup MNO
clear
echo -e "\033[1;36m"
echo "▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓"
echo -e "\033[1;33m"
echo "  ███╗   ███╗███╗   ██╗ ██████╗ "
echo "  ████╗ ████║████╗  ██║██╔═══██╗"
echo "  ██╔████╔██║██╔██╗ ██║██║   ██║"
echo "  ██║╚██╔╝██║██║╚██╗██║██║   ██║"
echo "  ██║ ╚═╝ ██║██║ ╚████║╚██████╔╝"
echo "  ╚═╝     ╚═╝╚═╝  ╚═══╝ ╚═════╝ "
echo -e "\033[1;36m"
echo "▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓"
echo -e "\033[0m"

DISTRO_NAME="Linux"
[ -f /etc/os-release ] && { . /etc/os-release; DISTRO_NAME="$NAME $VERSION_ID"; }
echo -e "\033[1;32m"
echo -n " ➤ "
type_effect "$(setupmno_bs_t banner_distro "$DISTRO_NAME")"

if [ "$IS_REINSTALLATION" -eq 1 ]; then
    echo -n " ➤ "
    type_effect "$(setupmno_bs_t banner_reconf)"
    echo -n " ➤ "
    type_effect "$(setupmno_bs_t banner_updating "$VERSIONSETUP")"
else
    echo -n " ➤ "
    type_effect "$(setupmno_bs_t banner_clean)"
    echo -n " ➤ "
    type_effect "$(setupmno_bs_t banner_starting "$VERSIONSETUP")"
fi

echo "┣━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┫"
echo -e "   \033[1;35m🚀 $(setupmno_bs_t req_min)\033[1;37m 4GB RAM - 2 vCPU\033[1;32m"
echo -e "   \033[1;35m🚀 $(setupmno_bs_t req_rec)\033[1;37m 8GB RAM - 4 vCPU\033[1;32m"
echo -e "   \033[1;35m🚀 $(setupmno_bs_t mode_label)\033[1;37m $(setupmno_bs_t mode_val)\033[1;32m"
echo -e "   \033[1;35m📡 $(setupmno_bs_t support_label)\033[1;36m WhatsApp +55 (11) 96816-2690 | GitHub github.com/francisbreit\033[1;32m"
echo "┣━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┫"
echo -e "\033[0m"

# Preparação e instalação de dependências via APT
if ! setupmno_prepare_debian13_apt; then
    echo -e "${vermelho}$(setupmno_bs_t apt_sources_err)${reset}"
    exit 1
fi

SETUPMNO_COMMAND_LOG="/tmp/setup-mno-bootstrap-apt.log"
: >"$SETUPMNO_COMMAND_LOG"
execute_with_spinner "$(setupmno_bs_t apt_updating)" setupmno_apt update || exit 1
execute_with_spinner "$(setupmno_bs_t apt_installing)" \
    setupmno_apt install sudo dnsutils dialog whiptail jq tmux curl wget unzip tar || exit 1

# Limpeza de sessões e temporários antigos
setup_mno_cleanup_stale_runtime

# Detecção de arquitetura
ARCH=$(uname -m)
case "$ARCH" in
    x86_64|amd64)
        ARCH_DIR="x86"
        echo -e "${verde}$(setupmno_bs_t arch_x86)${reset}"
        ;;
    aarch64|arm64)
        ARCH_DIR="arm"
        echo -e "${verde}$(setupmno_bs_t arch_arm)${reset}"
        ;;
    *)
        echo -e "${vermelho}$(setupmno_bs_t arch_bad "$ARCH")${reset}" >&2
        exit 1
        ;;
esac

# Preparação e sincronização dos arquivos do Setup MNO
mkdir -p "$TARGET_DIR"

if [ -d "./SetupLowCodeMno" ] && [ ! "$PWD" = "/root" ]; then
    echo -e "${bege}$(setupmno_bs_t sync_local)${reset}"
    rm -rf "$TARGET_DIR/.control-package" 2>/dev/null || true
    cp -af "./SetupLowCodeMno/." "$TARGET_DIR/"
elif [ -f "./SetupLowCodeMno.zip" ]; then
    echo -e "${bege}$(setupmno_bs_t sync_zip)${reset}"
    if [ -f "./SHA256SUMS.txt" ]; then
        if [ -f "./SHA256SUMS.txt.sig" ] && [ -f "./setupmno-release.pub" ]; then
            if ! setupmno_verify_ed25519_sig "./SHA256SUMS.txt" "./SHA256SUMS.txt.sig" "./setupmno-release.pub"; then
                echo -e "${vermelho}$(setupmno_bs_t sig_verify_err)${reset}" >&2
                exit 1
            fi
            echo -e "${verde}$(setupmno_bs_t sig_verify_ok)${reset}"
        fi
        if ! setupmno_verify_sha256_manifest "./SHA256SUMS.txt" "${ARCH_DIR}/SetupLowCodeMno.zip" "./SetupLowCodeMno.zip" \
            && ! setupmno_verify_sha256_manifest "./SHA256SUMS.txt" "SetupLowCodeMno.zip" "./SetupLowCodeMno.zip"; then
            echo -e "${vermelho}$(setupmno_bs_t sha_verify_err "SetupLowCodeMno.zip")${reset}" >&2
            exit 1
        fi
        LOCAL_ZIP_SHA=$(sha256sum "./SetupLowCodeMno.zip" | awk '{print $1}')
        echo -e "${verde}$(setupmno_bs_t sha_verify_ok "$LOCAL_ZIP_SHA")${reset}"
    fi
    if ! setupmno_verify_zip_entries "./SetupLowCodeMno.zip"; then
        echo -e "${vermelho}$(setupmno_bs_t zip_unsafe_err)${reset}" >&2
        exit 1
    fi
    unzip -q -o "./SetupLowCodeMno.zip" -d /root/
else
    if [ -f "$TARGET_DIR/install.sh" ]; then
        echo -e "${amarelo}$(setupmno_bs_t gh_updating "$TARGET_DIR")${reset}"
    else
        echo -e "${amarelo}$(setupmno_bs_t gh_downloading)${reset}"
    fi
    TMP_DIR=$(mktemp -d /tmp/setupmno_download.XXXXXX)
    chmod 700 "$TMP_DIR"
    TMP_TAR="$TMP_DIR/source.tar.gz"
    TMP_EXTRACT="$TMP_DIR/extract"
    mkdir -p "$TMP_EXTRACT"
    CACHE_BUSTER=$(date +%s 2>/dev/null || echo 1)
    SOURCE_REF="${SETUPMNO_SOURCE_REF:-master}"
    DOWNLOAD_URL="https://github.com/francisbreit/setup-mno/archive/refs/heads/${SOURCE_REF}.tar.gz?t=${CACHE_BUSTER}"
    if ! curl --fail --location --silent --show-error --proto '=https' --tlsv1.2 \
        --connect-timeout 15 --max-time 180 "$DOWNLOAD_URL" -o "$TMP_TAR"; then
        rm -rf "$TMP_DIR"
        echo -e "${vermelho}$(setupmno_bs_t gh_err)${reset}" >&2
        exit 1
    fi

    if ! setupmno_verify_tar_entries "$TMP_TAR"; then
        rm -rf "$TMP_DIR"
        echo -e "${vermelho}$(setupmno_bs_t tar_unsafe_err)${reset}" >&2
        exit 1
    fi

    ARCHIVE_SHA256=$(sha256sum "$TMP_TAR" 2>/dev/null | awk '{print $1}')
    if [ -n "$ARCHIVE_SHA256" ]; then
        echo -e "${verde}$(setupmno_bs_t sha_verify_ok "$ARCHIVE_SHA256")${reset}"
    fi

    if ! tar -xzf "$TMP_TAR" -C "$TMP_EXTRACT" 2>/dev/null; then
        rm -rf "$TMP_DIR"
        echo -e "${vermelho}$(setupmno_bs_t gh_err)${reset}" >&2
        exit 1
    fi

    STAGED_SOURCE="$TMP_EXTRACT/setup-mno-${SOURCE_REF}/1_codigo_fonte/${ARCH_DIR}/SetupLowCodeMno"
    if [ ! -d "$STAGED_SOURCE" ]; then
        STAGED_SOURCE=$(find "$TMP_EXTRACT" -maxdepth 4 -type d -path "*/1_codigo_fonte/${ARCH_DIR}/SetupLowCodeMno" | head -n 1 || true)
    fi
    if [ -z "$STAGED_SOURCE" ] || [ ! -d "$STAGED_SOURCE" ]; then
        rm -rf "$TMP_DIR"
        echo -e "${vermelho}$(setupmno_bs_t gh_err)${reset}" >&2
        exit 1
    fi

    echo -e "${verde}$(setupmno_bs_t gh_ok)${reset}"
    rm -rf "$TARGET_DIR/.control-package" 2>/dev/null || true
    cp -af "$STAGED_SOURCE/." "$TARGET_DIR/"
    rm -rf "$TMP_DIR"
fi

# Garantir permissões de execução
echo -e "${amarelo}$(setupmno_bs_t perms_cfg)${reset}"
chmod +x "$TARGET_DIR"/*.sh 2>/dev/null || true
ln -sf "$TARGET_DIR/install.sh" "$TARGET_DIR/install"

# Migrar e blindar credenciais legadas automaticamente ao instalar/atualizar
if [ -f "$TARGET_DIR/setupmno_vault.sh" ] && [ ! -L "$TARGET_DIR/setupmno_vault.sh" ]; then
    echo -e "${amarelo}$(setupmno_bs_t vault_migrating)${reset}"
    VAULT_MIG_COUNT=$(bash -c '. "$1"; setupmno_vault_migrate_legacy' _ "$TARGET_DIR/setupmno_vault.sh" 2>/dev/null || printf '0')
    echo -e "${verde}$(setupmno_bs_t vault_migrated_ok "${VAULT_MIG_COUNT:-0}")${reset}"
    LEGACY_STACK_REPORT=$(bash "$TARGET_DIR/setupmno_vault.sh" --check-stacks 2>/dev/null || true)
    case "$LEGACY_STACK_REPORT" in
        LEGACY_STACKS_DETECTED=*)
            LEGACY_STACK_LIST="${LEGACY_STACK_REPORT#LEGACY_STACKS_DETECTED=}"
            echo -e "${amarelo}$(setupmno_bs_t legacy_stacks_warn "$LEGACY_STACK_LIST")${reset}"
            ;;
    esac
fi

# Inicializar ou reparar o estado do plano para o Setup MNO Open-Source
TRIAL_DIR="$TARGET_DIR/.meu_app_trial"
TRIAL_FILE="$TRIAL_DIR/trial_info"
if [ ! -f "$TRIAL_FILE" ]; then
    mkdir -p "$TRIAL_DIR" 2>/dev/null || true
    chmod 700 "$TRIAL_DIR" 2>/dev/null || true
    CURRENT_DATE=$(date +%d/%m/%Y)
    TMP_TRIAL=$(mktemp "$TRIAL_DIR/trial_info.tmp.XXXXXX" 2>/dev/null || printf '%s/trial_info.tmp' "$TRIAL_DIR")
    chmod 600 "$TMP_TRIAL" 2>/dev/null || true
    cat > "$TMP_TRIAL" <<EOF
DATA_INSTALACAO=$CURRENT_DATE
DAYS_TRIAL=999
PLANO="pro"
EOF
    mv -f "$TMP_TRIAL" "$TRIAL_FILE"
    chmod 600 "$TRIAL_FILE" 2>/dev/null || true
fi

# Inicializar ou reparar o runtime do Control Center (.control)
setupmno_ensure_control_runtime() {
    local target_dir="${1:-$TARGET_DIR}"
    local control_dir="$target_dir/.control"
    local control_pkg="$target_dir/.control-package"
    local env_file="$control_dir/environment.json"
    local inst_type_file="/root/.cloudflared_config/installation_type"
    local trad_creds="/root/.tradicional_config/tradicional_credentials"
    local cf_creds="/root/.cloudflared_config/cloudflare_credentials"
    local plan_file="$target_dir/.meu_app_trial/trial_info"
    local inst_type="TRADICIONAL"
    local plan="pro"
    local tmp_file

    [ -d "$target_dir" ] || return 0

    if [ -f "$inst_type_file" ] && [ ! -L "$inst_type_file" ]; then
        inst_type=$(head -n 1 "$inst_type_file" | tr -d '\r\n')
    elif [ -s "$cf_creds" ]; then
        inst_type="CLOUDFLARE_TUNNEL"
    elif [ -s "$trad_creds" ]; then
        inst_type="TRADICIONAL"
    elif [ -f "$env_file" ] && [ ! -L "$env_file" ]; then
        inst_type=$(jq -r '.installationType // empty' "$env_file" 2>/dev/null || true)
    fi
    case "$inst_type" in
        CLOUDFLARE_TUNNEL|TRADICIONAL) ;;
        *) inst_type="TRADICIONAL" ;;
    esac

    if [ ! -f "$inst_type_file" ]; then
        mkdir -p "/root/.cloudflared_config" 2>/dev/null || true
        printf '%s\n' "$inst_type" > "$inst_type_file" 2>/dev/null || true
    fi

    if [ -f "$plan_file" ] && [ ! -L "$plan_file" ]; then
        local raw_plan
        raw_plan=$(grep -E '^PLANO=' "$plan_file" 2>/dev/null | head -n1 | cut -d'=' -f2 | tr -d '"'"'")
        [ -n "$raw_plan" ] && plan="$raw_plan"
    fi
    case "$plan" in
        free|free1|free2|pro|pro-master) ;;
        *) plan="pro" ;;
    esac

    mkdir -p "$control_dir" 2>/dev/null || true
    chmod 0755 "$control_dir" 2>/dev/null || true

    if [ -d "$control_pkg" ]; then
        local pkg_changed=0
        if [ -f "$control_pkg/release.json" ]; then
            if [ ! -f "$control_dir/release.json" ] || ! cmp -s "$control_pkg/release.json" "$control_dir/release.json" 2>/dev/null; then
                pkg_changed=1
            fi
        fi
        for item in catalog.json release.json protection-boundary.json control-source.tar.gz; do
            if [ -f "$control_pkg/$item" ] && { [ "$pkg_changed" -eq 1 ] || [ ! -f "$control_dir/$item" ]; }; then
                cp -p "$control_pkg/$item" "$control_dir/$item" 2>/dev/null || cp "$control_pkg/$item" "$control_dir/$item" 2>/dev/null || true
                chmod 0644 "$control_dir/$item" 2>/dev/null || true
            fi
        done
        for subdir in knowledge-package homologation-package sre-engine supply-chain; do
            if [ -d "$control_pkg/$subdir" ] && { [ "$pkg_changed" -eq 1 ] || [ ! -d "$control_dir/$subdir" ]; }; then
                rm -rf "$control_dir/$subdir" 2>/dev/null || true
                cp -rp "$control_pkg/$subdir" "$control_dir/$subdir" 2>/dev/null || cp -r "$control_pkg/$subdir" "$control_dir/$subdir" 2>/dev/null || true
                chmod -R 0755 "$control_dir/$subdir" 2>/dev/null || true
            fi
        done
    fi

    local active_lang="${SETUPMNO_LANG:-pt-BR}"
    local needs_env=0
    if [ ! -f "$env_file" ]; then
        needs_env=1
    elif ! jq -e '.schemaVersion == 1 and .plan and .installationType' "$env_file" >/dev/null 2>&1; then
        needs_env=1
    elif [ "$(jq -r '.installationType // empty' "$env_file" 2>/dev/null)" != "$inst_type" ]; then
        needs_env=1
    elif [ "$(jq -r '.language // empty' "$env_file" 2>/dev/null)" != "$active_lang" ]; then
        needs_env=1
    fi

    if [ "$needs_env" -eq 1 ]; then
        tmp_file=$(mktemp "$control_dir/environment.json.tmp.XXXXXX" 2>/dev/null || printf '%s/environment.json.tmp' "$control_dir")
        if [ -f "$env_file" ] && jq -e '.schemaVersion == 1' "$env_file" >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
            jq \
                --arg plan "$plan" \
                --arg installationType "$inst_type" \
                --arg language "$active_lang" \
                '.plan = $plan | .installationType = $installationType | .language = $language | .fleetMode = (.fleetMode // "disabled")' \
                "$env_file" > "$tmp_file" 2>/dev/null || true
        elif command -v jq >/dev/null 2>&1; then
            jq -n \
                --arg plan "$plan" \
                --arg installationType "$inst_type" \
                --arg language "$active_lang" \
                '{schemaVersion:1,plan:$plan,installationType:$installationType,fleetMode:"disabled",language:$language}' \
                > "$tmp_file" 2>/dev/null || {
                    cat > "$tmp_file" <<EOF
{"schemaVersion":1,"plan":"$plan","installationType":"$inst_type","fleetMode":"disabled","language":"$active_lang"}
EOF
                }
        else
            cat > "$tmp_file" <<EOF
{"schemaVersion":1,"plan":"$plan","installationType":"$inst_type","fleetMode":"disabled","language":"$active_lang"}
EOF
        fi
        mv -f "$tmp_file" "$env_file" 2>/dev/null || true
        chmod 0644 "$env_file" 2>/dev/null || true
    fi

    find "$control_dir" -type d -exec chmod 0755 {} + 2>/dev/null || true
    find "$control_dir" -type f ! -name "mfa-state.json" ! -name "*.key" -exec chmod 0644 {} + 2>/dev/null || true
    [ -f "$control_dir/mfa-state.json" ] && chmod 0600 "$control_dir/mfa-state.json" 2>/dev/null || true

    [ -f "$target_dir/install.sh" ] && [ ! -e "$target_dir/install" ] && ln -sf "$target_dir/install.sh" "$target_dir/install" 2>/dev/null || true
    [ -f "$target_dir/setupmno_control.sh" ] && [ ! -e "$target_dir/setupmno_control" ] && ln -sf "$target_dir/setupmno_control.sh" "$target_dir/setupmno_control" 2>/dev/null || true
}
setupmno_ensure_control_runtime "$TARGET_DIR"

echo -e "${verde}$(setupmno_bs_t ready_ok)${reset}"
sleep 1

# Limpeza de qualquer sessão tmux residual antes do handoff
if command -v tmux >/dev/null 2>&1; then
    tmux kill-session -t setup-mno 2>/dev/null || true
fi

# Handoff direto para o instalador oficial
cd "$TARGET_DIR"
[ "${_SETUPMNO_BS_LANG_PINNED:-0}" = "1" ] || unset SETUPMNO_LANG 2>/dev/null || true
exec bash "$TARGET_DIR/install.sh"
