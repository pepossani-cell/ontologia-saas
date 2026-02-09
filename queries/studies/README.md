# `queries/studies/` — estudos analíticos (não-audit)

Esta pasta é para **estudos analíticos** (produto/negócio) que não são “auditoria de saúde do dado”.

## O que entra aqui
- Cohorts, before/after, matching, análises longitudinais
- Hipóteses de produto (retenção, originação, funil), análises explicativas
- Queries que geram tabelas/outputs para relatórios (desde que **não sejam validações**)

## O que NÃO entra aqui
- Sanidade, drift, linkage, inventário, reconciliações → isso é `queries/audit/`
- SQL ad-hoc do dia-a-dia → usar o scratchpad correto até estabilizar:
  - Em EDA: `eda/<dominio>/scratchpad.sql`
  - Fora de EDA: `queries/audit/scratchpad.sql`
- DDL de views → `queries/views/`
- Espelho canônico de tabela fonte → `queries/origin/`

## Subpastas
- `financial_ops/`: estudos do módulo financeiro (não-audit).
- `saas_retention_origination/`: estudo SaaS vs retenção/originação (ver doc em `docs/reference/saas_retention_origination_hypothesis.md`).
- `bottom90/`: estudos “bottom 90%” (ex.: churn precoce, aprovação vs churn).

