#!/usr/bin/bash

# ==============================================================================
# Setup MNO - Funções de Gerenciamento e Prontidão do MySQL 8.4
# ==============================================================================
setupmno_mysql84_service_exists() {
    docker service inspect mysql84_mysql84 >/dev/null 2>&1 || [ -n "$(docker ps -qf name=mysql84 2>/dev/null | head -n1)" ]
}

setupmno_mysql84_wait_ready() {
    local yaml_file="${1:-/root/mysql84.yaml}"
    local progress_mode="${2:-silent}"
    local attempt auth_err percent elapsed

    MYSQL84_CONTAINER_ID=""
    MYSQL84_ROOT_PASSWORD=""

    if [ "$progress_mode" = "progress" ]; then
        printf 'XXX\n5\nPreparando a validação do MySQL 8.4...\nXXX\n'
    fi

    # 1. Obter a senha: tenta pelo yaml_file
    if [ -s "$yaml_file" ]; then
        MYSQL84_ROOT_PASSWORD=$(grep -oP '(?<=MYSQL_ROOT_PASSWORD=).+' "$yaml_file" 2>/dev/null | tr -d '\r\n ' || true)
    fi

    # 2. Aguarda o container do MySQL 8.4 aparecer no Docker Swarm
    for attempt in $(seq 1 60); do
        MYSQL84_CONTAINER_ID=$(docker ps -qf name=mysql84 2>/dev/null | head -n1)
        [ -n "$MYSQL84_CONTAINER_ID" ] && break
        if [ "$progress_mode" = "progress" ]; then
            percent=$((5 + (attempt * 20 / 60)))
            printf 'XXX\n%s\nAguardando o container do MySQL 8.4 iniciar... (%ss)\nXXX\n' "$percent" "$((attempt * 2))"
        fi
        sleep 2
    done

    [ -n "$MYSQL84_CONTAINER_ID" ] || return 64

    # Se a senha não veio do yaml, tenta inspecionar o container
    if [ -z "$MYSQL84_ROOT_PASSWORD" ]; then
        MYSQL84_ROOT_PASSWORD=$(docker inspect "$MYSQL84_CONTAINER_ID" --format '{{range .Config.Env}}{{println .}}{{end}}' 2>/dev/null | grep '^MYSQL_ROOT_PASSWORD=' | cut -d= -f2- | tr -d '\r\n ')
    fi

    [ -n "$MYSQL84_ROOT_PASSWORD" ] || return 66

    # 3. Aguardar o MySQL aceitar conexões autenticadas (até 3 minutos)
    local access_denied_consecutive=0
    local last_err=""
    for attempt in $(seq 1 60); do
        MYSQL84_CONTAINER_ID=$(docker ps -qf name=mysql84 2>/dev/null | head -n1)
        if [ -n "$MYSQL84_CONTAINER_ID" ]; then
            auth_err=$(docker exec -e MYSQL_PWD="$MYSQL84_ROOT_PASSWORD" "$MYSQL84_CONTAINER_ID" \
                mysql -uroot --batch --skip-column-names -e "SELECT 1" \
                2>&1) || true
            last_err="$auth_err"
            if [ "$auth_err" = "1" ]; then
                if [ "$progress_mode" = "progress" ]; then
                    printf 'XXX\n100\nMySQL 8.4 pronto e autenticado com sucesso!\nXXX\n'
                    sleep 1
                fi
                return 0
            fi
            if echo "$auth_err" | grep -qi "Access denied"; then
                access_denied_consecutive=$((access_denied_consecutive + 1))
                # Somente decreta conflito real se houver pelo menos 8 falhas consecutivas de "Access denied" (24s)
                # para tolerar a fase de inicialização temporária do Percona/MySQL 8.4 sem falsos positivos
                if [ "$access_denied_consecutive" -ge 8 ]; then
                    return 68
                fi
            else
                access_denied_consecutive=0
            fi
        fi

        if [ "$progress_mode" = "progress" ]; then
            percent=$((25 + (attempt * 70 / 60)))
            elapsed=$((attempt * 3))
            printf 'XXX\n%s\nMySQL 8.4 iniciando. Validando conexao autenticada... (%ss)\nXXX\n' "$percent" "$elapsed"
        fi
        sleep 3
    done

    if echo "$last_err" | grep -qi "Access denied"; then
        return 68
    fi

    return 67
}

setupmno_mysql84_require_ready() {
    local yaml_file="${1:-/root/mysql84.yaml}"
    local status message gauge_pid

    exec 9> >(whiptail --title "$(_t "app.c.mysql84_init_t" "INICIALIZANDO MYSQL 8.4")" --gauge \
        "$(_t "app.c.mysql84_init_g" "O MySQL 8.4 está iniciando. Aguarde a validação da conexão...")" \
        8 76 0)
    gauge_pid=$!

    setupmno_mysql84_wait_ready "$yaml_file" progress >&9
    status=$?

    exec 9>&-
    [ -n "$gauge_pid" ] && wait "$gauge_pid" 2>/dev/null || true

    [ "$status" -eq 0 ] && return 0

    case "$status" in
        64) message="O container do MySQL 8.4 não foi encontrado após 2 minutos." ;;
        65) message="O arquivo de configuração /root/mysql84.yaml não foi encontrado." ;;
        66) message="A senha do MySQL 8.4 não pôde ser recuperada com segurança." ;;
        68)
            {
              tput reset 2>/dev/null
              exec 0</dev/tty 1>/dev/tty 2>&1
              sleep 0.01
              clear
            } || true
            if whiptail --title "$(_t "app.m7.mysql84_1045_t" "CONFLITO DE SENHA MYSQL 8.4 (ERRO 1045)")" \
                --yesno "$(_t "app.m7.mysql84_1045_m" "O MySQL 8.4 rejeitou a senha informada (Access Denied).\n\nIsso ocorre quando o volume 'mysql84_mysql84_data' já existia no servidor com uma senha antiga diferente do arquivo /root/mysql84.yaml.\n\nDeseja que o instalador reinicialize o volume do MySQL 8.4 do zero com uma nova senha agora?\n\n[SIM] Recriar MySQL 8.4 limpo e continuar a instalação\n[NÃO] Cancelar a instalação para preservar os dados existentes")" 16 76; then
                docker stack rm mysql84 >/dev/null 2>&1 || true
                sleep 5
                docker volume rm -f mysql84_mysql84_data >/dev/null 2>&1 || true
                local nova_senha
                nova_senha=$(openssl rand -hex 8)
                MYSQL84_ROOT_PASSWORD="$nova_senha"
                senha_mysql="$nova_senha"
                cat > /root/mysql84.yaml << EOL
