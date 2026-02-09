# TRANSACTIONS

Fonte: `capim_data.DASH_PRODUCTION.transactions`
Query canônica: `queries/origin/dash_production_transactions.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| KIND | TEXT | YES | 2 |
| AMOUNT | NUMBER | YES | 3 |
| DESCRIPTION | TEXT | YES | 4 |
| STATUS | TEXT | YES | 5 |
| CLINIC_ID | NUMBER | YES | 6 |
| DEPOSIT_ACCOUNT_ID | NUMBER | YES | 7 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 8 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 9 |
| TITLE | TEXT | YES | 10 |
| EXTERNAL_ID | TEXT | YES | 15 |
| EXTERNAL_STATUS | TEXT | YES | 16 |
| INSTALLMENT_ID | NUMBER | YES | 17 |
| REFUNDED_TRANSACTION_ID | NUMBER | YES | 18 |
| FINANCIAL_OPERATION_ID | NUMBER | YES | 19 |
| INITIAL_RECEIVER | TEXT | YES | 20 |

## Visao geral
- linhas: **65.470** (ids distintos = **65.470**)
- janela `created_at`: **2023-02-03** → **2026-01-15**
- janela `updated_at`: **2023-02-06** → **2026-01-15**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0.00 |
| kind | 1 | 0.00 |
| amount | 0 | 0.00 |
| description | 16.526 | 25.24 |
| status | 0 | 0.00 |
| clinic_id | 0 | 0.00 |
| deposit_account_id | 0 | 0.00 |
| created_at | 0 | 0.00 |
| updated_at | 0 | 0.00 |
| title | 0 | 0.00 |
| external_id | 49.307 | 75.31 |
| external_status | 49.702 | 75.92 |
| installment_id | 59.800 | 91.34 |
| refunded_transaction_id | 65.159 | 99.52 |
| financial_operation_id | 16.966 | 25.91 |
| initial_receiver | 36.317 | 55.47 |

## Dominios (TEXT)

### STATUS
| VALUE | CNT |
|---|---|
| confirmed | 64.809 |
| pending | 387 |
| rejected | 274 |

### KIND
| VALUE | CNT |
|---|---|
| incoming | 49.252 |
| outgoing | 16.217 |
| <NULL> | 1 |

## Amounts
### AMOUNT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| 0 | 32.323.232.223 | 549.234,73 | 30.757,73 | 101.423,41 | 460.726,69 | 3 | 0 | 0 |

Observacoes:
- **100% inteiros** (0 fracionarios) → forte indicio de valores em centavos.
- zeros sao raros (3 linhas), negativos inexistentes.

## Drift temporal (todos os meses)
| MONTH | CNT | AMOUNT_P50 | AMOUNT_P90 | FIN_OPS |
|---|---|---|---|---|
| 2023-02-01 | 88 | 57.778,50 | 107.192,70 | 0 |
| 2023-03-01 | 168 | 48.812,50 | 100.000,00 | 0 |
| 2023-04-01 | 259 | 41.666,00 | 150.610,00 | 30 |
| 2023-05-01 | 460 | 33.333,00 | 112.750,00 | 352 |
| 2023-06-01 | 562 | 34.597,50 | 143.807,40 | 428 |
| 2023-07-01 | 702 | 27.887,00 | 112.181,10 | 554 |
| 2023-08-01 | 826 | 29.501,00 | 112.400,50 | 641 |
| 2023-09-01 | 866 | 30.000,00 | 107.026,00 | 683 |
| 2023-10-01 | 961 | 27.897,00 | 100.000,00 | 729 |
| 2023-11-01 | 907 | 28.333,00 | 100.000,00 | 710 |
| 2023-12-01 | 1.013 | 30.000,00 | 102.378,00 | 769 |
| 2024-01-01 | 1.105 | 29.387,00 | 100.000,00 | 813 |
| 2024-02-01 | 1.193 | 27.083,00 | 101.475,60 | 866 |
| 2024-03-01 | 1.352 | 27.536,00 | 100.000,00 | 1.020 |
| 2024-04-01 | 1.532 | 26.814,00 | 97.360,70 | 1.105 |
| 2024-05-01 | 1.613 | 27.658,75 | 93.050,80 | 1.190 |
| 2024-06-01 | 1.674 | 29.000,00 | 85.920,80 | 1.212 |
| 2024-07-01 | 1.984 | 30.275,00 | 91.488,70 | 1.445 |
| 2024-08-01 | 1.909 | 30.513,75 | 99.501,20 | 1.421 |
| 2024-09-01 | 2.180 | 30.946,44 | 100.000,00 | 1.605 |
| 2024-10-01 | 2.452 | 30.357,17 | 100.000,00 | 1.827 |
| 2024-11-01 | 2.322 | 31.113,50 | 100.000,00 | 1.743 |
| 2024-12-01 | 2.577 | 30.778,44 | 96.546,88 | 1.958 |
| 2025-01-01 | 2.540 | 32.932,33 | 100.670,25 | 1.863 |
| 2025-02-01 | 2.400 | 31.422,83 | 100.000,00 | 1.810 |
| 2025-03-01 | 2.775 | 30.000,00 | 104.963,00 | 2.079 |
| 2025-04-01 | 2.741 | 30.287,33 | 100.000,00 | 2.023 |
| 2025-05-01 | 2.919 | 30.604,81 | 105.605,65 | 2.137 |
| 2025-06-01 | 2.831 | 30.529,38 | 103.272,28 | 2.107 |
| 2025-07-01 | 3.083 | 30.677,91 | 103.172,65 | 2.265 |
| 2025-08-01 | 3.036 | 31.754,19 | 102.528,70 | 2.266 |
| 2025-09-01 | 3.151 | 32.185,56 | 106.803,35 | 2.343 |
| 2025-10-01 | 3.214 | 33.566,88 | 110.000,00 | 2.388 |
| 2025-11-01 | 2.957 | 34.000,44 | 106.972,73 | 2.211 |
| 2025-12-01 | 3.301 | 33.333,22 | 104.032,95 | 2.520 |
| 2026-01-01 | 1.817 | 34.016,13 | 110.000,00 | 1.388 |
