---
title: Blindaje Zero-Trust en 3 Capas
description: Cómo Setup MNO protege la cadena de suministro, las credenciales en bóveda cifrada y las redes Swarm.
---

Desde la versión `v7.50.1` hasta la `v7.50.3`, Setup MNO aplica controles de seguridad en 3 capas por defecto:

## Capa 1 — Cadena de Suministro y Frontera Pública

- Cero claves privadas, tokens ni credenciales versionadas en Git.
- `install.sh` descarga por TLS 1.2+ en directorio aislado `mktemp` (`0700`) y bloquea **path traversal (`..`)** o *symlinks* externos antes de extraer archivos `.tar.gz` y `.zip`.
- Releases verificables mediante `SHA256SUMS.txt` y firma **Ed25519** (`2_empacotador/assinar_release_opensource.sh`).

## Capa 2 — Bóveda AES-256-CBC + Docker Swarm Secrets

- Las credenciales (`PostgreSQL`, `PgBouncer`, `MinIO`, `Portainer`, tokens de `Cloudflare`) se cifran localmente con **AES-256-CBC + PBKDF2** (100.000 iteraciones) en `/root/.setupmno_vault/` (`0700`/`0600`).
- Los contenedores montan secretos en RAM (`tmpfs` en `/run/secrets/*`) y las copias en texto claro del disco se redactan a `[PROTEGIDO_NO_COFRE_AES256]`.

## Capa 3 — Cierre de Puertos Internos + Socket Proxy

- Puertos internos (`5432`, `3306`, `5672`, `6333`, `8000`, `7474`, `7687`, `8082`, `8085`) permanecen aislados en redes overlay (`interna`).
- **Traefik v3** consulta Docker únicamente a través de `tecnativa/docker-socket-proxy` en modo solo lectura (`POST=0`, `EXEC=0`, `SECRETS=0`).
