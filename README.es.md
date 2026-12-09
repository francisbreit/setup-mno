<p align="center">
  <img src="1_codigo_fonte/setup-mno-logo.svg" alt="Setup MNO Logo" width="150px">
</p>

<h1 align="center">Setup MNO — Orquestador Docker Swarm Open-Source (0 MB RAM Ociosa)</h1>

<p align="center">
  <strong>Nube privada ligera y blindada para desplegar 158+ aplicaciones de automatización, Agentes de IA, WhatsApp y DevOps sin consumir memoria RAM con paneles web pesados.</strong>
</p>

<p align="center">
  <a href="README.md">🇺🇸 English</a> •
  <a href="README.pt-BR.md">🇧🇷 Português (Brasil)</a> •
  <strong>🇪🇸 Español</strong>
</p>

<p align="center">
  <a href="https://github.com/francisbreit/setup-mno/releases/latest"><img src="https://img.shields.io/github/v/release/francisbreit/setup-mno?label=release&color=brightgreen" alt="Último Release"></a>
  <a href="https://github.com/francisbreit/setup-mno/actions/workflows/security-gate.yml"><img src="https://github.com/francisbreit/setup-mno/actions/workflows/security-gate.yml/badge.svg" alt="Security Gate"></a>
  <a href="https://github.com/francisbreit/setup-mno/stargazers"><img src="https://img.shields.io/github/stars/francisbreit/setup-mno?style=flat&color=yellow" alt="GitHub Stars"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/Licencia-MIT-green.svg" alt="Licencia MIT"></a>
  <img src="https://img.shields.io/badge/Arquitectura-x86__64%20%7C%20ARM64-orange.svg" alt="x86_64 y ARM64">
  <img src="https://img.shields.io/badge/Idiomas-ES%20%7C%20EN%20%7C%20PT--BR-blue.svg" alt="Español, Inglés y Portugués">
</p>

<p align="center">
  <a href="#-instalaci%C3%B3n-r%C3%A1pida">Instalación</a> •
  <a href="#%EF%B8%8F-arquitectura-de-seguridad-en-3-capas">Seguridad</a> •
  <a href="#-comparativa-t%C3%A9cnica">Comparativa</a> •
  <a href="#-ecosistema-de-158-aplicaciones">Catálogo</a> •
  <a href="https://francisbreit.github.io/setup-mno/es/">Documentación</a> •
  <a href="#-%EF%B8%8F-apoya-el-proyecto">Donar / Patrocinar</a>
</p>

---

## ⚡ ¿Qué es Setup MNO?

Mientras los paneles tradicionales consumen entre **1.5 GB y 2.5 GB de RAM** solo para mantenerse activos, **Setup MNO** orquesta **Docker Swarm**, **Traefik v3**, **Cloudflare Tunnel**, **Bóveda AES-256 + Swarm Secrets** y menús interactivos **Whiptail + Control Center (`v4.44.8`)** bajo demanda:

- **0 MB de RAM Ociosa en la Gestión:** El 100% de la memoria de tu VPS queda disponible para tus flujos de n8n, bases de datos y agentes de IA.
- **Cero Puertos Abiertos en el Firewall:** Integración nativa con **Cloudflare Tunnel** y redes overlay aisladas (`interna`), evitando exponer `80`, `443`, `3000`, `5432` o `9000` a internet. *(El modo Tradicional por IP/DNS también está soportado).*
- **158+ Stacks Homologados en 1 Clic:** Despliega servicios individuales o combos empresariales preconfigurados (ej.: *Chatwoot + Evolution API v2 + RabbitMQ Quorum + MinIO S3*).
- **Multilingüe Nativo (`ES` / `EN` / `PT-BR`):** Cambio sincronizado entre los menús de terminal y el panel web Control Center.
- **Paridad Total `x86_64` y `ARM64` + Laboratorio WSL2:** Compatible con Debian 11/12/13, Ubuntu 20.04/22.04/24.04, instancias gratuitas **ARM64** (Oracle Cloud Ampere, AWS Graviton) y **Windows 10/11 con WSL2 + Docker Desktop**.

---

## 🛡️ Arquitectura de Seguridad en 3 Capas

Desde las versiones `v7.50.1` → `v7.50.3`, Setup MNO aplica controles *Zero-Trust* por defecto (ver detalles en [SECURITY.md](SECURITY.md)):

