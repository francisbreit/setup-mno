---
title: Blindagem em 3 Camadas (Zero-Trust)
description: Como o Setup MNO protege cadeia de suprimentos, senhas em cofre criptografado e redes internas no Docker Swarm.
---

Da versão `v7.50.1` até a `v7.50.3`, o Setup MNO aplica segurança em 3 camadas por padrão:

## Camada 1 — Fronteira Pública & Cadeia de Suprimentos (Supply Chain)

- Zero chaves privadas, senhas estáticas, arquivos `.x.c` ou credenciais versionados no Git.
- O `install.sh` baixa pacotes via TLS 1.2+ para diretório isolado `mktemp` (`0700`) e bloqueia **path traversal (`..`)** ou *symlinks* maliciosos em arquivos `.tar.gz` e `.zip` antes de extrair.
- Cada release oficial traz manifesto `SHA256SUMS.txt` determinístico e suporte a assinatura offline **Ed25519** (`2_empacotador/assinar_release_opensource.sh`).

## Camada 2 — Cofre AES-256-CBC + Docker Swarm Secrets

- Credenciais operacionais (`PostgreSQL`, `PgBouncer`, `MinIO`, `Portainer`, tokens da `Cloudflare`) são criptografadas localmente com **AES-256-CBC + PBKDF2** (100.000 iterações) em `/root/.setupmno_vault/` (`0700`/`0600`) usando chave mestra exclusiva do servidor.
- Bancos e storage recebem senhas exclusivamente em memória RAM (`tmpfs` em `/run/secrets/*` via `POSTGRES_PASSWORD_FILE` e `MINIO_ROOT_PASSWORD_FILE`).
- Credenciais legadas em texto claro são migradas automaticamente na atualização por `setupmno_vault_migrate_legacy` e substituídas no disco por `[PROTEGIDO_NO_COFRE_AES256]`.

## Camada 3 — Fechamento de Portas Internas + Socket Proxy

- Portas internas de bancos e filas (`5432`, `3306`, `5672`, `6333`, `8000`, `7474`, `7687`, `8082`, `8085`) permanecem restritas às redes overlay isoladas (`interna`).
- O **Traefik v3** nunca monta `/var/run/docker.sock` diretamente — utiliza o serviço `tecnativa/docker-socket-proxy` em rede `--internal` com permissões estritas somente leitura (`POST=0`, `EXEC=0`, `SECRETS=0`).
