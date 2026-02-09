# PAYMENT_MEANS

Fonte: `capim_data.DASH_PRODUCTION.payment_means`
Query canônica: `queries/origin/dash_production_payment_means.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| FINANCIAL_OPERATION_ID | NUMBER | YES | 2 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 3 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 4 |
| CLINIC_ID | NUMBER | YES | 5 |

## Visao geral
- linhas: **273.962** (ids distintos = **273.962**)
- janela `created_at`: **2024-01-30** → **2026-01-15**
- janela `updated_at`: **2024-01-30** → **2026-01-15**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|
| id | 0 | 0.00 |
| financial_operation_id | 0 | 0.00 |
| created_at | 0 | 0.00 |
| updated_at | 0 | 0.00 |
| clinic_id | 0 | 0.00 |

## Observacoes
- Tabela minimalista (apenas IDs e timestamps).
- Não há colunas de `amount`, `status` ou `kind`.
