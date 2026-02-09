# PAYMENT_BOOKS

Fonte: `capim_data.DASH_PRODUCTION.payment_books`
Query canônica: `queries/origin/dash_production_payment_books.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| STATUS | TEXT | YES | 2 |
| PATIENT_ID | NUMBER | YES | 3 |
| CLINIC_ID | NUMBER | YES | 4 |
| TOTAL_AMOUNT | NUMBER | YES | 5 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 6 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 7 |
| INTEREST | FLOAT | YES | 8 |
| INSTALLMENTS_QTY | NUMBER | YES | 9 |
| BASE_DUE_DATE | DATE | YES | 10 |
| COLLECTION | BOOLEAN | YES | 15 |
| DENTIST_ID | NUMBER | YES | 16 |
| DESCRIPTION | TEXT | YES | 17 |

## Visao geral
- linhas: **4.881** (ids distintos = **4.881**)
- janela `created_at`: **2022-11-09** → **2024-01-29**
- janela `updated_at`: **2022-11-09** → **2024-03-27**

- status de populacao (heuristica, base `UPDATED_AT`): **provavel descontinuada** (max=2024-03-27)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0.00 |
| status | 0 | 0.00 |
| patient_id | 0 | 0.00 |
| clinic_id | 0 | 0.00 |
| total_amount | 0 | 0.00 |
| created_at | 0 | 0.00 |
| updated_at | 0 | 0.00 |
| interest | 0 | 0.00 |
| installments_qty | 0 | 0.00 |
| base_due_date | 0 | 0.00 |
| collection | 1 | 0.02 |
| dentist_id | 1 | 0.02 |
| description | 34 | 0.70 |

## Dominios (TEXT)

### STATUS
| VALUE | CNT |
|---|---|
| late_payment | 1.943 |
| partialy_canceled | 971 |
| payment_on_day | 799 |
| canceled | 647 |
| canceling | 363 |
| pending | 129 |
| paid | 29 |

## Amounts
### TOTAL_AMOUNT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| 1 | 4.000.000 | 279.797,96 | 148.472,33 | 680.400,00 | 1.675.325,20 | 0 | 0 | 0 |

Observacoes:
- **100% inteiros** (0 fracionarios) → forte indicio de valores em centavos.
- Sem valores negativos.

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2022-11-01 | 46 |
| 2022-12-01 | 300 |
| 2023-01-01 | 157 |
| 2023-02-01 | 414 |
| 2023-03-01 | 303 |
| 2023-04-01 | 230 |
| 2023-05-01 | 356 |
| 2023-06-01 | 334 |
| 2023-07-01 | 327 |
| 2023-08-01 | 319 |
| 2023-09-01 | 321 |
| 2023-10-01 | 346 |
| 2023-11-01 | 369 |
| 2023-12-01 | 423 |
| 2024-01-01 | 636 |
