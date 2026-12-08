#!/usr/bin/bash
# ============================================================
# INSTALAÇÃO DO REACTIVE RESUME (Construtor de CV)
# ============================================================

RED='\033[0;31m'
NC='\033[0m'
msg() { echo -e "${RED}$1${NC}"; }

INSTALL_TYPE_FILE="/root/.cloudflared_config/installation_type"
if [ -f "$INSTALL_TYPE_FILE" ]; then INSTALL_TYPE=$(cat "$INSTALL_TYPE_FILE"); else INSTALL_TYPE="TRADICIONAL"; fi

if [ "$INSTALL_TYPE" = "CLOUDFLARE_TUNNEL" ]; then source "${SETUPMNO_CLOUDFLARE_CREDENTIALS_FILE:-/root/.cloudflared_config/cloudflare_credentials}"
else source "${SETUPMNO_TRADITIONAL_CREDENTIALS_FILE:-/root/.tradicional_config/tradicional_credentials}"; fi

while true; do
    opcao=$(whiptail --title "INSTALAÇÃO DO REACTIVE RESUME" --menu "$(_t "app.c.t_action" "O que deseja fazer?")" --fb 12 60 2 "1" "Instalar Reactive Resume" "2" "Sair" 3>&1 1>&2 2>&3)
    case $opcao in "1") break;; "2") exit 0;; *) msg "$(_t "app.c.opt_invalid" "Opção inválida")";; esac
done

while true; do
    url_rr=$(whiptail --title "1/4 - URL do Reactive Resume" --inputbox "Digite o domínio (ex: cv.dominio.com):" --fb 12 60 3>&1 1>&2 2>&3) ; saida=$?
    if [[ $saida -eq '0' ]]; then [[ -z $url_rr ]] && { msg "$(_t "app.c.req_link2" "Digite o link")"; continue; } || break
    else echo $url_rr; echo "saindo..." & exit 0; fi
done

while true; do
    criar_portainer=$(whiptail --title "2/4 - Criar Stack no Portainer?" --inputbox "$(_t "app.c.port_p3" "Digite 0 (Portainer) ou 1 (Docker):")" --fb 12 60 3>&1 1>&2 2>&3) ; saida=$?
    if [[ $saida -eq '0' ]]; then
        if [[ "$criar_portainer" != "0" && "$criar_portainer" != "1" ]]; then msg "$(_t "app.c.port_err4" "Digite 0 ou 1")"; continue; else break; fi
    else echo $criar_portainer; echo "saindo..." & exit 0; fi
done

# GERAR SEGREDOS
rr_db_pass=$(openssl rand -hex 16)
rr_auth_secret=$(openssl rand -hex 32)
rr_enc_secret=$(openssl rand -hex 32)
nome_principal="reactiveresume"
sufixo_app=$(date | md5sum | head -c7)
nome_app=$nome_principal$sufixo_app

# CRIAR USUARIO E BANCO NO POSTGRESQL COMPARTILHADO
container_id=$(docker ps -qf name=postgres)
docker exec $container_id psql -U postgres -d postgres -c "DROP DATABASE IF EXISTS reactiveresume;" >/dev/null 2>&1
docker exec $container_id psql -U postgres -d postgres -c "DROP USER IF EXISTS reactiveresume;" >/dev/null 2>&1
docker exec $container_id psql -U postgres -d postgres -c "CREATE USER reactiveresume WITH PASSWORD '${rr_db_pass}';" >/dev/null 2>&1
docker exec $container_id psql -U postgres -d postgres -c "CREATE DATABASE reactiveresume OWNER reactiveresume;" >/dev/null 2>&1
docker exec $container_id psql -U postgres -d postgres -c "GRANT ALL PRIVILEGES ON DATABASE reactiveresume TO reactiveresume;" >/dev/null 2>&1
docker exec $container_id psql -U postgres -d reactiveresume -c "GRANT ALL ON SCHEMA public TO reactiveresume;" >/dev/null 2>&1

clear
{ tput reset 2>/dev/null; exec 0</dev/tty 1>/dev/tty 2>&1; sleep 0.01; clear; } || true
whiptail --title "$(_t "app.c.t_data" "Dados Fornecidos")" \
    --msgbox "TIPO: $INSTALL_TYPE\n\n1) URL: $url_rr\n2) Portainer: $([ "$criar_portainer" == "0" ] && echo "0 (Editável)" || echo "1 (Docker)")\n\nCadastre-se na primeira visita.\n\nTecle Enter." --fb 12 70

