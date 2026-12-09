---
title: Inicio Rápido (VPS Limpio)
description: Instala Setup MNO en un servidor limpio Debian o Ubuntu x86_64/ARM64 en menos de 5 minutos.
---

## Requisitos Previos

- Servidor limpio **Debian 11/12/13** o **Ubuntu 20.04/22.04/24.04** (`x86_64` o `ARM64` / `aarch64`), con acceso `root` por SSH.
- Mínimo recomendado de **2 GB RAM** para servicios base (`Traefik`, `Portainer`, `PostgreSQL`, `Redis`); **4 GB+** recomendados para combos de IA y WhatsApp.
- *(Recomendado)* Un dominio activo en **Cloudflare** para operar mediante **Cloudflare Tunnel** sin abrir puertos en el firewall.

## 1. Ejecutar el Instalador Oficial

Como usuario `root`:

```bash
curl -fsSL https://raw.githubusercontent.com/francisbreit/setup-mno/master/install.sh | bash
```

¿Prefieres revisar el script antes de ejecutar?

```bash
curl -fsSLo install.sh https://raw.githubusercontent.com/francisbreit/setup-mno/master/install.sh
less install.sh
chmod +x install.sh && ./install.sh
```

## 2. Elegir Idioma y Base del Servidor

1. En el primer inicio, elige **Español**, **English** o **Português** (sincronizado automáticamente con el panel Control Center).
2. Ejecuta la configuración de **Docker Swarm + Traefik + Cloudflare Tunnel (o DNS Tradicional)**.
3. Despliega cualquiera de las **158+ aplicaciones homologadas** desde el menú visual o Control Center.

## 3. Verificar Bóveda y Blindaje

Tras instalar o actualizar a la versión `v7.50.3+`, valida el estado de tu bóveda local:

```bash
bash /root/SetupLowCodeMno/setupmno_vault.sh --status
bash /root/SetupLowCodeMno/setupmno_vault.sh --check-stacks
```
