#!/usr/bin/bash
#########################################################
#
# LOADING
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
    whiptail --title "INSTALAÇÃO DO PLANKA: GESTÃO DE PROJETOS" --msgbox "$msg" --fb 10 70;
}

while true; do
CHOICE=$(
whiptail --title "INSTALAÇÃO DO PLANKA: GESTÃO DE PROJETOS" --menu "$(_t "app.c.menu_intro" "Aperte ENTER para iniciar a instalação ou selecione SAIR (Utilize setas e Enter)\n\nTIPO DE INSTALAÇÃO DETECTADA: %s\n\nINSTRUÇÕES:\nAntes de prosseguir, verifique os registros DNS conforme seu tipo de instalação:" "$INSTALL_TYPE")" 20 70 2 \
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


while true ; do
    url_planka=$(whiptail --title "1/9 - URL do Planka" --inputbox "Digite o dominio para acessar o Planka (ex: planka.dominio.com):" --fb 12 60 3>&1 1>&2 2>&3) ; saida=$?
    if [[ $saida -eq '0' ]] ; then
        if [[ -z $url_planka ]] ; then msg "Digite o link do PLANKA para poder continuar" ; continue ; else break; fi
    else
        echo $url_planka ; echo "saindo..."  &  exit 0 ;
    fi
done

while true ; do
    nome_adm_planka=$(whiptail --title "2/9 - Nome do Administrador" --inputbox "Digite o nome do administrador (ex: João):" --fb 12 60 3>&1 1>&2 2>&3) ; saida=$?
    if [[ $saida -eq '0' ]] ; then
        if [[ -z $nome_adm_planka ]] ; then msg "Digite o nome do administrador para poder continuar" ; continue ; else break; fi
    else
        echo $nome_adm_planka ; echo "saindo..."  &  exit 0 ;
    fi
done

while true ; do
    email_adm_planka=$(whiptail --title "3/9 - Email do Administrador" --inputbox "Digite o email do administrador (ex: admin@dominio.com):" --fb 12 60 3>&1 1>&2 2>&3) ; saida=$?
    if [[ $saida -eq '0' ]] ; then
        if [[ -z $email_adm_planka ]] ; then msg "Digite o email do administrador para poder continuar" ; continue ; else break; fi
    else
        echo $email_adm_planka ; echo "saindo..."  &  exit 0 ;
    fi
done

while true ; do
    user_adm_planka=$(whiptail --title "4/9 - Usuário do Administrador" --inputbox "Digite o usuário do administrador (ex: admin):" --fb 12 60 3>&1 1>&2 2>&3) ; saida=$?
    if [[ $saida -eq '0' ]] ; then
        if [[ -z $user_adm_planka ]] ; then msg "Digite o usuário do administrador para poder continuar" ; continue ; else break; fi
    else
        echo $user_adm_planka ; echo "saindo..."  &  exit 0 ;
    fi
done

while true ; do
    senha_adm_planka=$(whiptail --title "5/9 - Senha do Administrador" --inputbox "Digite a senha do administrador (ex: @Senha123_):" --fb 12 60 3>&1 1>&2 2>&3) ; saida=$?
    if [[ $saida -eq '0' ]] ; then
        if [[ -z $senha_adm_planka ]] ; then msg "Digite a senha do administrador para poder continuar" ; continue ; else break; fi
    else
        echo $senha_adm_planka ; echo "saindo..."  &  exit 0 ;
    fi
done

while true ; do
    email_planka=$(whiptail --title "6/9 - Email SMTP" --inputbox "Digite o email para SMTP (ex: noreply@dominio.com):" --fb 12 60 3>&1 1>&2 2>&3) ; saida=$?
    if [[ $saida -eq '0' ]] ; then
        if [[ -z $email_planka ]] ; then msg "Digite o email SMTP para poder continuar" ; continue ; else break; fi
    else
        echo $email_planka ; echo "saindo..."  &  exit 0 ;
    fi
done

while true ; do
    smtp_email_planka=$(whiptail --title "7/9 - Host SMTP" --inputbox "Digite o Host SMTP (ex: smtp.dominio.com):" --fb 12 60 3>&1 1>&2 2>&3) ; saida=$?
    if [[ $saida -eq '0' ]] ; then
        if [[ -z $smtp_email_planka ]] ; then msg "Digite o Host SMTP para poder continuar" ; continue ; else break; fi
    else
        echo $smtp_email_planka ; echo "saindo..."  &  exit 0 ;
    fi
done

while true ; do
    senha_smtp_planka=$(whiptail --title "8/9 - Senha SMTP" --inputbox "Digite a senha SMTP (sem caracteres especiais):" --fb 12 60 3>&1 1>&2 2>&3) ; saida=$?
    if [[ $saida -eq '0' ]] ; then
        if [[ -z $senha_smtp_planka ]] ; then msg "Digite a senha SMTP para poder continuar" ; continue ; else break; fi
    else
        echo $senha_smtp_planka ; echo "saindo..."  &  exit 0 ;
    fi
done

# Verificar se URL já existe no Cloudflare Tunnel (ANTES do gauge)
if [ "$INSTALL_TYPE" = "CLOUDFLARE_TUNNEL" ]; then
    CHECK_RESPONSE=$(curl -sS -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
      "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/cfd_tunnel/$TUNNEL_ID/configurations")
    EXISTING_HOST=$(echo "$CHECK_RESPONSE" | jq -r --arg h "$url_planka" '.result.config.ingress[] | select(.hostname == $h) | .hostname' 2>/dev/null)
    if [[ -n "$EXISTING_HOST" ]]; then
        EXISTING_SERVICE=$(echo "$CHECK_RESPONSE" | jq -r --arg h "$url_planka" '.result.config.ingress[] | select(.hostname == $h) | .service' 2>/dev/null)
        whiptail --title "$(_t "app.c.t_route_exists" "Rota Existente")" --msgbox "Já existe uma rota configurada para:\n\nURL: $url_planka\nServiço atual: $EXISTING_SERVICE\n\nA rota será substituída pela nova aplicação." --fb 14 70
    fi
fi

while true ; do
    criar_portainer=$(whiptail --title "9/9 - Criar Stack no Portainer?" --inputbox "$(_t "app.c.port_p2" "Digite 0 para criar stack editável no Portainer ou 1 para criar direto no Docker:")" --fb 12 60 3>&1 1>&2 2>&3) ; saida=$?
    if [[ $saida -eq '0' ]] ; then
        if [[ "$criar_portainer" != "0" && "$criar_portainer" != "1" ]] ; then msg "$(_t "app.c.port_err3" "Digite apenas 0 ou 1")" ; continue ; else break; fi
    else
        echo $criar_portainer ; echo "saindo..."  &  exit 0 ;
    fi
done

clear

#
# VERIFICAÇÃO DE DADOS
#

nome_principal="planka"
sufixo_app=$(date | md5sum | head -c7)
nome_app=$nome_principal$sufixo_app
postgres_password=$(grep -oP '(?<=POSTGRES_PASSWORD=).+' /root/postgres.yaml)
container_id=$(docker ps -qf name=postgres)
docker exec -it $container_id psql -U postgres -d postgres -c "CREATE DATABASE $nome_app;" 2>/dev/null || echo "Aviso: Não foi possível criar o banco de dados, continuando..."

{
  tput reset 2>/dev/null
  exec 0</dev/tty 1>/dev/tty 2>&1
  sleep 0.01
  clear
} || true

    whiptail --title "$(_t "app.c.t_data" "Dados Fornecidos")" \
    --msgbox "TIPO DE INSTALAÇÃO: $INSTALL_TYPE\n\nDados Preenchidos:\n\n1) Dominio do Planka: $url_planka\n2) Nome Admin: $nome_adm_planka\n3) Email Admin: $email_adm_planka\n4) Usuário Admin: $user_adm_planka\n5) Email SMTP: $email_planka\n6) Host SMTP: $smtp_email_planka\n7) Criar Stack no Portainer: $([ "$criar_portainer" == "0" ] && _t "app.c.editable" "0 (Editável)" || _t "app.c.non_editable" "1 (Não editável)")\n\nConfira e Tecle Enter para continuar." \
    --fb 22 80

while true; do
{
  tput reset 2>/dev/null
  exec 0</dev/tty 1>/dev/tty 2>&1
  sleep 0.01
  clear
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
        msg "$(_t "app.c.yn_err2" "Entrada inválida! Por favor, use apenas 'y' para sim ou 'n' para não.")"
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

echo -e "XXX\n5\nVERIFICANDO CONFIGURAÇÃO... \nXXX"

if [ "$INSTALL_TYPE" = "TRADICIONAL" ]; then
    echo -e "XXX\n10\nCONFIGURANDO DNS AUTOMÁTICO (TRADICIONAL)... \nXXX"

    DOMINIO_PRINCIPAL="${SETUPMNO_SELECTED_ROOT_DOMAIN:-${SETUPMNO_DOMAIN_ROOT:-${CLOUDFLARE_ZONE_NAME:-}}}"

    echo -e "XXX\n15\nVERIFICANDO REGISTROS EXISTENTES... \nXXX"
    EXISTING_RECORDS=$(curl -s -X GET \
        "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records?name=${url_planka}" \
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
        --data '{"type":"CNAME","name":"'${url_planka}'","content":"'${nome_servidor}'.'${DOMINIO_PRINCIPAL}'","ttl":1,"proxied":false}')

    if echo "$CNAME_RESPONSE" | grep -q '"success":true'; then
        echo -e "XXX\n30\nREGISTRO CNAME CRIADO COM SUCESSO! \nXXX"
    else
        echo -e "XXX\n30\nAVISO: ERRO AO CRIAR REGISTRO CNAME \nXXX"
    fi

elif [ "$INSTALL_TYPE" = "CLOUDFLARE_TUNNEL" ]; then
    echo -e "XXX\n10\nCONFIGURANDO CLOUDFLARE TUNNEL (DNS + ROTAS)... \nXXX"

    DOMINIO_PRINCIPAL="${SETUPMNO_SELECTED_ROOT_DOMAIN:-${SETUPMNO_DOMAIN_ROOT:-${CLOUDFLARE_ZONE_NAME:-}}}"

    echo -e "XXX\n15\nCONFIGURANDO REGISTRO DNS... \nXXX"

    EXISTING_RECORDS=$(curl -s -X GET \
        "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records?name=${url_planka}" \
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

    echo -e "XXX\n25\nCRIANDO REGISTRO CNAME PARA TUNNEL... \nXXX"
    DNS_RESPONSE=$(curl -s -X POST \
        "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records" \
        -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
        -H "Content-Type: application/json" \
        --data "{\"type\":\"CNAME\",\"name\":\"${url_planka}\",\"content\":\"${TUNNEL_ID}.cfargotunnel.com\",\"ttl\":1,\"proxied\":true}")

    if echo "$DNS_RESPONSE" | grep -q '"success":true'; then
        echo -e "XXX\n30\nREGISTRO DNS CRIADO COM SUCESSO! \nXXX"
    else
        echo -e "XXX\n30\nAVISO: ERRO AO CRIAR REGISTRO DNS \nXXX"
    fi

    echo -e "XXX\n35\nATUALIZANDO CONFIGURAÇÃO DO TUNNEL... \nXXX"

    NEW_SERVICE="http://${nome_app}_app:1337"

    TIMESTAMP=$(date -u +%Y%m%dT%H%M%SZ)
    TMPDIR=$(mktemp -d)
    BACKUP_RAW="$TMPDIR/backup_raw.$TIMESTAMP.json"
    TO_PUT="$TMPDIR/to_put.$TIMESTAMP.json"

    echo -e "XXX\n40\nOBTENDO CONFIGURAÇÃO ATUAL DO TUNNEL... \nXXX"
    curl -sS -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
      "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/cfd_tunnel/$TUNNEL_ID/configurations" \
      | jq '.' > "$BACKUP_RAW"

    if ! jq -e '.success == true' "$BACKUP_RAW" >/dev/null 2>&1; then
        echo -e "XXX\n45\nERRO: FALHA AO OBTER CONFIGURAÇÃO DO TUNNEL \nXXX"
        sleep 3
    else
        echo -e "XXX\n45\nCONFIGURAÇÃO OBTIDA COM SUCESSO \nXXX"
    fi

    echo -e "XXX\n50\nCONFIGURANDO NOVAS ROTAS... \nXXX"

    jq --arg host "$url_planka" --arg service "$NEW_SERVICE" '
      (.result.config // {}) as $cfg
      | ($cfg.ingress // []) as $ing
      | ($ing | map(select(.service != "http_status:404"))) as $clean
      
      | ($clean | map(select(.hostname != $host))) as $filtered
      | ($filtered + [ { hostname: $host, service: $service, originRequest: { noTlsVerify: true, httpHostHeader: $host } } ]) as $merged
      | ($merged + [{ service: "http_status:404" }]) as $final_ing
      | ($cfg + { ingress: $final_ing }) as $newcfg
      | { config: $newcfg }
    ' "$BACKUP_RAW" > "$TO_PUT"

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

    rm -rf "$TMPDIR"

else
    echo -e "XXX\n10\nVERIFICANDO CONFIGURAÇÃO (TRADICIONAL SEM AUTOMAÇÃO)... \nXXX"
    if nslookup "$url_planka" >/dev/null 2>&1; then
        echo -e "XXX\n15\nDNS CONFIGURADO \nXXX"
    else
        echo -e "XXX\n15\nAVISO: VERIFIQUE A CONFIGURAÇÃO DNS \nXXX"
    fi
fi


echo -e "XXX\n21\nCRIANDO STACK DO PLANKA 1/3 \nXXX"
sleep 1
echo -e "XXX\n30\nCRIANDO BANCO DE DADOS DO PLANKA 2/3 \nXXX"
sleep 1
echo -e "XXX\n50\nCRIANDO BANCO DE DADOS DO PLANKA 2/3 - CONCLUIDO \nXXX"


# FIM DE MENSAGEM DE INSTALANDO
#
#######################################################
#
#  INSTALANDO O PLANKA
#

cd

cd

secret_key=$(openssl rand -hex 16)

cat > $nome_app.yaml << EOL

version: "3.7"
services:
  ${nome_app}_app:
    image: ghcr.io/plankanban/planka:latest
    hostname: ${nome_app}_app
    networks:
      - externa
      - interna
    volumes:
      - ${nome_app}_avatars:/app/public/user-avatars
      - ${nome_app}_backgrounds:/app/public/project-background-images
      - ${nome_app}_attachments:/app/private/attachments
    environment:
      - BASE_URL=https://$url_planka
      - DEFAULT_ADMIN_NAME=$nome_adm_planka
      - DEFAULT_ADMIN_USERNAME=$user_adm_planka
      - DEFAULT_ADMIN_PASSWORD=$senha_adm_planka
      - DEFAULT_ADMIN_EMAIL=$email_adm_planka
      - SECRET_KEY=$secret_key
      - DATABASE_URL=postgresql://postgres:$postgres_password@postgres:5432/$nome_app
      - NODE_ENV=production
      - TLS_CERT_PATH=/certs/fullchain.pem
      - TLS_KEY_PATH=/certs/privkey.pem
      - SMTP_NAME=Planka
      - SMTP_FROM=Planka <$email_planka>
      - SMTP_HOST=$smtp_email_planka
      - SMTP_PORT=465
      - SMTP_SECURE=true
      - SMTP_USER=$email_planka
      - SMTP_PASSWORD=$senha_smtp_planka
    deploy:
      mode: replicated
      replicas: 1
      placement:
        constraints:
        - node.role == manager
      resources:
        limits:
          cpus: "1"
          memory: 1024M
EOL
if [ "$INSTALL_TYPE" = "TRADICIONAL" ]; then
cat >> $nome_app.yaml << EOL
      labels:
      - traefik.enable=true
      - traefik.http.routers.$nome_app.rule=Host(\`$url_planka\`)
      - traefik.http.routers.$nome_app.entrypoints=websecure
      - traefik.http.routers.$nome_app.priority=1
      - traefik.http.routers.$nome_app.tls.certresolver=letsencryptresolver
      - traefik.http.routers.$nome_app.tls=true
      - traefik.http.routers.$nome_app.service=$nome_app
      - traefik.http.services.$nome_app.loadbalancer.server.port=1337
      - traefik.http.services.$nome_app.loadbalancer.passHostHeader=1
EOL
fi
cat >> $nome_app.yaml << EOL

  ${nome_app}_redis:
    image: redis:7-alpine
    hostname: ${nome_app}_redis
    networks:
      - interna
    deploy:
      mode: replicated
      replicas: 1
      placement:
        constraints:
        - node.role == manager

networks:
  externa:
    external: true
  interna:
    external: true

volumes:
  ${nome_app}_avatars:
    external: true
    name: ${nome_app}_avatars
  ${nome_app}_backgrounds:
    external: true
    name: ${nome_app}_backgrounds
  ${nome_app}_attachments:
    external: true
    name: ${nome_app}_attachments

EOL


if [[ "$criar_portainer" == "0" ]]; then
    echo -e "XXX\n76\nCRIANDO STACK NO PORTAINER 3/3  \nXXX"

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
    sleep 5
echo -e "XXX\n77\nSEM ARQUIVO DE DADOS DO PORTAINER 3/3  \nXXX"
docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
sleep 5
    exit 1
fi

get_auth_token() {
    echo -e "XXX\n77\nAUTENTICANDO NO PORTAINER... 3/3  \nXXX"
    RESPONSE=$(curl -sS -X POST "https://$PORTAINER_URL/api/auth" \
        -H "Content-Type: application/json" \
        -d "{\"username\": \"$ADMIN_USERNAME\", \"password\": \"$ADMIN_PASSWORD\"}")
    TOKEN=$(echo "$RESPONSE" | jq -r '.jwt')
    if [ -z "$TOKEN" ] || [ "$TOKEN" = "null" ]; then
        echo -e "XXX\n77\nFALHA NA AUTENTICAÇÃO.. 3/3  \nXXX"
sleep 5
echo -e "XXX\n78\nREVERTENDO E CRIANDO STACK PELO SERVIDOR 3/3  \nXXX"
docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
sleep 5
        exit 1
    fi
 echo -e "XXX\n79\n[SUCESSO] AUTENTICAÇÃO OK 3/3  \nXXX"
}

get_endpoint_id() {
    echo -e "XXX\n80\n[INFO] OBTENDO ENDPOINTID 3/3  \nXXX"
    RESPONSE=$(curl -sS -X GET "https://$PORTAINER_URL/api/endpoints" \
        -H "Authorization: Bearer $TOKEN")
    ENDPOINT_ID=$(echo "$RESPONSE" | jq -r '.[0].Id')
    if [ -z "$ENDPOINT_ID" ] || [ "$ENDPOINT_ID" = "null" ]; then
        echo -e "XXX\n81\n[ERRO] ENDPOINTID NÃO ENCONTRADO 3/3  \nXXX"
        docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
        exit 1
    fi
     echo -e "XXX\n82\n[SUCESSO] ENDPOINTID OBTIDO: $ENDPOINT_ID  3/3  \nXXX"
}

get_swarm_id() {
    echo -e "XXX\n83\n[INFO] OBTENDO SWARMID  3/3  \nXXX"
    RESPONSE=$(curl -sS -X GET "https://$PORTAINER_URL/api/endpoints/$ENDPOINT_ID/docker/swarm" \
        -H "Authorization: Bearer $TOKEN")
    SWARM_ID=$(echo "$RESPONSE" | jq -r '.ID')
    if [ -z "$SWARM_ID" ] || [ "$SWARM_ID" = "null" ]; then
        echo -e "XXX\n84\n[ERRO] SWARMID NÃO ENCONTRADO 3/3  \nXXX"
        docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
        exit 1
    fi
    echo -e "XXX\n85\n[SUCESSO] SWARMID OBTIDO: $SWARM_ID  3/3  \nXXX"
}

create_stack() {
    echo -e "XXX\n86\n[INFO] VERIFICANDO SE YAML EXISTE 3/3  \nXXX"
    if [ ! -f "$STACK_FILE_PATH" ]; then
        echo -e "XXX\n87\n[ERRO] ARQUIVO $STACK_FILE_PATH NÃO ENCONTRADO 3/3  \nXXX"
        docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
        exit 1
    fi

     echo -e "XXX\n88\n[INFO] CRIANDO STACK $STACK_NAME NO PORTAINER 3/3  \nXXX"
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

    if [ "$http_code" -ne 200 ]; then
        echo -e "XXX\n89\n[ERRO] ERRO AO CRIAR STACK 3/3  \nXXX"
        docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
        exit 1
    fi

    echo -e "XXX\n90\n[SUCESSO] STACK $STACK_NAME  CRIADA COM SUCESSO 3/3  \nXXX"
}

get_auth_token || exit 1
get_endpoint_id || exit 1
get_swarm_id || exit 1
create_stack || exit 1



elif [[ "$criar_portainer" == "1" ]]; then
    echo "Criando a stack diretamente no Docker (não editável no Portainer)."
    docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
else
    echo -e "XXX\n91\n[ERRO] ERRO INESPERADO PARA CRIAR STACK NO PORTAINER 3/3  \nXXX"
    sleep 5
    echo -e "XXX\n92\nREVERTENDO E CRIANDO STACK PELO SERVIDOR 3/3  \nXXX"
docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
sleep 5

    exit 1
fi


echo -e "XXX\n95\nFINALIZANDO BUILD DO PLANKA 3/3  \nXXX"

sleep 12

echo -e "XXX\n100\nFINALIZANDO BUILD DO PLANKA 3/3 - CONCLUIDO  \nXXX"

sleep 3

}|whiptail --title "PLANKA - PROGRESSO DA INSTALAÇÃO" --gauge "$(_t "app.c.wait_items" "Aguarde a instalação dos ítens necessários")" 6 60 0


#######################################################
#
# VERIFICAÇÃO FINAL
#

if [ "$INSTALL_TYPE" = "TRADICIONAL" ]; then
    ip_servidor=$(curl -s --max-time 10 ipinfo.io/ip)
    dns_ip=$(timeout 10 nslookup "$url_planka" | grep "Address" | tail -n1 | awk '{print $2}' 2>/dev/null)

    if [[ "$dns_ip" != "$ip_servidor" ]]; then
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "Não foi possivel acessar o dominio do Planka ($url_planka). Verifique os apontamentos DNS. Pressione ENTER para voltar ao Menu Principal" 20 78
    else
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "Parabéns, Planka foi instalado com sucesso!\n\nAcesse: https://$url_planka\nUsuário: $user_adm_planka\nSenha: $senha_adm_planka\n\nPressione ENTER para voltar ao Menu Principal" 20 78
    fi
else
    if nslookup "$url_planka" >/dev/null 2>&1; then
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "Parabéns, Planka foi instalado com sucesso!\n\nAcesse: https://$url_planka\nUsuário: $user_adm_planka\nSenha: $senha_adm_planka\n\nPressione ENTER para voltar ao Menu Principal" 20 78
    else
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "AVISO: O domínio do Planka ($url_planka) não está resolvendo.\nVerifique a configuração do Cloudflare Tunnel.\n\nPressione ENTER para voltar ao Menu Principal" 20 78
    fi
fi

exit 0
