<p align="center">
  <img src="1_codigo_fonte/setup-mno-logo.svg" alt="Setup MNO Logo" width="150px">
</p>

<h1 align="center">Setup MNO — Orquestrador Docker Swarm Open-Source (0 MB RAM Ociosa)</h1>

<p align="center">
  <strong>Infraestrutura de nuvem privada, leve e blindada para rodar 158+ aplicações de automação, Agentes de IA, WhatsApp e DevOps sem desperdiçar RAM com painéis pesados.</strong>
</p>

<p align="center">
  <a href="README.md">🇺🇸 English</a> •
  <strong>🇧🇷 Português (Brasil)</strong> •
  <a href="README.es.md">🇪🇸 Español</a>
</p>

<p align="center">
  <a href="https://github.com/francisbreit/setup-mno/releases/latest"><img src="https://img.shields.io/github/v/release/francisbreit/setup-mno?label=release&color=brightgreen" alt="Última Release"></a>
  <a href="https://github.com/francisbreit/setup-mno/actions/workflows/security-gate.yml"><img src="https://github.com/francisbreit/setup-mno/actions/workflows/security-gate.yml/badge.svg" alt="Security Gate"></a>
  <a href="https://github.com/francisbreit/setup-mno/stargazers"><img src="https://img.shields.io/github/stars/francisbreit/setup-mno?style=flat&color=yellow" alt="Estrelas no GitHub"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/Licen%C3%A7a-MIT-green.svg" alt="Licença MIT"></a>
  <img src="https://img.shields.io/badge/Arquitetura-x86__64%20%7C%20ARM64-orange.svg" alt="x86_64 e ARM64">
  <img src="https://img.shields.io/badge/Idiomas-PT--BR%20%7C%20EN%20%7C%20ES-blue.svg" alt="Português, Inglês e Espanhol">
</p>

<p align="center">
  <a href="#-instala%C3%A7%C3%A3o-r%C3%A1pida">Instalação</a> •
  <a href="#%EF%B8%8F-arquitetura-de-seguran%C3%A7a-em-3-camadas">Segurança</a> •
  <a href="#-matriz-comparativa">Comparativo</a> •
  <a href="#-ecossistema-com-158-aplica%C3%A7%C3%B5es">Catálogo</a> •
  <a href="https://francisbreit.github.io/setup-mno/pt-br/">Documentação</a> •
  <a href="#-%EF%B8%8F-apoie-o-projeto-pix--paypal">Apoiar (Pix / PayPal)</a>
</p>

---

## ⚡ O que é o Setup MNO?

Enquanto painéis web tradicionais consomem de **1.5 GB a 2.5 GB de memória RAM** apenas para ficar ligados o tempo todo, o **Setup MNO** orquestra **Docker Swarm**, **Traefik v3**, **Cloudflare Tunnel**, **Cofre AES-256 + Swarm Secrets** e **menus interativos Whiptail + Control Center (`v4.44.8`)** sob demanda:

- **0 MB de RAM Ociosa na Gestão:** Toda a memória da sua **VPS** (*Virtual Private Server*, servidor privado na nuvem) vai 100% para seus aplicativos, bancos de dados e agentes de IA.
- **Zero Portas Abertas no Firewall:** Integração nativa com **Cloudflare Tunnel** e redes overlay isoladas (`interna`). Nenhuma porta administrativa (`80`, `443`, `3000`, `5432`, `9000`) precisa ficar exposta à internet. *(O modo Tradicional via IP/DNS direto também continua disponível).*
- **158+ Aplicações Homologadas em 1 Clique:** Instale apps avulsos ou combos prontos completos (ex.: *Chatwoot Desbloqueado + Evolution API v2 + RabbitMQ Quorum + MinIO S3*).
- **100% Multilíngue Nativo (`PT-BR` / `EN` / `ES`):** Troca sincronizada entre os menus do terminal e o Control Center web.
- **Paridade `x86_64` e `ARM64` + Laboratório WSL2:** Homologado em Debian 11/12/13, Ubuntu 20.04/22.04/24.04, servidores **ARM gratuitos** (Oracle Cloud Ampere, AWS Graviton) e localmente no **Windows 10/11 com WSL2 + Docker Desktop** sem gastar nada com servidor antes de ir para produção.

---

## 🛡️ Arquitetura de Segurança em 3 Camadas

Desde as versões `v7.50.1` → `v7.50.3`, o Setup MNO aplica blindagem padrão *Zero-Trust* (detalhes em [SECURITY.md](SECURITY.md)):

