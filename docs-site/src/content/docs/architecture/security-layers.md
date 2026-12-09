---
title: 3-Layer Zero-Trust Security Architecture
description: How Setup MNO hardens supply chain, secrets management, and Docker Swarm networking.
---

Starting in `v7.50.1` through `v7.50.3`, Setup MNO ships with a 3-layer security architecture enabled by default:

## Layer 1 — Supply Chain & Public Repository Boundary

- Zero static keys, credentials, `.x.c` intermediate artifacts, or secrets are tracked in Git.
- `install.sh` downloads over TLS 1.2+ into an isolated `mktemp` (`0700`) directory and rejects **path traversal (`..`)** or external symlinks inside `.tar.gz` and `.zip` archives before extraction.
- Releases ship with deterministic `SHA256SUMS.txt` manifests and optional offline **Ed25519** signatures (`2_empacotador/assinar_release_opensource.sh`).

## Layer 2 — Local AES-256 Vault + Docker Swarm Secrets

- Sensitive credentials (`PostgreSQL`, `PgBouncer`, `MinIO`, `Portainer`, `Cloudflare API tokens`) are encrypted locally using **AES-256-CBC + PBKDF2** (100,000 iterations) inside `/root/.setupmno_vault/` (`0700`/`0600`) with a per-host random master key.
- Database and storage stacks mount secrets in RAM (`tmpfs`) via `/run/secrets/*` (`POSTGRES_PASSWORD_FILE`, `MINIO_ROOT_PASSWORD_FILE`) instead of plain environment variables.
- Legacy plaintext credentials are automatically migrated on upgrade via `setupmno_vault_migrate_legacy` and replaced on disk with `[PROTEGIDO_NO_COFRE_AES256]`.

## Layer 3 — Zero Open Ports & Socket Proxy Isolation

- Internal databases and message brokers (`5432`, `3306`, `5672`, `6333`, `8000`, `7474`, `7687`, `8082`, `8085`) are restricted to encrypted Swarm overlay networks (`interna`).
- **Traefik v3** never mounts `/var/run/docker.sock` directly — it queries cluster metadata through `tecnativa/docker-socket-proxy` on an isolated `--internal` network (`POST=0`, `EXEC=0`, `SECRETS=0`).
