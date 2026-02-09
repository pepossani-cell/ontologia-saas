# SOURCE_DASH_CARD_BRAND_FEES

Fonte: `capim_data.SOURCE_STAGING.SOURCE_DASH_CARD_BRAND_FEES`
Query canônica: `queries/origin/source_staging_source_dash_card_brand_fees.sql`

## Schema
| COLUMN_NAME | DATA_TYPE |
|---|---|
| CARD_BRAND_FEE_ID | NUMBER |
| CLINIC_ID | NUMBER |
| POINT_OF_SALE_ID | NUMBER |
| CARD_BRAND_FEE_CREATED_AT | TIMESTAMP_NTZ |
| CARD_BRAND_FEE_UPDATED_AT | TIMESTAMP_NTZ |
| CARD_BRAND_FEE_DISCARDED_AT | TIMESTAMP_NTZ |
| CARD_BRAND | TEXT |
| COMPLETE_FEES_PER_INSTALLMENTS | VARIANT |
| DEBIT_FEE | NUMBER |
| CREDIT_1_INSTALLMENTS_FEE | FLOAT |
| CREDIT_2_INSTALLMENTS_FEE | FLOAT |
| CREDIT_3_INSTALLMENTS_FEE | FLOAT |
| CREDIT_4_INSTALLMENTS_FEE | FLOAT |
| CREDIT_5_INSTALLMENTS_FEE | FLOAT |
| CREDIT_6_INSTALLMENTS_FEE | FLOAT |
| CREDIT_7_INSTALLMENTS_FEE | FLOAT |
| CREDIT_8_INSTALLMENTS_FEE | FLOAT |
| CREDIT_9_INSTALLMENTS_FEE | FLOAT |
| CREDIT_10_INSTALLMENTS_FEE | FLOAT |
| CREDIT_11_INSTALLMENTS_FEE | FLOAT |
| CREDIT_12_INSTALLMENTS_FEE | FLOAT |
| IS_DISCARDED | BOOLEAN |

## Visao geral
- linhas: **21.448** (ids distintos = **21.448**)
- janela `card_brand_fee_created_at`: **2023-10-20** → **2026-01-21**
- janela `card_brand_fee_updated_at`: **2023-10-20** → **2026-01-21**
- status de populacao (heuristica, base `CARD_BRAND_FEE_UPDATED_AT`): **ativa** (max=2026-01-21)

## Perfil por coluna (nulos)
| column | null_count |
|---|---|
| card_brand_fee_id | 0 |
| point_of_sale_id | 0 |
| card_brand | 0 |
| complete_fees_per_installments | 0 |
| debit_fee | 1.340 |
| credit_1_installments_fee | 56 |
| credit_12_installments_fee | 56 |
| is_discarded | 0 |

## Dominios (TEXT)

### CARD_BRAND
| VALUE | CNT |
|---|---|
| visa | 2.339 |
| mastercard | 2.339 |
| elo | 2.338 |
| amex | 2.338 |
| hipercard | 2.293 |
| hiper | 1.066 |
| diners | 1.022 |
| agiplan | 1.021 |
| credz | 1.021 |
| banescard | 1.021 |
| banrisul | 1.021 |
| cabal | 1.021 |
| mais | 1.021 |
| jcb | 1.021 |
| aura | 283 |
| sorocred | 283 |

## Observacoes
- Esta fonte ja traz taxas por parcela em colunas dedicadas (`credit_1_installments_fee` ... `credit_12_installments_fee`) e em `complete_fees_per_installments`.
- Preferir esta fonte quando o objetivo e **taxas por parcela** (mais direta que `DASH_PRODUCTION.CARD_BRAND_FEES`).

Relacao com `PAYMENT_STATEMENTS` (fee aplicada):
- quando `fee_amount` existe e `card_brand` esta preenchido, o valor **bate** com `per_installment`/`credit_*` (fee esperada).
- ver detalhes em `PAYMENT_STATEMENTS` (match 99,99% e baixa divergencia).

## Semantica (negocio ↔ tecnico)
- **Grao**: 1 linha por combinacao POS + bandeira (taxa configurada), sem historico/versionamento.
- **Uso principal**: catalogo de taxas por parcela (1x..12x) para POS/brand.
- **Campos chave**: `point_of_sale_id` (POS), `card_brand` (bandeira), `credit_*_installments_fee` (taxa por parcela).
- **Completo vs colunas**: `complete_fees_per_installments` replica/expande o mesmo conteudo em VARIANT.

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2023-10-01 | 165 |
| 2023-11-01 | 425 |
| 2023-12-01 | 265 |
| 2024-01-01 | 430 |
| 2024-02-01 | 595 |
| 2024-03-01 | 610 |
| 2024-04-01 | 860 |
| 2024-05-01 | 1.020 |
| 2024-06-01 | 2.435 |
| 2024-07-01 | 2.378 |
| 2024-08-01 | 1.264 |
| 2024-09-01 | 1.390 |
| 2024-10-01 | 980 |
| 2024-11-01 | 1.105 |
| 2024-12-01 | 637 |
| 2025-01-01 | 1.141 |
| 2025-02-01 | 837 |
| 2025-03-01 | 438 |
| 2025-04-01 | 536 |
| 2025-05-01 | 412 |
| 2025-06-01 | 339 |
| 2025-07-01 | 486 |
| 2025-08-01 | 523 |
| 2025-09-01 | 538 |
| 2025-10-01 | 413 |
| 2025-11-01 | 493 |
| 2025-12-01 | 476 |
| 2026-01-01 | 257 |

## Descarte
- `is_discarded = TRUE`: **1.708** (100% com `card_brand_fee_discarded_at` preenchido).
