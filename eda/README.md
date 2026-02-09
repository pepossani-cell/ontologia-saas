# EDA (Explorações / investigações)

Esta pasta centraliza **artefatos de EDA** (notas, scripts locais e figuras) que suportam investigações Snowflake-first.

## Regras do repo (importante)
- **Regra de conduta**: toda EDA deve ter seu próprio scratchpad em `eda/<dominio>/scratchpad.sql`.
- Ao atuar em uma EDA, **use sempre** o scratchpad daquela EDA (e **não** o scratchpad “global” do projeto).
- O scratchpad global `queries/audit/scratchpad.sql` fica reservado para investigações rápidas **fora** de uma EDA (ex.: checagens cross-domain).
- Quando a investigação “estabilizar” e virar core, migre para:
  - `queries/audit/<dominio>/...` (sanidade, inventário, drift, validações), e/ou
  - `docs/reference/...` (definições, invariantes, armadilhas).
- Python local é permitido para **plots/orquestração**, mas não é o default.

## Subpastas (inventário)
- `budget_procedure_approvals/`: investigações de budgets/procedures (inclui plots e scripts).
- `leads_study/`: estudo de captação orgânica (plots e notes).
- `tag_payfac_pos/`: **(esta thread)** TAG × Payfac × POS (Capininha) — monitoramento e discrepâncias.

