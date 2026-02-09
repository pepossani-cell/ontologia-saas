# CREDITS

Fonte: `capim_data.DASH_PRODUCTION.credits`
Query canônica: `queries/origin/dash_production_credits.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| CLINIC_ID | NUMBER | YES | 2 |
| BUDGET_ID | NUMBER | YES | 3 |
| STATUS | TEXT | YES | 4 |
| EXTERNAL_ID | TEXT | YES | 5 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 6 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 7 |
| TOTAL_AMOUNT | NUMBER | YES | 8 |
| CONTRACT_SIGNED_AT | TIMESTAMP_NTZ | YES | 13 |
| TAKE_RATE_AMOUNT | NUMBER | YES | 14 |
| DESCRIPTION | TEXT | YES | 15 |
| REQUEST_ID | TEXT | YES | 16 |

## Visao geral
- linhas: **16.408** (ids distintos = **16.408**)
- janela `created_at`: **2023-03-04** → **2024-01-29**
- janela `updated_at`: **2023-03-04** → **2024-01-30**
- janela `contract_signed_at`: **2023-03-07** → **2024-01-29**

- status de populacao (heuristica, base `UPDATED_AT`): **provavel descontinuada** (max=2024-01-30)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0.00 |
| clinic_id | 0 | 0.00 |
| budget_id | 14.933 | 91.01 |
| status | 0 | 0.00 |
| external_id | 1 | 0.01 |
| created_at | 0 | 0.00 |
| updated_at | 0 | 0.00 |
| total_amount | 0 | 0.00 |
| contract_signed_at | 3.855 | 23.49 |
| take_rate_amount | 876 | 5.34 |
| description | 62 | 0.38 |
| request_id | 15.308 | 93.30 |

## Dominios (TEXT)

### STATUS
| VALUE | CNT |
|---|---|
| paid | 10.953 |
| expired | 2.606 |
| approved | 1.601 |
| pending | 706 |
| rejected | 542 |

## Amounts
### TOTAL_AMOUNT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| 100.000 | 3.000.000 | 357.236,99 | 254.225,49 | 729.149,45 | 1.459.875,50 | 0 | 0 | 0 |

### TAKE_RATE_AMOUNT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| 0 | 2.300.000 | 328.388,37 | 243.275,88 | 658.463,49 | 1.246.858,60 | 22 | 0 | 0 |

Observacoes:
- **100% inteiros** (0 fracionarios) → forte indicio de valores em centavos.
- `budget_id` tem baixa cobertura (8,99% nao nulo).

## Drift temporal (todos os meses)
| MONTH | CNT | TOTAL_AMOUNT_P50 | TOTAL_AMOUNT_P90 | TOTAL_AMOUNT_P99 |
|---|---|---|---|---|
| 2023-03-01 | 13 | 1.000.000,00 | 1.456.000,00 | 2.235.440,00 |
| 2023-04-01 | 8 | 910.500,00 | 1.290.000,00 | 1.479.000,00 |
| 2023-05-01 | 22 | 688.320,00 | 1.590.999,40 | 1.955.918,86 |
| 2023-06-01 | 17 | 750.003,00 | 2.361.000,00 | 3.000.000,00 |
| 2023-07-01 | 1.923 | 250.000,00 | 750.000,00 | 1.392.819,42 |
| 2023-08-01 | 2.317 | 251.333,33 | 727.720,00 | 1.386.600,00 |
| 2023-09-01 | 2.126 | 252.950,44 | 719.800,00 | 1.467.500,00 |
| 2023-10-01 | 2.409 | 243.822,22 | 661.525,00 | 1.394.100,00 |
| 2023-11-01 | 2.933 | 259.906,25 | 702.942,50 | 1.500.000,00 |
| 2023-12-01 | 2.103 | 260.000,00 | 750.000,00 | 1.500.000,00 |
| 2024-01-01 | 2.537 | 258.133,33 | 746.185,00 | 1.491.300,00 |
