# INSTALLMENTS

Fonte: `capim_data.DASH_PRODUCTION.installments`
Query canônica: `queries/origin/dash_production_installments.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| INTEREST | FLOAT | YES | 2 |
| DUE_DATE | DATE | YES | 3 |
| AMOUNT | NUMBER | YES | 4 |
| PAYMENT_METHOD | TEXT | YES | 5 |
| DOWN_PAYMENT | BOOLEAN | YES | 6 |
| INSTALLMENTABLE_ID | NUMBER | YES | 7 |
| CLINIC_ID | NUMBER | YES | 8 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 9 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 10 |
| STATUS | TEXT | YES | 11 |
| PAYMENT_AT | DATE | YES | 12 |
| INSTALLMENTABLE_TYPE | TEXT | YES | 13 |
| COLLECTION | BOOLEAN | YES | 18 |
| LATE_CHARGES_AMOUNT | NUMBER | YES | 19 |
| NUMBER | NUMBER | YES | 20 |
| PAYMENT_PROCESSED_AT | TIMESTAMP_NTZ | YES | 21 |
| PATIENT_ID | NUMBER | YES | 22 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 23 |

## Visao geral
- linhas: **437.012** (ids distintos = **437.012**)
- janela `created_at`: **2022-09-14** → **2024-03-26**
- janela `updated_at`: **2023-01-04** → **2024-03-27**

- status de populacao (heuristica, base `UPDATED_AT`): **provavel descontinuada** (max=2024-03-27)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0.00 |
| installmentable_id | 0 | 0.00 |
| installmentable_type | 0 | 0.00 |
| amount | 5 | 0.00 |
| status | 410 | 0.09 |
| created_at | 0 | 0.00 |
| updated_at | 0 | 0.00 |
| interest | 336.055 | 76.90 |
| due_date | 16.646 | 3.81 |
| payment_method | 83.547 | 19.12 |
| down_payment | 0 | 0.00 |
| payment_at | 128.397 | 29.38 |
| collection | 0 | 0.00 |
| late_charges_amount | 429.418 | 98.26 |
| number | 348.708 | 79.79 |
| payment_processed_at | 429.713 | 98.33 |
| patient_id | 200.774 | 45.94 |
| discarded_at | 429.256 | 98.23 |

## Dominios (TEXT)

### STATUS
| VALUE | CNT |
|---|---|
| paid | 298.160 |
| late_payment | 94.829 |
| unpaid | 29.736 |
| canceled | 11.278 |
| canceling | 2.598 |
| <NULL> | 410 |
| expired | 1 |

### INSTALLMENTABLE_TYPE
| VALUE | CNT |
|---|---|
| Revenue | 327.252 |
| Expense | 54.164 |
| PaymentBook | 43.042 |
| Credit | 12.554 |

## Amounts
### AMOUNT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| -860.000 | 1.231.230.132 | 48.036,38 | 11.000,00 | 79.991,46 | 506.333,02 | 5.578 | 1.027 | 0 |

Observacoes:
- **100% inteiros** (0 fracionarios) → forte indicio de valores em centavos.
- negativos existem (1.027), possiveis estornos/ajustes.

## Drift temporal (todos os meses)
| MONTH | CNT | AMOUNT_P50 | AMOUNT_P90 | INSTALLMENTABLES |
|---|---|---|---|---|
| 2022-09-01 | 7 | 30.000,00 | 158.800,00 | 3 |
| 2022-10-01 | 102 | 47.500,00 | 100.000,00 | 35 |
| 2022-11-01 | 253 | 45.100,00 | 79.167,00 | 35 |
| 2022-12-01 | 2.164 | 49.458,00 | 98.846,00 | 294 |
| 2023-01-01 | 1.266 | 38.180,50 | 100.000,00 | 233 |
| 2023-02-01 | 3.740 | 28.000,00 | 82.692,00 | 532 |
| 2023-03-01 | 2.872 | 28.500,00 | 84.935,00 | 669 |
| 2023-04-01 | 2.235 | 28.500,00 | 100.000,00 | 514 |
| 2023-05-01 | 4.607 | 17.556,78 | 66.554,93 | 889 |
| 2023-06-01 | 3.873 | 16.698,32 | 80.319,60 | 1.309 |
| 2023-07-01 | 6.095 | 31.723,68 | 314.522,20 | 3.344 |
| 2023-08-01 | 7.597 | 31.500,00 | 309.340,38 | 4.511 |
| 2023-09-01 | 10.186 | 24.744,06 | 250.000,00 | 5.796 |
| 2023-10-01 | 59.247 | 15.000,00 | 140.217,39 | 50.634 |
| 2023-11-01 | 69.914 | 10.000,00 | 58.999,37 | 63.253 |
| 2023-12-01 | 144.710 | 9.071,20 | 58.106,94 | 135.723 |
| 2024-01-01 | 117.955 | 9.000,00 | 50.000,00 | 108.569 |
| 2024-02-01 | 106 | 15.500,00 | 24.750,00 | 61 |
| 2024-03-01 | 83 | 30.500,00 | 50.070,00 | 29 |
