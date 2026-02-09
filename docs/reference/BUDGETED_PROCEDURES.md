# BUDGETED_PROCEDURES

Fonte: `capim_data.DASH_PRODUCTION.budgeted_procedures`
Query canonica: `queries/origin/dash_production_budgeted_procedures.sql`

## O que e
Procedimentos orcados (linha a linha) associados a um budget.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `budgeted_procedure_id`.
- **Chave primaria**: `budgeted_procedure_id` (origem: `budgeted_procedures.id`).
- **Relacionamentos**:
  - `budget_id` (com `budgets.id`)
  - `procedure_id` (com `procedures.id`)
  - `clinic_id`
- **Timestamps**:
  - `created_at`, `updated_at`
- **Exclusao logica**: inferir por `discarded_at` (mantem historico).

## Observacao importante (cobertura)
Esta fonte **nao** e recomendada como primaria para extrair procedimentos de orcamentos.
- O plano `docs/plans/BUDGETS_METADATA_EXTRACTION_PLAN.md` indica usar **METADATA** por maior cobertura e riqueza.
- Cobertura do raw em budgets com procedimentos: **83,23%** (vs ~99,9% em METADATA).
- Fonte recomendada:
  - View: [`BUDGETS_METADATA_PROCEDURES_V1`](BUDGETS_METADATA_PROCEDURES_V1.md)
  - Decisao: [`docs/adr/0001-use-budgets-metadata-over-budgeted-procedures.md`](../adr/0001-use-budgets-metadata-over-budgeted-procedures.md)

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| AMOUNT | NUMBER | YES | 2 |
| NAME | TEXT | YES | 3 |
| CODE | TEXT | YES | 4 |
| TOOTH | TEXT | YES | 5 |
| TOOTH_SURFACES | TEXT | YES | 6 |
| PROCEDURE_ID | NUMBER | YES | 7 |
| BUDGET_ID | NUMBER | YES | 8 |
| CLINIC_ID | NUMBER | YES | 9 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 10 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 11 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 16 |

## Visao geral
- linhas: **1.178.124** (ids distintos = **1.178.124**)
- budgets distintos: **381.933**
- procedures distintos: **964.493**
- clinicas distintas: **7.540**
- janela `created_at`: **2022-09-16** -> **2026-01-21**
- janela `updated_at`: **2022-09-16** -> **2026-01-21**
- descartados (`discarded_at`): **75.662** (**6,42%**)

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| amount | 3.898 | 0,33 |
| name | 0 | 0,00 |
| code | 1.178.124 | 100,00 |
| tooth | 0 | 0,00 |
| tooth_surfaces | 32.031 | 2,72 |
| procedure_id | 0 | 0,00 |
| budget_id | 0 | 0,00 |
| clinic_id | 0 | 0,00 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |
| discarded_at | 1.102.462 | 93,58 |

## Dominios (TEXT)
### TOOTH (top 30)
| VALUE | CNT |
|---|---|
| <NULL/EMPTY> | 264.855 |
| entire_arch | 84.254 |
| 11 | 40.746 |
| 46 | 40.332 |
| 36 | 40.041 |
| 16 | 38.521 |
| 26 | 38.324 |
| 21 | 35.752 |
| 14 | 34.064 |
| 15 | 33.420 |
| 25 | 32.188 |
| 24 | 32.100 |
| 12 | 31.260 |
| 37 | 29.141 |
| 47 | 28.720 |
| 22 | 28.516 |
| upper_arch | 26.005 |
| 27 | 24.328 |
| 17 | 23.158 |
| 13 | 23.150 |
| 35 | 22.721 |
| 45 | 22.685 |
| 23 | 21.617 |
| lower_arch | 18.807 |
| 34 | 16.629 |
| 44 | 16.042 |
| 38 | 13.719 |
| 18 | 13.171 |
| 48 | 13.073 |
| 28 | 12.682 |

## Valores (amount)
- `amount`: min **0**, p50 **22.000**, p90 **149.994,93**, max **800.000.000**
- Escala: **centavos** (soma de `amount` bate `budgets.total_amount` em **96,5%** dos budgets com ambos preenchidos).

## Relacao com outras entidades (fonte: `docs/maps/RELATIONSHIPS_MAP.md`)
- **Budgets ↔ Budgeted Procedures**:
  - match rate (budgets com procedures): **83,23%**
  - cardinalidade: **1:N** (media **3,08** procedures por budget)
- **Budgeted Procedures ↔ Procedures**:
  - match rate (procedures referenciados): **12,61%**
  - cardinalidade: **N:1** (media **1,22** budgeted_procedures por procedure)

## Observacoes
- `code` esta **100% nulo** (campo legado/descontinuado).
- `tooth` usa FDI e agregados (`entire_arch`, `upper_arch`, `lower_arch`).
- Recomendacao de uso: **preferir METADATA** (`BUDGETS_METADATA_PROCEDURES_V1`) e usar o raw apenas para reconciliacao.

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2022-09-01 | 46 |
| 2022-10-01 | 91 |
| 2022-11-01 | 13 |
| 2022-12-01 | 31 |
| 2023-01-01 | 367 |
| 2023-02-01 | 907 |
| 2023-03-01 | 1.141 |
| 2023-04-01 | 1.205 |
| 2023-05-01 | 2.651 |
| 2023-06-01 | 3.164 |
| 2023-07-01 | 4.784 |
| 2023-08-01 | 7.282 |
| 2023-09-01 | 9.912 |
| 2023-10-01 | 12.996 |
| 2023-11-01 | 13.942 |
| 2023-12-01 | 12.527 |
| 2024-01-01 | 23.006 |
| 2024-02-01 | 24.313 |
| 2024-03-01 | 27.872 |
| 2024-04-01 | 38.731 |
| 2024-05-01 | 40.742 |
| 2024-06-01 | 33.650 |
| 2024-07-01 | 30.510 |
| 2024-08-01 | 23.322 |
| 2024-09-01 | 22.564 |
| 2024-10-01 | 24.164 |
| 2024-11-01 | 21.631 |
| 2024-12-01 | 28.177 |
| 2025-01-01 | 37.138 |
| 2025-02-01 | 42.671 |
| 2025-03-01 | 49.130 |
| 2025-04-01 | 52.078 |
| 2025-05-01 | 58.348 |
| 2025-06-01 | 52.884 |
| 2025-07-01 | 67.054 |
| 2025-08-01 | 67.382 |
| 2025-09-01 | 75.889 |
| 2025-10-01 | 78.764 |
| 2025-11-01 | 75.029 |
| 2025-12-01 | 62.419 |
| 2026-01-01 | 49.597 |
