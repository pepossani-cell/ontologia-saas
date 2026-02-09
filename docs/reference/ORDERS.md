# ORDERS

Fonte: `capim_data.DASH_PRODUCTION.orders`
Query canônica: `queries/origin/dash_production_orders.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| CHECKOUT_URL | TEXT | YES | 2 |
| STATUS | TEXT | YES | 3 |
| METADATA | VARIANT | YES | 4 |
| EXTERNAL_ID | TEXT | YES | 5 |
| SOURCE | TEXT | YES | 6 |
| TOTAL_AMOUNT | NUMBER | YES | 7 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 8 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 9 |
| CLINIC_ID | NUMBER | YES | 10 |
| USER_ID | NUMBER | YES | 11 |
| PAYMENT_METHOD | TEXT | YES | 16 |
| KIND | TEXT | YES | 17 |
| BUDGET_ID | NUMBER | YES | 18 |

## Visao geral
- linhas: **1.028** (ids distintos = **1.028**)
- janela `created_at`: **2023-09-27** → **2026-01-14**
- janela `updated_at`: **2023-09-28** → **2026-01-14**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0.00 |
| checkout_url | 11 | 1.07 |
| status | 0 | 0.00 |
| metadata | 0 | 0.00 |
| external_id | 0 | 0.00 |
| source | 0 | 0.00 |
| total_amount | 0 | 0.00 |
| created_at | 0 | 0.00 |
| updated_at | 0 | 0.00 |
| clinic_id | 0 | 0.00 |
| user_id | 0 | 0.00 |
| payment_method | 503 | 48.93 |
| kind | 127 | 12.35 |
| budget_id | 1.017 | 98.93 |

## Dominios (TEXT)

### STATUS
| VALUE | CNT |
|---|---|
| paid | 514 |
| expired | 442 |
| pending | 72 |

### SOURCE
| VALUE | CNT |
|---|---|
| pagarme | 1.017 |
| stone | 11 |

### PAYMENT_METHOD
| VALUE | CNT |
|---|---|
| <NULL> | 503 |
| pix | 442 |
| credit_card | 80 |
| debit_card | 3 |

### KIND
| VALUE | CNT |
|---|---|
| product_item | 890 |
| <NULL> | 127 |
| point_of_sale | 11 |

## Amounts
### TOTAL_AMOUNT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| 100 | 310.000 | 4.960,12 | 4.000,00 | 9.000,00 | 9.000,00 | 0 | 0 | 0 |

Observacoes:
- **100% inteiros** (0 fracionarios) → forte indicio de valores em centavos.
- `budget_id` rarissimo (1,07% nao nulo).

## Drift temporal (todos os meses)
| MONTH | CNT | AMOUNT_P50 | AMOUNT_P90 | AMOUNT_P99 |
|---|---|---|---|---|
| 2023-09-01 | 8 | 9.000,00 | 9.000,00 | 9.000,00 |
| 2023-10-01 | 26 | 9.000,00 | 9.000,00 | 9.000,00 |
| 2023-11-01 | 23 | 4.000,00 | 9.000,00 | 9.000,00 |
| 2023-12-01 | 30 | 2.750,00 | 9.000,00 | 9.000,00 |
| 2024-01-01 | 40 | 4.000,00 | 9.000,00 | 9.000,00 |
| 2024-02-01 | 47 | 1.500,00 | 9.000,00 | 9.000,00 |
| 2024-03-01 | 31 | 4.000,00 | 9.000,00 | 20.000,00 |
| 2024-04-01 | 55 | 4.000,00 | 9.000,00 | 164.200,00 |
| 2024-05-01 | 52 | 4.000,00 | 9.000,00 | 9.000,00 |
| 2024-06-01 | 44 | 2.750,00 | 9.000,00 | 9.000,00 |
| 2024-07-01 | 38 | 1.500,00 | 9.000,00 | 9.000,00 |
| 2024-08-01 | 41 | 4.000,00 | 9.000,00 | 9.000,00 |
| 2024-09-01 | 51 | 4.000,00 | 9.000,00 | 9.000,00 |
| 2024-10-01 | 82 | 4.000,00 | 9.000,00 | 9.000,00 |
| 2024-11-01 | 42 | 4.000,00 | 9.000,00 | 9.000,00 |
| 2024-12-01 | 30 | 1.500,00 | 9.000,00 | 9.000,00 |
| 2025-01-01 | 23 | 1.500,00 | 9.000,00 | 9.000,00 |
| 2025-02-01 | 52 | 4.000,00 | 9.000,00 | 9.000,00 |
| 2025-03-01 | 36 | 1.500,00 | 9.000,00 | 9.000,00 |
| 2025-04-01 | 39 | 4.000,00 | 9.000,00 | 9.000,00 |
| 2025-05-01 | 27 | 4.000,00 | 9.000,00 | 9.000,00 |
| 2025-06-01 | 35 | 1.500,00 | 9.000,00 | 9.000,00 |
| 2025-07-01 | 27 | 4.000,00 | 9.000,00 | 9.000,00 |
| 2025-08-01 | 30 | 4.000,00 | 9.000,00 | 9.000,00 |
| 2025-09-01 | 36 | 4.000,00 | 9.000,00 | 9.000,00 |
| 2025-10-01 | 39 | 4.000,00 | 9.000,00 | 9.000,00 |
| 2025-11-01 | 23 | 4.000,00 | 9.000,00 | 9.000,00 |
| 2025-12-01 | 16 | 2.750,00 | 9.000,00 | 9.000,00 |
| 2026-01-01 | 5 | 4.000,00 | 9.000,00 | 9.000,00 |
