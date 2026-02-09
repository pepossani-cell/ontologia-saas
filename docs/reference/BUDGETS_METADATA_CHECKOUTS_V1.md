# BUDGETS_METADATA_CHECKOUTS_V1

Fonte: `CAPIM_DATA.DASH_PRODUCTION.BUDGETS` (campo `metadata:checkouts`)
Query canônica (view DDL): `queries/views/financial_ops/create_view_budgets_metadata_checkouts_v1.sql`

View: `CAPIM_DATA_DEV.POSSANI_SANDBOX.BUDGETS_METADATA_CHECKOUTS_V1`
Definicao: `queries/views/financial_ops/create_view_budgets_metadata_checkouts_v1.sql`

## O que a view representa
Extracao estruturada do array `budgets.metadata.checkouts`. Cada linha representa **um checkout** associado a um budget, identificado por:
- `budget_id`
- `checkout_idx` (indice no array)

Campos principais:
- `checkout_type`: tipo do checkout no metadata
- `total_amount_raw/reais`: valor total do checkout
- `payment_method`: forma de pagamento do checkout
- `financial_operations_quantity`: quantidade de operacoes esperadas
- `base_due_date`: data base de vencimento

## Volume e qualidade
- linhas: **129.534**
- budgets distintos: **111.293**
- `checkout_idx`: **0 → 70**

Nulos (principais):
| column | null_count | null_pct |
|---|---|---|
| total_amount_raw | 3 | 0.00 |
| payment_method | 374 | 0.29 |
| base_due_date | 864 | 0.67 |
| checkout_type | 0 | 0.00 |
| financial_operations_quantity | 179 | 0.14 |

## Dominios
### CHECKOUT_TYPE
| VALUE | CNT |
|---|---|
| remaining_balance | 120.076 |
| down_payment | 9.458 |

### PAYMENT_METHOD
| VALUE | CNT |
|---|---|
| pix | 46.075 |
| credit_card | 31.642 |
| cash | 25.345 |
| debit_card | 10.616 |
| others | 7.315 |
| bank_slip | 6.303 |
| wire_transfer | 1.021 |
| check | 843 |
| <NULL> | 374 |

## Amounts (total_amount_raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| -300.000 | 40.599.999.999.999.994 | 12.813.657.776.371,48 | 30.000,00 | 239.237,09 | 1.077.542,00 | 629 | 28 | 0 |

Observacoes:
- existem **outliers extremos** (provavel ruído no metadata).
- há valores negativos (28) e zeros (629).

## financial_operations_quantity
Distribuicao (top):
- **1**: 107.377
- **2–6**: 14.999 (total)
- **10**: 2.908
- **12**: 1.601
- **24**: 322

## Relacao com FINANCIAL_OPERATIONS (via budget)
Comparacao entre:
- `financial_operations_quantity` (metadata)
- contagem real de `financial_operations` (via `financial_registries` por `budget_id`)

Resumo (geral):
- budgets com fin_ops: **100.906**
- media metadata: **2,17**
- media real: **2,12**
- diffs: p50 **0**, p90 **1**, p99 **4**

Revisao importante por `checkout_type`:
- **remaining_balance**: metadata e real **quase alinham** (diff p50 **0**, p90 **1**).
- **down_payment**: metadata **subestima** operacoes (diff p50 **3**, p90 **10**).

Interpretacao: a leitura “ordem de grandeza” so e valida para `remaining_balance`. Em `down_payment`, a view **nao representa** bem a quantidade real de operacoes.

## Relacao com BUDGET_CHECKOUTS (tabela)
A tabela `budget_checkouts` representa **eventos operacionais** de checkout.  
Ja a view do metadata representa **intencao/estrutura de checkout** registrada no budget.

### Explicacao (negocio e tecnica)
**Negocio**
- **Metadata** = “o que deveria acontecer” no checkout do budget (intencao).
- **Tabela operacional** = “o que aconteceu” na execucao do checkout.