version: '3.7'
services:
    mysql84:
        image: percona/percona-server:8.4
        environment:
            - MYSQL_ROOT_PASSWORD=$nova_senha
            - TZ=America/Fortaleza
        networks:
            - externa
            - interna
        volumes:
            - mysql84_data:/var/lib/mysql
        deploy:
            placement:
                constraints: [node.role == manager]
        command:
            - --character-set-server=utf8mb4
            - --collation-server=utf8mb4_general_ci
            - --sql-mode=
            - --mysql-native-password=ON
            - --port=3306
            - --max-allowed-packet=512MB
volumes:
    mysql84_data:
networks:
    externa:
        external: true
    interna:
        external: true
EOL
                docker stack deploy --prune --resolve-image always -c /root/mysql84.yaml mysql84 >/dev/null 2>&1
                exec 9> >(whiptail --title "$(_t "app.c.mysql84_reinit_t" "REINICIANDO MYSQL 8.4 LIMPO")" --gauge \
                    "$(_t "app.c.mysql84_reinit_g" "Recriando o MySQL 8.4 limpo do zero. Aguarde a validação...")" \
                    8 76 0)
                gauge_pid=$!
                setupmno_mysql84_wait_ready "$yaml_file" progress >&9
                status=$?
                exec 9>&-
                [ -n "$gauge_pid" ] && wait "$gauge_pid" 2>/dev/null || true
                [ "$status" -eq 0 ] && return 0
                message="Falha ao tentar inicializar o MySQL 8.4 mesmo após a recriação do volume."
            else
                message="$(_t "app.m7.mysql84_cancel" "Instalação cancelada pelo usuário para preservar o volume 'mysql84_mysql84_data'.")"
            fi
            ;;
        *)  message="O MySQL 8.4 não aceitou conexão autenticada dentro do tempo limite de 3 minutos." ;;
    esac

    whiptail --title "$(_t "app.c.mysql84_err_t" "ERRO CRÍTICO MYSQL 8.4")" --msgbox \
        "$message\n\nA instalação foi interrompida para proteger seu servidor." \
        16 78 1>&2
    return "$status"
}

setupmno_mysql84_create_database() {
    local database_name="$1"
    local check

    [[ "$database_name" =~ ^[A-Za-z0-9_]+$ ]] || return 69
    [ -n "$MYSQL84_CONTAINER_ID" ] || return 70
    [ -n "$MYSQL84_ROOT_PASSWORD" ] || return 71

    # Executar CREATE DATABASE
    docker exec -e MYSQL_PWD="$MYSQL84_ROOT_PASSWORD" "$MYSQL84_CONTAINER_ID" \
        mysql -uroot -e "CREATE DATABASE IF NOT EXISTS \`$database_name\`;" >/dev/null 2>&1

    # Verificar se realmente foi criado
    check=$(docker exec -e MYSQL_PWD="$MYSQL84_ROOT_PASSWORD" "$MYSQL84_CONTAINER_ID" \
        mysql -uroot --batch --skip-column-names -e "SHOW DATABASES LIKE '$database_name';" 2>/dev/null | tr -d '\r\n ' || true)

    if [ "$check" = "$database_name" ]; then
        return 0
    else
        return 72
    fi
}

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
    [ -f /root/SetupLowCodeMno/cloudflare_app_guard.sh ] && . /root/SetupLowCodeMno/cloudflare_app_guard.sh
else
    if [ -f "${SETUPMNO_TRADITIONAL_CREDENTIALS_FILE:-/root/.tradicional_config/tradicional_credentials}" ]; then
        source "${SETUPMNO_TRADITIONAL_CREDENTIALS_FILE:-/root/.tradicional_config/tradicional_credentials}"
    fi
fi

function msg() {
                msg=$1
                whiptail --title "$(_t "app.m7p.title" "MAUTIC 7 PADRÃO: AUTOMAÇÃO DE MARKETING")" --msgbox "$msg" --fb 10 70;
        }

  while true; do
CHOICE=$(
whiptail --title "$(_t "app.m7p.title" "MAUTIC 7 PADRÃO: AUTOMAÇÃO DE MARKETING")" --menu "Aperte ENTER para iniciar a instalação do MAUTIC 7 PADRÃO ou selecione SAIR (Utilize setas e Enter)\n\nTIPO DE INSTALAÇÃO DETECTADO: $INSTALL_TYPE\n\nINSTRUÇÕES:\nAntes de prosseguir, verifique os registros DNS conforme seu tipo de instalação:" 20 70 2 \
        "1)" "$(_t "app.c.continue" "CONTINUAR")"   \
        "2)" "$(_t "app.c.exit" "SAIR")"  3>&2 2>&1 1>&3
)

case $CHOICE in
        "1)")
                clear
        break
        ;;

        "2)")
      #  sleep 1
        cd /
        cd
        exit 0
        ;;
esac
done


  while true ; do
                url_mautic=$(whiptail --title "$(_t "app.m7.t_url" "URL do Mautic")" --inputbox "$(_t "app.m7.p_url" "Digite o Link do Mautic (ex: mkt.seudominio.com):")" --fb 12 60 3>&1 1>&2 2>&3) ; saida=$?
                if [[ $saida -eq '0' ]] ; then
                        if [[ -z $url_mautic ]] ; then msg "Digite o link do Mautic, para poder continuar" ; continue ; fi
                        # Proteção de rotas Cloudflare Route Guard
                        if [ "$INSTALL_TYPE" = "CLOUDFLARE_TUNNEL" ] && declare -F setupmno_guard_route >/dev/null 2>&1; then
                            setupmno_guard_route "$url_mautic"
                            guard_res=$?
                            if [ "$guard_res" -eq 20 ]; then
                                continue
                            elif [ "$guard_res" -ne 0 ]; then
                                exit 0
                            fi
                        fi
                        break
                else
                        echo $url_mautic ; echo "saindo..."  &  exit 0 ;
                fi
        done



