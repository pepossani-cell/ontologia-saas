# RECEIPTS

Fonte: `capim_data.DASH_PRODUCTION.receipts`
Query canônica: `queries/origin/dash_production_receipts.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| CLINIC_ID | NUMBER | YES | 2 |
| PATIENT_ID | NUMBER | YES | 3 |
| DENTIST_ID | NUMBER | YES | 4 |
| FINANCIAL_REGISTRY_ID | NUMBER | YES | 5 |
| FINANCIAL_OPERATION_ID | NUMBER | YES | 6 |
| KIND | TEXT | YES | 7 |
| STATUS | TEXT | YES | 8 |
| CPF | TEXT | YES | 9 |
| CNPJ | TEXT | YES | 10 |
| DESCRIPTION | TEXT | YES | 11 |
| AMOUNT | NUMBER | YES | 12 |
| PAYMENT_DATE | TIMESTAMP_NTZ | YES | 13 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 14 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 15 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 16 |
| SEQUENCE | NUMBER | YES | 17 |

## Visao geral
- linhas: **5.584** (ids distintos = **5.584**)
- janela `created_at`: **2024-08-29** → **2026-01-15**
- janela `updated_at`: **2024-08-29** → **2026-01-15**
- `payment_date` tem valores fora do esperado: **1025-01-05** (min) e **2028-11-28** (max)

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0.00 |
| clinic_id | 0 | 0.00 |
| patient_id | 0 | 0.00 |
| dentist_id | 0 | 0.00 |
| financial_registry_id | 0 | 0.00 |
| financial_operation_id | 5 | 0.09 |
| kind | 0 | 0.00 |
| status | 0 | 0.00 |
| cpf | 0 | 0.00 |
| cnpj | 5.584 | 100.00 |
| description | 0 | 0.00 |
| amount | 0 | 0.00 |
| payment_date | 0 | 0.00 |
| discarded_at | 5.392 | 96.56 |
| created_at | 0 | 0.00 |
| updated_at | 0 | 0.00 |
| sequence | 0 | 0.00 |

## Dominios (TEXT)

### KIND
| VALUE | CNT |
|---|---|
| partial | 5.579 |
| total | 5 |

### STATUS
| VALUE | CNT |
|---|---|
| pending | 5.584 |

## Amounts
### AMOUNT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| 0 | 100.000.000 | 101.485,72 | 35.000,00 | 198.680,00 | 801.320,00 | 1 | 0 | 0 |

Observacoes:
- **100% inteiros** (0 fracionarios) → forte indicio de valores em centavos.
- `amount` negativo inexiste; zeros raros (1 linha).
- **Uso contábil**: cobertura extremamente baixa versus `financial_registries` (~0,09%).  
  Deve ser tratado como **fallback** para fluxo de caixa; o proxy primário é `payment_statements.payment_date`.

## Drift temporal (todos os meses)
| MONTH | CNT | AMOUNT_P50 | AMOUNT_P90 | AMOUNT_P99 |
|---|---|---|---|---|
| 2024-08-01 | 5 | 1.000,00 | 6.600,00 | 9.660,00 |
| 2024-09-01 | 282 | 30.500,00 | 172.250,00 | 906.333,27 |
| 2024-10-01 | 303 | 30.000,00 | 140.000,00 | 549.000,00 |
| 2024-11-01 | 312 | 30.000,00 | 179.000,00 | 518.650,00 |
| 2024-12-01 | 368 | 30.000,00 | 178.600,00 | 728.050,00 |
| 2025-01-01 | 314 | 30.000,00 | 144.900,00 | 428.720,00 |
| 2025-02-01 | 318 | 30.000,00 | 148.600,00 | 398.300,00 |
| 2025-03-01 | 328 | 30.000,00 | 310.784,10 | 1.086.500,00 |
| 2025-04-01 | 329 | 35.000,00 | 215.400,00 | 1.067.200,00 |
| 2025-05-01 | 316 | 44.500,00 | 247.832,00 | 789.500,30 |
| 2025-06-01 | 280 | 35.800,00 | 177.500,00 | 519.950,00 |
| 2025-07-01 | 373 | 50.000,00 | 246.000,00 | 856.000,00 |
| 2025-08-01 | 378 | 39.611,00 | 192.700,00 | 988.065,00 |
| 2025-09-01 | 372 | 40.113,50 | 200.000,00 | 775.150,00 |
| 2025-10-01 | 319 | 40.000,00 | 226.000,00 | 741.000,00 |
| 2025-11-01 | 337 | 35.000,00 | 163.800,00 | 928.720,00 |
| 2025-12-01 | 390 | 30.000,00 | 186.500,00 | 702.200,00 |
| 2026-01-01 | 260 | 25.000,00 | 106.400,00 | 441.480,00 |
