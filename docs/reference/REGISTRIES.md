# REGISTRIES

Fonte: `capim_data.DASH_PRODUCTION.registries`
Query canônica: `queries/origin/dash_production_registries.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| SOURCE | TEXT | YES | 2 |
| EXTERNAL_ID | TEXT | YES | 3 |
| CLINIC_ID | NUMBER | YES | 4 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 5 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 6 |
| TRANSACTION_ID | NUMBER | YES | 11 |

## Visao geral
- linhas: **48.927** (ids distintos = **48.927**)
- janela `created_at`: **2023-02-03** → **2026-01-15**
- janela `updated_at`: **2023-02-03** → **2026-01-15**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0.00 |
| source | 0 | 0.00 |
| external_id | 0 | 0.00 |
| clinic_id | 0 | 0.00 |
| created_at | 0 | 0.00 |
| updated_at | 0 | 0.00 |
| transaction_id | 426 | 0.87 |

## Observacoes
- Tabela minimalista (sem `amount`, `status` ou `kind`).
- `transaction_id` e o principal vinculo com a trilha operacional.
