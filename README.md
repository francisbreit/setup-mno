<p align="center">
  <img src="1_codigo_fonte/setup-mno-logo.svg" alt="Setup MNO Logo" width="150px">
</p>

<h1 align="center">Setup MNO — Zero-Idle-RAM Docker Swarm Orchestrator</h1>

<p align="center">
  <strong>Self-host 158+ Automation, AI Agent, Messaging & DevOps stacks on Docker Swarm with Zero Open Firewall Ports, Local AES-256 Vault, and Native Multilingual Control Center (EN / PT-BR / ES).</strong>
</p>

<p align="center">
  <strong>🇺🇸 English</strong> •
  <a href="README.pt-BR.md">🇧🇷 Português (Brasil)</a> •
  <a href="README.es.md">🇪🇸 Español</a>
</p>

<p align="center">
  <a href="https://github.com/francisbreit/setup-mno/releases/latest"><img src="https://img.shields.io/github/v/release/francisbreit/setup-mno?label=release&color=brightgreen" alt="Latest Release"></a>
  <a href="https://github.com/francisbreit/setup-mno/actions/workflows/security-gate.yml"><img src="https://github.com/francisbreit/setup-mno/actions/workflows/security-gate.yml/badge.svg" alt="Security Gate"></a>
  <a href="https://github.com/francisbreit/setup-mno/stargazers"><img src="https://img.shields.io/github/stars/francisbreit/setup-mno?style=flat&color=yellow" alt="GitHub Stars"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-green.svg" alt="License MIT"></a>
  <img src="https://img.shields.io/badge/Arch-x86__64%20%7C%20ARM64-orange.svg" alt="x86_64 and ARM64">
  <img src="https://img.shields.io/badge/Languages-EN%20%7C%20PT--BR%20%7C%20ES-blue.svg" alt="English, Portuguese, Spanish">
</p>

<p align="center">
  <a href="#-quick-start">Quick Start</a> •
  <a href="#-security-architecture">Security</a> •
  <a href="#-comparison">Comparison</a> •
  <a href="#-158-homologated-applications">App Catalog</a> •
  <a href="https://francisbreit.github.io/setup-mno/">Docs Portal</a> •
  <a href="#-%EF%B8%8F-support--sponsorship">Donate / Sponsor</a>
</p>

---

## ⚡ Why Setup MNO?

Traditional self-hosted PaaS dashboards keep heavy Node.js/Go/PHP web daemons running permanently, consuming **1.5 GB to 2.5 GB of RAM** just to stay online — leaving almost nothing on budget VPSs or free ARM instances.

**Setup MNO** orchestrates **Docker Swarm**, **Traefik v3**, **Cloudflare Tunnel**, **AES-256 Vault + Swarm Secrets**, and **Whiptail CLI / Control Center** so your server stays fast, hardened, and predictable:

- **0 MB Idle Management Overhead:** Native Bash orchestration runs on demand, leaving 100% of your VPS RAM for n8n, LLMs, databases, and client workloads.
- **Zero Open Firewall Ports (Cloudflare Tunnel + Overlay Networks):** Expose services safely without opening ports `80`, `443`, `3000`, `5432`, or `9000` on the public internet. *(Traditional IP + DNS mode is also supported).*
- **158+ Homologated Production Stacks:** Single-command deployment for single tools and pre-wired enterprise combos (e.g., *Chatwoot + Evolution API v2 + RabbitMQ Quorum + MinIO S3*).
- **Native Multilingual (`EN` / `PT-BR` / `ES`):** Switch language seamlessly between terminal Whiptail menus and the **Control Center** web UI (`v4.44.8`).
- **True `x86_64` & `ARM64` Parity:** Built for Debian 11/12/13, Ubuntu 20.04/22.04/24.04, Oracle Cloud Always Free Ampere (`aarch64`), AWS Graviton, and **Windows 10/11 WSL2 + Docker Desktop** local labs.

---

## 🛡️ Security Architecture (3-Layer Hardening)

Since `v7.50.1` → `v7.50.3`, Setup MNO enforces zero-trust defaults across host, Swarm, and supply chain (details in [SECURITY.md](SECURITY.md)):