**Tecnico**
- View: `budgets.metadata.checkouts` → chave logica `budget_id + checkout_idx`.
- Tabela: `dash_production.budget_checkouts` → chave propria + FKs (`budget_id`, `financial_registry_id`, `point_of_sale_id`).
- Conexao real: `budget_id`, o que gera **N:N** no join (ambas podem ter N eventos por budget).

### Interpretacao
- Sobreposicao parcial entre view e tabela e **esperada**.
- A view serve para **modelar o planejamento** (metodo, tipo, quantidade esperada de operacoes).
- A tabela serve para **auditar execucao** (POS, registry, brand).

### Cobertura por budget_id
- budgets na view: **111.293**
- budgets na tabela: **145.432**
- budgets em ambos: **100.903**
- cobertura da view na tabela: **90,66%**
- cobertura da tabela na view: **69,38%**

Conclusao: existe **sobreposicao relevante**, mas **nenhuma das fontes cobre 100% da outra**.

### Chaves e granularidade
- **View**: chave logica `budget_id + checkout_idx` (array).
- **Tabela**: chave `id` propria e campos operacionais (`financial_registry_id`, `point_of_sale_id`).
- **Nao existe** uma chave unica compartilhada entre as duas fontes.
- Relacao esperada: **1 budget → N checkouts** em ambas, mas **N:N** ao cruzar apenas por `budget_id`.

### Mapeamento de tipos
- `checkout_type` (view) e `payment_type` (tabela) sao semanticamente equivalentes:
  - `remaining_balance` domina ambas.
  - `down_payment` aparece como minoritario.
- Cross-check por `budget_id` indica que `payment_method` ocorre quase sempre com `payment_type = remaining_balance`.

Distribuicao comparativa (proporcao sobre o total):
- **Metadata**: `down_payment` **7,30%** | `remaining_balance` **92,70%**
- **Tabela**: `down_payment` **1,87%** | `remaining_balance` **87,74%** | `NULL` **10,43%**

Leitura: `down_payment` e **mais frequente no metadata** do que nos eventos operacionais.

### Reconciliacao (valores e quantidade)
Usando `budget_id` + `checkout_type`/`payment_type` e `financial_registry_id`:

**Cobertura por tipo**
- `remaining_balance`: budgets em ambos **100.894** (view: **111.243**, tabela: **129.646**)
- `down_payment`: budgets em ambos **2.783** (view: **9.458**, tabela: **2.800**)
- `payment_type = NULL` aparece **apenas** na tabela (**15.794 budgets**)

**Link com financial_registries**
- `down_payment`: **100%** dos registros operacionais possuem `financial_registry_id`
- `remaining_balance`: **57,74%** possuem `financial_registry_id`
- `payment_type = NULL`: **0%** possuem `financial_registry_id`

**Comparacao de valores (metadata vs registry.amount)**
- `down_payment`: diff p50 = **0**, p90 = **0**, p99 = **0**
- `remaining_balance`: diff p50 = **0**, p90 = **20.000**, p99 = **699.820,71**

Leitura: `down_payment` tem reconciliacao **quase perfeita**; `remaining_balance` tem **desvio alto** em cauda (p99), sugerindo ruído/outliers no metadata ou soma de parcelas.

## Efeito do STATUS do budget
O `status` e o principal fator que explica a conversao de “checkout intencional” (metadata) para registros operacionais.

**Cobertura por status (budget-level)**
- `finished`: **99,93%** com `financial_registries` e `financial_operations`
- `created`: **~4%** com registry/ops
- `pending`: **~9%** com registry/ops
- `draft`: **~11%** com registry/ops

**Leitura operacional**
- A ausencia de registry/ops **nao e atraso**: e majoritariamente budgets ainda **nao finalizados**.
- Quando o budget fecha (`finished`), a criacao de registry/ops ocorre **quase sempre**.

## Reconcilacao temporal (proxies)
Usando `budget.created_at` como proxy de inicio:
- Para budgets que geram registry/ops, o tempo e **muito curto**: p50 **0h**, p90 **1h**.
- O fator decisivo e **status**, nao o tempo.

