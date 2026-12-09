# Contributing to Setup MNO

🇺🇸 **English** • 🇧🇷 Contribuições em Português e 🇪🇸 Español são igualmente bem-vindas!

Thank you for helping improve **Setup MNO**! Because this orchestrator provisions real Docker Swarm infrastructure, security and cross-architecture parity are non-negotiable.

---

## Repository Architecture

| Path | Purpose |
| :--- | :--- |
| `install.sh` & `1_codigo_fonte/setup-mno-open.sh` | Open-source entrypoint bootstrapper (must stay byte-identical!) |
| `1_codigo_fonte/x86/SetupLowCodeMno/` | Bash installers & modules for `x86_64` / `amd64` |
| `1_codigo_fonte/arm/SetupLowCodeMno/` | Bash installers & modules for `ARM64` / `aarch64` |
| `1_codigo_fonte/setupmno-control/` | Go backend, web Control Center UI, i18n packs & test suite |
| `2_empacotador/` | Open-source distribution packager, version bumper & Ed25519 signer |
| `docs-site/` | Multilingual documentation portal (Astro Starlight on GitHub Pages) |
| `docs/releases/` | Official release notes following `RELEASE_POLICY.md` |

---

## Mandatory Engineering Rules

1. **Strict `x86` ↔ `ARM64` Parity:**
   Shared scripts under `1_codigo_fonte/x86/SetupLowCodeMno/` and `1_codigo_fonte/arm/SetupLowCodeMno/` must match identically (`cmp -s`), except explicit arch-specific files (`dockerswarm.sh`, `install.sh`, `waha.sh`).
2. **Bootstrap Sync:**
   Never edit `install.sh` alone — `1_codigo_fonte/setup-mno-open.sh` and `install.sh` must stay byte-identical.
3. **Zero Secrets / Hardening Compliance:**
   - Never hardcode passwords, tokens, IPs, or sample domains with real secrets.
   - New database/admin stacks must **never** expose internal ports (e.g. `5432`, `3306`, `5672`, `6333`, `8000`) on host `0.0.0.0`; route traffic via isolated overlay networks (`interna` / `externa`) and **Docker Swarm Secrets** + `setupmno_vault.sh`.
   - Never mount `/var/run/docker.sock` directly with write permissions; use the read-only `socket_proxy` endpoint (`tcp://socket_proxy_socket-proxy:2375`).
4. **Multilingual Consistency (`EN / PT-BR / ES`):**
   UI/CLI additions should support all 3 languages (`setupmno_i18n` packs & web locales) and run `i18n_test.sh`.
5. **`BETA` Maturity Labels:**
   Experimental or unvalidated features must stay explicitly marked `BETA` per `RELEASE_POLICY.md`.

---

## Local Verification Before Opening a Pull Request

Run the CI security & regression suite locally:

```bash
bash 1_codigo_fonte/setupmno-control/vault_test.sh
bash 1_codigo_fonte/setupmno-control/security-boundary_test.sh
bash 1_codigo_fonte/setupmno-control/i18n_test.sh
bash 1_codigo_fonte/setupmno-control/bootstrap-handoff_test.sh
python3 -B 1_codigo_fonte/setupmno-control/supply_chain_test.py -v
(cd 1_codigo_fonte/setupmno-control && node frontend_test.js)
```

For full packaging validation:

```bash
bash 2_empacotador/gerar_distribuicao_opensource.sh
bash 2_empacotador/assinar_release_opensource.sh --verify 3B_distribuicao_opensource
```

---

## Pull Request Workflow

1. Fork `francisbreit/setup-mno` and create a descriptive branch (`fix/...`, `feat/...`, `docs/...`).
2. Keep changes scoped and preserve existing comments/docstrings.
3. Verify all tests above pass without skipped or relaxed assertions.
4. Submit your PR using the repository template.
