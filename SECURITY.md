# Security Policy — Setup MNO

## Arquitetura de Fronteira: Código Público vs. Segredos Privados

O Setup MNO adota o princípio de **Zero Segredos no Repositório (Zero-Trust Boundary)**:

1. **O que é público e auditável no GitHub:**
   - Todos os scripts do instalador Open-Source (`install.sh`, `1_codigo_fonte/setup-mno-open.sh`, `1_codigo_fonte/x86/`, `1_codigo_fonte/arm/`).
   - O código-fonte do **Setup MNO Control Center** (`1_codigo_fonte/setupmno-control/`).
   - Pipelines de auditoria automatizada (`security-boundary_test.sh`, `supply_chain.py`, GitHub Actions `.github/workflows/security-gate.yml`).
   - Manifestos de integridade (`SHA256SUMS.txt`, evidências de supply chain `.control-package/manifest.json` e chaves **públicas** de verificação de release).

2. **O que NUNCA entra no GitHub público:**
   - Chaves privadas de assinatura de release (`*.key`, `*.pem`, `*.sec`, `*.agekey`, `*.priv`, `.setupmno-private/`).
   - Senhas de empacotamento comercial, scripts de compilação SHC (`*.x.c`) e artefatos binários comerciais (`3_distribuicao/`).
   - Credenciais operacionais geradas em tempo de execução por servidor (`cloudflare_credentials`, `dados_portainer`, tokens, senhas de banco e cofres locais). Cada servidor gera seus próprios segredos aleatórios únicos no momento da instalação.

> Segurança real não depende de esconder o código-fonte, e sim de **nunca compartilhar segredos estáticos entre instalações** e **verificar criptograficamente** cada pacote baixado.

---

## Verificando a Integridade de Downloads e Releases

### 1. Verificação automática no instalador Open-Source
O instalador (`install.sh` / `1_codigo_fonte/setup-mno-open.sh`):
- Valida a árvore do arquivo `.tar.gz` / `.zip` **antes** da extração para bloquear *path traversal* (`..`), caminhos absolutos, symlinks fora da árvore permitida e arquivos especiais.
- Verifica a assinatura e o manifesto `SHA256SUMS.txt` sempre que disponíveis no release oficial ou no pacote local.
- Valida o manifesto determinístico de supply chain em `.control-package/manifest.json` quando empacotado.

### 2. Verificação manual de pacotes de Release (`3B_distribuicao_opensource/`)
```bash
# Verificar integridade SHA-256 de todos os artefatos
sha256sum -c SHA256SUMS.txt

# Verificar assinatura Ed25519 (quando SHA256SUMS.txt.sig e a chave pública estiverem presentes)
openssl pkeyutl -verify -pubin -inkey setupmno-release.pub \
  -rawin -in SHA256SUMS.txt -sigfile SHA256SUMS.txt.sig
```

---

## Reportando Vulnerabilidades (Responsible Disclosure)

If you discover a security vulnerability in Setup MNO, please report it responsibly **before** publishing an exploit or issue with sensitive details:

- **Canal privado:** Envie detalhes para o mantenedor **Francis Breit (Francis MNO)** através dos canais oficiais em [manualnegocioonline.com.br](https://manualnegocioonline.com.br) ou via **GitHub Private Vulnerability Reporting** (`Security -> Advisories -> Report a vulnerability`), caso habilitado no repositório.
- **Nunca inclua** tokens reais da Cloudflare, senhas de Portainer/MinIO/PostgreSQL, IPs privados de produção ou logs com segredos em issues públicas.
- Inclua versão afetada (`VERSIONSETUP`), arquitetura (`x86_64` ou `aarch64`), passos para reprodução em ambiente isolado e impacto estimado.
