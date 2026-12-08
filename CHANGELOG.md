# Changelog — Setup MNO

Todas as mudanças relevantes de arquitetura, recursos, blindagem de segurança e correções de bugs do Setup MNO são documentadas neste arquivo seguindo a [Política de Releases](./RELEASE_POLICY.md).

---

## [7.50.3] — 2026-12-08 *(Latest — Cofre AES-256 para Credenciais Cloudflare & Tradicional)*

### Correções de Bugs (`Bug Fixes`)
- **Redação automática de `CLOUDFLARE_API_TOKEN` em disco (`setupmno_vault.sh`):** O comando de migração executado na atualização (`setupmno_vault_migrate_legacy`) agora valida a criptografia de `cloudflare_credentials`, `tradicional_credentials` e perfis `/root/.setupmno/domains/credentials.d/*.env` e substitui `CLOUDFLARE_API_TOKEN` em texto claro por `CLOUDFLARE_API_TOKEN='[PROTEGIDO_NO_COFRE_AES256]'`, mantendo metadados (`CLOUDFLARE_ACCOUNT_ID`, `CLOUDFLARE_ZONE_ID`, `TUNNEL_ID`) e compatibilidade total com `source` via `setupmno_vault_load_cf_token` na memória do shell.
- **Proteção na gravação e rotação de tokens (`dockerswarm.sh`, `cloudflare-mfa.sh`, `domain_profiles.sh`):** Novas instalações, configurações Tradicional com DNS Cloudflare e atualizações de token MFA agora gravam o segredo no Cofre AES-256 e redigem o arquivo em disco imediatamente em produção.

### Blindagem & Segurança (`Security`)
- Cobertura expandida em `vault_test.sh` e `security-boundary_test.sh` garantindo idempotência de `--migrate`, restauração transparente em RAM ao fazer `source` e ausência do token em texto claro no disco.

---

## [7.50.2] — 2026-12-08 *(Migração & Redação Automática no Update)*

### Correções de Bugs (`Bug Fixes`)
- **Migração automática no bootstrap (`install.sh` / `setup-mno-open.sh`):** Servidores atualizados a partir de versões antigas agora executam `setupmno_vault_migrate_legacy` automaticamente ao final da sincronização de arquivos, importando credenciais para o Cofre AES-256, verificando a descriptografia e substituindo senhas em texto claro por `[PROTEGIDO_NO_COFRE_AES256]` em `~/dados_portainer/dados_portainer` e `~/dados_minio/dados_minio`.
- **Leitores Vault-first em massa (`x86`, `ARM`, Control Center e App Studio):** Atualizados `155` scripts `x86`/`ARM`, `installer-template.sh`, `dockerswarm.sh`, `minio.sh`, `milvus.sh`, `plane.sh`, `hermes.sh`, `appstudio_engine.sh` e `fleet-clone.sh` para consumir `setupmno_vault_load_portainer_env` e `setupmno_vault_load_minio_env` antes do fallback legado.

### Novas Features (Novidades)
- **Detecção e endurecimento de stacks antigas (`--check-stacks` / `--harden-stacks`):** O update alerta sobre stacks legadas em execução (`postgres` com `5432`/env ou `traefik` sem `socket_proxy`) e oferece remediação em 1 comando sem causar reinício inesperado durante o `curl | bash`.

### Blindagem & Segurança (`Security`)
- Novas instalações já nascem com `dados_portainer` e `dados_minio` redigidos em `0700`/`0600` e manifestos `/root/*.yaml` travados em `0600`.
- `vault_test.sh` e `security-boundary_test.sh` ampliados para validar redação automática, idempotência e cobertura Vault-first em todos os leitores.

---

## [7.50.1] — 2026-12-08 *(Blindagem Completa em 3 Camadas)*

Versão focada integralmente no endurecimento de segurança Open-Source (Supply Chain no GitHub, Cofre Criptografado + Docker Secrets no servidor, e Fechamento de Portas + Socket Proxy). Control Center `v4.44.8`, compatível com `x86_64`, `ARM64` e Windows WSL2.

