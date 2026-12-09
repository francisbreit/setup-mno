---
title: Instalação Rápida (VPS Limpa)
description: Como instalar o Setup MNO em uma VPS Debian ou Ubuntu x86_64/ARM64 em menos de 5 minutos.
---

## Pré-requisitos

- Servidor limpo **Debian 11/12/13** ou **Ubuntu 20.04/22.04/24.04** (`x86_64` ou `ARM64` / `aarch64`), com acesso `root` via SSH.
- Recomendado mínimo de **2 GB de RAM** para os serviços base (`Traefik`, `Portainer`, `PostgreSQL`, `Redis`); **4 GB+** para combos com IA, WhatsApp e RAG.
- *(Recomendado)* Um domínio ativo na **Cloudflare** para operar via **Cloudflare Tunnel** com zero portas abertas no firewall.

## 1. Executar o Instalador Oficial

Como usuário `root`, rode:

```bash
curl -fsSL https://raw.githubusercontent.com/francisbreit/setup-mno/master/install.sh | bash
```

Prefere baixar e revisar antes de executar?

```bash
curl -fsSLo install.sh https://raw.githubusercontent.com/francisbreit/setup-mno/master/install.sh
less install.sh
chmod +x install.sh && ./install.sh
```

## 2. Escolher Idioma e Base do Servidor

1. No primeiro acesso, escolha **Português**, **English** ou **Español** (sincronizado automaticamente com o Control Center web).
2. Execute a configuração do **Docker Swarm + Traefik + Cloudflare Tunnel (ou DNS Tradicional)**.
3. Instale qualquer uma das **158+ aplicações homologadas** pelo menu visual ou pelo Control Center.

## 3. Conferir Cofre e Blindagem de Segurança

Após instalar ou atualizar para a `v7.50.3+`, verifique o cofre local:

```bash
bash /root/SetupLowCodeMno/setupmno_vault.sh --status
bash /root/SetupLowCodeMno/setupmno_vault.sh --check-stacks
```
