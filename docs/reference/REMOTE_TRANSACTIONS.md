# REMOTE_TRANSACTIONS

Fonte: `capim_data.DASH_PRODUCTION.remote_transactions`
Query canônica: `queries/origin/dash_production_remote_transactions .sql`

## Fonte canônica e contexto
`REMOTE_TRANSACTIONS` é a trilha “remota” de transações (pagamentos) associadas a uma `POINT_OF_SALE` (sempre preenchida nos dados observados).
Ela é uma ponte importante para conectar:
- POS (`POINTS_OF_SALE`)
- trilha financeira (`FINANCIAL_REGISTRIES` → `FINANCIAL_OPERATIONS` → `PAYMENT_STATEMENTS`)
- e integrações/Payfac (via linkage heurístico; ver abaixo).

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| BUDGET_ID | NUMBER | YES | 2 |
| CLINIC_ID | NUMBER | YES | 3 |
| PATIENT_ID | NUMBER | YES | 4 |
| POINT_OF_SALE_ID | NUMBER | YES | 5 |
| EXTERNAL_ID | TEXT | YES | 6 |
| CARD_BRAND | TEXT | YES | 7 |
| PAYMENT_METHOD | TEXT | YES | 8 |
| SOURCE | TEXT | YES | 9 |
| STATUS | TEXT | YES | 10 |
| AMOUNT | NUMBER | YES | 11 |
| FINANCIAL_OPERATIONS_QUANTITY | NUMBER | YES | 12 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 13 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 14 |
| EXTERNAL_STATUS | TEXT | YES | 19 |
| PROCEDURE_ID | NUMBER | YES | 20 |
| ORIGIN | TEXT | YES | 21 |
| PAYFAC_FEE | NUMBER | YES | 22 |
| RECONCILIATION_STATUS | TEXT | YES | 23 |
| PAYMENT_DATE | TIMESTAMP_NTZ | YES | 24 |
| METADATA | VARIANT | YES | 25 |
| CLINIC_AMOUNT | NUMBER | YES | 26 |

## Visao geral
- linhas: **97.613** (ids distintos = **97.613**)
- janela `created_at`: **2024-03-20** → **2026-01-15**
- janela `updated_at`: **2024-03-21** → **2026-01-15**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0.00 |
| budget_id | 96.808 | 99.18 |
| clinic_id | 0 | 0.00 |
| patient_id | 94.029 | 96.33 |
| point_of_sale_id | 0 | 0.00 |
| external_id | 236 | 0.24 |
| card_brand | 4.489 | 4.60 |
| payment_method | 78 | 0.08 |
| source | 0 | 0.00 |
| status | 0 | 0.00 |
| amount | 0 | 0.00 |
| financial_operations_quantity | 0 | 0.00 |
| created_at | 0 | 0.00 |
| updated_at | 0 | 0.00 |
| external_status | 1.473 | 1.51 |
| procedure_id | 96.456 | 98.81 |
| origin | 0 | 0.00 |
| payfac_fee | 36.718 | 37.62 |
| reconciliation_status | 27.840 | 28.52 |
| payment_date | 36.718 | 37.62 |
| metadata | 0 | 0.00 |
| clinic_amount | 36.718 | 37.62 |

## Dominios (TEXT)

### STATUS
| VALUE | CNT |
|---|---|
| approved | 94.641 |
| pending | 2.366 |
| refunded | 355 |
| status_error | 216 |
| cancelled | 35 |

### PAYMENT_METHOD
| VALUE | CNT |
|---|---|
| credit_card | 63.176 |
| debit_card | 29.709 |
| pix | 4.459 |
| others | 191 |
| <NULL> | 78 |

### CARD_BRAND
| VALUE | CNT |
|---|---|
| mastercard | 51.210 |
| visa | 34.172 |
| elo | 7.241 |
| <NULL> | 4.489 |
| amex | 350 |
| hipercard | 68 |
| hiper | 61 |
| banrisul | 10 |
| mais | 5 |
| cabal | 3 |
| banescard | 3 |
| agiplan | 1 |

## Amounts
### AMOUNT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| 0 | 7.230.000 | 71.395,97 | 25.000 | 170.000 | 676.093,45 | 118 | 0 | 0 |

Observacoes:
- **100% inteiros** (0 fracionarios) → forte indicio de valores em centavos.
- `budget_id` e `procedure_id` sao **quase sempre nulos** (99%+), logo a ligacao com budgets/procedures eh residual.

## Joins recomendados (clinic / POS / financial_ops / payfac)
- **Clínica (enriquecimento)**:
  - `REMOTE_TRANSACTIONS.clinic_id = CLINIC_DIM_V1.clinic_id` (preferencial; sem PII)
  - ou `clinic_most_relevant_info` (snapshot; mais atributos)
- **POS**:
  - `REMOTE_TRANSACTIONS.point_of_sale_id = POINTS_OF_SALE.id`