```mermaid
flowchart LR
    Internet["🌐 Internet Pública"] -->|"HTTPS (Zero Portas Abertas na VPS)"| CF["☁️ Cloudflare Tunnel / Access MFA"]
    CF -->|"Rede Overlay (externa)"| Traefik["🔀 Traefik v3"]
    Traefik -->|"TCP Somente Leitura (POST=0, EXEC=0)"| SockProxy["🛡️ Docker Socket Proxy"]
    Traefik -->|"Rede Isolada (interna)"| Apps["📦 158+ Stacks Swarm"]
    Vault["🔐 Cofre AES-256 + Swarm Secrets"] -->|"/run/secrets & RAM apenas"| Apps
```

1. **Supply Chain e Fronteira Segura:** Pacotes oficiais acompanham manifesto `SHA256SUMS.txt` (e suporte a assinatura criptográfica **Ed25519** via [`assinar_release_opensource.sh`](2_empacotador/assinar_release_opensource.sh)), bloqueio automático de *path traversal* e *symlinks* maliciosos antes da extração e auditoria contínua via [GitHub Actions](.github/workflows/security-gate.yml).
2. **Cofre Criptografado (`AES-256-CBC + PBKDF2`) + Docker Swarm Secrets:** Senhas do PostgreSQL, PgBouncer, MinIO, Portainer e tokens da Cloudflare são criptografados em `/root/.setupmno_vault/` (`0700`/`0600`), entregues aos containers em memória RAM (`tmpfs` em `/run/secrets/*`) e redigidos em texto claro do disco automaticamente tanto na instalação quanto em atualizações.
3. **Fechamento de Portas Internas + Socket Proxy:** Bancos e filas (`5432`, `3306`, `5672`, `6333`, `8000`, `7474`, `7687`, `8082`, `8085`) não respondem fora da rede interna do Swarm. O Traefik enxerga os serviços apenas via `tecnativa/docker-socket-proxy` em modo somente leitura (`POST=0`, `EXEC=0`, `SECRETS=0`).

---

## 💻 Instalação Rápida

Em uma VPS limpa (Debian/Ubuntu `x86_64` ou `ARM64`) ou no Windows 10/11 com **WSL2 + Docker Desktop**, execute como **root**:

```bash
curl -fsSL https://raw.githubusercontent.com/francisbreit/setup-mno/master/install.sh | bash
```

**Modo auditável (baixar e inspecionar antes de rodar):**

```bash
curl -fsSLo install.sh https://raw.githubusercontent.com/francisbreit/setup-mno/master/install.sh
less install.sh
chmod +x install.sh && ./install.sh
```