```mermaid
flowchart LR
    Internet["🌐 Internet Pública"] -->|"HTTPS (Cero Puertos Abiertos)"| CF["☁️ Cloudflare Tunnel / Access MFA"]
    CF -->|"Red Overlay (externa)"| Traefik["🔀 Traefik v3"]
    Traefik -->|"TCP Solo Lectura (POST=0, EXEC=0)"| SockProxy["🛡️ Docker Socket Proxy"]
    Traefik -->|"Red Aislada (interna)"| Apps["📦 158+ Stacks Swarm"]
    Vault["🔐 Bóveda AES-256 + Swarm Secrets"] -->|"/run/secrets & Solo RAM"| Apps
```

1. **Cadena de Suministro (Supply Chain):** Paquetes verificados con `SHA256SUMS.txt` (y firma **Ed25519** vía [`assinar_release_opensource.sh`](2_empacotador/assinar_release_opensource.sh)), bloqueo de *path traversal* y *symlinks* maliciosos antes de extraer, y portón automático en [GitHub Actions](.github/workflows/security-gate.yml).
2. **Bóveda `AES-256-CBC + PBKDF2` + Docker Swarm Secrets:** Credenciales de PostgreSQL, PgBouncer, MinIO, Portainer y tokens de Cloudflare se cifran en `/root/.setupmno_vault/` (`0700`/`0600`), se montan en RAM (`tmpfs` vía `/run/secrets/*`) y se redactan automáticamente del disco al instalar o actualizar.
3. **Cierre de Puertos Internos + Socket Proxy:** Bases de datos y colas (`5432`, `3306`, `5672`, `6333`, `8000`, `7474`, `7687`, `8082`, `8085`) permanecen aisladas en la red interna; Traefik consulta Docker únicamente a través de `tecnativa/docker-socket-proxy` (`POST=0`, `EXEC=0`, `SECRETS=0`).

---

## 💻 Instalación Rápida

En un servidor limpio (Debian/Ubuntu `x86_64` o `ARM64`) o en Windows 10/11 con **WSL2 + Docker Desktop**, ejecuta como **root**:

```bash
curl -fsSL https://raw.githubusercontent.com/francisbreit/setup-mno/master/install.sh | bash
```

**Modo verificable (descargar e inspeccionar antes de ejecutar):**

```bash
curl -fsSLo install.sh https://raw.githubusercontent.com/francisbreit/setup-mno/master/install.sh
less install.sh
chmod +x install.sh && ./install.sh
```