# Perguntar ao usuário se deseja criar a stack no Portainer

 while true ; do
                criar_portainer=$(whiptail --title "$(_t "app.c.t_portainer" "Criar Stack no Portainer? - 0 ou 1")" --inputbox "$(_t "app.c.port_p1" "Digite 0 para poder editar stack no portainer ou 1 para não poder editar")" --fb 12 60 3>&1 1>&2 2>&3) ; saida=$?
                if [[ $saida -eq '0' ]] ; then
                #       if [[ -z $senhamautic ]] ; then msg "Digite a senha do Mautic, para poder continuar" ; continue ; else break; fi
                if [[ "$criar_portainer" != "0" && "$criar_portainer" != "1" ]] ; then msg "$(_t "app.c.port_err1" "Digite apenas o número 0 ou o número 1, para poder continuar. Digite 0 para poder editar stack no portainer ou 1 para não poder editar")" ; continue ; else break; fi
    else
                        echo $criar_portainer ; echo "saindo..."  &  exit 0 ;
                fi
        done



# FIM DE PERGUNTAS PARA VARIAVEIS
#
#########################################################
#
# VERIFICAÇÃO DE DADOS
#


nome_principal="mautic"  #nome do app
sufixo_app=$(date | md5sum | head -c7)
nome_app=$nome_principal$sufixo_app
mysql_container=$(docker ps -qf name=mysql84 2>/dev/null | head -n1)

if [[ -z "$mysql_container" ]]; then
    # Verificar se já existe arquivo /root/mysql84.yaml com senha válida
    senha_mysql=""
    if [ -f /root/mysql84.yaml ]; then
        senha_mysql=$(grep -oP '(?<=MYSQL_ROOT_PASSWORD=).+' /root/mysql84.yaml 2>/dev/null | tr -d '\r\n ' || true)
    fi

    # Verificar se existe volume de dados órfão mysql84_mysql84_data
    volume_existe=$(docker volume ls -q -f name=^mysql84_mysql84_data$ 2>/dev/null || true)

    if [ -n "$volume_existe" ]; then
        if [ -z "$senha_mysql" ]; then
            # Volume existe mas não há arquivo de senha: volume órfão sem senha conhecida!
            {
              tput reset 2>/dev/null
              exec 0</dev/tty 1>/dev/tty 2>&1
              sleep 0.01
              clear
            } || true
            if whiptail --title "$(_t "app.m7.mysql84_orphan_t" "VOLUME MYSQL 8.4 ÓRFÃO DETECTADO")" \
                --yesno "$(_t "app.m7.mysql84_orphan_m" "Foi detectado um volume de dados antigo ('mysql84_mysql84_data') sem o arquivo de credenciais (/root/mysql84.yaml).\n\nPara que a nova instalação funcione corretamente, o volume precisa ser reinicializado.\n\nDeseja limpar o volume antigo e iniciar do zero?\n\n[SIM] Limpar volume antigo e instalar do zero\n[NÃO] Cancelar instalação para preservar dados")" 15 74; then
                docker volume rm -f mysql84_mysql84_data >/dev/null 2>&1 || true
                senha_mysql=$(openssl rand -hex 8)
            else
                whiptail --title "$(_t "app.c.t_cancelled" "INSTALAÇÃO CANCELADA")" --msgbox "$(_t "app.m7.mysql84_cancel" "Instalação cancelada pelo usuário para preservar o volume 'mysql84_mysql84_data'.")" 10 60
                exit 1
            fi
        fi
        # Se senha_mysql já existia em /root/mysql84.yaml, preservamos a senha para reconectar ao volume
    else
        # Se não há volume nem senha, gera uma nova senha segura
        if [ -z "$senha_mysql" ]; then
            senha_mysql=$(openssl rand -hex 8)
        fi
    fi

    cd /root || cd ~

    cat > /root/mysql84.yaml << EOL
version: '3.7'
services:
    mysql84:
        image: percona/percona-server:8.4
        environment:
            - MYSQL_ROOT_PASSWORD=$senha_mysql
            - TZ=America/Fortaleza
        networks:
            - externa
            - interna
        volumes:
            - mysql84_data:/var/lib/mysql
        deploy:
            placement:
                constraints: [node.role == manager]
        command:
            - --character-set-server=utf8mb4
            - --collation-server=utf8mb4_general_ci
            - --sql-mode=
            - --mysql-native-password=ON       # <<< substitui default-authentication-plugin
            - --port=3306
            - --max-allowed-packet=512MB
volumes:
    mysql84_data:
networks:
    externa:
        external: true
    interna:
        external: true

EOL

#docker stack deploy --prune --resolve-image always -c mysql84.yaml mysql84 >/dev/null 2>&1

if [[ "$criar_portainer" == "0" ]]; then

{
  tput reset 2>/dev/null         # Reinicia o terminal de forma segura
  exec 0</dev/tty 1>/dev/tty 2>&1 # Força redirecionamentos explícitos
  sleep 0.01                     # Pausa microscópica para sincronia
  clear                          # Limpeza final antes do whiptail
} || true

export NEWT_COLORS='
#root=,white
#window=,black
#border=white,black
#textbox=white,black
#button=black,white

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