```mermaid
flowchart LR
    Internet["🌐 Public Internet"] -->|"HTTPS (Zero Open VPS Ports)"| CF["☁️ Cloudflare Tunnel / Edge MFA"]
    CF -->|"Encrypted Overlay (externa)"| Traefik["🔀 Traefik v3"]
    Traefik -->|"TCP Read-Only (POST=0, EXEC=0)"| SockProxy["🛡️ Docker Socket Proxy"]
    Traefik -->|"Isolated Overlay (interna)"| Apps["📦 158+ Swarm Stacks"]
    Vault["🔐 AES-256 Vault + Swarm Secrets"] -->|"/run/secrets & RAM Only"| Apps
```

1. **Supply Chain & Boundary Protection:** All release bundles include deterministic `SHA256SUMS.txt` (plus optional Ed25519 signatures via [`assinar_release_opensource.sh`](2_empacotador/assinar_release_opensource.sh)), path-traversal / symlink validation before extraction, and automated CI checks ([`security-gate.yml`](.github/workflows/security-gate.yml)).
2. **AES-256-CBC + PBKDF2 Vault & Docker Swarm Secrets:** Operational credentials (PostgreSQL, PgBouncer, MinIO, Portainer, Cloudflare API tokens) are encrypted under `/root/.setupmno_vault/` (`0700`/`0600`), injected via `/run/secrets/*` in Swarm RAM (`tmpfs`), and redacted from plaintext files on disk during install and updates.
3. **Internal Port Closure & Socket Isolation:** Databases and brokers (`5432`, `3306`, `5672`, `6333`, `8000`, `7474`, `7687`, `8082`, `8085`) stay strictly on isolated Swarm overlay networks. Traefik communicates exclusively through `tecnativa/docker-socket-proxy` (`POST=0`, `EXEC=0`, `SECRETS=0`).

---

## 🚀 Quick Start

Run as `root` on a clean **Debian / Ubuntu VPS** (`x86_64` or `ARM64`) or **Windows 10/11 WSL2 + Docker Desktop**:

```bash
curl -fsSL https://raw.githubusercontent.com/francisbreit/setup-mno/master/install.sh | bash
```

**Verify-first installation (recommended for security-conscious environments):**

```bash
curl -fsSLo install.sh https://raw.githubusercontent.com/francisbreit/setup-mno/master/install.sh
less install.sh
chmod +x install.sh && ./install.sh
```

