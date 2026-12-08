#!/usr/bin/bash
#########################################################
# # cloudflare tunnel - records automáticos
#    LOADING
#
export NEWT_COLORS='
root=,white
border=black,gray
title=white,black
roottext=red,gray
window=red,gray
textbox=white,gray
button=white,green
compactbutton=white,black
listbox=black,white
actlistbox=white,black
actsellistbox=white,blue
checkbox=red,black
actcheckbox=white,blue
'    
[ -f /root/SetupLowCodeMno/i18n.sh ] && [ ! -L /root/SetupLowCodeMno/i18n.sh ] && { . /root/SetupLowCodeMno/i18n.sh; setupmno_i18n_load; } || true
_t() { local k="$1" d="$2"; shift 2 || true; if declare -F setupmno_t >/dev/null 2>&1; then local v; v=$(setupmno_t "$k" "$@"); [ "$v" != "$k" ] && { printf '%s' "$v"; return; }; fi; [ "$#" -gt 0 ] && printf -- "$d" "$@" || printf '%s' "$d"; }

clear

amarelo="\e[33m"
verde="\e[32m"
branco="\e[97m"
bege="\e[93m"
vermelho="\e[91m"
reset="\e[0m"

#
# FIM DE LOADING
#

#
# NOME DO PROGRAMA
#

{
  tput reset 2>/dev/null         # Reinicia o terminal de forma segura
  exec 0</dev/tty 1>/dev/tty 2>&1 # Força redirecionamentos explícitos
  sleep 0.01                     # Pausa microscópica para sincronia
  clear                          # Limpeza final antes do whiptail
} || true

# VERIFICAR TIPO DE INSTALAÇÃO
INSTALL_TYPE_FILE="/root/.cloudflared_config/installation_type"
if [ -f "$INSTALL_TYPE_FILE" ]; then
    INSTALL_TYPE=$(cat "$INSTALL_TYPE_FILE")
else
    INSTALL_TYPE="TRADICIONAL"
fi

# CARREGAR CREDENCIAIS CONFORME TIPO DE INSTALAÇÃO
if [ "$INSTALL_TYPE" = "CLOUDFLARE_TUNNEL" ]; then
    if [ -f "${SETUPMNO_CLOUDFLARE_CREDENTIALS_FILE:-/root/.cloudflared_config/cloudflare_credentials}" ]; then
        source "${SETUPMNO_CLOUDFLARE_CREDENTIALS_FILE:-/root/.cloudflared_config/cloudflare_credentials}"
    fi
else
    if [ -f "${SETUPMNO_TRADITIONAL_CREDENTIALS_FILE:-/root/.tradicional_config/tradicional_credentials}" ]; then
        source "${SETUPMNO_TRADITIONAL_CREDENTIALS_FILE:-/root/.tradicional_config/tradicional_credentials}"
    fi
fi

function msg() {
		msg=$1
		whiptail --title "INSTALAÇÃO DA EVO NEXUS: Sistema Multiagentes de IA" --msgbox "$msg" --fb 10 70;
	}

  while true; do
CHOICE=$(
whiptail --title "INSTALAÇÃO DA EVO NEXUS: Sistema Multiagentes de IA" --menu "Aperte ENTER para iniciar a instalação da EVO NEXUS ou selecione SAIR (Utilize setas e Enter)\n\nTIPO DE INSTALAÇÃO DETECTADA: $INSTALL_TYPE\n\nINSTRUÇÕES:\nAntes de prosseguir, verifique os registros DNS conforme seu tipo de instalação:" 20 70 2 \
	"1)" "$(_t "app.c.continue" "CONTINUAR")"   \
	"2)" "$(_t "app.c.exit" "SAIR")"  3>&2 2>&1 1>&3	
)

case $CHOICE in
	"1)")   
		clear
        break
	;;
	
	"2)") 
       # sleep 1
        cd /
        cd
        exit 0
        ;; 
esac
done

sufixo_app=$(date | md5sum | head -c7)

   
# Criando variaveis


#  Chatwootn variaveis - fim

#  Evolution variaveis - inicio

while true ; do
		dominio=$(whiptail --title "1/2 - URL da EVO NEXUS" --inputbox "Digite seu subdominio para acessar a EVO NEXUS (ex: evogo.dominio.com): " --fb 12 60 3>&1 1>&2 2>&3) ; saida=$?
		if [[ $saida -eq '0' ]] ; then
			if [[ -z $dominio ]] ; then msg "Digite o link da EVO NEXUS para poder continuar" ; continue ; else break; fi
		else
			echo $dominio ; echo "saindo..."  &  exit 0 ;
		fi
	done

  

# Perguntar ao usuário se deseja criar a stack no Portainer

 while true ; do
		criar_portainer=$(whiptail --title "2/2 - Criar Stack no Portainer? - 0 ou 1" --inputbox "$(_t "app.c.port_p1" "Digite 0 para poder editar stack no portainer ou 1 para não poder editar")" --fb 12 60 3>&1 1>&2 2>&3) ; saida=$?
		if [[ $saida -eq '0' ]] ; then
		#	if [[ -z $senhamautic ]] ; then msg "Digite a senha do Mautic, para poder continuar" ; continue ; else break; fi
		if [[ "$criar_portainer" != "0" && "$criar_portainer" != "1" ]] ; then msg "$(_t "app.c.port_err1" "Digite apenas o número 0 ou o número 1, para poder continuar. Digite 0 para poder editar stack no portainer ou 1 para não poder editar")" ; continue ; else break; fi
    else
			echo $criar_portainer ; echo "saindo..."  &  exit 0 ;
		fi
	done

