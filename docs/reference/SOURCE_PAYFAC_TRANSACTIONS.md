# SOURCE_PAYFAC_TRANSACTIONS

Fonte: `capim_data.SOURCE_STAGING.source_payfac_transactions`
Query canônica: `queries/origin/source_staging_payfac_transactions.sql`

## Papel desta fonte (vs canônica)
- Esta tabela é o **mirror de ingestão** (staging) das transações Payfac, com colunas técnicas `_DLT_*`.
- Para análises e joins com o “mundo SaaS/POS”, prefira a fonte canônica em analytics:
  - `CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS` (ver `docs/reference/PAYFAC_TRANSACTIONS.md`).

## Schema
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| PAYFAC_TRANSACTION_ID | NUMBER | NO | 1 |
| CLINIC_ID | NUMBER | YES | 2 |
| PAYFAC_TRANSACTION_CREATED_AT | TIMESTAMP_NTZ | YES | 3 |
| PAYFAC_TRANSACTION_DATE | DATE | YES | 4 |
| CARD_BRAND | TEXT | YES | 5 |
| CARD_HOLDER | TEXT | YES | 6 |
| PAYMENT_METHOD | TEXT | YES | 7 |
| TRANSACTION_AMOUNT | NUMBER | YES | 8 |
| INSTALLMENTS | NUMBER | YES | 9 |
| STATUS | TEXT | YES | 10 |
| _DLT_LOAD_ID | TEXT | NO | 11 |
| _DLT_ID | TEXT | NO | 12 |

## Visao geral
- linhas: **75.292** (ids distintos = **75.267**)
- janela `payfac_transaction_created_at`: **2025-05-02** → **2026-01-25**
- janela `payfac_transaction_date`: **2025-05-02** → **2026-01-25**

- status de populacao (heuristica, base `PAYFAC_TRANSACTION_CREATED_AT`): **ativa** (max=2026-01-25)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| payfac_transaction_id | 0 | 0.00 |
| clinic_id | 0 | 0.00 |
| payfac_transaction_created_at | 0 | 0.00 |
| payfac_transaction_date | 0 | 0.00 |
| card_brand | 0 | 0.00 |
| card_holder | 0 | 0.00 |
| payment_method | 0 | 0.00 |
| transaction_amount | 0 | 0.00 |
| installments | 0 | 0.00 |
| status | 0 | 0.00 |
| _dlt_load_id | 0 | 0.00 |
| _dlt_id | 0 | 0.00 |

## Dominios (TEXT)

### CARD_BRAND
| VALUE | CNT |
|---|---|
| MASTERCARD | 13.903 |
| VISA | 8.089 |
| MASTERCARD DEBITO | 4.113 |
| VISA ELECTRON NACIO | 2.808 |
| PIX | 2.088 |
| ELO CREDITO | 1.521 |
| ELO DEBITO | 1.351 |
| VISA ELECTRON | 1.124 |
| MAESTROCP | 709 |
| AMEX | 143 |
| ELO VISA DEBITO | 69 |
| ELO VISA CREDITO | 29 |
| VERDECARD CREDITO | 1 |
| CABAL DEBITO | 1 |
| HIPERCARD | 1 |

### PAYMENT_METHOD
| VALUE | CNT |
|---|---|
| credit | 23.686 |
| debit | 10.176 |
| pix | 2.088 |

### STATUS
| VALUE | CNT |
|---|---|
| processed | 32.422 |
| denied | 2.993 |
| canceled | 453 |
| undone | 80 |
| pending | 2 |

## Amounts
### TRANSACTION_AMOUNT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| 0,00 | 5.000.000,00 | 990,59 | 250,00 | 2.000,00 | 8.947,91 | 116 | 0 | 2.247 |

Observacoes:
- valores fracionarios existem (2.247 linhas), indicando escala possivelmente nao-centavos.
- `payfac_transaction_id` nao e totalmente unico (35.941 distintos em 35.950 linhas).

## Duplicidade de IDs
- **9 IDs duplicados**, com **2 linhas cada** (duplicatas exatas).
- A duplicidade **se repete** em `CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS`.

## Drift temporal (todos os meses)
| MONTH | CNT | AMOUNT_P50 | AMOUNT_P90 | AMOUNT_P99 |
|---|---|---|---|---|
| 2025-05-01 | 35 | 1,00 | 1,00 | 65,52 |
| 2025-06-01 | 179 | 80,00 | 456,00 | 2.658,24 |
| 2025-07-01 | 897 | 175,00 | 1.300,00 | 7.252,00 |
| 2025-08-01 | 1.995 | 200,00 | 1.584,00 | 7.500,00 |
| 2025-09-01 | 6.086 | 220,85 | 1.900,00 | 10.000,00 |
| 2025-10-01 | 12.184 | 250,00 | 1.997,14 | 8.925,72 |
| 2025-11-01 | 14.574 | 300,00 | 2.102,00 | 8.716,71 |

## Join recomendado com POS (via linkage)
O join de Payfac com POS não é por ID (não existe identificador transacional comum). A estratégia recomendada é:
1) deduplicar por `payfac_transaction_id` (se necessário);
2) ligar com `PAYFAC_REMOTE_LINKAGE_V1` por `payfac_transaction_id`;
3) seguir por `remote_transactions.point_of_sale_id`.

Ver detalhes em `docs/reference/PAYFAC_REMOTE_LINKAGE_REPORT.md`.