clear
{




    # A stack será criada no Portainer
    echo -e "XXX\n6\nCRIANDO STACK NO PORTAINER 3/4  \nXXX"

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
STACK_NAME=mysql84
STACK_FILE_PATH="/root/mysql84.yaml"

else
   # echo "Erro: Arquivo de dados não encontrado em $dados_file."
    sleep 5
echo -e "XXX\n7\nSEM ARQUIVO DE DADOS DO PORTAINER 3/4  \nXXX"
docker stack deploy --prune --resolve-image always -c mysql84.yaml mysql84 >/dev/null 2>&1
sleep 5
    exit 1
fi

# Função para autenticação
get_auth_token() {
    #echo "[INFO] Autenticando no Portainer..."
    echo -e "XXX\n8\nAUTENTICANDO NO PORTAINER... 3/4  \nXXX"
    RESPONSE=$(curl -sS -X POST "https://$PORTAINER_URL/api/auth" \
        -H "Content-Type: application/json" \
        -d "{\"username\": \"$ADMIN_USERNAME\", \"password\": \"$ADMIN_PASSWORD\"}")
    TOKEN=$(echo "$RESPONSE" | jq -r '.jwt')
    if [ -z "$TOKEN" ] || [ "$TOKEN" = "null" ]; then
        # echo "[ERRO] Falha na autenticação."
        echo -e "XXX\n9\nFALHA NA AUTENTICAÇÃO.. 3/4  \nXXX"
sleep 5
echo -e "XXX\n78\nREVERTENDO E CRIANDO STACK PELO SERVIDOR 3/4  \nXXX"
docker stack deploy --prune --resolve-image always -c mysql84.yaml mysql84 >/dev/null 2>&1
sleep 5
        exit 1
    fi
  #  echo "[SUCESSO] Autenticação realizada com sucesso. Token obtido."
 echo -e "XXX\n10\n[SUCESSO] AUTENTICAÇÃO OK 3/4  \nXXX"
}

# Função para obter o EndpointID
get_endpoint_id() {
   # echo "[INFO] Obtendo EndpointID..."
    echo -e "XXX\n11\n[INFO] OBTENDO ENDPOINTID 3/4  \nXXX"
    RESPONSE=$(curl -sS -X GET "https://$PORTAINER_URL/api/endpoints" \
        -H "Authorization: Bearer $TOKEN")
    ENDPOINT_ID=$(echo "$RESPONSE" | jq -r '.[0].Id')
    if [ -z "$ENDPOINT_ID" ] || [ "$ENDPOINT_ID" = "null" ]; then
        # echo "[ERRO] EndpointID não encontrado! Resposta: $RESPONSE"
        echo -e "XXX\n12\n[ERRO] ENDPOINTID NÃO ENCONTRADO 3/4  \nXXX"
        docker stack deploy --prune --resolve-image always -c mysql84.yaml mysql84 >/dev/null 2>&1
        exit 1
    fi
     echo -e "XXX\n13\n[SUCESSO] ENDPOINTID OBTIDO: $ENDPOINT_ID  3/4  \nXXX"
    #echo "[SUCESSO] EndpointID obtido: $ENDPOINT_ID"
}

# Função para obter o SwarmID
get_swarm_id() {
   # echo "[INFO] Obtendo SwarmID..."
    echo -e "XXX\n14\n[INFO] OBTENDO SWARMID  3/4  \nXXX"
    RESPONSE=$(curl -sS -X GET "https://$PORTAINER_URL/api/endpoints/$ENDPOINT_ID/docker/swarm" \
        -H "Authorization: Bearer $TOKEN")
    SWARM_ID=$(echo "$RESPONSE" | jq -r '.ID')
    if [ -z "$SWARM_ID" ] || [ "$SWARM_ID" = "null" ]; then
        #echo "[ERRO] SwarmID não encontrado! Resposta: $RESPONSE"
        echo -e "XXX\n15\n[ERRO] SWARMID NÃO ENCONTRADO 3/4  \nXXX"
        docker stack deploy --prune --resolve-image always -c mysql84.yaml mysql84 >/dev/null 2>&1
        exit 1
    fi
    #echo "[SUCESSO] SwarmID obtido: $SWARM_ID"
    echo -e "XXX\n16\n[SUCESSO] SWARMID OBTIDO: $SWARM_ID  3/4  \nXXX"
}

# Função para criar a stack
create_stack() {
    ##echo "[INFO] Verificando existência do arquivo YAML..."
    echo -e "XXX\n17\n[INFO] VERIFICANDO SE YAML EXISTE 3/4  \nXXX"
    if [ ! -f "$STACK_FILE_PATH" ]; then
        #echo "[ERRO] Arquivo $STACK_FILE_PATH não encontrado!"
        echo -e "XXX\n18\n[ERRO] ARQUIVO $STACK_FILE_PATH NÃO ENCONTRADO 3/4  \nXXX"
        docker stack deploy --prune --resolve-image always -c mysql84.yaml mysql84 >/dev/null 2>&1
        exit 1
    fi

    #echo "[INFO] Criando stack '$STACK_NAME' no Portainer..."
     echo -e "XXX\n19\n[INFO] CRIANDO STACK $STACK_NAME NO PORTAINER 3/4  \nXXX"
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
        echo -e "XXX\n20\n[ERRO] ERRO AO CRIAR STACK 3/4  \nXXX"
        docker stack deploy --prune --resolve-image always -c mysql84.yaml mysql84 >/dev/null 2>&1
        exit 1
    fi

   # echo "[SUCESSO] Stack '$STACK_NAME' criada com sucesso!"
    echo -e "XXX\n21\n[SUCESSO] STACK $STACK_NAME  CRIADA COM SUCESSO 3/4  \nXXX"
}

# Fluxo de execução principal
# echo "[INFO] Iniciando processo de criação da stack..."
get_auth_token || exit 1
get_endpoint_id || exit 1
get_swarm_id || exit 1
create_stack || exit 1
# echo "[SUCESSO] Processo concluído."

}|whiptail --title "$(_t "app.c.mysql_t_stack" "CRIANDO STACK MYSQL")" --gauge "$(_t "app.c.wait_items" "Aguarde a instalação dos ítens necessários")" 6 60 0

elif [[ "$criar_portainer" == "1" ]]; then
    # A stack será criada diretamente no Docker
    echo -e "XXX\n22\nCRIANDO STACK NO DOCKER SWARM 3/4  \nXXX"
    docker stack deploy --prune --resolve-image always -c /root/mysql84.yaml mysql84 >/dev/null 2>&1
else
    # Caso inesperado (não deve ocorrer devido à validação anterior no while loop)
    echo -e "XXX\n22\n[ERRO] ERRO INESPERADO PARA CRIAR STACK NO PORTAINER 3/4  \nXXX"
    sleep 5
    echo -e "XXX\n22\nREVERTENDO E CRIANDO STACK PELO SERVIDOR 3/4  \nXXX"
    docker stack deploy --prune --resolve-image always -c /root/mysql84.yaml mysql84 >/dev/null 2>&1
    sleep 5
    exit 1
fi

fi



#CRIAÇÃO DE BANCO MYSQL INICIO

{
  tput reset 2>/dev/null         # Reinicia o terminal de forma segura
  exec 0</dev/tty 1>/dev/tty 2>&1 # Força redirecionamentos explícitos
  sleep 0.01                     # Pausa microscópica para sincronia
  clear                          # Limpeza final antes do whiptail
} || true

if ! setupmno_mysql84_require_ready /root/mysql84.yaml; then
    exit 1
fi

if ! setupmno_mysql84_create_database "$nome_app"; then
    {
      tput reset 2>/dev/null
      exec 0</dev/tty 1>/dev/tty 2>&1
      sleep 0.01
      clear
    } || true
    whiptail --title "$(_t "app.c.mysql84_err_t" "ERRO CRÍTICO MYSQL 8.4")" --msgbox \
        "$(_t "app.m7.mysql84_db_err" "Não foi possível criar o banco de dados '%s'. A instalação foi cancelada para proteger o servidor." "$nome_app")" \
        12 76 1>&2
    exit 1
fi

# Sincroniza credenciais para as etapas subsequentes do Mautic
senha_mysql="$MYSQL84_ROOT_PASSWORD"
container_id2="$MYSQL84_CONTAINER_ID"