> **Release Integrity:** Official packages, manifests (`SHA256SUMS.txt`), and release notes are published in [GitHub Releases](https://github.com/francisbreit/setup-mno/releases). See [SECURITY.md](SECURITY.md) for offline verification commands.

---

## 🏆 Comparison

| Feature | **Setup MNO (Open-Source)** | Coolify / Easypanel | Standalone Portainer | Ad-Hoc Compose Scripts |
| :--- | :---: | :---: | :---: | :---: |
| **Idle Control RAM** | **0 MB** (on-demand CLI + lightweight Swarm UI) | 1.5 GB – 2.5 GB | 300 MB – 500 MB | Varies |
| **Public Firewall Exposure** | **Zero Open Ports** (Cloudflare Tunnel native) | Multiple open ports | `9000`/`9443` exposed | `80`/`443` exposed |
| **Orchestration Engine** | **Docker Swarm** (secrets, rolling updates, rollback) | Single-host / Compose | Manual stacks | Plain Compose |
| **Pre-Wired Multi-App Combos** | **Yes** (Chatwoot + Evolution v2 + RabbitMQ + S3) | Individual templates | Manual wiring | Rare |
| **Secrets Protection** | **AES-256 Vault + Swarm Secrets** (`tmpfs`) | `.env` plaintext files | Manual secrets | `.env` plaintext |
| **Multilingual UX** | **Native EN / PT-BR / ES** (CLI & Web) | Web only (partial) | English | None |
| **Windows WSL2 Local Lab** | **Official 1:1 Parity** | Heavy / Complex | Basic | Error-prone |

---

## 📦 158+ Homologated Applications

Browse the complete architecture and interactive catalog in the [Docs Portal](https://francisbreit.github.io/setup-mno/) *(or open `1_codigo_fonte/ferramentas.html` locally)*:

- **🤖 AI, Agents & RAG:** Dify, Flowise, AnythingLLM, Open WebUI, Ollama, vLLM, Qdrant, ChromaDB, Weaviate, Milvus, Neo4j, Memgraph, Cognee, LibreTranslate.
- **⚙️ Workflow & Automation:** n8n (Standard, Redis Queue & V3), Activepieces, Kestra, Windmill.
- **💬 Omnichannel & WhatsApp:** Chatwoot (Standard & Unlocked), Evolution API v2, WAHA, Evolution Go, Typebot, QuePasa.
- **📧 CRM, Marketing & Growth:** Mautic 7 (Standard & WhatsApp Mkt), Twenty CRM, Listmonk, WordPress, Ghost.
- **🗄️ Databases & Storage:** PostgreSQL 16 + PgBouncer, MySQL 8, MariaDB, Redis, MinIO S3, ClickHouse, Metabase, Directus, PocketBase.
- **🛡️ Observability & Ops:** Traefik v3, Portainer CE, Dozzle, Beszel, Uptime Kuma, Prometheus/Grafana stacks, AdGuard Home, Vaultwarden.

---

## 📸 Visual Tour *(Screenshots Coming Soon)*

Clean walkthrough screenshots of the multilingual Whiptail installer and Control Center Web UI are being curated under [`docs/assets/`](docs/assets/) *(sanitized lab environment — zero real credentials or production domains)*.

---

## 📚 Documentation, Tutorials & Community

- 📖 **Official Multilingual Docs (EN / PT-BR / ES):** [francisbreit.github.io/setup-mno](https://francisbreit.github.io/setup-mno/)
- 📜 **Release Policy & Changelog:** [RELEASE_POLICY.md](RELEASE_POLICY.md) • [CHANGELOG.md](CHANGELOG.md)
- 🤝 **Contributing & Engineering Rules:** [CONTRIBUTING.md](CONTRIBUTING.md) • [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)
- 🎓 **Academia MNO:** `https://academia.manualnegocioonline.com.br` *(em breve)*
- 📺 **YouTube Tutorials (`@FrancisMNO`):** `https://www.youtube.com/@FrancisMNO` *(em breve)*
- 🌐 **Official Website:** `https://manualnegocioonline.com.br` *(em breve)*

---

## ❤️ Support & Sponsorship

**Setup MNO** is 100% free and MIT-licensed. Your sponsorship directly funds **CI/CD runners, ARM64 & x86 VPS test labs, security audits, and homologation of new open-source AI & automation stacks**.

### 🌍 International Donations (Ko-fi, Cards & PayPal)

<p align="left">
  <a href="https://ko-fi.com/francismno">
    <img src="https://img.shields.io/badge/Support_on-Ko--fi-FF5E5B?style=for-the-badge&logo=ko-fi&logoColor=white" alt="Support on Ko-fi">
  </a>
  <a href="https://www.paypal.com/donate/?business=DFVXQSX3Q8KF8&no_recurring=0&currency_code=BRL">
    <img src="https://img.shields.io/badge/Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white" alt="Donate with PayPal">
  </a>
</p>

- **Ko-fi (PayPal & International Cards — 0% platform fee):** [ko-fi.com/francismno](https://ko-fi.com/francismno)
- **Direct PayPal Donate:** [Click here to support via PayPal](https://www.paypal.com/donate/?business=DFVXQSX3Q8KF8&no_recurring=0&currency_code=BRL)

### 🇧🇷 Brasil — Pix (Chave Aleatória PJ)

<p align="left">
  <img src="docs/assets/pix-qr.svg" alt="QR Code Pix Setup MNO" width="180">
</p>

- **Chave Aleatória (EVP):** `c36a9fe1-3372-4321-9f1d-9651d817919f`
- **Pix Copia e Cola:**
  ```text
  00020126580014br.gov.bcb.pix0136c36a9fe1-3372-4321-9f1d-9651d817919f5204000053039865802BR5908SETUPMNO6006BRASIL62070503***6304AEE7
  ```

---

## 📄 License

Distributed under the **MIT License**. See [LICENSE](LICENSE) for full details.

<p align="center">
  Built with passion by <strong>Francis Breit (Francis MNO)</strong> for the global self-hosted & open-source community.
</p>