> **Verificação de Integridade:** Os pacotes oficiais e hashes `SHA256SUMS.txt` estão disponíveis em [GitHub Releases](https://github.com/francisbreit/setup-mno/releases). Consulte [SECURITY.md](SECURITY.md) para validar passo a passo.

---

## 🏆 Matriz Comparativa

| Critério | **Setup MNO (Open-Source)** | Coolify / Easypanel | Portainer Puro | Scripts Avulsos |
| :--- | :---: | :---: | :---: | :---: |
| **Consumo de RAM Ociosa** | **0 MB** (terminal sob demanda + UI leve) | 1.5 GB ~ 2.5 GB | 300 MB ~ 500 MB | Variável |
| **Portas Abertas na VPS** | **Zero** (Cloudflare Tunnel nativo) | Várias portas expostas | Portas 9000/9443 abertas | Portas 80/443 expostas |
| **Orquestração Nativa** | **Docker Swarm** (secrets, réplicas e rollback) | Standalone / Compose | Stacks manuais | Compose simples |
| **Combos em 1 Clique** | **Sim** (Chatwoot + Evolution v2 + RabbitMQ + S3) | Containers avulsos | Manual | Não |
| **Cofre e Proteção de Segredos** | **Cofre AES-256 + Swarm Secrets** | Arquivos `.env` em claro | Configuração manual | `.env` em claro |
| **Idiomas Nativos** | **PT-BR / EN / ES** (Terminal + Web) | Web (parcial) | Inglês | Nenhum |
| **Laboratório Local no WSL2** | **Paridade Real 1:1** | Pesado / Complexo | Básico | Limitado |

---

## 📦 Ecossistema com 158+ Aplicações

Explore o catálogo detalhado no [Portal de Documentação](https://francisbreit.github.io/setup-mno/pt-br/) *(ou abra `1_codigo_fonte/ferramentas.html` no navegador)*:

- **🤖 Inteligência Artificial, Agentes & RAG:** Dify, Flowise, AnythingLLM, Open WebUI, Ollama, vLLM, Qdrant, ChromaDB, Weaviate, Milvus, Neo4j, Memgraph, Cognee, LibreTranslate.
- **⚙️ Automação & Workflows:** n8n (Padrão, Fila Redis e V3), Activepieces, Kestra, Windmill.
- **💬 Atendimento & WhatsApp:** Chatwoot (Padrão e Desbloqueado), Evolution API v2, WAHA, Evolution Go, Typebot, QuePasa.
- **📧 CRM, Marketing & Conteúdo:** Mautic 7 (Padrão e WhatsMkt), Twenty CRM, Listmonk, WordPress, Ghost.
- **🗄️ Bancos de Dados & Storage:** PostgreSQL 16 + PgBouncer, MySQL 8, MariaDB, Redis, MinIO S3, ClickHouse, Metabase, Directus, PocketBase.
- **🛡️ Infraestrutura & Observabilidade:** Traefik v3, Portainer CE, Dozzle, Beszel, Uptime Kuma, AdGuard Home, Vaultwarden.

---

## 📸 Capturas de Tela *(Em Breve)*

Telas limpas do instalador Whiptail e do Control Center Web UI estão sendo organizadas em [`docs/assets/`](docs/assets/) *(usando ambiente de laboratório sem dados ou tokens reais)*.

---

## 📚 Documentação, Tutoriais e Comunidade

- 📖 **Portal Oficial de Documentação (PT-BR / EN / ES):** [francisbreit.github.io/setup-mno/pt-br/](https://francisbreit.github.io/setup-mno/pt-br/)
- 📜 **Política de Releases & Histórico:** [RELEASE_POLICY.md](RELEASE_POLICY.md) • [CHANGELOG.md](CHANGELOG.md)
- 🤝 **Como Contribuir & Regras Técnicas:** [CONTRIBUTING.md](CONTRIBUTING.md) • [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)
- 🎓 **Academia MNO:** `https://academia.manualnegocioonline.com.br` *(em breve)*
- 📺 **Canal do YouTube (`@FrancisMNO`):** `https://www.youtube.com/@FrancisMNO` *(em breve)*
- 🌐 **Site Oficial:** `https://manualnegocioonline.com.br` *(em breve)*

---

## ❤️ Apoie o Projeto (Pix & PayPal)

O **Setup MNO** é 100% gratuito e open-source sob licença **MIT**. Sua contribuição ajuda a custear **servidores de homologação x86/ARM64, auditorias de segurança e integração de novas ferramentas de IA e automação**.

### 🇧🇷 Brasil — Pix (Chave Aleatória PJ)

<p align="left">
  <img src="docs/assets/pix-qr.svg" alt="QR Code Pix Setup MNO" width="180">
</p>

- **Chave Aleatória PJ (copiar):** `c36a9fe1-3372-4321-9f1d-9651d817919f`
- **Pix Copia e Cola:**
  ```text
  00020126580014br.gov.bcb.pix0136c36a9fe1-3372-4321-9f1d-9651d817919f5204000053039865802BR5908SETUPMNO6006BRASIL62070503***6304AEE7
  ```

### 🌍 Exterior & PayPal (Ko-fi & Doações Diretas)

<p align="left">
  <a href="https://ko-fi.com/francismno">
    <img src="https://img.shields.io/badge/Apoiar_no-Ko--fi-FF5E5B?style=for-the-badge&logo=ko-fi&logoColor=white" alt="Apoiar no Ko-fi">
  </a>
  <a href="https://www.paypal.com/donate/?business=DFVXQSX3Q8KF8&no_recurring=0&currency_code=BRL">
    <img src="https://img.shields.io/badge/Apoiar-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white" alt="Doar com PayPal">
  </a>
</p>

- **Ko-fi (PayPal + Cartão Internacional — 0% de taxa):** [ko-fi.com/francismno](https://ko-fi.com/francismno)
- **Botão Oficial PayPal:** [Clique aqui para doar pelo PayPal](https://www.paypal.com/donate/?business=DFVXQSX3Q8KF8&no_recurring=0&currency_code=BRL)

---

## 📄 Licença

Este projeto é distribuído sob a licença **MIT**. Veja o arquivo [LICENSE](LICENSE) para mais detalhes.

<p align="center">
  Criado com paixão por <strong>Francis Breit (Francis MNO)</strong> para a comunidade maker e open-source global.
</p>