#CRIAÇÃO DE BANCO MYSQL FIM

# Ajuste do terminal para garantir compatibilidade
{
  tput reset 2>/dev/null         # Reinicia o terminal de forma segura
  exec 0</dev/tty 1>/dev/tty 2>&1 # Força redirecionamentos explícitos
  sleep 0.01                     # Pausa microscópica para sincronia
  clear                          # Limpeza final antes do whiptail
} || true


    # Exibe as informações formatadas com mais espaço na tela
    whiptail --title "$(_t "app.c.t_data" "Dados Fornecidos")" \
    --msgbox "TIPO DE INSTALAÇÃO: $INSTALL_TYPE\n\nDados Preenchidos:\n\n1) URL do Mautic: $url_mautic\n2) Criar Stack no Portainer: $([ "$criar_portainer" == "0" ] && _t "app.c.editable" "0 (Editável)" || _t "app.c.non_editable" "1 (Não editável)")\n\nConfira e Tecle Enter para continuar. Na próxima etapa você poderá confirmar os dados ou corrigir, se necessário." \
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
    SUBDOMINIO=${url_mautic%%.$DOMINIO_PRINCIPAL}

    # Verificar e remover registros existentes
    echo -e "XXX\n15\nVERIFICANDO REGISTROS EXISTENTES... \nXXX"
    EXISTING_RECORDS=$(curl -s -X GET \
        "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records?name=${url_mautic}" \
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
        --data '{"type":"CNAME","name":"'${url_mautic}'","content":"'${nome_servidor}'.'${DOMINIO_PRINCIPAL}'","ttl":1,"proxied":false}')

    if echo "$CNAME_RESPONSE" | grep -q '"success":true'; then
        echo -e "XXX\n30\nREGISTRO CNAME CRIADO COM SUCESSO! \nXXX"
    else
        echo -e "XXX\n30\nAVISO: ERRO AO CRIAR REGISTRO CNAME \nXXX"
    fi

elif [ "$INSTALL_TYPE" = "CLOUDFLARE_TUNNEL" ]; then
    # CONFIGURAÇÃO CLOUDFLARE TUNNEL - DNS E ROTAS
    echo -e "XXX\n10\nCONFIGURANDO CLOUDFLARE TUNNEL (DNS + ROTAS)... \nXXX"
    
    DOMINIO_PRINCIPAL="${SETUPMNO_SELECTED_ROOT_DOMAIN:-${SETUPMNO_DOMAIN_ROOT:-${CLOUDFLARE_ZONE_NAME:-}}}"
    SUBDOMINIO=${url_mautic%%.$DOMINIO_PRINCIPAL}

    # 1. PRIMEIRO CONFIGURAR O DNS
    echo -e "XXX\n15\nCONFIGURANDO REGISTRO DNS... \nXXX"
    
    # Verificar e remover registros existentes
    EXISTING_RECORDS=$(curl -s -X GET \
        "https://api.cloudflare.com/client/v4/zones/${CLOUDFLARE_ZONE_ID}/dns_records?name=${url_mautic}" \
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
        --data "{\"type\":\"CNAME\",\"name\":\"${url_mautic}\",\"content\":\"${TUNNEL_ID}.cfargotunnel.com\",\"ttl\":1,\"proxied\":true}")

    if echo "$DNS_RESPONSE" | grep -q '"success":true'; then
        echo -e "XXX\n30\nREGISTRO DNS CRIADO COM SUCESSO! \nXXX"
    else
        echo -e "XXX\n30\nAVISO: ERRO AO CRIAR REGISTRO DNS \nXXX"
    fi

    # 2. AGORA ATUALIZAR AS ROTAS DO TUNNEL
    echo -e "XXX\n35\nATUALIZANDO CONFIGURAÇÃO DO TUNNEL... \nXXX"

    # Configuração do novo serviço para o Baserow
    NEW_SERVICE="http://mautic_web${sufixo_app}:80"
    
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
    
    jq --arg host "$url_mautic" --arg service "$NEW_SERVICE" '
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

 else
    # INSTALAÇÃO TRADICIONAL SEM DNS AUTOMÁTICO
    echo -e "XXX\n10\nVERIFICANDO CONFIGURAÇÃO (TRADICIONAL SEM AUTOMAÇÃO)... \nXXX"
    # Verificação básica de DNS
    if nslookup "$url_mautic" >/dev/null 2>&1; then
        echo -e "XXX\n15\nDNS CONFIGURADO \nXXX"
    else
        echo -e "XXX\n15\nAVISO: VERIFIQUE A CONFIGURAÇÃO DNS \nXXX"
    fi
fi


if [ "$INSTALL_TYPE" = "TRADICIONAL" ] && [ "$criar_dns" = "1" ]; then


# Função para verificar o domínio quando fora do cloudflare
# url_mautic=$1
ip_servidor=$(curl -s --max-time 10 ipinfo.io/ip)

echo -e "XXX\n3\nVERIFICANDO SUBDOMÍNIO: $url_mautic \nXXX"
sleep 3

tentativas=5
tentativa_atual=1
sucesso=0

while [ $tentativa_atual -le $tentativas ]; do
    echo -e "XXX\n$(( (tentativa_atual * 12) / tentativas + 3 ))\nTentativa $tentativa_atual de $tentativas...\nXXX"
    
    dns_ip=$(timeout 10 nslookup -type=A "$url_mautic" | grep -E "Address: [0-9]+\." | awk '{print $2}' | head -n1)
    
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


####### fim de verificando dominio

echo -e "XXX\n27\nCRIANDO STACK DO MAUTIC 7 1/4 \nXXX"
sleep 1
echo -e "XXX\n29\nFAZENDO O BUILD DO STACK DO MAUTIC 7 2/4 \nXXX"
sleep 1
echo -e "XXX\n50\nFAZENDO O BUILD DO STACK DO MAUTIC 7 2/4 - CONCLUIDO \nXXX"
sleep 1




#######################################################
#
#  INSTALANDO O MAUTIC 7
#

cd

cd

#secret_key="base64:$(openssl rand -base64 32)"

clear
if [ -z "$senha_mysql" ] && [ -f /root/mysql84.yaml ]; then
    senha_mysql=$(grep -oP '(?<=MYSQL_ROOT_PASSWORD=).+' /root/mysql84.yaml 2>/dev/null || true)