while true; do
    { tput reset 2>/dev/null; exec 0</dev/tty 1>/dev/tty 2>&1; sleep 0.01; clear; } || true
    confirma1=$(whiptail --title "$(_t "app.c.t_confirm" "Confirmação")" --inputbox "$(_t "app.c.conf_p3" "Confirmar? (y/n):")" --fb 10 60 3>&1 1>&2 2>&3)
    if [[ $confirma1 =~ ^[yY]$ ]]; then break; elif [[ $confirma1 =~ ^[nN]$ ]]; then exit 0; else msg "$(_t "app.c.yn_err3" "Use 'y' ou 'n'")"; fi
done

export NEWT_COLORS='root=,white window=,black border=white,black textbox=white,black button=black,white'
[ -f /root/SetupLowCodeMno/i18n.sh ] && [ ! -L /root/SetupLowCodeMno/i18n.sh ] && { . /root/SetupLowCodeMno/i18n.sh; setupmno_i18n_load; } || true
_t() { local k="$1" d="$2"; shift 2 || true; if declare -F setupmno_t >/dev/null 2>&1; then local v; v=$(setupmno_t "$k" "$@"); [ "$v" != "$k" ] && { printf '%s' "$v"; return; }; fi; [ "$#" -gt 0 ] && printf -- "$d" "$@" || printf '%s' "$d"; }

