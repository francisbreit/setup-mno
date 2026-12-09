---
title: Laboratório Local no Windows WSL2
description: Teste o Setup MNO gratuitamente no seu Windows 10/11 com WSL2 e Docker Desktop antes de contratar uma VPS.
---

## Por que usar o Laboratório no WSL2?

O **Setup MNO** mantém paridade real para **Windows 10/11 com WSL2 + Docker Desktop**, permitindo testar stacks, atualizações e fluxos do Control Center localmente antes de investir em servidores pagos.

## Pré-requisitos

1. **Windows 10/11** com **WSL2** habilitado (`wsl --install -d Ubuntu-24.04`).
2. **Docker Desktop** instalado com integração WSL2 ativa para sua distribuição Ubuntu (`Settings -> Resources -> WSL Integration`).

## Como iniciar

Abra o terminal do Ubuntu no WSL2 como root (`sudo -i` ou `wsl -u root`) e execute:

```bash
curl -fsSL https://raw.githubusercontent.com/francisbreit/setup-mno/master/install.sh | bash
```

Consulte também os guias detalhados de onboarding e segurança versionados em `1_codigo_fonte/setupmno-docs/` no repositório.
