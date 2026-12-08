#!/usr/bin/bash
#########################################################
# # cloudflare tunnel - records automáticos
#   LOADING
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

{
  tput reset 2>/dev/null
  exec 0</dev/tty 1>/dev/tty 2>&1
  sleep 0.01
  clear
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
    whiptail --title "INSTALAÇÃO DO OPENFANG" --msgbox "$msg" --fb 10 70
}

while true; do
CHOICE=$(
whiptail --title "INSTALAÇÃO DO OPENFANG (AGENT OS)" --menu "$(_t "app.c.menu_intro" "Aperte ENTER para iniciar a instalação ou selecione SAIR (Utilize setas e Enter)\n\nTIPO DE INSTALAÇÃO DETECTADA: %s\n\nINSTRUÇÕES:\nAntes de prosseguir, verifique os registros DNS conforme seu tipo de instalação:" "$INSTALL_TYPE")" 20 75 2 \
    "1)" "$(_t "app.c.continue" "CONTINUAR")"   \
    "2)" "$(_t "app.c.exit" "SAIR")"  3>&2 2>&1 1>&3    
)

case $CHOICE in
    "1)")   
        clear
        break
    ;;
    
    "2)") 
        cd /
        cd
        exit 0
        ;; 
esac
done

# SOLICITAR URL DO OPENFANG
while true; do
    urlopenfang=$(whiptail --title "URL do OpenFang" --inputbox "Digite o Link de acesso do Painel (ex: fang.seudominio.com):" --fb 12 60 3>&1 1>&2 2>&3)
    saida=$?
    if [[ $saida -eq '0' ]]; then
        if [[ -z $urlopenfang ]]; then 
            msg "$(_t "app.c.req_link" "Digite o link para poder continuar")"
            continue
        else 
            break
        fi
    else
        echo $urlopenfang
        echo "saindo..."
        exit 0
    fi
done

admin_password_hex=$(openssl rand -hex 12)
while true ; do
    admin_password=$(whiptail --title "Senha do Dashboard" --inputbox "Crie uma senha forte para acessar o painel web do OpenFang (sugestão gerada aleatoriamente: $admin_password_hex):" --fb 12 75 3>&1 1>&2 2>&3) ; saida=$?
    if [[ $saida -eq '0' ]] ; then
        if [[ -z $admin_password ]] ; then msg "Crie uma senha para continuar" ; continue ; else break; fi
    else
        echo $admin_password ; echo "saindo..."  &  exit 0 ;
    fi
done

# SOLICITAR SE CRIA STACK NO PORTAINER
while true; do
    criar_portainer=$(whiptail --title "$(_t "app.c.t_portainer" "Criar Stack no Portainer? - 0 ou 1")" --inputbox "$(_t "app.c.port_p1" "Digite 0 para poder editar stack no portainer ou 1 para não poder editar")" --fb 12 60 3>&1 1>&2 2>&3)
    saida=$?
    if [[ $saida -eq '0' ]]; then
        if [[ "$criar_portainer" != "0" && "$criar_portainer" != "1" ]]; then 
            msg "$(_t "app.c.port_err2" "Digite apenas o número 0 ou o número 1, para poder continuar.")"
            continue
        else 
            break
        fi
    else
        echo $criar_portainer
        echo "saindo..."
        exit 0
    fi
done

#########################################################
# VERIFICAÇÃO DE DADOS
#########################################################

nome_principal="openfang"
sufixo_app=$(date | md5sum | head -c7)
nome_app=$nome_principal$sufixo_app

{
  tput reset 2>/dev/null
  exec 0</dev/tty 1>/dev/tty 2>&1
  sleep 0.01
  clear
} || true

