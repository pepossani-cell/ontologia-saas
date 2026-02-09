# COMMISSIONS

Fonte: `capim_data.DASH_PRODUCTION.commissions`
Query canônica: `queries/origin/dash_production_commissions.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| BUDGET_ID | NUMBER | YES | 2 |
| USER_ID | NUMBER | YES | 3 |
| CLINIC_ID | NUMBER | YES | 4 |
| AMOUNT | NUMBER | YES | 5 |
| METADATA | VARIANT | YES | 6 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 7 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 8 |
| PROCEDURE_ID | NUMBER | YES | 13 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 14 |

## Visao geral
- linhas: **45.235** (ids distintos = **45.235**)
- janela `created_at`: **2023-11-10** → **2026-01-15**
- janela `updated_at`: **2023-11-10** → **2026-01-15**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0.00 |
| budget_id | 19.626 | 43.39 |
| user_id | 0 | 0.00 |
| clinic_id | 0 | 0.00 |
| amount | 0 | 0.00 |
| metadata | 0 | 0.00 |
| procedure_id | 25.609 | 56.61 |
| discarded_at | 43.244 | 95.60 |
| created_at | 0 | 0.00 |
| updated_at | 0 | 0.00 |

## Amounts
### AMOUNT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| 0 | 960.046.000 | 98.320,37 | 5.424,74 | 36.550,45 | 224.745,37 | 643 | 0 | 0 |

Observacoes:
- **100% inteiros** (0 fracionarios) → forte indicio de valores em centavos.
- zeros existem, mas sao minoritarios.

## METADATA (VARIANT)
- `metadata` sempre presente (100%).
- tipo: **OBJECT**
- chave observada: `procedure_commissions` (100% das linhas)

Exemplo (estrutura observada):
```
[
  {
    "amount": 3600,
    "clinic_id": 27605,
    "created_at": "2025-05-03T11:24:21.359-03:00",
    "id": 6407,
    "percentage": "30.0",
    "procedure_type_id": 10188176,
    "updated_at": "2025-10-02T08:31:06.783-03:00",
    "user_id": 41468
  }
]
```

### Extracao minima (cobertura e consistencia)
- linhas em `metadata:procedure_commissions`: **60.949**
- commissions com pelo menos 1 item no metadata: **42.415** (**93,74%** do total)
- `pc_amount` nulo: **1** (residual)
- `pc_percentage` nulo: **19.802**
- `pc_procedure_type_id` nulo: **0**
- match exato `pc_amount = commissions.amount`: **28.383** de **60.948** comparaveis (~**46,6%**)
- diferenca absoluta (pc_amount vs commissions.amount):
  - p50: **1.213,27**
  - p90: **70.109,62**
  - p99: **523.275,15**

Conclusao: o metadata tem boa cobertura, mas os **amounts nao sao equivalentes** na maioria dos casos (provavelmente valores por procedimento vs comissao agregada).

### View materializada
- `COMMISSIONS_METADATA_PROCEDURE_COMMISSIONS_V1`
- SQL: `queries/views/financial_ops/create_view_commissions_metadata_procedure_commissions_v1.sql`

## Drift temporal (todos os meses)
| MONTH | CNT | AMOUNT_P50 | AMOUNT_P90 | BUDGETS |
|---|---|---|---|---|
| 2023-11-01 | 534 | 0,00 | 0,00 | 534 |
| 2023-12-01 | 142 | 810,00 | 42.050,00 | 142 |
| 2024-01-01 | 168 | 6.900,00 | 47.200,00 | 168 |
| 2024-02-01 | 200 | 6.000,00 | 55.500,00 | 200 |
| 2024-03-01 | 273 | 6.000,00 | 59.980,00 | 273 |
| 2024-04-01 | 764 | 4.200,00 | 37.332,60 | 764 |
| 2024-05-01 | 1.199 | 4.500,00 | 26.520,00 | 1.199 |
| 2024-06-01 | 1.350 | 5.000,00 | 31.834,00 | 1.350 |
| 2024-07-01 | 1.697 | 6.500,00 | 38.850,00 | 1.697 |
| 2024-08-01 | 1.760 | 7.280,00 | 50.000,00 | 1.760 |
| 2024-09-01 | 1.651 | 8.400,00 | 61.800,00 | 1.651 |
| 2024-10-01 | 1.907 | 7.500,00 | 58.960,00 | 1.907 |
| 2024-11-01 | 1.837 | 7.500,00 | 48.000,00 | 1.837 |
| 2024-12-01 | 938 | 6.000,00 | 50.000,00 | 926 |
| 2025-01-01 | 683 | 4.480,00 | 48.480,00 | 672 |
| 2025-02-01 | 686 | 6.000,00 | 56.500,00 | 666 |
| 2025-03-01 | 738 | 8.450,00 | 102.930,00 | 712 |
| 2025-04-01 | 863 | 7.600,00 | 71.600,00 | 771 |
| 2025-05-01 | 2.219 | 4.398,33 | 29.577,60 | 775 |
| 2025-06-01 | 2.630 | 4.033,67 | 26.125,00 | 952 |
| 2025-07-01 | 2.610 | 6.000,00 | 40.125,00 | 1.173 |
| 2025-08-01 | 2.915 | 5.737,00 | 35.000,00 | 1.086 |
| 2025-09-01 | 3.301 | 5.997,28 | 30.000,00 | 799 |
| 2025-10-01 | 4.408 | 5.000,00 | 30.000,00 | 924 |
| 2025-11-01 | 3.621 | 4.505,60 | 24.054,44 | 906 |
| 2025-12-01 | 4.362 | 4.800,00 | 27.000,00 | 1.083 |
| 2026-01-01 | 1.779 | 4.800,00 | 20.000,00 | 338 |