- **Financial Ops (parcial, determinístico quando existe)**:
  - `FINANCIAL_REGISTRIES.remote_transaction_id = REMOTE_TRANSACTIONS.id`
  - `FINANCIAL_OPERATIONS.financial_registry_id = FINANCIAL_REGISTRIES.id`
  - `PAYMENT_STATEMENTS.financial_operation_id = FINANCIAL_OPERATIONS.id`
- **Payfac (heurístico; quando não há ID compartilhado)**:
  - via `CAPIM_DATA_DEV.POSSANI_SANDBOX.PAYFAC_REMOTE_LINKAGE_V1.remote_transaction_id`
  - referência: `docs/reference/PAYFAC_REMOTE_LINKAGE_REPORT.md`

Exemplo (remote → POS → clinic):
```sql
SELECT
  r.ID AS remote_transaction_id,
  r.CLINIC_ID,
  r.POINT_OF_SALE_ID,
  r.AMOUNT,
  r.PAYMENT_METHOD,
  r.CARD_BRAND,
  pos.SOURCE AS point_of_sale_source,
  c.BUSINESS_SEGMENTATION
FROM CAPIM_DATA.DASH_PRODUCTION.REMOTE_TRANSACTIONS r
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
  ON pos.ID = r.POINT_OF_SALE_ID
LEFT JOIN CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_DIM_V1 c
  ON c.CLINIC_ID = r.CLINIC_ID;
```

### PAYFAC_FEE (raw)
| ROWS | NULLS | ZERO | NEGATIVE | MIN | MAX | AVG | P50 | P90 | P99 | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|---|---|
| 98.640 | 36.787 | 4.325 | 0 | 0 | 1.291.680 | 4.239,06 | 460,14 | 9.725,78 | 58.556,56 | 0 |

Observacoes:
- `payfac_fee` aparece principalmente a partir de **2025-09** (ver drift abaixo).

## Drift temporal (payfac_fee)
| MONTH | CNT | PAYFAC_FEE_P50 | PAYFAC_FEE_P90 | PAYFAC_FEE_P99 |
|---|---|---|---|---|
| 2025-09-01 | 7.986 | 380,29 | 8.434,28 | 55.277,93 |
| 2025-10-01 | 11.408 | 478,59 | 9.297,46 | 58.148,20 |
| 2025-11-01 | 14.041 | 561,84 | 11.381,07 | 64.647,86 |
| 2025-12-01 | 19.328 | 430,77 | 9.128,67 | 53.056,57 |
| 2026-01-01 | 9.090 | 460,00 | 9.794,25 | 65.698,55 |

## Drift temporal (todos os meses)
| MONTH | CNT | AMOUNT_P50 | AMOUNT_P90 | POS |
|---|---|---|---|---|
| 2024-03-01 | 4 | 25.250,00 | 57.000,00 | 4 |
| 2024-04-01 | 208 | 24.500,00 | 200.000,00 | 14 |
| 2024-05-01 | 336 | 25.000,00 | 170.824,00 | 38 |
| 2024-06-01 | 861 | 15.000,00 | 137.500,00 | 60 |
| 2024-07-01 | 1.176 | 20.000,00 | 144.000,00 | 87 |
| 2024-08-01 | 1.417 | 20.000,00 | 150.000,00 | 103 |
| 2024-09-01 | 1.499 | 22.412,50 | 160.000,00 | 119 |
| 2024-10-01 | 1.846 | 25.000,00 | 174.640,00 | 136 |
| 2024-11-01 | 1.826 | 25.000,00 | 178.472,60 | 148 |
| 2024-12-01 | 2.056 | 25.000,00 | 154.720,00 | 159 |
| 2025-01-01 | 2.118 | 20.000,00 | 150.000,00 | 169 |
| 2025-02-01 | 2.438 | 25.000,00 | 150.000,00 | 180 |
| 2025-03-01 | 2.290 | 24.667,17 | 165.000,00 | 166 |
| 2025-04-01 | 2.272 | 25.000,00 | 160.000,00 | 157 |
| 2025-05-01 | 2.516 | 25.000,00 | 174.830,60 | 166 |
| 2025-06-01 | 2.132 | 25.000,00 | 160.000,00 | 152 |
| 2025-07-01 | 2.480 | 25.000,00 | 152.389,00 | 148 |
| 2025-08-01 | 2.232 | 25.000,00 | 155.200,00 | 143 |
| 2025-09-01 | 9.919 | 20.106,15 | 160.000,00 | 559 |
| 2025-10-01 | 13.136 | 25.000,00 | 176.152,74 | 814 |
| 2025-11-01 | 15.630 | 27.055,73 | 196.416,50 | 955 |
| 2025-12-01 | 20.633 | 25.000,00 | 167.254,09 | 1.249 |
| 2026-01-01 | 8.588 | 25.000,00 | 178.871,67 | 1.113 |