whiptail --title "$(_t "app.c.t_data" "Dados Fornecidos")" \
 --msgbox "TIPO DE INSTALAÇÃO: $INSTALL_TYPE\n\nDados Preenchidos:\n\n1) Url: $urlopenfang\n2) Senha do Painel: $admin_password\n3) Criar Stack no Portainer: $([ "$criar_portainer" == "0" ] && _t "app.c.editable" "0 (Editável)" || _t "app.c.non_editable" "1 (Não editável)")\n\nConfira e Tecle Enter para continuar." \
 --fb 22 80

while true; do
    confirma1=$(whiptail --title "$(_t "app.c.t_confirm" "Confirmação")" \
    --inputbox "$(_t "app.c.conf_p2" "Informações estão corretas? Digite 'y' para confirmar e instalar ou 'n' para voltar e corrigir:")" \
    --fb 10 60 3>&1 1>&2 2>&3)
    
    if [[ "$confirma1" =~ ^[yY]$ ]]; then
        break
    elif [[ "$confirma1" =~ ^[nN]$ ]]; then
        msg "$(_t "app.c.cancel_n2" "Você digitou N. Tecle Enter para sair da instalação")"
        exit 0
    else
        msg "$(_t "app.c.yn_err4" "Entrada inválida! Por favor, use apenas 'y' ou 'n'.")"
    fi
done

# =====================================================================
# CONFIGURAÇÃO DE IA (LLM) PARA O OPENFANG
# =====================================================================
LLM_PROVIDER=""
API_KEY=""

if whiptail --title "$(_t "app.c.t_llm_main" "Configurar LLM Principal")" --yesno "Deseja configurar a chave de API (OpenAI, Anthropic ou OpenRouter) agora? O OpenFang usará esse modelo para alimentar as Hands (agentes autônomos)." 12 70; then
    while true; do
        PROVIDER_CHOICE=$(whiptail --title "$(_t "app.c.t_llm_prov" "Selecione o Provedor LLM")" --menu "$(_t "app.c.p_llm_base" "Escolha o provedor de IA base:")" 15 60 4 \
            "OPENAI_API_KEY" "OpenAI" \
            "ANTHROPIC_API_KEY" "Anthropic" \
            "OPENROUTER_API_KEY" "OpenRouter" \
            "skip" "Pular configuração" 3>&1 1>&2 2>&3)
        
        exit_status=$?
        if [ $exit_status != 0 ] || [ "$PROVIDER_CHOICE" = "skip" ]; then
            LLM_PROVIDER=""
            break
        fi

        API_KEY=$(whiptail --title "Chave da API" --inputbox "$(_t "app.c.p_api_key" "Digite sua chave de API para %s:" "$PROVIDER_CHOICE")" 10 60 3>&1 1>&2 2>&3)
        if [ -z "$API_KEY" ]; then
            whiptail --msgbox "$(_t "app.c.err_api_key_empty" "Chave não pode ser vazia. Tente novamente.")" 8 50
            continue
        fi

        LLM_PROVIDER="$PROVIDER_CHOICE"
        break
    done
fi

#########################################################
# CRIAÇÃO DE DNS E ROTAS CLOUDFLARE TUNNEL
#########################################################
clear

export NEWT_COLORS='
root=,white
window=,black
border=white,black
textbox=white,black
button=black,white
'  

clear

