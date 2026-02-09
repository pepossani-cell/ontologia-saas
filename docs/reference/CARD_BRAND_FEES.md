# CARD_BRAND_FEES

Fonte: `capim_data.DASH_PRODUCTION.card_brand_fees`
Query canônica: `queries/origin/dash_production_card_brand_fees .sql`

Fonte recomendada: `CAPIM_DATA.SOURCE_STAGING.SOURCE_DASH_CARD_BRAND_FEES`
Query canônica (source): `queries/origin/source_staging_source_dash_card_brand_fees.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| POINT_OF_SALE_ID | NUMBER | YES | 2 |
| BRAND | TEXT | YES | 3 |
| PER_INSTALLMENT | VARIANT | YES | 5 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 6 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 7 |
| CLINIC_ID | NUMBER | YES | 8 |
| DEBIT | NUMBER | YES | 14 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 15 |

## Visao geral
- linhas: **21.359** (ids distintos = **21.359**)
- janela `created_at`: **2023-10-20** → **2026-01-13**
- janela `updated_at`: **2023-10-20** → **2026-01-13**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-20)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0.00 |
| point_of_sale_id | 0 | 0.00 |
| brand | 0 | 0.00 |
| per_installment | 0 | 0.00 |
| created_at | 0 | 0.00 |
| updated_at | 0 | 0.00 |
| clinic_id | 0 | 0.00 |
| debit | 1.340 | 6.27 |
| discarded_at | 19.695 | 92.21 |

## Dominios (TEXT)

### BRAND
| VALUE | CNT |
|---|---|
| visa | 2.330 |
| mastercard | 2.330 |
| elo | 2.329 |
| amex | 2.329 |
| hipercard | 2.284 |
| hiper | 1.062 |
| diners | 1.018 |
| credz | 1.017 |
| mais | 1.017 |
| agiplan | 1.017 |
| banescard | 1.017 |
| cabal | 1.017 |
| banrisul | 1.017 |
| jcb | 1.017 |
| aura | 279 |
| sorocred | 279 |

## Valores numericos

### DEBIT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| 0 | 1 | 0,0160 | 0,0137 | 0,0255 | 0,10 | 2.912 | 0 | 17.105 |

Observacoes:
- `debit` parece **taxa percentual** (0–1), com muitos valores fracionarios.
- `per_installment` e um objeto estruturado por numero de parcelas (1..24), util para desaninhar taxas por parcela.

Relacao com `PAYMENT_STATEMENTS` (fee aplicada):
- quando `fee_amount` existe e `card_brand` esta preenchido, o valor **bate** com `per_installment` (fee esperada).
- ver detalhes em `PAYMENT_STATEMENTS` (match 99,99% e baixa divergencia).

## Semantica (negocio ↔ tecnico)
- **Grao**: 1 linha por combinacao `point_of_sale_id` + `brand` (sem historico/versionamento).
- **Escopo**: taxas **cadastradas pelo usuario** (o sistema nao preenche automaticamente).
- **`debit`**: taxa unica de debito (percentual).
- **Parcelas > 12**: nao suportadas no produto (exceto possiveis POS Capim).
- **`same_fee_for_brands` (em POS)**: evidencias nos dados mostram que **nem sempre** e verdade:
  - 58,23% dos POS tem **taxas identicas** entre bandeiras.
  - entre POS com `same_fee_for_brands = TRUE`, **8,8%** ainda apresentam diferenca entre bandeiras (129 / 1.462).
  - investigar se isso e drift/configuracao incorreta.

## Referencias externas (internet)
- Pagar.me — Calculadora de taxas: documenta que o calculo considera **taxas configuradas** (MDR, antecipacao e cobertura de fraude) e exemplifica simulacao de transacao com **bandeira** e metodo de captura (ex.: Mastercard/Ecommerce).  
  Fonte: https://docs.pagar.me/v4/docs/calculadora-de-taxas

Observacao: nao encontrei fonte publica que confirme de forma direta se adquirentes **sempre** variam taxa por bandeira; a documentacao acima indica que bandeira faz parte da simulacao, o que **sugere** que pode haver variacao. Nos dados internos, ~58% dos POS tem taxas iguais entre bandeiras.

Busca direcionada (Cielo, InfinitePay, Ton, Stone):
- Nao encontrei, nas paginas publicas visitadas, afirmacao explicita de **taxa independente de bandeira**. O foco das paginas e marketing/precos gerais, sem detalhar MDR por bandeira.

### PER_INSTALLMENT (VARIANT)
Tipo: **OBJECT** (100%).
Chaves observadas:
-- `1..12` em quase todos os registros.
-- `13..18` em parte relevante.
-- `19..24` em menor volume.

Estatisticas (flatten):
- linhas no flatten: **306.113**
- registros distintos (`card_brand_fees.id`): **21.448**
- `fee_percentage` (P50/P90/P99): **0,0622 / 0,1559 / 0,2099**

## Drift temporal (todos os meses)
| MONTH | CNT | DEBIT_P50 | POS |
|---|---|---|---|
| 2023-10-01 | 165 | 0,0139 | 33 |
| 2023-11-01 | 425 | 0,0157 | 85 |
| 2023-12-01 | 265 | 0,0139 | 53 |
| 2024-01-01 | 430 | 0,0139 | 86 |
| 2024-02-01 | 595 | 0,0148 | 119 |
| 2024-03-01 | 610 | 0,0148 | 122 |
| 2024-04-01 | 860 | 0,0113 | 172 |
| 2024-05-01 | 1.020 | 0,0135 | 204 |
| 2024-06-01 | 2.435 | 0,0100 | 190 |
| 2024-07-01 | 2.378 | 0,0100 | 193 |
| 2024-08-01 | 1.259 | 0,0137 | 106 |
| 2024-09-01 | 1.390 | 0,0137 | 116 |
| 2024-10-01 | 985 | 0,0135 | 89 |
| 2024-11-01 | 1.105 | 0,0139 | 104 |
| 2024-12-01 | 637 | 0,0129 | 59 |
| 2025-01-01 | 1.141 | 0,0137 | 122 |
| 2025-02-01 | 837 | 0,0134 | 82 |
| 2025-03-01 | 438 | 0,0163 | 44 |
| 2025-04-01 | 536 | 0,0135 | 39 |
| 2025-05-01 | 412 | 0,0135 | 34 |
| 2025-06-01 | 339 | 0,0145 | 26 |
| 2025-07-01 | 486 | 0,0137 | 40 |
| 2025-08-01 | 497 | 0,0114 | 40 |
| 2025-09-01 | 564 | 0,0126 | 49 |
| 2025-10-01 | 413 | 0,0139 | 32 |
| 2025-11-01 | 461 | 0,0137 | 35 |
| 2025-12-01 | 508 | 0,0137 | 40 |
| 2026-01-01 | 168 | 0,0138 | 16 |