### Blindagem & Segurança (`Security`)
- **Camada 1 — Fronteira GitHub Público vs Privado & Supply Chain:**
  - Ampliação do `.gitignore` para bloquear chaves privadas (`*.key`, `*.pem`, `*.sec`, `*.agekey`, `*.priv`), cofres locais (`*.vault`, `.setupmno_vault/`, `.setupmno-private/`), arquivos intermediários SHC (`*.x.c`) e credenciais operacionais (`cloudflare_credentials`, `dados_portainer`).
  - Criação da política [`SECURITY.md`](./SECURITY.md) com guia de verificação `SHA-256` / Ed25519 e canal de *Responsible Disclosure*.
  - Endurecimento de [`install.sh`](./install.sh) e [`1_codigo_fonte/setup-mno-open.sh`](./1_codigo_fonte/setup-mno-open.sh): substituição do download `curl | tar` direto por download com TLS 1.2+ em diretório `mktemp` (`0700`), bloqueio prévio de *path traversal* (`..`, `/`) e symlinks que escapam da árvore do pacote em `.tar.gz` e `.zip`, exibição de hash `SHA-256` verificado e suporte a validação de `SHA256SUMS.txt` + assinatura Ed25519.
  - Adição do assinador offline [`2_empacotador/assinar_release_opensource.sh`](./2_empacotador/assinar_release_opensource.sh) (recusa gravar chave privada dentro do repositório Git).
  - Adição de CI automático no GitHub Actions ([`.github/workflows/security-gate.yml`](./.github/workflows/security-gate.yml)) e do portão estático/funcional [`security-boundary_test.sh`](./1_codigo_fonte/setupmno-control/security-boundary_test.sh).
- **Camada 2 — Cofre Criptografado no Servidor + Docker Secrets:**
  - Novo motor [`setupmno_vault.sh`](./1_codigo_fonte/x86/SetupLowCodeMno/setupmno_vault.sh) (`x86` e `ARM`) utilizando criptografia **AES-256-CBC + PBKDF2 (100.000 iterações)** em `/root/.setupmno_vault/` (`0700`/`0600`) com chave mestra única por servidor e exportação direta via `stdin` para **Docker Swarm Secrets** (em RAM `tmpfs`).
  - PostgreSQL (`dockerswarm.sh` `x86`/`ARM`) migrado de `POSTGRES_PASSWORD` para `POSTGRES_PASSWORD_FILE=/run/secrets/postgres_password` (`setupmno_postgres_password`).
  - PgBouncer (`dockerswarm.sh` `x86`/`ARM`) migrado para secrets `setupmno_pgbouncer_ini` e `setupmno_pgbouncer_userlist` (`UID 70`, modo `0400`), removendo `DB_PASSWORD` do ambiente e arquivos abertos em `/etc/pgbouncer`.
  - MinIO (`minio.sh` `x86`/`ARM`) migrado para `MINIO_ROOT_PASSWORD_FILE=/run/secrets/minio_root_password` via Docker Secret e escrita atômica `0700`/`0600` de `~/dados_minio/dados_minio`.
  - Portainer (`dockerswarm.sh`), `cloudflare-mfa.sh`, `configure-control.sh` e `strap.sh` integrados ao Cofre com endurecimento `chmod 700` / `chmod 600` e migração legada (`--migrate`).
