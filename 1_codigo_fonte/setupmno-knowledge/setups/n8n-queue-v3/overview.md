---
{
  "schemaVersion": 1,
  "documentId": "setup-n8n-queue-v3-overview",
  "documentVersion": "1.0.0",
  "contentSHA256": "5295dcb7fcfc801e1891035012fe93e9840a8abd06ad8987880e91baa7d3361b",
  "documentType": "setup",
  "title": "n8n v3 em modo fila no Setup MNO",
  "setupId": "n8n-queue-v3",
  "setupVersion": "7.50.0",
  "architectures": [
    "amd64",
    "arm64"
  ],
  "category": "overview",
  "status": "reviewed",
  "updatedAt": "2026-12-01",
  "sourceType": "setup-mno",
  "risk": "high",
  "language": "pt-BR",
  "tags": [
    "n8n",
    "n8n-v3",
    "queue",
    "workers",
    "task-runners",
    "redis"
  ],
  "sources": [
    {
      "sourceId": "n8n-queue-v3-installer",
      "title": "Instalador n8n v3 em fila",
      "sourceType": "setup-mno",
      "location": "x86/SetupLowCodeMno/n8n3.sh",
      "license": "project-internal",
      "verifiedAt": "2026-12-01"
    },
    {
      "sourceId": "n8n-v3-breaking-changes",
      "title": "Notas de versão e mudanças da linha n8n v3",
      "sourceType": "official-documentation",
      "location": "https://docs.n8n.io/release-notes/",
      "license": "documentation-reference",
      "verifiedAt": "2026-12-01"
    }
  ],
  "homologation": {
    "verifiedAt": null,
    "verifiedPorts": [],
    "verifiedImages": []
  }
}
---
# n8n v3 em modo fila no Setup MNO

## Quando usar

Use para novas instalações da geração v3 (n8n 3.4.1) que exigem modo fila com Redis dedicado, webhooks escaláveis, endpoint MCP, workers dedicados e execução isolada de código via Task Runners externos. Em cargas simples, avalie setups individuais mais leves. Não atualize instâncias v2 existentes apenas trocando imagem sem revisão prévia de workflows, dados binários e backups.

## Arquitetura no Setup MNO

O instalador provisiona Redis dedicado (`n8n3<sufixo>-redis`) e stacks independentes para editor (`n8n3_editor`), webhook (`n8n3_webhook`), endpoint auxiliar MCP (`n8n3_mcp_api`), worker (`n8n3_worker`) e task runner (`n8n3_runner`). Na linha v3, execuções manuais pelo editor também são encaminhadas aos workers, e o armazenamento compartilhado de dados binários utiliza o banco PostgreSQL (`N8N_DEFAULT_BINARY_DATA_MODE=database`).

## Pré-requisitos

Exige dois domínios ou subdomínios válidos (editor e webhook), PostgreSQL base em operação, capacidade compatível de RAM e CPU (~8GB recomendados para a topologia completa), SMTP opcional e planejamento de concorrência. Considere retenção de execuções e tamanho de payloads binários armazenados no PostgreSQL.

## Fluxo seguro

O Instalador Seguro coleta os domínios de admin e webhook, parâmetros opcionais de SMTP e modo de deploy (Portainer ou Docker direto), cria o banco dedicado no PostgreSQL, sobe o Redis dedicado e implanta todas as stacks com versões alinhadas da linha v3, preservando `N8N_ENCRYPTION_KEY` e `N8N_RUNNERS_AUTH_TOKEN`.

## Primeiro acesso e integrações

Valide primeiro um workflow de teste, o disparo de webhook público e um nó Code executado pelo runner externo. Adicione credenciais e nós da comunidade de forma controlada, observando timeouts configurados em `N8N_RUNNERS_TASK_TIMEOUT` e permissões de acesso a variáveis.

## Backup e atualização

Inclua no backup o banco PostgreSQL, a chave `N8N_ENCRYPTION_KEY` e o token do runner. Ao atualizar versões no futuro, mantenha editor, webhook, endpoint MCP, worker e os task runners externos sempre na mesma versão exata e teste em ambiente isolado antes da produção.

## Validação

Verifique a convergência de todas as stacks no Docker Swarm, conexão ao PostgreSQL e ao Redis dedicado, resposta HTTPS do editor e do webhook, processamento pelos workers e execução isolada de JavaScript/Python no runner.

## Riscos e limites

É uma topologia distribuída de múltiplos serviços com alto consumo de recursos. Como execuções manuais na v3 rodam diretamente nos workers e dados binários usam o PostgreSQL por padrão na fila, picos simultâneos impactam diretamente memória dos workers e disco do banco. Restrinja acesso de pacotes e variáveis conforme a política do ambiente.

## Diagnóstico

Isole falhas entre editor, webhook, worker, runner, PostgreSQL e Redis dedicado por logs sanitizados. Confira se `N8N_DEFAULT_BINARY_DATA_MODE=database` está alinhado em todos os serviços e nunca compartilhe chaves de criptografia, tokens de runner, credenciais ou payloads de clientes.