clear






# FIM DAS PERGUNTAS PARA VARIAVEIS
#
#########################################################
#
# VERIFICAÇÃO DE DADOS
#

nome_principal_evonexus="evonexus-"  #nome do app
nome_app_evonexus=$nome_principal_evonexus$sufixo_app


#  Evolution variaveis - fim




# Ajuste do terminal para garantir compatibilidade
{
  tput reset 2>/dev/null         # Reinicia o terminal de forma segura
  exec 0</dev/tty 1>/dev/tty 2>&1 # Força redirecionamentos explícitos
  sleep 0.01                     # Pausa microscópica para sincronia
  clear                          # Limpeza final antes do whiptail
} || true

    # Exibe as informações formatadas com mais espaço na tela
    whiptail --title "$(_t "app.c.t_data" "Dados Fornecidos")" \
    --msgbox "TIPO DE INSTALAÇÃO: $INSTALL_TYPE\n\nDados Preenchidos:\n\n1) Dominio EVO NEXUS: $dominio\n2) Criar Stack no Portainer: $([ "$criar_portainer" == "0" ] && _t "app.c.editable" "0 (Editável)" || _t "app.c.non_editable" "1 (Não editável)")\n\nConfira e Tecle Enter para continuar. Na próxima etapa você poderá confirmar os dados ou corrigir, se necessário." \
    --fb 22 80

# Solicita confirmação dentro de um loop
while true; do
# Ajuste do terminal para garantir compatibilidade
{
  tput reset 2>/dev/null         # Reinicia o terminal de forma segura
  exec 0</dev/tty 1>/dev/tty 2>&1 # Força redirecionamentos explícitos
  sleep 0.01                     # Pausa microscópica para sincronia
  clear                          # Limpeza final antes do whiptail
} || true
    confirma1=$(whiptail --title "$(_t "app.c.t_confirm" "Confirmação")" \
    --inputbox "$(_t "app.c.conf_p1" "Informações estavam corretas? Digite 'y' para confirmar e instalar ou 'n' para voltar e corrigir:")" \
    --fb 10 60 3>&1 1>&2 2>&3)
    if [[ "$confirma1" =~ ^[yY]$ ]]; then
        break
    elif [[ "$confirma1" =~ ^[nN]$ ]]; then
        msg "$(_t "app.c.cancel_n1" "Você digitou N e não confirmou os dados preenchidos. Tecle Enter para sair da instalação")"
        exit 0
    else
        msg "$(_t "app.c.yn_err1" "Entrada inválida! Por favor, use apenas 'y' para sim ou 'n' para não. Digite Enter para continuar")"
    fi
done

#
# FIM DE VERIFICAÇÃO DE DADOS
#
#########################################################
#
# MENSAGEM DE INSTALANDO
#
export NEWT_COLORS='
root=,white
window=,black
border=white,black
textbox=white,black
button=black,white
'  