{
echo -e "XXX\n5\nVERIFICANDO CONFIGURAÇÃO... \nXXX"

if [ "$INSTALL_TYPE" = "TRADICIONAL" ] && [ "$criar_dns" = "0" ]; then
    echo -e "XXX\n10\nCONFIGURANDO DNS AUTOMÁTICO (TRADICIONAL)... \nXXX"
    DOMINIO_PRINCIPAL="${SETUPMNO_SELECTED_ROOT_DOMAIN:-${SETUPMNO_DOMAIN_ROOT:-${CLOUDFLARE_ZONE_NAME:-}}}"
    
    EXISTING_RECORDS=$(curl -s -X GET \
        "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records?name=${urlopenfang}" \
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

    echo -e "XXX\n25\nCRIANDO REGISTRO CNAME... \nXXX"
    CNAME_RESPONSE=$(curl -s -X POST \
        "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records" \
        -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
        -H "Content-Type: application/json" \
        --data '{"type":"CNAME","name":"'${urlopenfang}'","content":"'${nome_servidor}'.'${DOMINIO_PRINCIPAL}'","ttl":1,"proxied":false}')

    if echo "$CNAME_RESPONSE" | grep -q '"success":true'; then
        echo -e "XXX\n30\nREGISTRO CNAME CRIADO COM SUCESSO! \nXXX"
    else
        echo -e "XXX\n30\nAVISO: ERRO AO CRIAR REGISTRO CNAME \nXXX"
    fi

elif [ "$INSTALL_TYPE" = "CLOUDFLARE_TUNNEL" ]; then
    echo -e "XXX\n10\nCONFIGURANDO CLOUDFLARE TUNNEL (DNS + ROTAS)... \nXXX"
    
    EXISTING_RECORDS=$(curl -s -X GET \
        "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records?name=${urlopenfang}" \
        -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
        -H "Content-Type: application/json")

    COUNT=$(echo "$EXISTING_RECORDS" | jq '.result | length')
    if [[ "$COUNT" -gt 0 ]]; then
        echo "$EXISTING_RECORDS" | jq -r '.result[].id' | while read -r REC_ID; do
            [[ -z "$REC_ID" ]] && continue
            curl -s -X DELETE \
                "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records/${REC_ID}" \
                -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
                -H "Content-Type: application/json" >/dev/null 2>&1
        done
    fi

    DNS_RESPONSE=$(curl -s -X POST \
        "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records" \
        -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
        -H "Content-Type: application/json" \
        --data "{\"type\":\"CNAME\",\"name\":\"${urlopenfang}\",\"content\":\"${TUNNEL_ID}.cfargotunnel.com\",\"ttl\":1,\"proxied\":true}")

    echo -e "XXX\n35\nATUALIZANDO CONFIGURAÇÃO DO TUNNEL... \nXXX"
    NEW_SERVICE="http://${nome_app}-web:4200"
    
    TIMESTAMP=$(date -u +%Y%m%dT%H%M%SZ)
    TMPDIR=$(mktemp -d)
    BACKUP_RAW="$TMPDIR/backup_raw.$TIMESTAMP.json"
    TO_PUT="$TMPDIR/to_put.$TIMESTAMP.json"

    curl -sS -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
      "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/cfd_tunnel/$TUNNEL_ID/configurations" \
      | jq '.' > "$BACKUP_RAW"

    jq --arg host "$urlopenfang" --arg service "$NEW_SERVICE" '
      (.result.config // {}) as $cfg
      | ($cfg.ingress // []) as $ing
      | ($ing | map(select(.service != "http_status:404"))) as $clean
      
      | ($clean | map(select(.hostname != $host))) as $filtered
      | ($filtered + [ { hostname: $host, service: $service, originRequest: { noTlsVerify: true, httpHostHeader: $host } } ]) as $merged
      | ($merged + [{ service: "http_status:404" }]) as $final_ing
      | ($cfg + { ingress: $final_ing }) as $newcfg
      | { config: $newcfg }
    ' "$BACKUP_RAW" > "$TO_PUT"

    APPLY_RESPONSE=$(curl -sS -X PUT "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/cfd_tunnel/$TUNNEL_ID/configurations" \
      -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
      -H "Content-Type: application/json" \
      --data-binary @"$TO_PUT")

    rm -rf "$TMPDIR"

else
    echo -e "XXX\n10\nVERIFICANDO CONFIGURAÇÃO (TRADICIONAL SEM AUTOMAÇÃO)... \nXXX"
    if ! nslookup "$urlopenfang" >/dev/null 2>&1; then
        echo -e "XXX\n15\nAVISO: VERIFIQUE A CONFIGURAÇÃO DNS \nXXX"
    fi
fi

if [ "$INSTALL_TYPE" = "TRADICIONAL" ] && [ "$criar_dns" = "1" ]; then
    ip_servidor=$(curl -s --max-time 10 ipinfo.io/ip)
    echo -e "XXX\n3\nVERIFICANDO SUBDOMÍNIO: $urlopenfang \nXXX"
    sleep 3

    tentativas=5
    tentativa_atual=1
    sucesso=0

    while [ $tentativa_atual -le $tentativas ]; do
        echo -e "XXX\n$(( (tentativa_atual * 12) / tentativas + 3 ))\nTentativa $tentativa_atual de $tentativas...\nXXX"
        dns_ip=$(timeout 10 nslookup -type=A "$urlopenfang" | grep -E "Address: [0-9]+\." | awk '{print $2}' | head -n1)
        if [[ -n "$dns_ip" && "$dns_ip" == "$ip_servidor" ]]; then
            sucesso=1
            break
        fi
        sleep 1
        ((tentativa_atual++))
    done

    if [ $sucesso -eq 0 ]; then
        echo -e "XXX\n10\nERRO: SUBDOMÍNIO NÃO APONTA PARA O IP ($ip_servidor) \nXXX"
        sleep 3
        exit 1
    fi
fi

#######################################################
#  INSTALAÇÃO DO OPENFANG
#######################################################
echo -e "XXX\n65\nCRIANDO STACK DO OPENFANG... \nXXX"
cd ~/

cat > $nome_app.yaml << EOL
version: "3.9"

services:

  ${nome_app}-web:
    image: debian:bookworm-slim
    hostname: ${nome_app}-web
    container_name: ${nome_app}-web
    init: true
    restart: unless-stopped
    networks:
      - externa
      - interna
    volumes:
      - ${nome_app}-data:/data
    ports:
      - "4200:4200"
    environment:
      - OPENFANG_DATA_DIR=/data
      - OPENFANG_LISTEN=0.0.0.0:4200
      - OPENFANG_ADMIN_PASSWORD=${admin_password}
      - OPENFANG_EXTERNAL_URL=https://${urlopenfang}
EOL

# Injetar a key do LLM se foi fornecida
if [ -n "$LLM_PROVIDER" ]; then
cat >> $nome_app.yaml << EOL
      - ${LLM_PROVIDER}=${API_KEY}
EOL
fi

cat >> $nome_app.yaml << EOL
    command: >
      bash -c "apt-get update && apt-get install -y curl ca-certificates tar && 
      echo 'Baixando OpenFang versão estável...' && 
      curl -L -o openfang.tar.gz https://github.com/RightNow-AI/openfang/releases/download/v0.3.33/openfang-x86_64-unknown-linux-gnu.tar.gz && 
      tar -xzf openfang.tar.gz && 
      mv openfang /usr/local/bin/ || mv */openfang /usr/local/bin/ && 
      chmod +x /usr/local/bin/openfang && 
      rm openfang.tar.gz && 
      openfang start"
    deploy:
      mode: replicated
      replicas: 1
      placement:
        constraints:
          - node.role == manager
EOL

if [ "$INSTALL_TYPE" = "TRADICIONAL" ]; then
cat >> $nome_app.yaml << EOL
      labels:
        - traefik.enable=true
        - traefik.docker.network=externa
        - traefik.http.routers.${nome_app}-web.rule=Host(\`${urlopenfang}\`)
        - traefik.http.routers.${nome_app}-web.entrypoints=websecure
        - traefik.http.routers.${nome_app}-web.priority=1
        - traefik.http.routers.${nome_app}-web.tls.certresolver=letsencryptresolver
        - traefik.http.routers.${nome_app}-web.service=${nome_app}-web
        - traefik.http.routers.${nome_app}-web.middlewares=websocket-headers@docker
        - traefik.http.services.${nome_app}-web.loadbalancer.server.port=4200
        - traefik.http.services.${nome_app}-web.loadbalancer.passHostHeader=true
        - traefik.http.middlewares.redirect-to-secure.redirectscheme.scheme=https
        - traefik.http.middlewares.websocket-headers.headers.customrequestheaders.X-Forwarded-Proto=https
        - traefik.http.middlewares.websocket-headers.headers.customrequestheaders.X-Forwarded-Port=443
EOL
fi

cat >> $nome_app.yaml << EOL

volumes:
  ${nome_app}-data:
    external: true
    name: ${nome_app}-data

networks:
  externa:
    external: true
  interna:
    external: true
EOL

echo -e "XXX\n70\nIMPLANTANDO OPENFANG... \nXXX"

if [[ "$criar_portainer" == "0" ]]; then
    echo -e "XXX\n76\nCRIANDO STACK NO PORTAINER 3/4  \nXXX"
    dados_file="$HOME/dados_portainer/dados_portainer"
    
    PORTAINER_URL=""; ADMIN_USERNAME=""; ADMIN_PASSWORD=""
    [ -f /root/SetupLowCodeMno/setupmno_vault.sh ] && . /root/SetupLowCodeMno/setupmno_vault.sh >/dev/null 2>&1 || true
    declare -F setupmno_vault_load_portainer_env >/dev/null 2>&1 && setupmno_vault_load_portainer_env >/dev/null 2>&1 || true
    if [ -z "$ADMIN_PASSWORD" ] && [[ -f "$dados_file" ]]; then
        PORTAINER_URL=$(grep "Dominio do portainer:" "$dados_file" | cut -d':' -f2- | xargs)
        ADMIN_USERNAME=$(grep "Usuario:" "$dados_file" | cut -d':' -f2 | xargs)
        ADMIN_PASSWORD=$(grep "Senha:" "$dados_file" | cut -d':' -f2 | xargs)
    fi
    if [ -n "$PORTAINER_URL" ] && [ -n "$ADMIN_USERNAME" ] && [ -n "$ADMIN_PASSWORD" ]; then
    :
        STACK_NAME=$nome_app
        STACK_FILE_PATH="/root/$nome_app.yaml"
    else
        docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
    fi

    get_auth_token() {
        RESPONSE=$(curl -sS -X POST "https://$PORTAINER_URL/api/auth" -H "Content-Type: application/json" -d "{\"username\": \"$ADMIN_USERNAME\", \"password\": \"$ADMIN_PASSWORD\"}")
        TOKEN=$(echo "$RESPONSE" | jq -r '.jwt')
        if [ -z "$TOKEN" ] || [ "$TOKEN" = "null" ]; then
            docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
            return 1
        fi
    }

    get_endpoint_id() {
        RESPONSE=$(curl -sS -X GET "https://$PORTAINER_URL/api/endpoints" -H "Authorization: Bearer $TOKEN")
        ENDPOINT_ID=$(echo "$RESPONSE" | jq -r '.[0].Id')
    }

    get_swarm_id() {
        RESPONSE=$(curl -sS -X GET "https://$PORTAINER_URL/api/endpoints/$ENDPOINT_ID/docker/swarm" -H "Authorization: Bearer $TOKEN")
        SWARM_ID=$(echo "$RESPONSE" | jq -r '.ID')
    }

    create_stack() {
        response_output=$(mktemp)
        erro_output=$(mktemp)
        http_code=$(curl -s -o "$response_output" -w "%{http_code}"  -X POST \
            -H "Authorization: Bearer $TOKEN" \
            -F "Name=$STACK_NAME" -F "file=@$STACK_FILE_PATH" \
            -F "SwarmID=$SWARM_ID" -F "endpointId=$ENDPOINT_ID" \
            "https://$PORTAINER_URL/api/stacks/create/swarm/file" 2> "$erro_output")
        rm -f "$response_output" "$erro_output"
        
        if [ "$http_code" -ne 200 ]; then
            docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
        fi
    }

    if [[ -f "$dados_file" ]]; then
        get_auth_token && get_endpoint_id && get_swarm_id && create_stack
    fi

elif [[ "$criar_portainer" == "1" ]]; then
    docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
else
    docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
fi

#######################################################
# FINALIZANDO INSTALAÇÃO DO OPENFANG
#######################################################

echo -e "XXX\n85\nAGUARDANDO INICIALIZAÇÃO DOS CONTAINERS... \nXXX"
max_wait_time=300
wait_interval=5
elapsed_time=0

while [ $elapsed_time -lt $max_wait_time ]; do
    CONTAINER_ID=$(docker ps -qf name=${nome_app}-web)
    if [ -n "$CONTAINER_ID" ]; then break; fi
    sleep $wait_interval
    elapsed_time=$((elapsed_time + wait_interval))
done

if [ -z "$CONTAINER_ID" ]; then
    echo "O container não foi encontrado após $max_wait_time segundos."
    exit 1
fi

echo -e "XXX\n95\nFINALIZANDO CONFIGURAÇÕES... \nXXX"
sleep 5

echo -e "XXX\n98\nCONFIGURAÇÃO CONCLUÍDA... \nXXX"
echo -e "XXX\n100\nINSTALAÇÃO DO OPENFANG CONCLUÍDA! \nXXX"
sleep 3

}|whiptail --title "OPENFANG - PROGRESSO DA INSTALAÇÃO" --gauge "$(_t "app.c.wait_install" "Aguarde a instalação")" 6 60 0

#######################################################
# VERIFICAÇÃO FINAL E INSTRUÇÕES DE SETUP
#######################################################

TEXTO_ACESSO="👉 Painel Web: https://$urlopenfang\n\nConfigure suas Hands Autônomas (Agentes) e canais (WhatsApp/Telegram) diretamente pela interface visual."

if [ "$INSTALL_TYPE" = "TRADICIONAL" ]; then
    ip_servidor=$(curl -s --max-time 10 ipinfo.io/ip)
    dns_ip=$(timeout 10 nslookup "$urlopenfang" | grep "Address" | tail -n1 | awk '{print $2}' 2>/dev/null)

    if [[ "$dns_ip" != "$ip_servidor" ]]; then
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "Não foi possivel acessar o dominio ($urlopenfang). A instalação foi cancelada. Por favor, verifique se os apontamentos DNS estão corretos e propagados!. Depois, instale novamente. Pressione ENTER para voltar ao Menu Principal" 20 78
    else
        whiptail --title "$(_t "app.c.t_done" "Instalação Concluída")" --msgbox "Parabéns, o Agent OS OpenFang foi instalado com sucesso!\n\n$TEXTO_ACESSO\n\nSua senha do Admin gerada é: $admin_password\n\nPressione ENTER para voltar ao Menu Principal" 24 85
    fi
else
    if timeout 10 nslookup "$urlopenfang" >/dev/null 2>&1; then
        whiptail --title "$(_t "app.c.t_done" "Instalação Concluída")" --msgbox "Parabéns, o Agent OS OpenFang foi instalado com sucesso!\n\nConfiguração Cloudflare Tunnel concluída com rotas e DNS.\n\n$TEXTO_ACESSO\n\nSua senha do Admin gerada é: $admin_password\n\nPressione ENTER para voltar ao Menu Principal" 24 85
    else
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "AVISO: O domínio ($urlopenfang) não está resolvendo.\nVerifique a configuração do Cloudflare Tunnel.\n\nA instalação foi concluída, mas o acesso pode não funcionar até que o DNS esteja configurado corretamente.\n\n$TEXTO_ACESSO\n\nPressione ENTER para voltar ao Menu Principal" 24 85
    fi
fi

exit 0