clear
{
echo -e "XXX\n5\nCONFIGURANDO... \nXXX"

if [ "$INSTALL_TYPE" = "TRADICIONAL" ]; then
    DOMINIO_PRINCIPAL="${SETUPMNO_SELECTED_ROOT_DOMAIN:-${SETUPMNO_DOMAIN_ROOT:-${CLOUDFLARE_ZONE_NAME:-}}}"
    EXISTING_RECORDS=$(curl -s -X GET "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records?name=${url_rr}" \
        -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" -H "Content-Type: application/json")
    COUNT=$(echo "$EXISTING_RECORDS" | jq '.result | length')
    if [[ "$COUNT" -gt 0 ]]; then
        echo "$EXISTING_RECORDS" | jq -r '.result[].id' | while read -r REC_ID; do
            [[ -z "$REC_ID" ]] && continue
            curl -s -X DELETE "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records/${REC_ID}" \
                -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" -H "Content-Type: application/json" >/dev/null 2>&1
        done
    fi
    curl -s -X POST "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records" \
        -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" -H "Content-Type: application/json" \
        --data '{"type":"CNAME","name":"'${url_rr}'","content":"'${nome_servidor}'.'${DOMINIO_PRINCIPAL}'","ttl":1,"proxied":false}' >/dev/null 2>&1

elif [ "$INSTALL_TYPE" = "CLOUDFLARE_TUNNEL" ]; then
    DOMINIO_PRINCIPAL="${SETUPMNO_SELECTED_ROOT_DOMAIN:-${SETUPMNO_DOMAIN_ROOT:-${CLOUDFLARE_ZONE_NAME:-}}}"
    EXISTING_RECORDS=$(curl -s -X GET "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records?name=${url_rr}" \
        -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" -H "Content-Type: application/json")
    COUNT=$(echo "$EXISTING_RECORDS" | jq '.result | length')
    if [[ "$COUNT" -gt 0 ]]; then
        echo "$EXISTING_RECORDS" | jq -r '.result[].id' | while read -r REC_ID; do
            [[ -z "$REC_ID" ]] && continue
            curl -s -X DELETE "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records/${REC_ID}" \
                -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" -H "Content-Type: application/json" >/dev/null 2>&1
        done
    fi
    curl -s -X POST "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records" \
        -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" -H "Content-Type: application/json" \
        --data "{\"type\":\"CNAME\",\"name\":\"${url_rr}\",\"content\":\"${TUNNEL_ID}.cfargotunnel.com\",\"ttl\":1,\"proxied\":true}" >/dev/null 2>&1

    NEW_SERVICE="http://${nome_app}:3000"
    TIMESTAMP=$(date -u +%Y%m%dT%H%M%SZ)
    TMPDIR=$(mktemp -d)
    BACKUP_RAW="$TMPDIR/backup_raw.$TIMESTAMP.json"
    TO_PUT="$TMPDIR/to_put.$TIMESTAMP.json"
    curl -sS -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
        "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/cfd_tunnel/$TUNNEL_ID/configurations" | jq '.' > "$BACKUP_RAW"
    jq --arg host "$url_rr" --arg service "$NEW_SERVICE" '
        (.result.config // {}) as $cfg | ($cfg.ingress // []) as $ing | ($ing | map(select(.service != "http_status:404"))) as $clean | ($clean | map(select(.hostname != $host))) as $filtered | ($filtered + [ { hostname: $host, service: $service, originRequest: { noTlsVerify: true, httpHostHeader: $host } } ]) as $merged | ($merged + [{ service: "http_status:404" }]) as $final_ing | ($cfg + { ingress: $final_ing }) as $newcfg | { config: $newcfg }
    ' "$BACKUP_RAW" > "$TO_PUT"
    curl -sS -X PUT "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/cfd_tunnel/$TUNNEL_ID/configurations" \
        -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" -H "Content-Type: application/json" --data-binary @"$TO_PUT" >/dev/null 2>&1
    rm -rf "$TMPDIR"
fi

echo -e "XXX\n50\nCRIANDO STACK... \nXXX"

cd
cd

# Redis dedicado
cat > ${nome_app}-redis.yaml << EOL

version: '3.7'
services:
    ${nome_app}_redis:
        image: redis:7-alpine
        command: redis-server --maxmemory 256mb --maxmemory-policy allkeys-lru
        hostname: ${nome_app}_redis
        networks:
            - interna
        volumes:
            - ${nome_app}_redis_data:/data
        deploy:
            placement:
                constraints: [node.role == manager]
volumes:
    ${nome_app}_redis_data:
networks:
    interna:
        external: true
        name: interna
EOL

cat > $nome_app.yaml << EOL

version: "3.7"
services:
  ${nome_app}:
    image: amruthpillai/reactive-resume:latest
    hostname: ${nome_app}
    networks:
      - externa
      - interna
    environment:
      - APP_URL=https://${url_rr}
      - DATABASE_URL=postgres://reactiveresume:${rr_db_pass}@postgres:5432/reactiveresume
      - AUTH_SECRET=${rr_auth_secret}
      - ENCRYPTION_SECRET=${rr_enc_secret}
      - REDIS_URL=redis://${nome_app}_redis:6379
      - FLAG_DISABLE_SIGNUPS=false
      - FLAG_DISABLE_IMAGE_PROCESSING=false
    volumes:
      - ${nome_app}_data:/app/data
    ports:
      - "3100:3000"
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
      - traefik.docker.network=externa
      - traefik.http.routers.${nome_app}.rule=Host(\`${url_rr}\`)
      - traefik.http.routers.${nome_app}.entrypoints=websecure
      - traefik.http.routers.${nome_app}.priority=1
      - traefik.http.routers.${nome_app}.tls.certresolver=letsencryptresolver
      - traefik.http.routers.${nome_app}.tls=true
      - traefik.http.routers.${nome_app}.service=${nome_app}
      - traefik.http.services.${nome_app}.loadbalancer.server.port=3000
EOL
fi

cat >> $nome_app.yaml << EOL

networks:
  externa:
    external: true
  interna:
    external: true

volumes:
  ${nome_app}_data:
    external: true
    name: ${nome_app}_data
EOL

# Criar volumes externos
docker volume create ${nome_app}_data >/dev/null 2>&1

# DEPLOY
if [[ "$criar_portainer" == "0" ]]; then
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
    else
        docker stack deploy --prune --resolve-image always -c ${nome_app}-redis.yaml ${nome_app}-redis >/dev/null 2>&1
        docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
        exit 1
    fi
    get_auth_token() {
        RESPONSE=$(curl -sS -X POST "https://$PORTAINER_URL/api/auth" -H "Content-Type: application/json" -d "{\"username\": \"$ADMIN_USERNAME\", \"password\": \"$ADMIN_PASSWORD\"}")
        TOKEN=$(echo "$RESPONSE" | jq -r '.jwt')
        if [ -z "$TOKEN" ] || [ "$TOKEN" = "null" ]; then
            docker stack deploy --prune --resolve-image always -c ${nome_app}-redis.yaml ${nome_app}-redis >/dev/null 2>&1
            docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
            exit 1
        fi
    }
    get_endpoint_id() {
        RESPONSE=$(curl -sS -X GET "https://$PORTAINER_URL/api/endpoints" -H "Authorization: Bearer $TOKEN")
        ENDPOINT_ID=$(echo "$RESPONSE" | jq -r '.[0].Id')
        if [ -z "$ENDPOINT_ID" ] || [ "$ENDPOINT_ID" = "null" ]; then
            docker stack deploy --prune --resolve-image always -c ${nome_app}-redis.yaml ${nome_app}-redis >/dev/null 2>&1
            docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
            exit 1
        fi
    }
    get_swarm_id() {
        RESPONSE=$(curl -sS -X GET "https://$PORTAINER_URL/api/endpoints/$ENDPOINT_ID/docker/swarm" -H "Authorization: Bearer $TOKEN")
        SWARM_ID=$(echo "$RESPONSE" | jq -r '.ID')
        if [ -z "$SWARM_ID" ] || [ "$SWARM_ID" = "null" ]; then
            docker stack deploy --prune --resolve-image always -c ${nome_app}-redis.yaml ${nome_app}-redis >/dev/null 2>&1
            docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
            exit 1
        fi
    }
    create_stack_redis() {
        REDIS_STACK_FILE_PATH="/root/${nome_app}-redis.yaml"
        if [ ! -f "$REDIS_STACK_FILE_PATH" ]; then docker stack deploy --prune --resolve-image always -c ${nome_app}-redis.yaml ${nome_app}-redis >/dev/null 2>&1; exit 1; fi
        response_output=$(mktemp); erro_output=$(mktemp)
        http_code=$(curl -s -o "$response_output" -w "%{http_code}"  -X POST -H "Authorization: Bearer $TOKEN" -F "Name=${nome_app}-redis" -F "file=@$REDIS_STACK_FILE_PATH" -F "SwarmID=$SWARM_ID" -F "endpointId=$ENDPOINT_ID" "https://$PORTAINER_URL/api/stacks/create/swarm/file" 2> "$erro_output")
        response=$(cat "$response_output"); rm -f "$response_output" "$erro_output"
        if [ "$http_code" -ne 200 ]; then docker stack deploy --prune --resolve-image always -c ${nome_app}-redis.yaml ${nome_app}-redis >/dev/null 2>&1; exit 1; fi
    }
    create_stack() {
        STACK_FILE_PATH="/root/$nome_app.yaml"
        if [ ! -f "$STACK_FILE_PATH" ]; then docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1; exit 1; fi
        response_output=$(mktemp); erro_output=$(mktemp)
        http_code=$(curl -s -o "$response_output" -w "%{http_code}"  -X POST -H "Authorization: Bearer $TOKEN" -F "Name=$nome_app" -F "file=@$STACK_FILE_PATH" -F "SwarmID=$SWARM_ID" -F "endpointId=$ENDPOINT_ID" "https://$PORTAINER_URL/api/stacks/create/swarm/file" 2> "$erro_output")
        response=$(cat "$response_output"); rm -f "$response_output" "$erro_output"
        if [ "$http_code" -ne 200 ]; then docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1; exit 1; fi
    }
    get_auth_token || exit 1; get_endpoint_id || exit 1; get_swarm_id || exit 1
    create_stack_redis || exit 1
    sleep 5
    create_stack || exit 1
elif [[ "$criar_portainer" == "1" ]]; then
    docker stack deploy --prune --resolve-image always -c ${nome_app}-redis.yaml ${nome_app}-redis >/dev/null 2>&1
    sleep 5
    docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
else
    docker stack deploy --prune --resolve-image always -c ${nome_app}-redis.yaml ${nome_app}-redis >/dev/null 2>&1
    sleep 5
    docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
    exit 1
fi

echo -e "XXX\n90\nFINALIZANDO... \nXXX"; sleep 15
echo -e "XXX\n100\nCONCLUÍDO! \nXXX"; sleep 3

}|whiptail --title "REACTIVE RESUME - INSTALAÇÃO" --gauge "$(_t "app.c.wait_short" "Aguarde...")" 6 60 0

if [ "$INSTALL_TYPE" = "TRADICIONAL" ]; then
    ip_servidor=$(curl -s --max-time 10 ipinfo.io/ip)
    dns_ip=$(timeout 10 nslookup "$url_rr" | grep "Address" | tail -n1 | awk '{print $2}' 2>/dev/null)
    if [[ "$dns_ip" != "$ip_servidor" ]]; then
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "Não foi possível acessar $url_rr. Verifique o DNS.\n\nPressione ENTER." 20 78
    else
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "Reactive Resume instalado!\n\nAcesse: https://$url_rr\n\nCadastre-se na primeira visita.\n\nPressione ENTER." 20 78
    fi
else
    if nslookup "$url_rr" >/dev/null 2>&1; then
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "Reactive Resume instalado!\n\nAcesse: https://$url_rr\n\nCadastre-se na primeira visita.\n\nPressione ENTER." 20 78
    else
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "AVISO: $url_rr não está resolvendo.\nVerifique o Cloudflare Tunnel.\n\nPressione ENTER." 20 78
    fi
fi

exit 0
