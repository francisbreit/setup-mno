---
title: Windows WSL2 Local Lab
description: Test Setup MNO locally for free on Windows 10/11 with WSL2 and Docker Desktop before renting a VPS.
---

## Why Use a Local WSL2 Lab?

**Setup MNO** maintains 1:1 parity for local **Windows 10/11 WSL2 + Docker Desktop** environments, allowing you to validate stacks, test upgrades, and explore the Control Center before spending anything on cloud servers.

## Prerequisites

1. **Windows 10/11** with **WSL2** enabled (`wsl --install -d Ubuntu-24.04`).
2. **Docker Desktop for Windows** installed with **WSL2 integration enabled** for your Ubuntu distro (`Settings -> Resources -> WSL Integration`).

## Start Testing in Minutes

Open your Ubuntu WSL2 terminal as root (`sudo -i` or `wsl -u root`) and run:

```bash
curl -fsSL https://raw.githubusercontent.com/francisbreit/setup-mno/master/install.sh | bash
```

For full walkthrough guides on WSL2 verification & Control Center onboarding, see also the versioned human docs inside `1_codigo_fonte/setupmno-docs/` in the repository.
