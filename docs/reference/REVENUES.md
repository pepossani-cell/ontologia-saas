# REVENUES

Fonte: `capim_data.DASH_PRODUCTION.revenues`
Query canonica: `queries/origin/dash_production_revenues.sql`

## O que e
Receitas registradas no modulo financeiro.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `revenue_id`.
- **Chave primaria**: `revenue_id` (origem: `revenues.id`).
- **Relacionamentos**:
  - `clinic_id`
  - `budgets.revenue_id` -> `revenues.id` (observavel, mas rara: **0,04%** dos budgets)
- **Timestamps**:
  - `created_at`, `updated_at`
- **Exclusao logica**: inferir por `discarded_at` (mantem historico).

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| CLINIC_ID | NUMBER | YES | 2 |
| DENTIST_ID | NUMBER | YES | 3 |
| STATUS | TEXT | YES | 4 |
| DESCRIPTION | TEXT | YES | 5 |
| COMPETENCY_AT | TIMESTAMP_NTZ | YES | 6 |
| TOTAL_AMOUNT | NUMBER | YES | 7 |
| CODE | TEXT | YES | 8 |
| OBSERVATIONS | TEXT | YES | 9 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 10 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 11 |
| DISCOUNT_AMOUNT | NUMBER | YES | 16 |
| CATEGORY | TEXT | YES | 17 |
| INSTALLMENTS_QTY | NUMBER | YES | 18 |
| RECURRING_EVENT_ID | NUMBER | YES | 19 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 20 |

## Visao geral
- linhas: **310.525** (ids distintos = **310.525**)
- clinicas distintas: **1.534**
- janela `created_at`: **2022-11-22** -> **2024-03-26**
- janela `updated_at`: **2023-07-26** -> **2024-03-26**
- descartados (`discarded_at`): **5.373** (**1,73%**)

- status de populacao (heuristica, base `UPDATED_AT`): **provavel descontinuada** (max=2024-03-26)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| clinic_id | 0 | 0,00 |
| dentist_id | 275.586 | 88,75 |
| status | 0 | 0,00 |
| description | 18.683 | 6,02 |
| competency_at | 310.281 | 99,92 |
| total_amount | 3 | 0,00 |
| code | 310.281 | 99,92 |
| observations | 310.281 | 99,92 |
| discount_amount | 290.985 | 93,71 |
| category | 1.855 | 0,60 |
| installments_qty | 16.405 | 5,28 |
| recurring_event_id | 309.036 | 99,52 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |
| discarded_at | 305.152 | 98,27 |

## Dominios (TEXT)
### STATUS
| VALUE | CNT |
|---|---|
| paid | 225.194 |
| pending | 85.010 |
| canceled | 321 |

### CATEGORY (top 30)
| VALUE | CNT |
|---|---|
| service_revenue | 301.942 |
| others | 5.362 |
| <NULL> | 1.855 |
| financial_revenues | 715 |
| product_sales | 651 |

## Observacoes
- `status` e apenas **informado** (nao necessariamente pagamento efetivo).
- `competency_at` e competencia contabil, mas quase sempre nulo (legado).
- `dentist_id` e majoritariamente nulo (88,75%); aparece mais em `financial_revenues` e `product_sales` (86%+).
- `total_amount` parece estar em **centavos** quando comparado a `budgets.total_amount` (match perfeito em 117/117 no join, mas amostra pequena).

### INSTALLMENTS_QTY
| VALUE | CNT |
|---|---|
| 1 | 293.199 |
| <NULL> | 16.405 |
| 0 | 236 |
| 2 | 183 |
| 3 | 131 |
| 4 | 70 |
| 5 | 62 |
| 6 | 60 |
| 7 | 22 |
| 8 | 10 |
| 9 | 12 |
| 10 | 44 |
| 11 | 29 |
| 12 | 23 |
| 13 | 14 |
| 14 | 1 |
| 15 | 1 |
| 18 | 3 |
| 19 | 3 |
| 20 | 1 |
| 21 | 1 |
| 22 | 1 |
| 23 | 2 |
| 24 | 3 |
| 25 | 1 |
| 30 | 2 |
| 36 | 4 |
| 37 | 1 |
| 56 | 1 |

## Valores (amount)
- `total_amount`: min **0**, p50 **10.000**, p90 **51.614,86**, max **1.231.230.132**
- `discount_amount`: 93,71% nulo (provavel uso raro).
- Escala (centavos vs reais) **a confirmar**.

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2022-11-01 | 3 |
| 2022-12-01 | 2 |
| 2023-01-01 | 177 |
| 2023-02-01 | 121 |
| 2023-03-01 | 363 |
| 2023-04-01 | 285 |
| 2023-05-01 | 867 |
| 2023-06-01 | 934 |
| 2023-07-01 | 1.416 |
| 2023-08-01 | 2.163 |
| 2023-09-01 | 2.982 |
| 2023-10-01 | 42.994 |
| 2023-11-01 | 54.575 |
| 2023-12-01 | 111.459 |
| 2024-01-01 | 92.090 |
| 2024-02-01 | 65 |
| 2024-03-01 | 29 |
