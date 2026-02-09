# POINTS_OF_SALE

Fonte: `capim_data.DASH_PRODUCTION.points_of_sale`
Query canônica: `queries/origin/dash_production_points_of_sale.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| SOURCE | TEXT | YES | 2 |
| CLINIC_ID | NUMBER | YES | 4 |
| NICKNAME | TEXT | YES | 5 |
| SERIAL_NUMBER | TEXT | YES | 6 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 7 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 8 |
| SAME_FEE_FOR_BRANDS | BOOLEAN | YES | 9 |
| PIX | NUMBER | YES | 18 |
| AUTOMATIC_ANTICIPATION | BOOLEAN | YES | 19 |
| ANTICIPATION_FEE | NUMBER | YES | 20 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 21 |
| EXTERNAL_ID | TEXT | YES | 22 |

## Visao geral
- linhas: **3.929** (ids distintos = **3.929**)
- janela `created_at`: **2023-10-20** → **2026-01-15**
- janela `updated_at`: **2023-10-20** → **2026-01-15**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0.00 |
| source | 0 | 0.00 |
| clinic_id | 0 | 0.00 |
| nickname | 1.769 | 45.02 |
| serial_number | 1.648 | 41.94 |
| created_at | 0 | 0.00 |
| updated_at | 0 | 0.00 |
| same_fee_for_brands | 0 | 0.00 |
| pix | 1.773 | 45.13 |
| automatic_anticipation | 2.309 | 58.77 |
| anticipation_fee | 2.806 | 71.42 |
| discarded_at | 3.764 | 95.80 |
| external_id | 3.929 | 100.00 |

## Dominios (TEXT/BOOLEAN)

### SOURCE
| VALUE | CNT |
|---|---|
| capim | 1.600 |
| saude_service | 400 |
| ton | 386 |
| infinitepay | 301 |
| other | 249 |
| pagseguro | 229 |
| stone | 153 |
| mercado_pago | 143 |
| sumup | 127 |
| cielo | 85 |
| rede | 71 |
| barte | 47 |
| getnet | 47 |
| sicredi | 30 |
| adiq | 20 |
| safrapay | 13 |
| bin | 12 |
| acqio | 10 |
| banrisul | 6 |

### SAME_FEE_FOR_BRANDS
| VALUE | CNT |
|---|---|
| False | 2.470 |
| True | 1.459 |

## Valores numericos

### PIX (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| 0 | 1 | 0,0088 | 0,0 | 0,0138 | 0,10 | 1.337 | 0 | 814 |

### ANTICIPATION_FEE (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| 0 | 1 | 0,0267 | 0,01 | 0,08 | 0,20 | 502 | 0 | 619 |

Observacao: `pix` e `anticipation_fee` parecem taxas percentuais (0–1) com valores fracionarios.

## Preenchimento: automatic_anticipation / anticipation_fee
Total POS: **4.005**.
- `automatic_anticipation` nao nulo: **40,67%** (TRUE: **23,35%**).
- `anticipation_fee` nao nulo: **28,11%**.

Por source (percentuais de preenchimento):
- `ton`: auto_anticipation **60,72%** (TRUE **36,18%**); `anticipation_fee` **47,29%**.
- `saude_service`: auto_anticipation **78,55%** (TRUE **59,85%**); `anticipation_fee` **21,45%**.
- `infinitepay`: auto_anticipation **70,63%** (TRUE **46,53%**); `anticipation_fee` **40,59%**.
- `pagseguro`: auto_anticipation **63,76%** (TRUE **34,50%**); `anticipation_fee` **55,02%**.
- `capim`: preenchimento muito baixo (auto_anticipation **0,18%**, `anticipation_fee` **0,06%**).

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2023-10-01 | 33 |
| 2023-11-01 | 84 |
| 2023-12-01 | 52 |
| 2024-01-01 | 85 |
| 2024-02-01 | 119 |
| 2024-03-01 | 123 |
| 2024-04-01 | 172 |
| 2024-05-01 | 205 |
| 2024-06-01 | 190 |
| 2024-07-01 | 193 |
| 2024-08-01 | 106 |
| 2024-09-01 | 116 |
| 2024-10-01 | 89 |
| 2024-11-01 | 104 |
| 2024-12-01 | 59 |
| 2025-01-01 | 123 |
| 2025-02-01 | 82 |
| 2025-03-01 | 44 |
| 2025-04-01 | 39 |
| 2025-05-01 | 37 |
| 2025-06-01 | 56 |
| 2025-07-01 | 113 |
| 2025-08-01 | 234 |
| 2025-09-01 | 354 |
| 2025-10-01 | 300 |
| 2025-11-01 | 458 |
| 2025-12-01 | 273 |
| 2026-01-01 | 86 |

## Joins recomendados (onde a POS aparece)
- **Remote transactions (trilha POS/integrações)**:
  - `REMOTE_TRANSACTIONS.point_of_sale_id = POINTS_OF_SALE.id`
  - Observação: é o caminho mais direto para conectar POS a eventos transacionais “remotos”.
- **Taxas por bandeira (cadastro manual do usuário)**:
  - `CARD_BRAND_FEES.point_of_sale_id = POINTS_OF_SALE.id`
- **Payfac (quando necessário amarrar Payfac ↔ POS)**:
  - `PAYFAC_REMOTE_LINKAGE_V1` → `REMOTE_TRANSACTIONS` → `POINTS_OF_SALE`
  - Ver `docs/reference/PAYFAC_REMOTE_LINKAGE_REPORT.md`.

## Fonte canônica
- `CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE` (este doc) é a fonte canônica operacional de POS no contexto do SaaS.
