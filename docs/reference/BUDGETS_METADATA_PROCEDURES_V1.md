# BUDGETS_METADATA_PROCEDURES_V1

Fonte: `CAPIM_DATA.DASH_PRODUCTION.BUDGETS` (campo `metadata:procedures`)
Query canônica (view DDL): `queries/views/financial_ops/create_view_budgets_metadata_procedures_v1.sql`

View (ambiente dev): `CAPIM_DATA_DEV.POSSANI_SANDBOX.BUDGETS_METADATA_PROCEDURES_V1`
Definicao: `queries/views/financial_ops/create_view_budgets_metadata_procedures_v1.sql`

## O que a view representa
Extracao estruturada do array `budgets.metadata.procedures`.

Cada linha representa **um procedimento** associado a um budget, identificado por:
- `budget_id`
- `procedure_idx` (indice no array)

Campos principais (exemplos):
- `procedure_type_id`, `procedure_id`, `procedure_name`
- `tooth`, `tooth_surfaces`
- `amount_raw` / `amount_reais` (cast tolerante, remove `R$` e caracteres)
- `dentist_id`, `dentist_name`
- `commission_amount_*`, `commission_type`, `commission_*`

## Por que e a fonte recomendada
Esta e a fonte recomendada para procedimentos do budget (ver ADR):
- `docs/adr/0001-use-budgets-metadata-over-budgeted-procedures.md`

Motivos (resumo):
- **Cobertura superior** vs `BUDGETED_PROCEDURES`
- **Riqueza de atributos** ausentes no raw

## Volume (referencia)
No plano de extracao, a query-base reportou:
- `procedures_rows`: **1.430.639**

Fonte: `docs/plans/BUDGETS_METADATA_EXTRACTION_PLAN.md`

## Observacoes / armadilhas
- `amount_*`: assumir **centavos** como base (padrao do dominio financeiro no repo).
- Como e baseado em `metadata`, pode conter **ruido/outliers** e exige drift/QA por periodo.

