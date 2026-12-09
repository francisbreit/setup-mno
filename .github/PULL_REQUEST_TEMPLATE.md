## Summary

Describe the problem solved or feature added, and reference any related issues.

## Checklist (Required before Merge)

- [ ] **x86 ↔ ARM64 parity verified:** Shared scripts under `1_codigo_fonte/x86/SetupLowCodeMno/` and `1_codigo_fonte/arm/SetupLowCodeMno/` match (`cmp -s`), or arch differences are intentionally scoped.
- [ ] **Bootstrap sync verified:** `/install.sh` matches `1_codigo_fonte/setup-mno-open.sh` byte-for-byte (if modified).
- [ ] **Security boundary respected:** Zero plaintext secrets, zero internal ports exposed (`5432`, etc.), no direct writable `docker.sock` mount, and Swarm Secrets / `setupmno_vault.sh` used where sensitive data exists.
- [ ] **Multilingual check:** If UI or CLI text changed, updated `EN` / `PT-BR` / `ES` packs cleanly.
- [ ] **Tests passed locally:**
  - [ ] `bash 1_codigo_fonte/setupmno-control/vault_test.sh`
  - [ ] `bash 1_codigo_fonte/setupmno-control/security-boundary_test.sh`
  - [ ] `bash 1_codigo_fonte/setupmno-control/i18n_test.sh`
  - [ ] `bash 1_codigo_fonte/setupmno-control/bootstrap-handoff_test.sh`
  - [ ] `python3 -B 1_codigo_fonte/setupmno-control/supply_chain_test.py -v`
  - [ ] `(cd 1_codigo_fonte/setupmno-control && node frontend_test.js)`
