# ADR-0001 — Preferir `budgets.metadata` a `budgeted_procedures` para procedimentos do budget

Status: **Aceito**

## Contexto
Existe uma tabela raw (`CAPIM_DATA.DASH_PRODUCTION.BUDGETED_PROCEDURES`) que representa procedimentos orcados por budget.
Na pratica, o budget tambem carrega um array rico em `budgets.metadata:procedures`, do qual extraimos uma view analitica.

O objetivo e maximizar:
- cobertura (budgets com procedimentos)
- riqueza de atributos (procedure_type_id, dentist, comissao, etc.)
- consistencia para consumo analitico

## Decisao
- **Fonte primaria (recomendada)**: extracao via **METADATA** (`budgets.metadata:procedures`), usando a view:
  - `BUDGETS_METADATA_PROCEDURES_V1` (DDL em `queries/views/financial_ops/create_view_budgets_metadata_procedures_v1.sql`)
- **Fonte secundaria**: `BUDGETED_PROCEDURES` fica para reconciliacao/auditoria quando necessario.

## Evidencias (resumo)
- Cobertura inferior no raw:
  - budgets com procedimentos no raw: **~83%**
  - budgets com procedimentos no metadata: **~99,9%**
- Campos ricos ausentes no raw (ex.: comissao, dentist_name, procedure_type_id, etc.).

Referencias:
- Plano: `docs/plans/BUDGETS_METADATA_EXTRACTION_PLAN.md`
- View DDL: `queries/views/financial_ops/create_view_budgets_metadata_procedures_v1.sql`
- Doc do raw: `docs/reference/BUDGETED_PROCEDURES.md`

## Consequencias
- Analises e modelos devem usar `BUDGETS_METADATA_PROCEDURES_V1` por padrao.
- `BUDGETED_PROCEDURES` continua util para checks historicos e reconciliacao pontual.

