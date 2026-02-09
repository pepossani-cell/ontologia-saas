# NEW_CREDITS

Fonte: `capim_data.DASH_PRODUCTION.new_credits`
Query canônica: `queries/origin/dash_production_new_credits.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| STATUS | TEXT | YES | 2 |
| PRE_ANALYSIS_ID | NUMBER | YES | 3 |
| CONTRACT_SIGNED_AT | TIMESTAMP_NTZ | YES | 4 |
| DESCRIPTION | TEXT | YES | 5 |
| CLINIC_ID | NUMBER | YES | 6 |
| EXPIRED_AT | TIMESTAMP_NTZ | YES | 7 |
| REJECTED_AT | TIMESTAMP_NTZ | YES | 8 |
| APPROVED_AT | TIMESTAMP_NTZ | YES | 9 |
| PAID_AT | TIMESTAMP_NTZ | YES | 10 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 11 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 12 |
| PAYMENT_MEAN_ID | NUMBER | YES | 13 |

## Visao geral
- linhas: **72.246** (ids distintos = **72.246**)
- janela `created_at`: **2023-07-03** → **2026-01-15**
- janela `updated_at`: **2023-07-03** → **2026-01-15**
- janela `contract_signed_at`: **2023-07-03** → **2026-01-15**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0.00 |
| status | 0 | 0.00 |
| pre_analysis_id | 1 | 0.00 |
| contract_signed_at | 12.306 | 17.03 |
| description | 1 | 0.00 |
| clinic_id | 0 | 0.00 |
| expired_at | 63.311 | 87.63 |
| rejected_at | 71.842 | 99.44 |
| approved_at | 23.259 | 32.19 |
| paid_at | 19.884 | 27.52 |
| created_at | 0 | 0.00 |
| updated_at | 0 | 0.00 |
| payment_mean_id | 0 | 0.00 |

## Dominios (TEXT)

### STATUS
| VALUE | CNT |
|---|---|
| paid | 52.362 |
| expired | 8.935 |
| approved | 7.578 |
| pending | 3.294 |
| rejected | 77 |

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2023-07-01 | 1.549 |
| 2023-08-01 | 1.883 |
| 2023-09-01 | 1.697 |
| 2023-10-01 | 1.837 |
| 2023-11-01 | 1.991 |
| 2023-12-01 | 1.593 |
| 2024-01-01 | 2.230 |
| 2024-02-01 | 2.371 |
| 2024-03-01 | 2.369 |
| 2024-04-01 | 2.992 |
| 2024-05-01 | 2.874 |
| 2024-06-01 | 2.816 |
| 2024-07-01 | 3.072 |
| 2024-08-01 | 3.201 |
| 2024-09-01 | 3.195 |
| 2024-10-01 | 3.461 |
| 2024-11-01 | 2.891 |
| 2024-12-01 | 2.190 |
| 2025-01-01 | 2.960 |
| 2025-02-01 | 2.703 |
| 2025-03-01 | 2.132 |
| 2025-04-01 | 2.311 |
| 2025-05-01 | 2.574 |
| 2025-06-01 | 2.180 |
| 2025-07-01 | 2.596 |
| 2025-08-01 | 1.947 |
| 2025-09-01 | 1.875 |
| 2025-10-01 | 2.282 |
| 2025-11-01 | 2.235 |
| 2025-12-01 | 1.426 |
| 2026-01-01 | 813 |
