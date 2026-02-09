# FINANCIAL_OPERATIONS

Fonte: `capim_data.DASH_PRODUCTION.financial_operations`
Query canônica: `queries/origin/dash_production_financial_operations.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| FINANCIAL_REGISTRY_ID | NUMBER | YES | 2 |
| PATIENT_ID | NUMBER | YES | 3 |
| CLINIC_ID | NUMBER | YES | 4 |
| NUMBER | NUMBER | YES | 6 |
| DUE_DATE | DATE | YES | 7 |
| STATUS | TEXT | YES | 8 |
| ACTIVE_AT | TIMESTAMP_NTZ | YES | 9 |
| ERROR_AT | TIMESTAMP_NTZ | YES | 10 |
| FINISHED_AT | TIMESTAMP_NTZ | YES | 11 |
| CANCELED_AT | TIMESTAMP_NTZ | YES | 12 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 13 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 14 |
| PAY_MEAN | TEXT | YES | 15 |
| PAYMENT_METHOD | TEXT | YES | 16 |
| AMOUNT | NUMBER | YES | 21 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 22 |
| INTEGER_AMOUNT | NUMBER | YES | 23 |
| INACTIVE_AT | TIMESTAMP_NTZ | YES | 24 |
| DEPRECATED_AMOUNT | NUMBER | YES | 25 |
| PAYMENT_STATEMENT_ID | NUMBER | YES | 26 |
| REFUNDED_AT | TIMESTAMP_NTZ | YES | 27 |
| FEE | NUMBER | YES | 28 |

## Perfil por coluna
Observacao: stats completos para todo o periodo historico.
| column_name | data_type | null_count | null_pct | approx_distinct | min_value | max_value | avg_value | cnt_negative | cnt_true | cnt_false |
|---|---|---|---|---|---|---|---|---|---|---|
| ID | NUMBER | 0.0 | 0.0 | 6352258.0 | 1.0 | 6732124.0 | 3351411.012454 | 0.0 | None | None |
| FINANCIAL_REGISTRY_ID | NUMBER | 0.0 | 0.0 | 5965038.0 | 1.0 | 6307970.0 | 3125690.93767 | 0.0 | None | None |
| PATIENT_ID | NUMBER | 3470032.0 | 54.24 | 572704.0 | 0 | 9966187 | 4280536.495906 | 0.0 | None | None |
| CLINIC_ID | NUMBER | 0.0 | 0.0 | 10523.0 | 62.0 | 47277.0 | 25571.710028 | 0.0 | None | None |
| NUMBER | NUMBER | 4598305.0 | 71.87 | 56.0 | 0.0 | 55.0 | 2.438166 | 0.0 | None | None |
| DUE_DATE | DATE | 533064.0 | 8.33 | 10627.0 | 0001-02-25 | 9025-02-10 | None | nan | None | None |
| STATUS | TEXT | 0.0 | 0.0 | 7.0 | None | None | None | nan | None | None |
| ACTIVE_AT | TIMESTAMP_NTZ | 6397895.0 | 100.0 | 0.0 | NaT | NaT | None | nan | None | None |
| ERROR_AT | TIMESTAMP_NTZ | 6366137.0 | 99.5 | 32218.0 | 2024-01-31 14:59:02.368000 | 2026-01-14 15:00:37.182000 | None | nan | None | None |
| FINISHED_AT | TIMESTAMP_NTZ | 2419756.0 | 37.82 | 172609.0 | 0001-02-25 03:06:28 | 8202-10-15 03:00:00 | None | nan | None | None |
| CANCELED_AT | TIMESTAMP_NTZ | 6311854.0 | 98.66 | 86221.0 | 2023-03-15 20:22:01.571000 | 2026-01-14 22:26:25.634000 | None | nan | None | None |
| CREATED_AT | TIMESTAMP_NTZ | 0.0 | 0.0 | 6330928.0 | 2022-09-14 14:46:23.139000 | 2026-01-14 22:49:17.095000 | None | nan | None | None |
| UPDATED_AT | TIMESTAMP_NTZ | 0.0 | 0.0 | 6320687.0 | 2023-01-04 16:05:38.491000 | 2026-01-14 22:49:17.095000 | None | nan | None | None |
| PAY_MEAN | TEXT | 82749.0 | 1.29 | 4.0 | None | None | None | nan | None | None |
| PAYMENT_METHOD | TEXT | 49875.0 | 0.78 | 9.0 | None | None | None | nan | None | None |
| AMOUNT | NUMBER | 0.0 | 0.0 | 119858.0 | -2745000.0 | 1345200000.0 | 48659.20009800 | 9086.0 | None | None |
| DISCARDED_AT | TIMESTAMP_NTZ | 5897444.0 | 92.18 | 483203.0 | 2023-10-04 16:33:24.280000 | 2026-01-14 22:41:29.506000 | None | nan | None | None |
| INTEGER_AMOUNT | NUMBER | 6397895.0 | 100.0 | 0.0 | nan | nan | nan | 0.0 | None | None |
| INACTIVE_AT | TIMESTAMP_NTZ | 6397895.0 | 100.0 | 0.0 | NaT | NaT | None | nan | None | None |
| DEPRECATED_AMOUNT | NUMBER | 6397895.0 | 100.0 | 0.0 | nan | nan | nan | 0.0 | None | None |
| PAYMENT_STATEMENT_ID | NUMBER | 6316953.0 | 98.73 | 78926.0 | 13352 | 827382 | 343941.928665 | 0.0 | None | None |
| REFUNDED_AT | TIMESTAMP_NTZ | 6397874.0 | 100.0 | 21.0 | 2024-11-12 22:58:30.579000 | 2026-01-05 16:42:26.504000 | None | nan | None | None |
| FEE | NUMBER | 6395423.0 | 99.96 | 901.0 | 0 | 183985 | 3328.046521 | 0.0 | None | None |

## Valores mais frequentes (TEXT)

### STATUS
| VALUE | CNT |
|---|---|
| finished | 4647719 |
| pending | 1627523 |
| canceled | 83381 |
| error | 26571 |
| inactive | 12285 |
| active | 395 |
| refunded | 21 |

### PAY_MEAN
| VALUE | CNT |
|---|---|
| manual | 5934347 |
| bank_slip | 201873 |
| none | 106771 |
| <NULL> | 82749 |
| credit | 72155 |

### PAYMENT_METHOD
| VALUE | CNT |
|---|---|
| credit_card | 1531391 |
| others | 1503436 |
| debit_card | 1211108 |
| cash | 964498 |
| pix | 414261 |
| bank_slip | 378266 |
| wire_transfer | 310419 |
| <NULL> | 49875 |
| check | 33272 |
| point_of_sale | 1369 |

## Escala dos amounts (possivel divisao por 100)
Abaixo, stats no valor bruto e dividido por 100, para avaliar escala em reais.

### AMOUNT
| ROW_COUNT | NULL_COUNT | MIN_VALUE | MAX_VALUE | AVG_VALUE | MIN_VALUE_DIV_100 | MAX_VALUE_DIV_100 | AVG_VALUE_DIV_100 | CNT_DIVISIBLE_100 |
|---|---|---|---|---|---|---|---|---|
| 6397895 | 0 | -2745000.0 | 1345200000.0 | 48659.20009800 | -27450.0 | 13452000.0 | 486.592000980010 | 4649217 |

### DEPRECATED_AMOUNT
| ROW_COUNT | NULL_COUNT | MIN_VALUE | MAX_VALUE | AVG_VALUE | MIN_VALUE_DIV_100 | MAX_VALUE_DIV_100 | AVG_VALUE_DIV_100 | CNT_DIVISIBLE_100 |
|---|---|---|---|---|---|---|---|---|
| 6397895 | 6397895 | nan | nan | nan | nan | nan | nan | 0 |

### INTEGER_AMOUNT
| ROW_COUNT | NULL_COUNT | MIN_VALUE | MAX_VALUE | AVG_VALUE | MIN_VALUE_DIV_100 | MAX_VALUE_DIV_100 | AVG_VALUE_DIV_100 | CNT_DIVISIBLE_100 |
|---|---|---|---|---|---|---|---|---|
| 6397895 | 6397895 | nan | nan | nan | nan | nan | nan | 0 |

### FEE
| ROW_COUNT | NULL_COUNT | MIN_VALUE | MAX_VALUE | AVG_VALUE | MIN_VALUE_DIV_100 | MAX_VALUE_DIV_100 | AVG_VALUE_DIV_100 | CNT_DIVISIBLE_100 |
|---|---|---|---|---|---|---|---|---|
| 6397895 | 6395423 | 0 | 183985 | 3328.046521 | 0.0 | 1839.85 | 33.280465210356 | 171 |

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2022-09-01 | 7 |
| 2022-10-01 | 102 |
| 2022-11-01 | 253 |
| 2022-12-01 | 2164 |
| 2023-01-01 | 1302 |
| 2023-02-01 | 3990 |
| 2023-03-01 | 2869 |
| 2023-04-01 | 2233 |
| 2023-05-01 | 4702 |
| 2023-06-01 | 4047 |
| 2023-07-01 | 6613 |
| 2023-08-01 | 7635 |
| 2023-09-01 | 10284 |
| 2023-10-01 | 51266 |
| 2023-11-01 | 70227 |
| 2023-12-01 | 142374 |
| 2024-01-01 | 144587 |
| 2024-02-01 | 217434 |
| 2024-03-01 | 203320 |
| 2024-04-01 | 170432 |
| 2024-05-01 | 121475 |
| 2024-06-01 | 178408 |
| 2024-07-01 | 209083 |
| 2024-08-01 | 132118 |
| 2024-09-01 | 125017 |
| 2024-10-01 | 271991 |
| 2024-11-01 | 366039 |
| 2024-12-01 | 126631 |
| 2025-01-01 | 240388 |
| 2025-02-01 | 454001 |
| 2025-03-01 | 192090 |
| 2025-04-01 | 295094 |
| 2025-05-01 | 198256 |
| 2025-06-01 | 219114 |
| 2025-07-01 | 214699 |
| 2025-08-01 | 279916 |
| 2025-09-01 | 311087 |
| 2025-10-01 | 372284 |
| 2025-11-01 | 424009 |
| 2025-12-01 | 465784 |
| 2026-01-01 | 154570 |

## Relacionamento com FINANCIAL_REGISTRIES (grão, cardinalidade e drift)

### Observado (dados) — como ligar
- `FINANCIAL_OPERATIONS.financial_registry_id` é a **ligação primária** com `FINANCIAL_REGISTRIES.id`.
- Evidência (rodada via EDA em 2026-01-22):
  - `FINANCIAL_OPERATIONS`: **6.484.932** linhas; `financial_registry_id` **100% não nulo**.
  - **Órfãos**: **39.517** operações com `financial_registry_id` que **não** existe em `FINANCIAL_REGISTRIES` (~**0,61%** das operações).
    - `financial_registry_id` distintos nesses órfãos: **39.269**.
    - janela `fo.created_at`: **2023-07-19** → **2026-01-22**.
    - concentração temporal (por mês de `fo.created_at`): **2024-01 (17.815)** + **2024-02 (19.405)** ≈ **94%** dos órfãos.

### Observado (dados) — cardinalidade (registry → operations)
Mesmo existindo `financial_registry_id` na operação (FK), a cardinalidade é **1 registry : N operations**, com forte concentração em 1.

Evidência (2026-01-22; base `FINANCIAL_REGISTRIES.created_at`):
- `FINANCIAL_REGISTRIES`: **6.025.495** linhas.
- **Ops por registry**:
  - média: **1,0697**
  - p50: **1**, p90: **1**, p99: **3**, max: **56**
  - `0 ops`: **26.700** registries (**0,44%**)
  - `>1 op`: **92.957** registries (**1,54%**)

### Observado (dados) — drift histórico da multiplicidade
Mudança relevante ao longo do tempo (por `FINANCIAL_REGISTRIES.created_at`):
- **2022-11 a 2023-06**: cauda **muito mais pesada** (p50 > 1 e alta % `>1 op`), sugerindo modelo/processo diferente.
- **2023-10 em diante**: estabiliza em p50=1, p90=1 e `>1 op` na casa de ~**1–3%**.

Amostras (por mês do `FINANCIAL_REGISTRIES.created_at`):
| month | avg_ops_per_registry | pct_gt1_ops |
|---|---:|---:|
| 2023-02-01 | 6,8579 | 65,48% |
| 2023-10-01 | 1,1340 | 1,77% |
| 2024-07-01 | 1,0294 | 1,22% |
| 2025-02-01 | 1,0414 | 0,91% |
| 2025-07-01 | 1,1105 | 2,75% |
| 2025-12-01 | 1,0429 | 1,00% |

### Observado (dados) — ligação com PAYMENT_STATEMENTS (satélite)
- Ligação canônica é **`PAYMENT_STATEMENTS.financial_operation_id` → `FINANCIAL_OPERATIONS.id`** (match **99,9999%**, 847.350/847.351).
- Campos “reversos” têm **cobertura desprezível**:
  - `FINANCIAL_OPERATIONS.payment_statement_id`: **3** operações (~0,0004% das operações alcançadas via join).
  - `FINANCIAL_REGISTRIES.payment_statement_id`: **31** registries (~0,0042%).

### Hipóteses (a confirmar com dono de domínio)
- O período 2022-11 a 2023-06 (alta multiplicidade) pode refletir **parcelamento/backfill/migração** ou um fluxo legado; precisa de confirmação de negócio.
- Os **órfãos** (`financial_registry_id` sem pai em `FINANCIAL_REGISTRIES`) podem ser lag de ingestão, soft delete assimétrico, ou inconsistência de pipeline; vale investigar se há correlação com `discarded_at`/janela temporal.

## Visao geral
- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