clear
{

# Função para verificar o domínio
echo -e "XXX\n5\nVERIFICANDO CONFIGURAÇÃO... \nXXX"

if [ "$INSTALL_TYPE" = "TRADICIONAL" ] && [ "$criar_dns" = "0" ]; then
    # CONFIGURAÇÃO TRADICIONAL COM DNS AUTOMÁTICO
    echo -e "XXX\n10\nCONFIGURANDO DNS AUTOMÁTICO (TRADICIONAL)... \nXXX"
    
    DOMINIO_PRINCIPAL="${SETUPMNO_SELECTED_ROOT_DOMAIN:-${SETUPMNO_DOMAIN_ROOT:-${CLOUDFLARE_ZONE_NAME:-}}}"
    SUBDOMINIO=${dominio%%.$DOMINIO_PRINCIPAL}

    # Verificar e remover registros existentes
    echo -e "XXX\n15\nVERIFICANDO REGISTROS EXISTENTES... \nXXX"
    EXISTING_RECORDS=$(curl -s -X GET \
        "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records?name=${dominio}" \
        -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
        -H "Content-Type: application/json")

    COUNT=$(echo "$EXISTING_RECORDS" | jq '.result | length')
    if [[ "$COUNT" -gt 0 ]]; then
        echo -e "XXX\n20\nREMOVENDO REGISTROS ANTIGOS... \nXXX"
        echo "$EXISTING_RECORDS" | jq -r '.result[].id' | while read -r REC_ID; do
            [[ -z "$REC_ID" ]] && continue
            curl -s -X DELETE \
                "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records/${REC_ID}" \
                -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
                -H "Content-Type: application/json" >/dev/null 2>&1
        done
    fi

    # Criar registro CNAME
    echo -e "XXX\n25\nCRIANDO REGISTRO CNAME... \nXXX"
    CNAME_RESPONSE=$(curl -s -X POST \
        "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records" \
        -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
        -H "Content-Type: application/json" \
        --data '{"type":"CNAME","name":"'${dominio}'","content":"'${nome_servidor}'.'${DOMINIO_PRINCIPAL}'","ttl":1,"proxied":false}')

    if echo "$CNAME_RESPONSE" | grep -q '"success":true'; then
        echo -e "XXX\n30\nREGISTRO CNAME CRIADO COM SUCESSO! \nXXX"
    else
        echo -e "XXX\n30\nAVISO: ERRO AO CRIAR REGISTRO CNAME \nXXX"
    fi

elif [ "$INSTALL_TYPE" = "CLOUDFLARE_TUNNEL" ]; then
    # CONFIGURAÇÃO CLOUDFLARE TUNNEL - DNS E ROTAS
    echo -e "XXX\n10\nCONFIGURANDO CLOUDFLARE TUNNEL (DNS + ROTAS)... \nXXX"
    
    DOMINIO_PRINCIPAL="${SETUPMNO_SELECTED_ROOT_DOMAIN:-${SETUPMNO_DOMAIN_ROOT:-${CLOUDFLARE_ZONE_NAME:-}}}"
    SUBDOMINIO=${dominio%%.$DOMINIO_PRINCIPAL}

    # 1. PRIMEIRO CONFIGURAR O DNS
    echo -e "XXX\n15\nCONFIGURANDO REGISTRO DNS... \nXXX"
    
    # Verificar e remover registros existentes
    EXISTING_RECORDS=$(curl -s -X GET \
        "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records?name=${dominio}" \
        -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
        -H "Content-Type: application/json")

    COUNT=$(echo "$EXISTING_RECORDS" | jq '.result | length')
    if [[ "$COUNT" -gt 0 ]]; then
        echo -e "XXX\n20\nREMOVENDO REGISTROS DNS ANTIGOS... \nXXX"
        echo "$EXISTING_RECORDS" | jq -r '.result[].id' | while read -r REC_ID; do
            [[ -z "$REC_ID" ]] && continue
            curl -s -X DELETE \
                "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records/${REC_ID}" \
                -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
                -H "Content-Type: application/json" >/dev/null 2>&1
        done
    fi

    # Criar registro CNAME para o tunnel
    echo -e "XXX\n25\nCRIANDO REGISTRO CNAME PARA TUNNEL... \nXXX"
    DNS_RESPONSE=$(curl -s -X POST \
        "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records" \
        -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
        -H "Content-Type: application/json" \
        --data "{\"type\":\"CNAME\",\"name\":\"${dominio}\",\"content\":\"${TUNNEL_ID}.cfargotunnel.com\",\"ttl\":1,\"proxied\":true}")

    if echo "$DNS_RESPONSE" | grep -q '"success":true'; then
        echo -e "XXX\n30\nREGISTRO DNS CRIADO COM SUCESSO! \nXXX"
    else
        echo -e "XXX\n30\nAVISO: ERRO AO CRIAR REGISTRO DNS \nXXX"
    fi

    # 2. AGORA ATUALIZAR AS ROTAS DO TUNNEL
    echo -e "XXX\n35\nATUALIZANDO CONFIGURAÇÃO DO TUNNEL... \nXXX"

    # Configuração do novo serviço para o Baserow
    NEW_SERVICE="http://${nome_app_evonexus}-dashboard:8080"
    
    # Arquivos temporários
    TIMESTAMP=$(date -u +%Y%m%dT%H%M%SZ)
    TMPDIR=$(mktemp -d)
    BACKUP_RAW="$TMPDIR/backup_raw.$TIMESTAMP.json"
    TO_PUT="$TMPDIR/to_put.$TIMESTAMP.json"

    # 1) Obter configuração atual do tunnel
    echo -e "XXX\n40\nOBTENDO CONFIGURAÇÃO ATUAL DO TUNNEL... \nXXX"
    curl -sS -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
      "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/cfd_tunnel/$TUNNEL_ID/configurations" \
      | jq '.' > "$BACKUP_RAW"

    # Verificar se obteve sucesso
    if ! jq -e '.success == true' "$BACKUP_RAW" >/dev/null 2>&1; then
        echo -e "XXX\n45\nERRO: FALHA AO OBTER CONFIGURAÇÃO DO TUNNEL \nXXX"
        sleep 3
    else
        echo -e "XXX\n45\nCONFIGURAÇÃO OBTIDA COM SUCESSO \nXXX"
    fi

    # 2) Construir novo payload
    echo -e "XXX\n50\nCONFIGURANDO NOVAS ROTAS... \nXXX"
    
    jq --arg host "$dominio" --arg service "$NEW_SERVICE" '
      (.result.config // {}) as $cfg
      | ($cfg.ingress // []) as $ing
      # Remover entradas catch-all existentes no meio
      | ($ing | map(select(.service != "http_status:404"))) as $clean
      # Coletar hostnames existentes para evitar duplicatas
      
      # Se o novo host já existe, não adicionar duplicata; senão adicionar nova rota
      | ($clean | map(select(.hostname != $host))) as $filtered
      | ($filtered + [ { hostname: $host, service: $service, originRequest: { noTlsVerify: true, httpHostHeader: $host } } ]) as $merged
      # Adicionar exatamente um catch-all
      | ($merged + [{ service: "http_status:404" }]) as $final_ing
      # Construir novo objeto de configuração, preservando outras chaves
      | ($cfg + { ingress: $final_ing }) as $newcfg
      | { config: $newcfg }
    ' "$BACKUP_RAW" > "$TO_PUT"

    # 3) Aplicar nova configuração
    echo -e "XXX\n55\nAPLICANDO NOVA CONFIGURAÇÃO DO TUNNEL... \nXXX"
    APPLY_RESPONSE=$(curl -sS -X PUT "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/cfd_tunnel/$TUNNEL_ID/configurations" \
      -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
      -H "Content-Type: application/json" \
      --data-binary @"$TO_PUT")

    if echo "$APPLY_RESPONSE" | grep -q '"success":true'; then
        echo -e "XXX\n60\nTUNNEL CONFIGURADO COM SUCESSO! \nXXX"
    else
        echo -e "XXX\n60\nAVISO: ERRO AO CONFIGURAR TUNNEL \nXXX"
    fi

    # Limpeza
    rm -rf "$TMPDIR"

echo -e "XXX\n65\nCONFIGURANDO ROTA TERMINAL NO CLOUDFLARE TUNNEL... \nXXX"
    NEW_SERVICE_TERMINAL="http://${nome_app_evonexus}-dashboard:32352"
    TIMESTAMP_TERMINAL=$(date -u +%Y%m%dT%H%M%SZ)
    TMPDIR_TERMINAL=$(mktemp -d)
    BACKUP_RAW_TERMINAL="$TMPDIR_TERMINAL/backup_raw_terminal.$TIMESTAMP_TERMINAL.json"
    TO_PUT_TERMINAL="$TMPDIR_TERMINAL/to_put_terminal.$TIMESTAMP_TERMINAL.json"
    echo -e "XXX\n67\nOBTENDO CONFIGURAÇÃO ATUAL DO TUNNEL PARA TERMINAL... \nXXX"
    curl -sS -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
      "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/cfd_tunnel/$TUNNEL_ID/configurations" \
      | jq '.' > "$BACKUP_RAW_TERMINAL"
    echo -e "XXX\n70\nCONFIGURANDO ROTA TERMINAL... \nXXX"
    jq --arg host "$dominio" --arg service_terminal "$NEW_SERVICE_TERMINAL" '
      (.result.config // {}) as $cfg
      | ($cfg.ingress // []) as $ing
      # Remover entradas catch-all existentes
      | ($ing | map(select(.service != "http_status:404"))) as $clean
      # Coletar hostnames e paths existentes para evitar duplicatas
      | ($clean | map("\(.hostname // "")|\(.path // "")")) as $existing_routes
      # Se a rota TERMINAL já existe, não adicionar duplicata
      | (if ($existing_routes | index("\($host)|/terminal/*")) then $clean else 
          ($clean + [ 
            {
              hostname: $host,
              path: "/terminal/*",
              service: $service_terminal,
              originRequest: { 
                noTlsVerify: true, 
                httpHostHeader: $host
              }
            }
          ]) 
        end) as $with_terminal
      # Adicionar catch-all no final
      | ($with_terminal + [{ service: "http_status:404" }]) as $final_ing
      # Construir novo objeto de configuração
      | ($cfg + { ingress: $final_ing }) as $newcfg
      | { config: $newcfg }
    ' "$BACKUP_RAW_TERMINAL" > "$TO_PUT_TERMINAL"
    echo -e "XXX\n73\nAPLICANDO CONFIGURAÇÃO TERMINAL NO TUNNEL... \nXXX"
    APPLY_RESPONSE_TERMINAL=$(curl -sS -X PUT "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/cfd_tunnel/$TUNNEL_ID/configurations" \
      -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
      -H "Content-Type: application/json" \
      --data-binary @"$TO_PUT_TERMINAL")

    if echo "$APPLY_RESPONSE_TERMINAL" | grep -q '"success":true'; then
        echo -e "XXX\n75\nROTA TERMINAL CONFIGURADA COM SUCESSO! \nXXX"
    else
        echo -e "XXX\n75\nAVISO: ERRO AO CONFIGURAR ROTA TERMINAL \nXXX"
    fi
    rm -rf "$TMPDIR_TERMINAL"

 else
    # INSTALAÇÃO TRADICIONAL SEM DNS AUTOMÁTICO
    echo -e "XXX\n10\nVERIFICANDO CONFIGURAÇÃO (TRADICIONAL SEM AUTOMAÇÃO)... \nXXX"
    # Verificação básica de DNS
    if nslookup "$dominio" >/dev/null 2>&1; then
        echo -e "XXX\n15\nDNS CONFIGURADO \nXXX"
    else
        echo -e "XXX\n15\nAVISO: VERIFIQUE A CONFIGURAÇÃO DNS \nXXX"
    fi
fi


if [ "$INSTALL_TYPE" = "TRADICIONAL" ] && [ "$criar_dns" = "1" ]; then


# Função para verificar o domínio quando fora do cloudflare
# dominio=$1
ip_servidor=$(curl -s --max-time 10 ipinfo.io/ip)

echo -e "XXX\n3\nVERIFICANDO SUBDOMÍNIO: $dominio \nXXX"
sleep 3

tentativas=5
tentativa_atual=1
sucesso=0

while [ $tentativa_atual -le $tentativas ]; do
    echo -e "XXX\n$(( (tentativa_atual * 12) / tentativas + 3 ))\nTentativa $tentativa_atual de $tentativas...\nXXX"
    
    dns_ip=$(timeout 10 nslookup -type=A "$dominio" | grep -E "Address: [0-9]+\." | awk '{print $2}' | head -n1)
    
    if [[ -n "$dns_ip" && "$dns_ip" == "$ip_servidor" ]]; then
        sucesso=1
       # break
    fi
    
  #  sleep $((tentativa_atual * 2))
  sleep 1
    ((tentativa_atual++))
done

if [ $sucesso -eq 0 ]; then

    echo -e "XXX\n10\nERRO: SUBDOMÍNIO NÃO APONTA PARA O IP ($ip_servidor) \nXXX"
    sleep 3
    echo -e "XXX\n18\nERRO: DNS NÃO CONFIGURADO CORRETAMENTE \nXXX"
    sleep 3
    exit 1
fi
    echo -e "XXX\n18\nDOMÍNIO VERIFICADO COM SUCESSO \nXXX"
sleep 4
fi



echo -e "XXX\n21\nCRIANDO STACK 1/4 \nXXX"
sleep 1
echo -e "XXX\n25\nCRIANDO STACK 1/4 - CONCLUIDO \nXXX"



sleep 3 
echo -e "XXX\n45\nFAZENDO O BUILD DO STACK 2/4 \nXXX"
sleep 3
echo -e "XXX\n50\nFAZENDO O BUILD DO STACK 2/4 \nXXX"




#######################################################
#
#  INSTALANDO A EVOLUTION API - INICIO
#

sleep 3
echo -e "XXX\n50\nFAZENDO O BUILD DO STACK 3/4 \nXXX"
sleep 3
echo -e "XXX\n75\nFAZENDO O BUILD DO STACK 3/4 - CONCLUIDO \nXXX"

cd

cd

cat > $nome_app_evonexus.yaml << EOL

## ============================================================================
## EvoNexus — Portainer / Docker Swarm deployment stack
##
## Before deploying, replace the placeholders below with your own values:
##   * $dominio         → your public hostname (two places)
##   * traefik-public               → the external Docker network shared
##                                    with your Traefik stack (some setups
##                                    call it \`web\`, \`proxy\`, etc.)
##
## Images are pulled from the official Docker Hub namespace
## \`evoapicloud/evo-nexus-*\`. If you want to use your own fork, update the
## three \`image:\` lines below and point them at your registry.
##
## Images are published automatically by .github/workflows/docker-publish.yml
## on every version tag and on pushes to \`main\`.
##
## Everything else (provider API keys, integration tokens, channel
## credentials) is configured through the dashboard UI after the first
## deploy. The stack intentionally ships with zero secrets.
## ============================================================================
version: "3.7"

services:

  $nome_app_evonexus-dashboard:
    image: evoapicloud/evo-nexus-dashboard:latest

    volumes:
      - $nome_app_evonexus-config:/workspace/config
      - $nome_app_evonexus-workspace:/workspace/workspace
      - $nome_app_evonexus-dashboard_data:/workspace/dashboard/data
      - $nome_app_evonexus-memory:/workspace/memory
      - $nome_app_evonexus-adw_logs:/workspace/ADWs/logs
      - $nome_app_evonexus-agent_memory:/workspace/.claude/agent-memory
      - $nome_app_evonexus-claude_auth:/root/.claude
      - $nome_app_evonexus-codex_auth:/root/.codex
      #- $nome_app_evonexus-adw_custom:/workspace/ADMs/routines/custom

    networks: 
      - externa
      - interna

    environment:
      ## Infrastructure-only env vars. Everything else (Anthropic, OpenAI,
      ## Codex, Telegram, Stripe, Omie, Bling, Asaas, etc.) is configured
      ## through the dashboard UI after the first boot. The entrypoint
      ## generates nome_app_evonexus-SECRET_KEY automatically on first boot.
      - TZ=America/Sao_Paulo
      - EVONEXUS_PORT=8080
      - TERMINAL_SERVER_PORT=32352
      - FORWARDED_ALLOW_IPS=*

    deploy:
      placement:
        constraints:
          - node.role == manager
      resources:
        limits:
          cpus: "1"
          memory: 1024M

EOL
# Adicionar as labels apenas se for instalação tradicional
if [ "$INSTALL_TYPE" = "TRADICIONAL" ]; then
cat >> $nome_app_evonexus.yaml << EOL
      labels:
        - traefik.enable=1
        - traefik.docker.network=traefik-public

        ## Primary router — Flask / SPA on port 8080
        - traefik.http.routers.$nome_app_evonexus-dashboard.rule=Host(\`$dominio\`)
        - traefik.http.routers.$nome_app_evonexus-dashboard.entrypoints=websecure
        - traefik.http.routers.$nome_app_evonexus-dashboard.priority=1
        - traefik.http.routers.$nome_app_evonexus-dashboard.tls.certresolver=letsencryptresolver
        - traefik.http.routers.$nome_app_evonexus-dashboard.service=$nome_app_evonexus-dashboard
        - traefik.http.services.$nome_app_evonexus-dashboard.loadbalancer.server.port=8080
        - traefik.http.services.$nome_app_evonexus-dashboard.loadbalancer.passHostHeader=true

        ## Terminal-server router — Node PTY (HTTP + WebSocket) on port 32352.
        ## Higher priority (10) so /terminal/* wins over the primary router.
        ## The stripprefix middleware removes /terminal before forwarding
        ## because the terminal-server exposes /api/... at its root.
        - traefik.http.routers.$nome_app_evonexus-terminal.rule=Host(\`$dominio\`) && PathPrefix(\`/terminal\`)
        - traefik.http.routers.$nome_app_evonexus-terminal.entrypoints=websecure
        - traefik.http.routers.$nome_app_evonexus-terminal.priority=10
        - traefik.http.routers.$nome_app_evonexus-terminal.tls.certresolver=letsencryptresolver
        - traefik.http.routers.$nome_app_evonexus-terminal.service=$nome_app_evonexus-terminal
        - traefik.http.routers.$nome_app_evonexus-terminal.middlewares=$nome_app_evonexus-terminal_strip
        - traefik.http.middlewares.$nome_app_evonexus-terminal_strip.stripprefix.prefixes=/terminal
        - traefik.http.services.$nome_app_evonexus-terminal.loadbalancer.server.port=32352
        - traefik.http.services.$nome_app_evonexus-terminal.loadbalancer.passHostHeader=true

EOL
fi
cat >> $nome_app_evonexus.yaml << EOL

  $nome_app_evonexus-telegram:
    image: evoapicloud/evo-nexus-runtime:latest
    command:
      - "claude"
      - "--channels"
      - "plugin:telegram@claude-plugins-official"
      - "--dangerously-skip-permissions"

    volumes:
      - $nome_app_evonexus-config:/workspace/config
      - $nome_app_evonexus-workspace:/workspace/workspace
      - $nome_app_evonexus-memory:/workspace/memory
      - $nome_app_evonexus-adw_logs:/workspace/ADWs/logs
      - $nome_app_evonexus-agent_memory:/workspace/.claude/agent-memory
      - $nome_app_evonexus-claude_auth:/root/.claude
      - $nome_app_evonexus-codex_auth:/root/.codex
      #- $nome_app_evonexus-adw_custom:/workspace/ADMs/routines/custom

    networks: 
      - externa
      - interna

    environment:
      ## The entrypoint waits in a 30s polling loop until ANTHROPIC_API_KEY
      ## appears in the .env file (i.e. until you configure the provider in
      ## the dashboard). No crash-loop while the user is still onboarding.
      - TZ=America/Sao_Paulo
      - REQUIRE_ANTHROPIC_KEY=1

    stdin_open: true
    tty: true

    deploy:
      placement:
        constraints:
          - node.role == manager
      resources:
        limits:
          cpus: "1"
          memory: 1024M

  $nome_app_evonexus-scheduler:
    image: evoapicloud/evo-nexus-runtime:latest
    command: ["uv", "run", "python", "scheduler.py"]

    volumes:
      - $nome_app_evonexus-config:/workspace/config
      - $nome_app_evonexus-workspace:/workspace/workspace
      - $nome_app_evonexus-memory:/workspace/memory
      - $nome_app_evonexus-adw_logs:/workspace/ADWs/logs
      - $nome_app_evonexus-agent_memory:/workspace/.claude/agent-memory
      - $nome_app_evonexus-codex_auth:/root/.codex
      #- $nome_app_evonexus-adw_custom:/workspace/ADMs/routines/custom

    networks: 
      - externa
      - interna

    environment:
      - TZ=America/Sao_Paulo
      - REQUIRE_ANTHROPIC_KEY=1

    deploy:
      placement:
        constraints:
          - node.role == manager
      resources:
        limits:
          cpus: "1"
          memory: 1024M

volumes:

  $nome_app_evonexus-config:
    external: true
    name: $nome_app_evonexus-config
  $nome_app_evonexus-workspace:
    external: true
    name: $nome_app_evonexus-workspace
  $nome_app_evonexus-dashboard_data:
    external: true
    name: $nome_app_evonexus-dashboard_data
  $nome_app_evonexus-memory:
    external: true
    name: $nome_app_evonexus-memory
  $nome_app_evonexus-adw_logs:
    external: true
    name: $nome_app_evonexus-adw_logs
  $nome_app_evonexus-agent_memory:
    external: true
    name: $nome_app_evonexus-agent_memory
  $nome_app_evonexus-claude_auth:
    external: true
    name: $nome_app_evonexus-claude_auth
  $nome_app_evonexus-codex_auth:
    external: true
    name: $nome_app_evonexus-codex_auth
 # $nome_app_evonexus-adw_custom:
   # external: true
   # name: $nome_app_evonexus-adw_custom

networks: 
  externa: 
    external: true
  interna: 
    external: true

EOL

#docker stack deploy --prune --resolve-image always -c $nome_app_evonexus.yaml $nome_app_evonexus >/dev/null 2>&1


if [[ "$criar_portainer" == "0" ]]; then
    # A stack será criada no Portainer
    echo -e "XXX\n76\nCRIANDO STACK NO PORTAINER 3/4  \nXXX"
   # echo "Criando a stack no Portainer para edição."
    # Substituir pelo comando ou rotina para criar a stack no Portainer
    # Aqui pode chamar um novo script ou rotina específica, exemplo:
   ## /path/to/criar_stack_no_portainer.sh "$nome_app" "$painelpma"

#!/bin/bash

# Configurações

# Caminho para o arquivo de dados
dados_file="$HOME/dados_portainer/dados_portainer"

# Verifica se o arquivo existe
if [[ -f "$dados_file" ]]; then
    # Coleta as informações do arquivo
PORTAINER_URL=""; ADMIN_USERNAME=""; ADMIN_PASSWORD=""
[ -f /root/SetupLowCodeMno/setupmno_vault.sh ] && . /root/SetupLowCodeMno/setupmno_vault.sh >/dev/null 2>&1 || true
if ! declare -F setupmno_vault_load_portainer_env >/dev/null 2>&1 || ! setupmno_vault_load_portainer_env >/dev/null 2>&1; then
    PORTAINER_URL=$(grep "Dominio do portainer:" "$dados_file" | cut -d':' -f2- | xargs)
    ADMIN_USERNAME=$(grep "Usuario:" "$dados_file" | cut -d':' -f2 | xargs)
    ADMIN_PASSWORD=$(grep "Senha:" "$dados_file" | cut -d':' -f2 | xargs)
fi
STACK_NAME=$nome_app_evonexus
STACK_FILE_PATH="/root/$nome_app_evonexus.yaml"

else
   # echo "Erro: Arquivo de dados não encontrado em $dados_file."
    sleep 5
echo -e "XXX\n77\nSEM ARQUIVO DE DADOS DO PORTAINER 3/4  \nXXX"
docker stack deploy --prune --resolve-image always -c $nome_app_evonexus.yaml $nome_app_evonexus >/dev/null 2>&1
sleep 5
    exit 1
fi

# Função para autenticação
get_auth_token() {
    #echo "[INFO] Autenticando no Portainer..."
    echo -e "XXX\n77\nAUTENTICANDO NO PORTAINER... 3/4  \nXXX"
    RESPONSE=$(curl -sS -X POST "https://$PORTAINER_URL/api/auth" \
        -H "Content-Type: application/json" \
        -d "{\"username\": \"$ADMIN_USERNAME\", \"password\": \"$ADMIN_PASSWORD\"}")
    TOKEN=$(echo "$RESPONSE" | jq -r '.jwt')
    if [ -z "$TOKEN" ] || [ "$TOKEN" = "null" ]; then
        # echo "[ERRO] Falha na autenticação."
        echo -e "XXX\n77\nFALHA NA AUTENTICAÇÃO.. 3/4  \nXXX"
sleep 5
echo -e "XXX\n78\nREVERTENDO E CRIANDO STACK PELO SERVIDOR 3/4  \nXXX"
docker stack deploy --prune --resolve-image always -c $nome_app_evonexus.yaml $nome_app_evonexus >/dev/null 2>&1
sleep 5
        exit 1
    fi
  #  echo "[SUCESSO] Autenticação realizada com sucesso. Token obtido."
 echo -e "XXX\n79\n[SUCESSO] AUTENTICAÇÃO OK 3/4  \nXXX"
}

# Função para obter o EndpointID
get_endpoint_id() {
   # echo "[INFO] Obtendo EndpointID..."
    echo -e "XXX\n80\n[INFO] OBTENDO ENDPOINTID 3/4  \nXXX"
    RESPONSE=$(curl -sS -X GET "https://$PORTAINER_URL/api/endpoints" \
        -H "Authorization: Bearer $TOKEN")
    ENDPOINT_ID=$(echo "$RESPONSE" | jq -r '.[0].Id')
    if [ -z "$ENDPOINT_ID" ] || [ "$ENDPOINT_ID" = "null" ]; then
        # echo "[ERRO] EndpointID não encontrado! Resposta: $RESPONSE"
        echo -e "XXX\n81\n[ERRO] ENDPOINTID NÃO ENCONTRADO 3/4  \nXXX"
        docker stack deploy --prune --resolve-image always -c $nome_app_evonexus.yaml $nome_app_evonexus >/dev/null 2>&1
        exit 1
    fi
     echo -e "XXX\n82\n[SUCESSO] ENDPOINTID OBTIDO: $ENDPOINT_ID  3/4  \nXXX"
    #echo "[SUCESSO] EndpointID obtido: $ENDPOINT_ID"
}

# Função para obter o SwarmID
get_swarm_id() {
   # echo "[INFO] Obtendo SwarmID..."
    echo -e "XXX\n83\n[INFO] OBTENDO SWARMID  3/4  \nXXX"
    RESPONSE=$(curl -sS -X GET "https://$PORTAINER_URL/api/endpoints/$ENDPOINT_ID/docker/swarm" \
        -H "Authorization: Bearer $TOKEN")
    SWARM_ID=$(echo "$RESPONSE" | jq -r '.ID')
    if [ -z "$SWARM_ID" ] || [ "$SWARM_ID" = "null" ]; then
        #echo "[ERRO] SwarmID não encontrado! Resposta: $RESPONSE"
        echo -e "XXX\n84\n[ERRO] SWARMID NÃO ENCONTRADO 3/4  \nXXX"
        docker stack deploy --prune --resolve-image always -c $nome_app_evonexus.yaml $nome_app_evonexus >/dev/null 2>&1
        exit 1
    fi
    #echo "[SUCESSO] SwarmID obtido: $SWARM_ID"
    echo -e "XXX\n85\n[SUCESSO] SWARMID OBTIDO: $SWARM_ID  3/4  \nXXX"
}

# Função para criar a stack
create_stack() {
    #echo "[INFO] Verificando existência do arquivo YAML..."
    echo -e "XXX\n86\n[INFO] VERIFICANDO SE YAML EXISTE 3/4  \nXXX"
    if [ ! -f "$STACK_FILE_PATH" ]; then
        #echo "[ERRO] Arquivo $STACK_FILE_PATH não encontrado!"
        echo -e "XXX\n87\n[ERRO] ARQUIVO $STACK_FILE_PATH NÃO ENCONTRADO 3/4  \nXXX"
        docker stack deploy --prune --resolve-image always -c $nome_app_evonexus.yaml $nome_app_evonexus >/dev/null 2>&1
        exit 1
    fi

    #echo "[INFO] Criando stack '$STACK_NAME' no Portainer..."
     echo -e "XXX\n88\n[INFO] CRIANDO STACK $STACK_NAME NO PORTAINER 3/4  \nXXX"
    response_output=$(mktemp)
    erro_output=$(mktemp)

    http_code=$(curl -s -o "$response_output" -w "%{http_code}"  -X POST \
        -H "Authorization: Bearer $TOKEN" \
        -F "Name=$STACK_NAME" \
        -F "file=@$STACK_FILE_PATH" \
        -F "SwarmID=$SWARM_ID" \
        -F "endpointId=$ENDPOINT_ID" \
        "https://$PORTAINER_URL/api/stacks/create/swarm/file" 2> "$erro_output")

    response=$(cat "$response_output")
    rm -f "$response_output" "$erro_output"

   # echo "[DEBUG] Resposta da criação da stack: $response"
   # echo "[DEBUG] Código HTTP: $http_code"

    if [ "$http_code" -ne 200 ]; then
       # echo "[ERRO] Erro ao criar a stack. Código HTTP: $http_code. Resposta: $response"
        echo -e "XXX\n89\n[ERRO] ERRO AO CRIAR STACK 3/4  \nXXX"
        docker stack deploy --prune --resolve-image always -c $nome_app_evonexus.yaml $nome_app_evonexus >/dev/null 2>&1
        exit 1
    fi

   # echo "[SUCESSO] Stack '$STACK_NAME' criada com sucesso!"
    echo -e "XXX\n90\n[SUCESSO] STACK $STACK_NAME  CRIADA COM SUCESSO 3/4  \nXXX"
}

# Fluxo de execução principal
# echo "[INFO] Iniciando processo de criação da stack..."
get_auth_token || exit 1
get_endpoint_id || exit 1
get_swarm_id || exit 1
create_stack || exit 1
# echo "[SUCESSO] Processo concluído."




elif [[ "$criar_portainer" == "1" ]]; then
    # A stack será criada diretamente no Docker
    echo "Criando a stack diretamente no Docker (não editável no Portainer)."
    docker stack deploy --prune --resolve-image always -c $nome_app_evonexus.yaml $nome_app_evonexus >/dev/null 2>&1
else
    # Caso inesperado (não deve ocorrer devido à validação anterior no while loop)
   # echo "Erro: valor inesperado para criar_portainer. Encerrando..."
    echo -e "XXX\n91\n[ERRO] ERRO INESPERADO PARA CRIAR STACK NO PORTAINER 3/4  \nXXX"
    sleep 5
    echo -e "XXX\n92\nREVERTENDO E CRIANDO STACK PELO SERVIDOR 3/4  \nXXX"
docker stack deploy --prune --resolve-image always -c $nome_app_evonexus.yaml $nome_app_evonexus >/dev/null 2>&1
sleep 5

    exit 1
fi




#######################################################


echo -e "XXX\n93\nFINALIZANDO INSTALAÇÃO 4/4  \nXXX"


sleep 12
echo -e "XXX\n100\nFINALIZANDO INSTALAÇÃO 4/4 - CONCLUIDO  \nXXX"

sleep 3

}|whiptail --title "EVO NEXUS - PROGRESSO DA INSTALAÇÃO" --gauge "$(_t "app.c.wait_items" "Aguarde a instalação dos ítens necessários")" 6 60 0


#
# 
#
#######################################################

# Verificação conforme tipo de instalação
if [ "$INSTALL_TYPE" = "TRADICIONAL" ]; then
    ip_servidor=$(curl -s --max-time 10 ipinfo.io/ip)
    dns_ip=$(timeout 10 nslookup "$dominio" | grep "Address" | tail -n1 | awk '{print $2}' 2>/dev/null)

    if [[ "$dns_ip" != "$ip_servidor" ]]; then
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "Não foi possivel acessar o dominio da EVO NEXUS ($dominio). A instalação foi cancelada. Por favor, verifique se os apontamentos DNS estão corretos e propagados!. Depois, instale novamente. Pressione ENTER para voltar ao Menu Principal" 20 78
    else
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "Parabéns, EVO NEXUS foi instalada com sucesso!\n\nAcesse: https://$dominio\n\nPressione ENTER para voltar ao Menu Principal" 20 78
    fi
else
    # Para Cloudflare Tunnel, verificação mais simples
    if nslookup "$dominio" >/dev/null 2>&1; then
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "Parabéns, EVO NEXUS foi instalada com sucesso!\n\nAcesse: https://$dominio\n\nConfiguração Cloudflare Tunnel concluída com rotas e DNS.\n\nPressione ENTER para voltar ao Menu Principal" 20 78
    else
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "AVISO: O domínio da EVO NEXUS ($dominio) não está resolvendo.\nVerifique a configuração do Cloudflare Tunnel.\n\nA instalação foi concluída, mas o acesso pode não funcionar até que o DNS esteja configurado corretamente.\n\nPressione ENTER para voltar ao Menu Principal" 20 78
    fi
fi

exit 0


