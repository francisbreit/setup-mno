# Política de Releases — Setup MNO

Este documento define as regras oficiais de versionamento, estrutura obrigatória de notas de lançamento, classificação de mudanças e publicação de **GitHub Releases** do **Setup MNO Open-Source**.

---

## 1. Versionamento (`MAJOR.MINOR.PATCH`)

O Setup MNO utiliza versionamento no formato `X.Y.Z` (ex.: `7.50.0`, `7.50.1`):

- **`PATCH` (`7.50.X`)**: Correções de bugs, melhorias de segurança/blindagem, ajustes de interface ou atualizações de dependências sem quebra de compatibilidade com stacks já implantadas.
- **`MINOR` (`7.X.0`)**: Adição de novos aplicativos ao catálogo, novas capacidades estruturais no Control Center, mudanças de arquitetura de painel ou grandes evoluções funcionais (ex.: Sistema Multilíngue completo, N8N V3 Queue).
- **`MAJOR` (`X.0.0`)**: Alteração incompatível de arquitetura base, reestruturação de redes/volumes Swarm ou quebra intencional de contratos anteriores.

### Regras de Maturidade (`beta` vs `stable`)
- Recursos ainda em amadurecimento mantêm o rótulo explícito **BETA** (no menu, Control Center, Help e notas de release).
- Uma tag `vX.Y.Z` marcada como **`Latest`** no GitHub representa exclusivamente uma versão **estável e homologada** aprovada em todos os portões automáticos do repositório.
- Tags de pré-lançamento utilizam sufixo (`vX.Y.Z-rc.1`, `vX.Y.Z-beta.1`), são publicadas como **Pre-release** e **nunca** recebem a marcação `Latest`.

---

## 2. Estrutura Obrigatória das Notas de Release

Todo arquivo em `docs/releases/vX.Y.Z.md` e todo resumo no `CHANGELOG.md` devem separar de forma clara e auditable:

1. **Resumo Executivo (`Snapshot`):** Contexto da entrega, commit base, versão do Control Center e nível de compatibilidade (`x86_64` / `ARM64` / `WSL2`).
2. **Novas Features (Novidades):** Novos setups, comandos, painéis, idiomas ou capacidades entregues ao usuário final.
3. **Blindagem & Segurança (`Security`):** Endurecimentos de rede, portas fechadas, gestão de segredos, validações de supply chain ou remoção de superfícies de ataque (sem nunca expor tokens, senhas ou dados de servidores reais).
4. **Correções de Bugs (`Bug Fixes`):** Falhas funcionais corrigidas, com explicação simples do sintoma anterior e do comportamento após a correção.
5. **Notas de Atualização e Limites (`Upgrade Notes`):** Passos manuais extras quando aplicáveis a servidores já em produção (ex.: migração de stacks antigas) e limitações conhecidas.
6. **Verificação de Integridade:** Referência aos arquivos `SHA256SUMS.txt`, assinatura Ed25519 (quando aplicável) e resultados dos portões de teste.

---

## 3. Processo Oficial de Corte de Release

1. **Atualizar a versão em todos os pontos canônicos** usando o script padronizado:
   ```bash
   bash 2_empacotador/definir_versao.sh <X.Y.Z>
   ```
2. **Escrever o changelog e as notas da versão:**
   - Atualizar [`CHANGELOG.md`](./CHANGELOG.md).
   - Criar [`docs/releases/vX.Y.Z.md`](./docs/releases/).
3. **Executar todos os portões de segurança e empacotamento:**
   ```bash
   bash 1_codigo_fonte/setupmno-control/security-boundary_test.sh
   bash 1_codigo_fonte/setupmno-control/vault_test.sh
   bash 1_codigo_fonte/setupmno-control/i18n_test.sh
   bash 2_empacotador/gerar_distribuicao_opensource.sh
   bash 2_empacotador/assinar_release_opensource.sh --verify 3B_distribuicao_opensource
   ```
4. **Commitar, criar tag anotada e publicar:**
   ```bash
   git add -A
   git commit -m "release(vX.Y.Z): <resumo objetivo>"
   git tag -a "vX.Y.Z" -m "Setup MNO vX.Y.Z"
   git push origin master "vX.Y.Z"
   ```
5. **Publicação automática no GitHub Releases (`.github/workflows/release.yml`):**
   - Ao receber o push da tag `vX.Y.Z`, o GitHub Actions revalida todos os portões, gera os artefatos oficiais de distribuição open-source, anexa os pacotes `.tar.gz`, `.zip`, `install.sh`, `setup-mno-open.sh` e `SHA256SUMS.txt` no Release do GitHub e marca a versão estável mais recente como **`Latest`**.
   - Se desejar adicionar assinatura criptográfica offline `SHA256SUMS.txt.sig` ao release, utilize `./2_empacotador/assinar_release_opensource.sh` com a chave privada armazenada fora do repositório (`~/.setupmno-private/`).

---

## 4. Política de Tag Histórica vs. `Latest`

- Apenas **um** release permanece com a tag visual **`Latest`** no GitHub Releases por vez (sempre a versão estável em produção mais recente, iniciando em **`v7.50.1`**).
- Releases anteriores de referência (como **`v7.50.0`**, que preserva a última fotografia funcional antes da blindagem de segurança em 3 camadas) continuam disponíveis no histórico com notas claras indicando quais vulnerabilidades foram sanadas nas versões seguintes.
