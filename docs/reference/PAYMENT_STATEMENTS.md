# PAYMENT_STATEMENTS

Fonte: `capim_data.DASH_PRODUCTION.payment_statements`
Query canônica: `queries/origin/dash_production_payment_statements.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| CLINIC_ID | NUMBER | YES | 2 |
| BUDGET_ID | NUMBER | YES | 3 |
| FINANCIAL_OPERATION_ID | NUMBER | YES | 4 |
| AMOUNT | NUMBER | YES | 5 |
| PAYMENT_DATE | TIMESTAMP_NTZ | YES | 6 |
| PAYMENT_METHOD | TEXT | YES | 7 |
| CARD_BRAND | TEXT | YES | 8 |
| NUMBER | NUMBER | YES | 9 |
| PROCEDURE_ID | NUMBER | YES | 10 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 11 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 12 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 13 |
| FEE_AMOUNT | NUMBER | YES | 14 |
| COMMISSION_AMOUNT | NUMBER | YES | 15 |

## Visao geral
- linhas: **829.148** (ids distintos = **829.148**)
- janela `created_at`: **2024-10-07** → **2026-01-15**
- janela `updated_at`: **2024-10-07** → **2026-01-15**
- `payment_date` tem valores fora do esperado: **0202-06-18** (min) e **8202-10-15** (max)
 - **Uso contábil**: `payment_date` é o melhor proxy de **fluxo de caixa** (alta cobertura; ~99,7% preenchido).

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)

## Semantica (negocio ↔ tecnico)
- **Grao**: 1 linha por evento de pagamento/baixa de uma `FINANCIAL_OPERATION` (pode haver mais de um por operacao, ex.: parcelas).
- **Ligacao principal**: `financial_operation_id` e **obrigatorio**, e e a chave tecnica mais confiavel.
- **Vinculo com procedimentos**: `procedure_id` pode existir, mas nao e universal (76% nulos).
- **Uso contábil**: `payment_date` e o timestamp mais confiavel para fluxo de caixa.

## Relacao com PROCEDURE_CHECKOUTS (cobertura)
Em checkouts de procedimento:
- checkouts totais: **238.575**
- com `FINANCIAL_OPERATIONS`: **217.001** (91,0%)
- com `PAYMENT_STATEMENTS` via `financial_operation_id`: **169.423** (71,0%)
- com `PAYMENT_STATEMENTS` via `procedure_id`: **186.585** (78,2%)

Observacao: a ligacao por `financial_operation_id` e **mais confiavel** do que por `procedure_id`.

Distribuicao temporal do caso `procedure_id` com `PAYMENT_STATEMENTS` **sem** `FINANCIAL_OPERATION`:
- 2024-10 a 2025-01: **alta incidencia** (66–84% em 2024-10..12; 58% em 2025-01).
- 2025-02 a 2025-12: **0%**.
- 2026-01: **0,04%** (7 casos).

## Latencia `created_at` → `payment_date`
Com filtro de datas plausiveis (2015–2030):
- P50 = **0 dias**, P90 = **0 dias**, P99 = **32,47 dias**
- min = **-3.789 dias**, max = **1.096 dias**

Observacao: existem outliers antigos/invalidos em `payment_date` (anos 0202/8202), que distorcem o max/min; por isso o filtro.

## Fees e POS (sinalizacao)
- `fee_amount` aparece em **7,62%** dos `PAYMENT_STATEMENTS` (64.537 / 846.513).
- Em checkouts com POS+brand, quando `fee_amount` existe e `number` esta preenchido, o fee **bate** com `CARD_BRAND_FEES.per_installment`:
  - match com tabela de fees: **99,99%** (17.220/17.221)
  - erro relativo |fee_amount − fee_esperado| / amount: **P50 = 0,0086%**, **P90 = 2,89%**

Conclusao: o fee parece **materializado em PAYMENT_STATEMENTS** (quando existe), enquanto `FINANCIAL_* .fee` segue pouco preenchido.

Padrao de preenchimento:
- quando `card_brand` existe, `fee_amount` esta **100%** preenchido;
- sem `card_brand`, `fee_amount` aparece em **3,69%**.
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0.00 |
| clinic_id | 0 | 0.00 |
| budget_id | 635.875 | 76.69 |
| financial_operation_id | 0 | 0.00 |
| amount | 0 | 0.00 |
| payment_date | 2.482 | 0.30 |
| payment_method | 1.880 | 0.23 |
| card_brand | 795.115 | 95.90 |
| number | 5.795 | 0.70 |
| procedure_id | 632.447 | 76.28 |
| created_at | 0 | 0.00 |
| updated_at | 0 | 0.00 |
| discarded_at | 822.371 | 99.18 |
| fee_amount | 765.602 | 92.34 |
| commission_amount | 784.942 | 94.67 |

## Dominios (TEXT)

### PAYMENT_METHOD
| VALUE | CNT |
|---|---|
| pix | 263.315 |
| credit_card | 179.391 |
| cash | 131.908 |
| others | 108.549 |
| bank_slip | 60.566 |
| debit_card | 59.428 |
| wire_transfer | 18.684 |
| check | 4.054 |
| point_of_sale | 1.373 |
| <NULL> | 1.880 |

### CARD_BRAND
| VALUE | CNT |
|---|---|
| <NULL> | 795.115 |
| MASTERCARD | 12.426 |
| VISA_CREDITO | 7.547 |
| MAESTRO | 3.475 |
| VISA_ELECTRON | 3.107 |
| mastercard | 3.024 |
| visa | 2.007 |
| ELO_DEBITO | 997 |
| ELO | 918 |
| elo | 370 |
| AMEX | 113 |
| HIPER | 23 |
| amex | 21 |
| HIPERCARD | 3 |
| BANRISUL | 1 |
| CABAL | 1 |

Observacao: `card_brand` tem baixa cobertura e variacoes de grafia/capitalizacao.

## Amounts
### AMOUNT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| -625.500 | 1.345.200.000 | 55.739,00 | 18.000,00 | 110.043,54 | 540.820,62 | 957 | 230 | 0 |

### FEE_AMOUNT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| 0 | 482.020 | 2.859,69 | 593,31 | 5.730,20 | 41.433,24 | 1.031 | 0 | 0 |

### COMMISSION_AMOUNT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| 0 | 200.000.000 | 14.025,14 | 0,00 | 9.005,84 | 67.837,68 | 29.051 | 0 | 0 |

Observacoes:
- **100% inteiros** (0 fracionarios) → forte indicio de valores em centavos.
- `amount` possui negativos e zeros (baixa incidencia).

## Drift temporal (todos os meses)
| MONTH | CNT | AMOUNT_P50 | AMOUNT_P90 | AMOUNT_P99 |
|---|---|---|---|---|
| 2024-10-01 | 18.261 | 20.000,00 | 180.000,00 | 749.246,08 |
| 2024-11-01 | 20.939 | 19.000,00 | 172.551,99 | 718.917,45 |
| 2024-12-01 | 33.443 | 18.000,00 | 125.906,88 | 627.391,56 |
| 2025-01-01 | 42.481 | 18.000,00 | 120.409,09 | 600.321,13 |
| 2025-02-01 | 45.718 | 18.000,00 | 123.230,88 | 601.388,12 |
| 2025-03-01 | 46.931 | 18.000,00 | 109.279,68 | 560.525,77 |
| 2025-04-01 | 48.988 | 18.000,00 | 110.586,54 | 553.301,41 |
| 2025-05-01 | 53.702 | 18.000,00 | 114.330,79 | 546.528,98 |
| 2025-06-01 | 51.872 | 18.000,00 | 108.196,18 | 536.530,23 |
| 2025-07-01 | 64.030 | 18.000,00 | 109.838,00 | 500.186,82 |
| 2025-08-01 | 65.194 | 18.000,00 | 100.000,00 | 501.019,51 |
| 2025-09-01 | 71.326 | 18.000,00 | 100.000,00 | 500.000,00 |
| 2025-10-01 | 78.454 | 18.146,03 | 101.998,52 | 500.000,00 |
| 2025-11-01 | 74.532 | 18.000,00 | 107.085,85 | 500.000,00 |
| 2025-12-01 | 76.872 | 18.397,29 | 100.000,00 | 491.827,50 |
| 2026-01-01 | 36.405 | 16.764,70 | 98.695,28 | 426.052,10 |