Usando `base_due_date` do metadata (quando parsavel):
- `first_registry_created_at` ocorre **no mesmo dia** (p50/p90 = **0 dias**), p99 ate **2 dias**.

Conclusao: o fluxo operacional parece “gatilhado” no fechamento do budget, e **nao** por atraso acumulado.

## Drift temporal (status e conversao operacional)
Evolucao dos status em `budgets` (por `created_at`):
- `draft` aparece em **2023-08**, mas **cresce fortemente** a partir de **2024-06/07**.
- `created` aparece em **2023-11**, mas **ganha peso** apenas a partir de **2025-05**.
- `pending` perde participacao a partir de **2024-07**.

Impacto na conversao de non-finished:
- **pre_2024-07**: `created` e `draft` com **0%** de registry/ops; `pending` ~**0,43%**; `analyzing` ~**33,6%**.
- **post_2024-07**: `analyzing` sobe para **100%**; `pending` ~**1,52%**; `created` ~**0,68%**; `draft` ~**0,18%**.

Leitura: houve **mudanca estrutural** em 2024-06/07, com deslocamento de volume para `draft` e queda de `pending`, alem de um novo regime para `analyzing`.
Referencia cruzada: ver tambem `docs/reference/BUDGETS.md` (seção **Drift temporal (STATUS)**).

## Drift do METADATA (chaves principais)
- `procedure_commissions`: sai de ~0% ate 2024-05 e chega a **~100% em 2024-08**.
- `checkouts` e `last_step`: quase ausentes ate 2024-11, sobem em 2025-02 (~45%) e ficam **~100% a partir de 2025-03**.
- `metadata` nulo tem pico pequeno em **2024-12/2025-01** e depois volta a ~0%.

## Pico de `created` (2025-05)
O aumento de `created` em 2025-05 e **concentrado por clinica**, com comportamentos distintos:
- algumas clinicas exibem **alta conversao** para registry/ops (ate ~100%);
- outras clinicas mantem **0%**.

Leitura: o efeito **nao e global**; e consistente com mudanca de fluxo/implantacao em subconjuntos de clinicas.

### Creation_source (pos 2025-05)
- Em 2025-05, `created` tem `creation_source` **100% NULL**.
- Pos 2025-05:
  - `created` + `creation_source = NULL`: **8,45%** com registry/ops.
  - `created` + `creation_source != NULL`: **0,14%** com registry/ops.

Leitura: o comportamento de `created` apos 2025-05 muda **fortemente** conforme `creation_source`, com maior conversao quando o campo esta nulo.

## Timeline (updated_at vs registry finished)
Usando `budget.updated_at` e `financial_registries.finished_at`:
- `finished`: **74,82%** dos budgets possuem registry finished.
- `created`: **0,49%**; `pending`: **0,28%**; `draft`: **0,02%**; `analyzing`: **0%**.
- Quando existe registry finished, a diferenca `finished_at - updated_at` tem p50 **0h** (p90 varia por status, mas sem sinal de atraso sistematico).

Leitura: o problema nao e latencia; e a **baixa proporcao** de budgets non-finished que chegam a registry finished.

## Presenca de checkouts por status (BUDGETS)
- `created`: **100%** com `metadata.checkouts`.
- `draft`: **52,8%**; `pending`: **31,3%**; `finished`: **50%**.
- `analyzing`: **5,88%**.

Leitura: `created` ja nasce com checkout; `analyzing` ocorre antes da etapa de checkout.

## Implicacoes
- Para analise de checkout **previsto** (intencao), use a view de metadata.
- Para rastrear **execucao operacional**, use `budget_checkouts` e `financial_registries`.
- Para reconciliacao completa, e necessario:
  - `budget_id` (chave comum)
  - `payment_method`/`payment_type` como validacao auxiliar
  - `financial_registry_id` quando disponivel

## Visao geral
- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
