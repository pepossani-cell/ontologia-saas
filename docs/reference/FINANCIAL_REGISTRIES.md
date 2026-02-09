# FINANCIAL_REGISTRIES

Fonte: `capim_data.DASH_PRODUCTION.financial_registries`
Query canônica: `queries/origin/dash_production_financial_registries.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| DENTIST_ID | NUMBER | YES | 2 |
| RECURRING_EVENT_ID | NUMBER | YES | 3 |
| BUDGET_ID | NUMBER | YES | 4 |
| CLINIC_ID | NUMBER | YES | 5 |
| COMPETENCY_DATE | DATE | YES | 7 |
| STATUS | TEXT | YES | 8 |
| DESCRIPTION | TEXT | YES | 9 |
| CATEGORY | TEXT | YES | 10 |
| KIND | TEXT | YES | 11 |
| SOURCE | TEXT | YES | 12 |
| FINANCIAL_OPERATIONS_COUNT | NUMBER | YES | 13 |
| FINISHED_AT | TIMESTAMP_NTZ | YES | 14 |
| CANCELED_AT | TIMESTAMP_NTZ | YES | 15 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 16 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 17 |
| NEW_BANK_SLIP_ID | NUMBER | YES | 18 |
| PAYMENT_MEAN_ID | NUMBER | YES | 23 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 24 |
| AMOUNT | NUMBER | YES | 25 |
| INTEGER_AMOUNT | NUMBER | YES | 26 |
| REGISTRY_TYPE | TEXT | YES | 27 |
| DEPRECATED_AMOUNT | NUMBER | YES | 28 |
| REMOTE_TRANSACTION_ID | NUMBER | YES | 29 |
| PROCEDURE_ID | NUMBER | YES | 30 |
| PAYMENT_STATEMENT_ID | NUMBER | YES | 31 |
| USER_ID | NUMBER | YES | 32 |
| INSTALLMENTS_NUMBER | NUMBER | YES | 33 |
| OUTSTANDING_BALANCE | NUMBER | YES | 34 |
| FEE | NUMBER | YES | 35 |

## Perfil por coluna
Observacao: stats completos para todo o periodo historico.
| column_name | data_type | null_count | null_pct | approx_distinct | min_value | max_value | avg_value | cnt_negative | cnt_true | cnt_false |
|---|---|---|---|---|---|---|---|---|---|---|
| ID | NUMBER | 0.0 | 0.0 | 5945626.0 | 1.0 | 6307970.0 | 3155310.224322 | 0.0 | None | None |
| DENTIST_ID | NUMBER | 5147957.0 | 86.58 | 11527.0 | 2.0 | 74337.0 | 34551.457947 | 0.0 | None | None |
| RECURRING_EVENT_ID | NUMBER | 5811593.0 | 97.75 | 9048.0 | 1.0 | 15977.0 | 4965.225378 | 0.0 | None | None |
| BUDGET_ID | NUMBER | 5649576.0 | 95.02 | 250751.0 | 97.0 | 452497.0 | 225259.493912 | 0.0 | None | None |
| CLINIC_ID | NUMBER | 0.0 | 0.0 | 10549.0 | 62.0 | 47277.0 | 26104.425352 | 0.0 | None | None |
| COMPETENCY_DATE | DATE | 5902898.0 | 99.28 | 817.0 | 2022-09-02 | 2027-09-16 | None | nan | None | None |
| STATUS | TEXT | 0.0 | 0.0 | 3.0 | None | None | None | nan | None | None |
| DESCRIPTION | TEXT | 120160.0 | 2.02 | 1290073.0 | None | None | None | nan | None | None |
| CATEGORY | TEXT | 16308.0 | 0.27 | 242.0 | None | None | None | nan | None | None |
| KIND | TEXT | 8861.0 | 0.15 | 2.0 | None | None | None | nan | None | None |
| SOURCE | TEXT | 0.0 | 0.0 | 9.0 | None | None | None | nan | None | None |
| FINANCIAL_OPERATIONS_COUNT | NUMBER | 13688.0 | 0.23 | 41.0 | 1.0 | 56.0 | 1.074326 | 0.0 | None | None |
| FINISHED_AT | TIMESTAMP_NTZ | 2423497.0 | 40.76 | 1238436.0 | 0001-02-25 03:06:28 | 4052-01-25 03:00:00 | None | nan | None | None |
| CANCELED_AT | TIMESTAMP_NTZ | 5927598.0 | 99.7 | 17637.0 | 2023-07-10 22:44:49.752000 | 2026-01-14 21:17:21.670000 | None | nan | None | None |
| CREATED_AT | TIMESTAMP_NTZ | 0.0 | 0.0 | 5937032.0 | 2022-11-11 16:39:15.275000 | 2026-01-14 22:49:17.090000 | None | nan | None | None |
| UPDATED_AT | TIMESTAMP_NTZ | 0.0 | 0.0 | 2584091.0 | 2023-02-22 16:19:51.114000 | 2026-01-14 22:49:17.090000 | None | nan | None | None |
| NEW_BANK_SLIP_ID | NUMBER | 5945661.0 | 100.0 | 0.0 | nan | nan | nan | 0.0 | None | None |
| PAYMENT_MEAN_ID | NUMBER | 5881747.0 | 98.93 | 48421.0 | 12708.0 | 276342.0 | 131533.097913 | 0.0 | None | None |
| DISCARDED_AT | TIMESTAMP_NTZ | 5508052.0 | 92.64 | 444368.0 | 2023-10-04 16:33:24.270000 | 2026-01-14 22:13:23.261000 | None | nan | None | None |
| AMOUNT | NUMBER | 0.0 | 0.0 | 121051.0 | -2745000.0 | 1453300000.0 | 52916.63790048 | 7799.0 | None | None |
| INTEGER_AMOUNT | NUMBER | 5945661.0 | 100.0 | 0.0 | nan | nan | nan | 0.0 | None | None |
| REGISTRY_TYPE | TEXT | 0.0 | 0.0 | 7.0 | None | None | None | nan | None | None |
| DEPRECATED_AMOUNT | NUMBER | 5945661.0 | 100.0 | 0.0 | nan | nan | nan | 0.0 | None | None |
| REMOTE_TRANSACTION_ID | NUMBER | 5871074.0 | 98.75 | 36482.0 | 1.0 | 100912.0 | 26074.302988 | 0.0 | None | None |
| PROCEDURE_ID | NUMBER | 5683346.0 | 95.59 | 236387.0 | 21248 | 8677399 | 5528353.737346 | 0.0 | None | None |
| PAYMENT_STATEMENT_ID | NUMBER | 5945124.0 | 99.99 | 498.0 | 6604 | 13310 | 10379.445065 | 0.0 | None | None |
| USER_ID | NUMBER | 5223217.0 | 87.85 | 7837.0 | 1.0 | 74338.0 | 39463.505029 | 0.0 | None | None |
| INSTALLMENTS_NUMBER | NUMBER | 3401015.0 | 57.2 | 34.0 | 0.0 | 36.0 | 0.238551 | 0.0 | None | None |
| OUTSTANDING_BALANCE | NUMBER | 828169.0 | 13.93 | 47299.0 | -3960000 | 1451846700 | 16261.358139 | 8562.0 | None | None |
| FEE | NUMBER | 5943710.0 | 99.97 | 926.0 | 0 | 183985 | 4216.891850 | 0.0 | None | None |

## Valores mais frequentes (TEXT)

### STATUS
| VALUE | CNT |
|---|---|
| finished | 4432488 |
| pending | 1495144 |
| canceled | 18029 |

### DESCRIPTION
| VALUE | CNT |
|---|---|
| Pagamento de Tratamento | 350308 |
| Manutenção de Aparelho Ortodôntico Fixo | 144230 |
| <NULL> | 120160 |
| Lançamento de Tratamento | 110797 |
| Previsão de Comissão | 81066 |
| Pagamento De Tratamento | 80975 |
| Reconciliação de Pagamento com Cartão de Crédito | 72614 |
| Lançamento De Tratamento | 69667 |
| Comissão por Recebimento | 68075 |
| Taxas de cartão | 56032 |
| Confirmação Transferência | 56018 |
| Cobrança automática de tarifa de pagamento de boleto | 48845 |
| Manutenção de Aparelho Metálico | 46561 |
| Tratamento Odontológico | 43437 |
| Reconciliação De Pagamento Com Cartão De Crédito | 37498 |

### CATEGORY
| VALUE | CNT |
|---|---|
| service_revenue | 4270871 |
| others | 972988 |
| wages | 168346 |
| dental_material | 91867 |
| bank_fees | 64544 |
| card_fees | 59435 |
| commission | 55006 |
| rent | 29132 |
| tax | 21849 |
| internet_bill | 19026 |
| product_sales | 17238 |
| <NULL> | 16308 |
| energy_bill | 14038 |
| accounting | 13984 |
| collection | 13784 |

### KIND
| VALUE | CNT |
|---|---|
| revenue | 4370210 |
| expense | 1566590 |
| <NULL> | 8861 |

### SOURCE
| VALUE | CNT |
|---|---|
| financial_control | 5193223 |
| budget | 294972 |
| procedure | 261940 |
| bnpl | 71115 |
| bank_slip_payment | 64439 |
| remote_transaction | 37119 |
| payment_book | 22269 |
| order | 502 |
| commission | 82 |

### REGISTRY_TYPE
| VALUE | CNT |
|---|---|
| manual | 5648591 |
| fee | 121138 |
| credit | 72155 |
| point_of_sale | 40343 |
| commission | 37645 |
| payment_book | 25287 |
| credit_check | 502 |

## Escala dos amounts (possivel divisao por 100)
Abaixo, stats no valor bruto e dividido por 100, para avaliar escala em reais.

### AMOUNT
| ROW_COUNT | NULL_COUNT | MIN_VALUE | MAX_VALUE | AVG_VALUE | MIN_VALUE_DIV_100 | MAX_VALUE_DIV_100 | AVG_VALUE_DIV_100 | CNT_DIVISIBLE_100 |
|---|---|---|---|---|---|---|---|---|
| 5945661 | 0 | -2745000.0 | 1453300000.0 | 52916.63790048 | -27450.0 | 14533000.0 | 529.166379004790 | 4364276 |

### OUTSTANDING_BALANCE
| ROW_COUNT | NULL_COUNT | MIN_VALUE | MAX_VALUE | AVG_VALUE | MIN_VALUE_DIV_100 | MAX_VALUE_DIV_100 | AVG_VALUE_DIV_100 | CNT_DIVISIBLE_100 |
|---|---|---|---|---|---|---|---|---|
| 5945661 | 828169 | -3960000 | 1451846700 | 16261.358139 | -39600.0 | 14518467.0 | 162.613581387133 | 4700945 |

### INTEGER_AMOUNT
| ROW_COUNT | NULL_COUNT | MIN_VALUE | MAX_VALUE | AVG_VALUE | MIN_VALUE_DIV_100 | MAX_VALUE_DIV_100 | AVG_VALUE_DIV_100 | CNT_DIVISIBLE_100 |
|---|---|---|---|---|---|---|---|---|
| 5945661 | 5945661 | nan | nan | nan | nan | nan | nan | 0 |

### DEPRECATED_AMOUNT
| ROW_COUNT | NULL_COUNT | MIN_VALUE | MAX_VALUE | AVG_VALUE | MIN_VALUE_DIV_100 | MAX_VALUE_DIV_100 | AVG_VALUE_DIV_100 | CNT_DIVISIBLE_100 |
|---|---|---|---|---|---|---|---|---|
| 5945661 | 5945661 | nan | nan | nan | nan | nan | nan | 0 |

### FEE
| ROW_COUNT | NULL_COUNT | MIN_VALUE | MAX_VALUE | AVG_VALUE | MIN_VALUE_DIV_100 | MAX_VALUE_DIV_100 | AVG_VALUE_DIV_100 | CNT_DIVISIBLE_100 |
|---|---|---|---|---|---|---|---|---|
| 5945661 | 5943710 | 0 | 183985 | 4216.891850 | 0.0 | 1839.85 | 42.168918503332 | 151 |

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2022-11-01 | 29 |
| 2022-12-01 | 292 |
| 2023-01-01 | 288 |
| 2023-02-01 | 591 |
| 2023-03-01 | 900 |
| 2023-04-01 | 797 |
| 2023-05-01 | 1710 |
| 2023-06-01 | 2146 |
| 2023-07-01 | 4288 |
| 2023-08-01 | 5584 |
| 2023-09-01 | 6661 |
| 2023-10-01 | 46043 |
| 2023-11-01 | 65405 |
| 2023-12-01 | 134266 |
| 2024-01-01 | 109442 |
| 2024-02-01 | 189265 |
| 2024-03-01 | 193503 |
| 2024-04-01 | 159790 |
| 2024-05-01 | 111936 |
| 2024-06-01 | 170437 |
| 2024-07-01 | 203159 |
| 2024-08-01 | 119848 |
| 2024-09-01 | 111916 |
| 2024-10-01 | 257565 |
| 2024-11-01 | 353369 |
| 2024-12-01 | 112863 |
| 2025-01-01 | 226848 |
| 2025-02-01 | 436004 |
| 2025-03-01 | 173843 |
| 2025-04-01 | 275999 |
| 2025-05-01 | 183561 |
| 2025-06-01 | 200749 |
| 2025-07-01 | 193576 |
| 2025-08-01 | 259002 |
| 2025-09-01 | 290903 |
| 2025-10-01 | 347660 |
| 2025-11-01 | 404878 |
| 2025-12-01 | 445885 |
| 2026-01-01 | 144660 |

---

## OUTSTANDING_BALANCE (saldo em aberto)
Definicao operacional (inferida):
- **Saldo remanescente** associado ao registro financeiro (valor ainda em aberto).
- **> 0** indica saldo pendente; **= 0** indica quitado; **< 0** sugere ajuste/estorno.

Comportamento temporal:
- **Alta nulidade** ate 2025-09; a partir de 2025-10 o `NULL_CNT` vai a **zero** (provavel backfill/mudanca de preenchimento).
- **Positivos** dominam; **negativos** existem, mas sao raros.
- **Rangos** observados: min **-3.960.000**, max **1.451.846.700** (valores em centavos, conforme regra canonica de amounts).

Por status:
- `pending` tem maior media (~60k) vs `finished` (~1,3k), coerente com saldo em aberto.

---

## Relacionamento com FINANCIAL_OPERATIONS (grão, cardinalidade, satélites e drift)

### Observado (dados) — papel ontológico
- `FINANCIAL_REGISTRIES` se comporta como **evento canônico** (um “fato” financeiro/operacional), ao qual se associam **uma ou mais** `FINANCIAL_OPERATIONS` (itens/parcelas).
- Evidência: `FINANCIAL_OPERATIONS` referencia `FINANCIAL_REGISTRIES` via `financial_registry_id` (FK “de fato”, embora existam órfãos).
  - Órfãos observados (2026-01-22): **39.517** operações (39.269 `financial_registry_id` distintos), com forte concentração em **2024-01/2024-02** (~94% dos casos).

### Observado (dados) — cobertura e cardinalidade (registry → operations)
Rodada EDA (2026-01-22):
- Base `FINANCIAL_REGISTRIES`: **6.025.495** linhas.
- `ops por registry`:
  - média: **1,0697**
  - p50: **1**, p90: **1**, p99: **3**, max: **56**
  - `0 ops`: **26.700** (**0,44%**)
  - `>1 op`: **92.957** (**1,54%**)

### Observado (dados) — consistência do campo FINANCIAL_OPERATIONS_COUNT
Comparando `FINANCIAL_REGISTRIES.financial_operations_count` vs contagem real de `FINANCIAL_OPERATIONS` por `financial_registry_id`:
- `financial_operations_count` nulo: **13.686** (0,23%).
- mismatch (campo vs contagem real): **27.722** (**0,4601%**).

### Observado (dados) — drift temporal (multiplicidade e consistência)
Por mês de `FINANCIAL_REGISTRIES.created_at`:
- Há um regime inicial (2022-11 a 2023-06) com **alta multiplicidade**.
- A partir de 2023-10, o padrão dominante é 1:1 com cauda pequena (`>1 op` ~1–3%).
- Há meses com picos de `pct_zero_ops` e `pct_mismatch_ops_count` (ex.: 2024-07 ~2,88%), sugerindo drift de relacionamento (pipeline/consistência).

### Observado (dados) — onde a multiplicidade se concentra (satélites)
A multiplicidade não é homogênea; concentra-se em alguns `SOURCE`/`REGISTRY_TYPE`:
- `payment_book` + `payment_book`: **80,74%** com `>1 op` (p90=15; max=46).
- `budget` + `manual`: **16,32%** com `>1 op` (p90≈2,22; max=44).
- `procedure` + `point_of_sale`: **37,33%** com `>1 op` (p90=2; max=24).
- `financial_control` + `manual` (maior volume): **0,20%** com `>1 op`.

### Observado (docs correlatas) — o que cria / o que é criado
- `PROCEDURE_CHECKOUTS.financial_registry_id` liga checkout → registry; e (via registry) chega em `FINANCIAL_OPERATIONS`.
  - Ver: `docs/reference/PROCEDURE_CHECKOUTS.md` (seção “Output do checkout” + drift 2024-09..2025-02).
- `PAYMENT_STATEMENTS` se liga canonicamente a `FINANCIAL_OPERATIONS` via `financial_operation_id` (e não via `FINANCIAL_* .payment_statement_id`).
  - Ver: `docs/reference/PAYMENT_STATEMENTS.md` (grao e ligação principal).

### Hipóteses (a confirmar com dono de domínio)
- A alta multiplicidade no início do histórico (2022-11..2023-06) pode ser fluxo legado/migração/parcelamento antigo; precisa de confirmação de negócio.
- Os meses com aumento de `zero ops`/mismatch podem indicar inconsistência de pipeline, ou efeito de `discarded_at`/atualizações tardias.
- O “buraco” de registries que gera órfãos em `FINANCIAL_OPERATIONS` (especialmente 2024-01/02) pode ser drift de ingestão ou retenção de dados na tabela `FINANCIAL_REGISTRIES`.

## Observacoes — budgets finished sem financial_registries (source='budget', kind='revenue')

### Achado (2026-01-22): Budgets finished sem finregs de receita

Investigacao EDA identificou **7.850 budgets finished** (periodo desde primeiro mes com dados de procedures) que nao possuem `FINANCIAL_REGISTRIES` com `source='budget'` e `kind='revenue'`.

**Caracteristicas dos budgets sem finreg:**
- **Valores maiores**: p50 de R$ 1.099 vs R$ 296 (budgets com finreg)
- **Mais procedures**: p50 de 2 procedures vs 1 (budgets com finreg)
- **Concentracao temporal**: problema se intensifica a partir de **set/2025**, com pico em **2025-09-07** (51,61% dos budgets finished sem finreg)
- **Payment type**: **99,48%** sao `remaining_balance` (vs 88,36% nos budgets com finreg)
- **Checkouts**: 99,48% possuem checkout (vs 91,61% nos budgets com finreg), mas **nenhum** tem `financial_registry_id` preenchido

**Relacao com payment_type:**
- Budgets com `payment_type = 'down_payment'` **sempre geram finregs** (0% de ausencia)
- Budgets com `payment_type = 'remaining_balance'` apresentam **taxa significativamente maior de ausencia de finregs**
- Ver detalhes em `docs/reference/BUDGET_CHECKOUTS.md` (secao "Observacoes — payment_type e geracao de financial_registries")

**Finops associados:**
- Budgets sem finreg (source='budget', kind='revenue') **nao possuem finops** (esperado, pois finops sao criados a partir de finregs)
- **519 budgets** possuem finregs com `source='budget'` e `kind='expense'` (528 finregs totais), que por sua vez geram 528 finops
- Isso confirma que o problema e especifico a ausencia de finregs de **revenue**, nao uma ausencia geral de registros financeiros

**Fonte da investigacao:**
- EDA: `eda/budget_procedure_approvals/scripts/deep_dive_budgets_without_finreg.py`
- Periodo analisado: desde o primeiro mes com dados de procedures (dinamico via `PROCEDURE_CHECKOUTS`)

## Visao geral
- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