> **Integridad de Releases:** Descargas oficiales y sumas `SHA256SUMS.txt` en [GitHub Releases](https://github.com/francisbreit/setup-mno/releases). Consulta [SECURITY.md](SECURITY.md) para validar firmas.

---

## 🏆 Comparativa Técnica

| Criterio | **Setup MNO (Open-Source)** | Coolify / Easypanel | Portainer Puro | Scripts Sueltos |
| :--- | :---: | :---: | :---: | :---: |
| **Consumo de RAM Ociosa** | **0 MB** (terminal bajo demanda + UI ligera) | 1.5 GB ~ 2.5 GB | 300 MB ~ 500 MB | Variable |
| **Puertos Expuestos en VPS** | **Cero** (Cloudflare Tunnel nativo) | Múltiples puertos | Puertos `9000`/`9443` | Puertos `80`/`443` |
| **Orquestación** | **Docker Swarm** (secrets, réplicas y rollback) | Standalone / Compose | Stacks manuales | Compose simple |
| **Combos en 1 Clic** | **Sí** (Chatwoot + Evolution v2 + RabbitMQ + S3) | Contenedores sueltos | Manual | No |
| **Gestión de Secretos** | **Bóveda AES-256 + Swarm Secrets** | Archivos `.env` en claro | Manual | `.env` en claro |
| **Idiomas Nativos** | **ES / EN / PT-BR** (Terminal + Web) | Web (parcial) | Inglés | Ninguno |
| **Laboratorio Local WSL2** | **Paridad Real 1:1** | Pesado / Complejo | Básico | Limitado |

---

## 📦 Ecosistema de 158+ Aplicaciones

Explora todas las categorías en el [Portal de Documentación](https://francisbreit.github.io/setup-mno/es/) *(o abriendo `1_codigo_fonte/ferramentas.html` localmente)*:

- **🤖 IA, Agentes y RAG:** Dify, Flowise, AnythingLLM, Open WebUI, Ollama, vLLM, Qdrant, ChromaDB, Weaviate, Milvus, Neo4j, Memgraph, Cognee, LibreTranslate.
- **⚙️ Automatización y Workflows:** n8n (Estándar, Colas Redis y V3), Activepieces, Kestra, Windmill.
- **💬 Atención Omnicanal y WhatsApp:** Chatwoot (Estándar y Desbloqueado), Evolution API v2, WAHA, Evolution Go, Typebot, QuePasa.
- **📧 CRM y Marketing:** Mautic 7 (Estándar y WhatsMkt), Twenty CRM, Listmonk, WordPress, Ghost.
- **🗄️ Bases de Datos y Storage:** PostgreSQL 16 + PgBouncer, MySQL 8, MariaDB, Redis, MinIO S3, ClickHouse, Metabase, Directus, PocketBase.
- **🛡️ Infraestructura y Monitoreo:** Traefik v3, Portainer CE, Dozzle, Beszel, Uptime Kuma, AdGuard Home, Vaultwarden.

---

## 📸 Capturas de Pantalla *(Próximamente)*

Capturas limpias del instalador Whiptail y Control Center Web UI serán añadidas en [`docs/assets/`](docs/assets/) *(entorno de laboratorio sin credenciales reales)*.

---

## 📚 Documentación, Tutoriales y Comunidad

- 📖 **Portal Oficial de Documentación (ES / EN / PT-BR):** [francisbreit.github.io/setup-mno/es/](https://francisbreit.github.io/setup-mno/es/)
- 📜 **Política de Releases y Changelog:** [RELEASE_POLICY.md](RELEASE_POLICY.md) • [CHANGELOG.md](CHANGELOG.md)
- 🤝 **Guía para Contribuir:** [CONTRIBUTING.md](CONTRIBUTING.md) • [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)
- 🎓 **Academia MNO:** `https://academia.manualnegocioonline.com.br` *(em breve / próximamente)*
- 📺 **Canal de YouTube (`@FrancisMNO`):** `https://www.youtube.com/@FrancisMNO` *(em breve / próximamente)*
- 🌐 **Sitio Oficial:** `https://manualnegocioonline.com.br` *(em breve / próximamente)*

---

## ❤️ Apoya el Proyecto

**Setup MNO** es 100% gratuito bajo licencia **MIT**. Tus aportes financian **servidores de prueba ARM64/x86, auditorías de seguridad y la homologación de nuevas herramientas open-source**.

### 🌍 Donaciones Internacionales (Ko-fi y PayPal)

<p align="left">
  <a href="https://ko-fi.com/francismno">
    <img src="https://img.shields.io/badge/Apoyar_en-Ko--fi-FF5E5B?style=for-the-badge&logo=ko-fi&logoColor=white" alt="Apoyar en Ko-fi">
  </a>
  <a href="https://www.paypal.com/donate/?business=DFVXQSX3Q8KF8&no_recurring=0&currency_code=BRL">
    <img src="https://img.shields.io/badge/Donar-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white" alt="Donar con PayPal">
  </a>
</p>

- **Ko-fi (PayPal + Tarjetas internacionales — 0% comisión):** [ko-fi.com/francismno](https://ko-fi.com/francismno)
- **PayPal Donate:** [Haz clic aquí para apoyar vía PayPal](https://www.paypal.com/donate/?business=DFVXQSX3Q8KF8&no_recurring=0&currency_code=BRL)

### 🇧🇷 Brasil — Pix (Clave Aleatoria PJ)

<p align="left">
  <img src="docs/assets/pix-qr.svg" alt="QR Code Pix Setup MNO" width="180">
</p>

- **Clave Aleatoria PJ:** `c36a9fe1-3372-4321-9f1d-9651d817919f`

---

## 📄 Licencia

Distribuido bajo licencia **MIT**. Consulta [LICENSE](LICENSE) para más detalles.

<p align="center">
  Creado con pasión por <strong>Francis Breit (Francis MNO)</strong> para la comunidad self-hosted y open-source global.
</p>