- **Camada 3 — Fechamento de Portas Internas + Docker Socket Proxy:**
  - Remoção da porta exposta `5432:5432` do PostgreSQL (`dockerswarm.sh` `x86`/`ARM`), restringindo o acesso à rede overlay `interna`.
  - Implantação automática de `tecnativa/docker-socket-proxy:v0.4.2` (pinado por digest `sha256`) em rede isolada `--internal --opt encrypted socket_proxy` com permissões estritas somente leitura (`POST=0`, `EXEC=0`, `SECRETS=0`, `CONFIGS=0`, `VOLUMES=0`, `IMAGES=0`).
  - Traefik (`TRADICIONAL` e `CLOUDFLARE_TUNNEL` em `x86`/`ARM`) isolado para `tcp://socket_proxy_socket-proxy:2375` sem montagem de `/var/run/docker.sock`.
  - Fechamento de portas publicadas em `0.0.0.0` nos módulos `odoo.sh` (`5434:5432`), `moodle.sh` (`3307:3306`), `rabbitmq.sh` (`5672`/`15672`), combos `chatwoot*` (`5672`/`15672`), `qdrant.sh` (`6333`/`6334`), `chromadb.sh` (`8000`), `neo4j.sh` (`7474`/`7688`), `memgraph.sh` (`7687`/`7688`), `redicommander.sh` (`8082`), `weaviate.sh` (`8085`), `cognee.sh` (`8001`), `openclawpro.sh` (`7474`/`7687`/`6333`/`6334`/`8001`) e `dozzle.sh` (`4040:8080`, passando a usar `socket_proxy` ou `:ro`).

### Novas Features (Novidades)
- **Política Oficial de Releases & Automação GitHub Releases:** Adição de [`RELEASE_POLICY.md`](./RELEASE_POLICY.md), histórico [`CHANGELOG.md`](./CHANGELOG.md), notas por tag em `docs/releases/`, helper [`2_empacotador/definir_versao.sh`](./2_empacotador/definir_versao.sh) e workflow [`.github/workflows/release.yml`](./.github/workflows/release.yml) para publicação automática de artefatos e controle de `Latest`.
- **Auditoria ampliada no Diagnóstico de Segurança (`securitydiagnostic.sh`):** Exibição local do estado do Cofre (`/root/.setupmno_vault`), permissões de credenciais (`600`), status do `Docker Socket Proxy` e detecção de portas internas/de banco expostas em containers ativos.

### Correções de Bugs (`Bug Fixes`)
- **PgBouncer (`dockerswarm.sh` `x86`/`ARM`):** Corrigido o bug histórico `$postgres_senhapostgres` (variável inexistente que gerava hash MD5 vazio em `/etc/pgbouncer/userlist.txt`) para o cálculo correto `"${postgres_senha}postgres"` + eliminação de `chmod 644 /etc/pgbouncer/*`.
- **Consistência de empacotamento open-source (`gerar_distribuicao_opensource.sh`):** Inclusão de `MANIFEST.sha256` determinístico por arquitetura (`x86`/`arm`), preservação explícita de symlinks locais válidos (`zip --symlinks`) e validação obrigatória de sincronia entre `/install.sh` e `1_codigo_fonte/setup-mno-open.sh`.

---

## [7.50.0] — 2026-12-07 *(Snapshot Pré-Blindagem — Baseline Funcional)*

Última versão antes da introdução das 3 camadas de blindagem da `v7.50.1`. Mantida como referência histórica de funcionalidades base.

### Novas Features (Novidades)
- **Sistema Multilíngue Completo (`pt-BR`, `en`, `es`):**
  - Escolha trilíngue no início da instalação (pulando automaticamente quando `/root/.setupmno_config/language` já existir em atualizações).
  - Tradução de menus SSH/Whiptail, scripts essenciais `x86`/`ARM`, 167 instaladores de aplicativos, fluxo do Control Center e catálogo HTML.
  - Control Center Web (`v4.44.8`) e tela de login com seletor instantâneo de idioma e sincronização bidirecional Web ↔ Servidor SSH via API.
- **Setup N8N V3 — FILA (`QUEUE`)**: Novo setup no catálogo utilizando `n8n@3.4.1` com runners externos em Docker Swarm.

### Blindagem & Segurança (`Security`)
- Remoção inicial de credenciais hardcoded, segredos estáticos e endereços IP reais de desenvolvimento no código-fonte público.

### Correções de Bugs (`Bug Fixes`)
- Alinhamento da largura do menu principal no Whiptail em modos normal e compacto com título completo no cabeçalho após introdução do sistema multilíngue.
- Tradução das mensagens de progresso durante instalação e sincronização do Control Center respeitando o idioma ativo.
- Correção do bootstrap GitHub Open-Source (`install.sh`) para preservar `.control` e estado do plano durante atualizações de servidores existentes.