fi
if [ -z "$senha_mysql" ]; then
    senha_mysql=$(docker inspect $(docker ps -qf name=mysql84 2>/dev/null | head -n1) --format '{{range .Config.Env}}{{println .}}{{end}}' 2>/dev/null | grep '^MYSQL_ROOT_PASSWORD=' | cut -d= -f2-)
fi

cat > $nome_app.yaml << EOL

version: "3.7"
services:


  mautic_web$sufixo_app:
    image: mautic/mautic:7.2.2-20261026-apache

    volumes:
      - $nome_app-config:/var/www/html/config
      - $nome_app-docroot:/var/www/html/docroot
      - $nome_app-media:/var/www/html/docroot/media
      - $nome_app-logs:/var/www/html/var/logs
      - $nome_app-cron:/opt/mautic/cron
      - $nome_app-var-import:/var/www/html/var/import  # <-- Adicionar esta linha

    networks:
      - externa
      - interna

    environment:
      ## Dados MySQL
      - MAUTIC_DB_NAME=$nome_app
      - MAUTIC_DB_HOST=mysql84
      - MAUTIC_DB_PORT=3306
      - MAUTIC_DB_USER=root
      - MAUTIC_DB_PASSWORD=$senha_mysql

      ## Dados de acesso
      - MAUTIC_ADMIN_EMAIL=
      - MAUTIC_ADMIN_USERNAME=
      - MAUTIC_ADMIN_PASSWORD=
      - MAUTIC_URL=https://$url_mautic

      ## Configurações
      - MAUTIC_TRUSTED_PROXIES=["0.0.0.0/0"]
      - DOCKER_MAUTIC_ROLE=mautic_web
      - DOCKER_MAUTIC_WORKERS_CONSUME_EMAIL=2
      - DOCKER_MAUTIC_WORKERS_CONSUME_HIT=2
      - DOCKER_MAUTIC_WORKERS_CONSUME_FAILED=2
      - PHP_INI_VALUE_MEMORY_LIMIT=1024M
      - PHP_INI_VALUE_UPLOAD_MAX_FILESIZE=1024M
      - PHP_INI_VALUE_POST_MAX_FILESIZE=1024M
      - PHP_INI_VALUE_MAX_EXECUTION_TIME=600

    deploy:
      mode: replicated
      replicas: 1
      placement:
        constraints:
          - node.role == manager
      resources:
        limits:
          cpus: "2"
          memory: 2048M
