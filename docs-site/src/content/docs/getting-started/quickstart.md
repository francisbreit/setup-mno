---
title: Quickstart (Clean VPS)
description: Install Setup MNO on a clean Debian/Ubuntu x86_64 or ARM64 server in under 5 minutes.
---

## Prerequisites

- A clean **Debian 11/12/13** or **Ubuntu 20.04/22.04/24.04** server (`x86_64` or `ARM64` / `aarch64`), root SSH access.
- Minimum **2 GB RAM** recommended for Swarm base services (`Traefik`, `Portainer`, `PostgreSQL`, `Redis`); **4 GB+** recommended for AI/LLM and omnichannel combos.
- *(Recommended)* A domain active on **Cloudflare** to run via **Cloudflare Tunnel** with zero open firewall ports.

## 1. Run the Official Installer

Execute as `root`:

```bash
curl -fsSL https://raw.githubusercontent.com/francisbreit/setup-mno/master/install.sh | bash
```

Prefer inspecting before executing?

```bash
curl -fsSLo install.sh https://raw.githubusercontent.com/francisbreit/setup-mno/master/install.sh
less install.sh
chmod +x install.sh && ./install.sh
```

## 2. Select Language & Base Stack

1. On first launch, select **English**, **Português**, or **Español** (synced automatically with the web Control Center).
2. Run **Docker Swarm + Traefik + Cloudflare Tunnel (or Traditional DNS)** setup.
3. Choose any of the **158+ homologated applications** from the visual menu or Control Center.

## 3. Verify Vault & Hardening Status

After installation or upgrading to `v7.50.3+`, confirm your encrypted secrets vault status:

```bash
bash /root/SetupLowCodeMno/setupmno_vault.sh --status
bash /root/SetupLowCodeMno/setupmno_vault.sh --check-stacks
```