EOL
# Adicionar as labels apenas se for instalação tradicional
if [ "$INSTALL_TYPE" = "TRADICIONAL" ]; then
cat >> $nome_app.yaml << EOL
      labels:
        - traefik.enable=true
        - traefik.http.routers.$nome_app.rule=Host(\`$url_mautic\`) # substitua SeuDominio.com.br pelo seu domínio
        - traefik.http.services.$nome_app.loadbalancer.server.port=80
        - traefik.http.routers.$nome_app.entrypoints=websecure
        - traefik.http.routers.$nome_app.service=$nome_app
        - traefik.http.routers.$nome_app.tls.certresolver=letsencryptresolver
        - traefik.http.services.$nome_app.loadbalancer.passHostHeader=true
EOL
fi
cat >> $nome_app.yaml << EOL

  mautic_worker$sufixo_app:
    image: mautic/mautic:7.2.2-20261026-apache

    volumes:
      - $nome_app-config:/var/www/html/config
      - $nome_app-docroot:/var/www/html/docroot
      - $nome_app-media:/var/www/html/docroot/media
      - $nome_app-logs:/var/www/html/var/logs
      - $nome_app-cron:/opt/mautic/cron
      - $nome_app-var-import:/var/www/html/var/import  # <-- Adicionar esta linha

    networks:
      - externa
      - interna

    environment:
      ## Dados MySQL
      - MAUTIC_DB_NAME=$nome_app
      - MAUTIC_DB_HOST=mysql84
      - MAUTIC_DB_PORT=3306
      - MAUTIC_DB_USER=root
      - MAUTIC_DB_PASSWORD=$senha_mysql

       ## Dados de acesso
      - MAUTIC_ADMIN_EMAIL=
      - MAUTIC_ADMIN_USERNAME=
      - MAUTIC_ADMIN_PASSWORD=
      - MAUTIC_URL=https://$url_mautic

      ## Configurações
      - MAUTIC_TRUSTED_PROXIES=["0.0.0.0/0"]
      - DOCKER_MAUTIC_ROLE=mautic_worker
      - DOCKER_MAUTIC_WORKERS_CONSUME_EMAIL=2
      - DOCKER_MAUTIC_WORKERS_CONSUME_HIT=2
      - DOCKER_MAUTIC_WORKERS_CONSUME_FAILED=2
      - PHP_INI_VALUE_MEMORY_LIMIT=1024M
      - PHP_INI_VALUE_UPLOAD_MAX_FILESIZE=1024M
      - PHP_INI_VALUE_POST_MAX_FILESIZE=1024M
      - PHP_INI_VALUE_MAX_EXECUTION_TIME=600

    deploy:
      mode: replicated
      replicas: 1
      placement:
        constraints:
          - node.role == manager
      resources:
        limits:
          cpus: "2"
          memory: 2048M


  mautic_cron$sufixo_app:
    image: mautic/mautic:7.2.2-20261026-apache

    volumes:
      - $nome_app-config:/var/www/html/config
      - $nome_app-docroot:/var/www/html/docroot
      - $nome_app-media:/var/www/html/docroot/media
      - $nome_app-logs:/var/www/html/var/logs
      - $nome_app-cron:/opt/mautic/cron
      - $nome_app-var-import:/var/www/html/var/import  # <-- Adicionar esta linha

    networks:
      - externa
      - interna

    environment:
      ## Dados MySQL
      - MAUTIC_DB_NAME=$nome_app
      - MAUTIC_DB_HOST=mysql84
      - MAUTIC_DB_PORT=3306
      - MAUTIC_DB_USER=root
      - MAUTIC_DB_PASSWORD=$senha_mysql

       ## Dados de acesso
      - MAUTIC_ADMIN_EMAIL=
      - MAUTIC_ADMIN_USERNAME=
      - MAUTIC_ADMIN_PASSWORD=
      - MAUTIC_URL=https://$url_mautic

      ## Configurações
      - MAUTIC_TRUSTED_PROXIES=["0.0.0.0/0"]
      - DOCKER_MAUTIC_ROLE=mautic_cron
      - DOCKER_MAUTIC_WORKERS_CONSUME_EMAIL=2
      - DOCKER_MAUTIC_WORKERS_CONSUME_HIT=2
      - DOCKER_MAUTIC_WORKERS_CONSUME_FAILED=2
      - PHP_INI_VALUE_MEMORY_LIMIT=1024M
      - PHP_INI_VALUE_UPLOAD_MAX_FILESIZE=1024M
      - PHP_INI_VALUE_POST_MAX_FILESIZE=1024M
      - PHP_INI_VALUE_MAX_EXECUTION_TIME=600

    deploy:
      mode: replicated
      replicas: 1
      placement:
        constraints:
          - node.role == manager
      resources:
        limits:
          cpus: "2"
          memory: 2048M


volumes:
  $nome_app-config:
    external: true
    name: $nome_app-config
  $nome_app-docroot:
    external: true
    name: $nome_app-docroot
  $nome_app-media:
    external: true
    name: $nome_app-media
  $nome_app-logs:
    external: true
    name: $nome_app-logs
  $nome_app-cron:
    external: true
    name: $nome_app-cron
  $nome_app-var-import:
    external: true
    name: $nome_app-var-import

networks:
  externa:
    external: true
  interna:
    external: true


EOL

#docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1


if [[ "$criar_portainer" == "0" ]]; then
    # A stack será criada no Portainer
    echo -e "XXX\n76\nCRIANDO STACK NO PORTAINER 3/4  \nXXX"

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
STACK_NAME=$nome_app
STACK_FILE_PATH="/root/$nome_app.yaml"

else
   # echo "Erro: Arquivo de dados não encontrado em $dados_file."
    sleep 5
echo -e "XXX\n77\nSEM ARQUIVO DE DADOS DO PORTAINER 3/4  \nXXX"
docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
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
docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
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
        docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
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
        docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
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
        docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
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
        docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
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
    echo -e "XXX\n91\nCRIANDO STACK NO PORTAINER 3/4  \nXXX"
    docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
else
    # Caso inesperado (não deve ocorrer devido à validação anterior no while loop)
   # echo "Erro: valor inesperado para criar_portainer. Encerrando..."
    echo -e "XXX\n91\n[ERRO] ERRO INESPERADO PARA CRIAR STACK NO PORTAINER 3/4  \nXXX"
    sleep 5
    echo -e "XXX\n92\nREVERTENDO E CRIANDO STACK PELO SERVIDOR 3/4  \nXXX"
docker stack deploy --prune --resolve-image always -c $nome_app.yaml $nome_app >/dev/null 2>&1
sleep 5

    exit 1
fi


echo -e "XXX\n93\nREALIZANDO CUSTOMIZAÇÕES NO MAUTIC 7  \nXXX"

sleep 2

echo -e "XXX\n94\nREALIZANDO CUSTOMIZAÇÕES NO MAUTIC 7  \nXXX"

sleep 3


#######################################################

# Aguardar a stack subir completamente
echo -e "XXX\n95\nCUSTOMIZAÇÕES NO MAUTIC 7 - LEVA ATÉ 15 MIN  \nXXX"

max_wait_time=800  #ajuste do tempo máximo de espera

wait_interval=60

elapsed_time=0

while [ $elapsed_time -lt $max_wait_time ]; do
        CONTAINER_ID=$(docker ps -qf name=mautic_web$sufixo_app)
        if [ -n "$CONTAINER_ID" ]; then
                break
        fi
        sleep $wait_interval
        elapsed_time=$((elapsed_time + wait_interval))
done

if [ -z "$CONTAINER_ID" ]; then
echo -e "XXX\n94\nERRO: CONTAINER DO MAUTIC NÃO ENCONTRADO  \nXXX"
        exit 1
fi

sleep 15

################################################################
#
# CUSTOMIZAÇÃO AUTOMÁTICA DOS ARQUIVOS
#


echo -e "XXX\n95\nINICIANDO CUSTOMIZAÇÃO AUTOMÁTICA  \nXXX"


docker run -d --rm --name temp_container -v $nome_app-docroot:/var/www/html busybox sleep 3600 >/dev/null 2>&1

# Atualizar o arquivo de cron
echo -e "XXX\n98\nATUALIZANDO CRON JOB  \nXXX"
sleep 2
# Conteúdo do novo cron

# Criar container temporário ESPECÍFICO para o volume do cron
docker logout >/dev/null 2>&1
docker run -d --rm --name cron_container -v $nome_app-cron:/opt/mautic/cron busybox sleep 3600 >/dev/null 2>&1


# 1. Usar cat com EOF para garantir a quebra de linha no final (Exigência do Cron)
cat << 'EOF' > /tmp/mautic_cron
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/sbin:/bin:/usr/sbin:/usr/bin
BASH_ENV=/tmp/cron.env

# Core (Excelente offset mantido)
0,4,8,12,16,20,24,28,32,36,40,44,48,52,56 * * * * php /var/www/html/bin/console mautic:segments:update --batch-limit=300 > /dev/null 2>&1
1,5,9,13,17,21,25,29,33,37,41,45,49,53,57 * * * * php /var/www/html/bin/console mautic:campaigns:update > /dev/null 2>&1
2,6,10,14,18,22,26,30,34,38,42,46,50,54,58 * * * * php /var/www/html/bin/console mautic:campaigns:trigger --batch-limit=100 > /dev/null 2>&1

# O Worker  (Com limite de tempo e memória)
* * * * * php /var/www/html/bin/console messenger:consume email --time-limit=55 --memory-limit=128M --no-interaction > /dev/null 2>&1

# Outras tarefas espaçadas adequadamente
*/5 * * * * php /var/www/html/bin/console mautic:import --limit=1000 > /dev/null 2>&1
*/3 * * * * php /var/www/html/bin/console mautic:contacts:scheduled_export > /dev/null 2>&1
*/10 * * * * php /var/www/html/bin/console mautic:email:fetch > /dev/null 2>&1
*/15 * * * * php /var/www/html/bin/console mautic:social:monitoring > /dev/null 2>&1
*/4 * * * * php /var/www/html/bin/console mautic:webhooks:process > /dev/null 2>&1
*/2 * * * * php /var/www/html/bin/console mautic:broadcasts:send > /dev/null 2>&1
10,25,40,55 * * * * php /var/www/html/bin/console mautic:messages:send > /dev/null 2>&1
* 1 * * * php /var/www/html/bin/console mautic:maintenance:cleanup --days-old=365 --no-interaction > /dev/null 2>&1
*/5 * * * * php /var/www/html/bin/console mautic:reports:scheduler > /dev/null 2>&1

#0 * * * * php /var/www/html/bin/console mautic:iplookup:download > /dev/null 2>&1
# MaxMind CCPA compliance - at 03:02 on sunday, at 03:12 on sunday
#2 3 * * 0 php /var/www/html/bin/console mautic:donotsell:download > /dev/null 2>&1
#12 3 * * 0 php /var/www/html/bin/console mautic:max-mind:purge > /dev/null 2>&1

# Mautic Integrations - every 13 min - READ DOCUMENTATION BEFORE ENABLING
#*/13 * * * 0 php /var/www/html/bin/console mautic:integration:fetchleads > /dev/null 2>&1
#*/13 * * * 0 php /var/www/html/bin/console mautic:integration:pushactivity > /dev/null 2>&1

EOF


# Copiar para o container CRON
docker cp /tmp/mautic_cron cron_container:/opt/mautic/cron/mautic >/dev/null 2>&1
rm /tmp/mautic_cron >/dev/null 2>&1


# Verificar se a cópia foi bem sucedida
if docker exec cron_container test -f /opt/mautic/cron/mautic; then
    echo -e "XXX\n98\nCRON ATUALIZADO COM SUCESSO  \nXXX"
    sleep 4

# 2. Aplicar permissões específicas (CORRIGIDO PARA 644)
    docker exec cron_container chown root:root /opt/mautic/cron/mautic
    docker exec cron_container chmod 644 /opt/mautic/cron/mautic
else
    echo -e "XXX\n98\nERRO AO ATUALIZAR CRON  \nXXX"
    sleep 4
fi

# Remover container do cron
docker stop cron_container >/dev/null 2>&1


# Ajustar permissões
echo -e "XXX\n99\nFINALIZANDO BUILD DO MAUTIC  \nXXX"
docker exec temp_container chown -R www-data:www-data /var/www/html >/dev/null 2>&1
docker exec temp_container chmod -R g+rw /var/www/html >/dev/null 2>&1

# Limpar cache para forçar a leitura do novo local.php
docker exec -it $CONTAINER_ID rm -rf /var/www/html/var/cache/* >/dev/null 2>&1

# Remover container temporário
echo -e "XXX\n100\nFINALIZANDO - ISSO PODE LEVAR ALGUNS MINUTOS  \nXXX"

docker exec -it $CONTAINER_ID chown -R www-data:www-data /var/www/html/var/import
docker exec -it $CONTAINER_ID chmod -R 755 /var/www/html/var/import

docker stop temp_container >/dev/null 2>&1

################################################################


docker service ls --filter name=$nome_app -q | xargs -I {} docker service update --force {} >/dev/null 2>&1

}|whiptail --title "$(_t "app.m7.prog" "MAUTIC 7 - PROGRESSO DA INSTALAÇÃO")" --gauge "$(_t "app.c.wait_items" "Aguarde a instalação dos ítens necessários")" 6 60 0

# FIM DE INSTALANDO O MAUTIC 7
#

#
# VERIFICAÇÃO FINAL
#
if [ -z "$senha_mysql" ] && [ -f /root/mysql84.yaml ]; then
    senha_mysql=$(grep -oP '(?<=MYSQL_ROOT_PASSWORD=).+' /root/mysql84.yaml 2>/dev/null || true)
fi
if [ -z "$senha_mysql" ]; then
    senha_mysql=$(docker inspect $(docker ps -qf name=mysql84 2>/dev/null | head -n1) --format '{{range .Config.Env}}{{println .}}{{end}}' 2>/dev/null | grep '^MYSQL_ROOT_PASSWORD=' | cut -d= -f2-)
fi
# Verificação conforme tipo de instalação
if [ "$INSTALL_TYPE" = "TRADICIONAL" ]; then
    ip_servidor=$(curl -s --max-time 10 ipinfo.io/ip)
    dns_ip=$(timeout 10 nslookup "$url_mautic" | grep "Address" | tail -n1 | awk '{print $2}' 2>/dev/null)

    if [[ "$dns_ip" != "$ip_servidor" ]]; then
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "Não foi possivel acessar o dominio do MAUTIC 7 Padrão ($url_mautic). A instalação foi cancelada. Por favor, verifique se os apontamentos DNS estão corretos e propagados!. Depois, instale novamente. Pressione ENTER para voltar ao Menu Principal" 20 78
    else
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "$(_t "app.m7p.done" "MAUTIC 7 Padrão foi instalado com sucesso!\nPressione ENTER para voltar ao Menu Principal\nATENÇÃO SALVE DOS DADOS ABAIXO, ANTES DE SAIR: Foram criados um banco de dados e senha do banco para você finalizar a instalação.\nOs dados estão abaixo. Copie/anote em um local seguro! Assim que acessar pela primeira a pagina de instalação, insira o nome do banco de dados e a senha do mesmo.\nDADOS DE ACESSO:\nDatabase Host: mysql84\nLink do Mautic: %s\nNome do Banco de dados: %s\nSenha do Banco de dados: %s" "$url_mautic" "$nome_app" "$senha_mysql")" 20 78
    fi
else
    # Para Cloudflare Tunnel, validação resiliente de resolução DNS
    if setupmno_check_dns "$url_mautic" 8 || nslookup "$url_mautic" >/dev/null 2>&1; then
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "$(_t "app.m7p.done_cf" "MAUTIC 7 Padrão foi instalado com sucesso!\nConfiguração Cloudflare Tunnel concluída com rotas e DNS.\nPressione ENTER para voltar ao Menu Principal\nATENÇÃO SALVE DOS DADOS ABAIXO, ANTES DE SAIR: Foram criados um banco de dados e senha do banco para você finalizar a instalação.\nOs dados estão abaixo. Copie/anote em um local seguro! Assim que acessar pela primeira a pagina de instalação, insira o nome do banco de dados e a senha do mesmo.\n\nDADOS DE ACESSO:\nDatabase Host: mysql84\nLink do Mautic: %s\nNome do Banco de dados: %s\nSenha do Banco de dados: %s" "$url_mautic" "$nome_app" "$senha_mysql")" 20 78
    else
        whiptail --title "$(_t "app.c.t_msg" "Mensagem")" --msgbox "AVISO: O domínio do MAUTIC 7 Padrão ($url_mautic) não está resolvendo.\nVerifique a configuração do Cloudflare Tunnel.\n\nA instalação foi concluída, mas o acesso pode não funcionar até que o DNS esteja configurado corretamente.\n\nPressione ENTER para voltar ao Menu Principal" 20 78
    fi
fi

exit 0
