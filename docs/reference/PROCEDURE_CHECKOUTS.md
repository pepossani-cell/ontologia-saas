# PROCEDURE_CHECKOUTS

Fonte: `capim_data.DASH_PRODUCTION.procedure_checkouts`
Query canônica: `queries/origin/dash_production_procedure_checkouts.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| PROCEDURE_ID | NUMBER | YES | 2 |
| POINT_OF_SALE_ID | NUMBER | YES | 3 |
| CLINIC_ID | NUMBER | YES | 4 |
| CARD_BRAND | TEXT | YES | 5 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 6 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 7 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 8 |
| FINANCIAL_REGISTRY_ID | NUMBER | YES | 13 |

## Visao geral
- linhas: **238.430** (ids distintos = **238.430**)
- janela `created_at`: **2024-09-30** → **2026-01-22**
- janela `updated_at`: **2024-09-30** → **2026-01-22**
- linhas com `discarded_at`: **10.699**
- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-22)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0.00 |
| procedure_id | 0 | 0.00 |
| point_of_sale_id | 215.873 | 90.54 |
| clinic_id | 0 | 0.00 |
| card_brand | 219.590 | 92.10 |
| created_at | 0 | 0.00 |
| updated_at | 0 | 0.00 |
| discarded_at | 227.731 | 95.51 |
| financial_registry_id | 21.574 | 9.05 |

## Dominios (TEXT)

### CARD_BRAND
| VALUE | CNT |
|---|---|
| <NULL> | 214.472 |
| mastercard | 11.435 |
| visa | 5.832 |
| elo | 1.099 |
| hiper | 151 |
| hipercard | 135 |
| amex | 110 |
| diners | 19 |
| banrisul | 16 |
| credz | 12 |
| agiplan | 12 |
| banescard | 9 |
| mais | 5 |
| cabal | 3 |
| aura | 1 |
| jcb | 1 |

Observacao: `card_brand` tem baixa cobertura (92% nulos) e grafias inconsistentes.

## Semantica (negocio ↔ tecnico)
- **Grao**: 1 linha por checkout de procedimento (`id`).
- **Regra de negocio**: fluxo para informar se um procedimento avulso foi cobrado, via qual meio de pagamento e POS; serve de input para gerar recebiveis/despesas automaticamente.
- **Ligacao principal**: `procedure_id` aponta para `PROCEDURES.id` (match **~100%** e `clinic_id` consistente).
- **Multiplicidade**: a regra dominante e **1 checkout por procedure** (p50/p90 = **1**), mas ha **casos com ate 4** checkouts por procedimento (investigar se e retry/ajuste).
- **Checkout financeiro**: `financial_registry_id` aparece em **90,96%** dos casos; quando presente, o match com `FINANCIAL_REGISTRIES` e **100%**.
- **POS**: `point_of_sale_id` liga a `POINTS_OF_SALE` (match **99,99%** nos nao nulos).
- **`card_brand`**: quase sempre vem com POS, mas ha **62** casos de `card_brand` sem POS (0,03%) e **3.785** casos de POS sem `card_brand` (1,59%).
- **Nao POS**: quando `point_of_sale_id` e NULL, **91,08%** ainda tem `financial_registry_id` (indicando checkout sem POS, mas com lancamento financeiro).
- **`discarded_at`**: soft delete administrativo; nao implica reversao financeira.

## Relacionamentos (qualidade)
- `procedure_id` → `PROCEDURES.id`: **238.575 / 238.575** (match **100%**).
- `financial_registry_id` → `FINANCIAL_REGISTRIES.id`: **217.001 / 217.001** (match **100%**).
- `point_of_sale_id` → `POINTS_OF_SALE.id`: **22.554 / 22.557** (match **99,99%**).

## Observacoes — procedimentos com multiplos checkouts
Casos sao **raros** (85 procedimentos):
- distribuicao: **74** com 2 checkouts, **9** com 3, **2** com 4.
- gaps entre checkouts: **95** eventos em 0–5 min; poucos casos acima de 1h (provavel retry/ajuste imediato).
- **POS**: nenhum caso com multiplas POS; quando ha POS, e sempre a mesma.
- **financial_registry_id**:
  - **54** procedimentos com todos os `financial_registry_id` nulos (provavel reprocessamento sem lancamento).
  - **31** procedimentos com **multiplos** `financial_registry_id` (split/ajuste financeiro).
- **discarded_at**: 12,94% dos procedimentos com multiplos checkouts tem algum checkout descartado.

## Drift temporal (volume mensal)
Tendencia de crescimento desde 2024-10, com pico em 2025-10:
- 2024-10: **3.579**
- 2025-07: **19.716**
- 2025-10: **24.224**
- 2026-01: **16.695** (mes parcial)

## POS → taxas/parcelamento (investigacao)
Objetivo: verificar se regras de POS (taxas/parcelamento) condicionam `financial_registries`/`financial_operations`.

Achados:
- **Match POS+brand → CARD_BRAND_FEES**: **99,97%** (quando `point_of_sale_id` e `card_brand` existem).
- **installments_number** em `FINANCIAL_REGISTRIES` e majoritariamente **0/NULL**:
  - com POS: 6.623 nulos; 15.582 zeros; apenas 369 > 0.
  - sem POS: 60.582 nulos; 155.316 zeros; apenas 103 > 0.
- **fees** pouco preenchidas:
  - `FINANCIAL_REGISTRIES.fee` nao nulo: **944** (em 32.028 checkouts com POS).
  - `FINANCIAL_OPERATIONS.fee` nao nulo: **416**.
- `PAYMENT_STATEMENTS` ligado a `procedure_id` existe em **201.584** linhas, mas `card_brand` aparece em **445** e `fee_amount` em **17.883**.

Conclusao:
- Ha **catalogo de taxas** por POS/brand (`CARD_BRAND_FEES`) e alto match, mas **nao ha evidência** clara de aplicacao sistematica nas tabelas financeiras (parcelamento/fees pouco preenchidos).
- Precisamos investigar **como/onde** as taxas sao efetivamente aplicadas (possivel fora de `FINANCIAL_*`).

## Output do checkout (entidades criadas) + drift
Cobertura geral (266.078 checkouts):
- `FINANCIAL_REGISTRIES`: **244.504** (91,9%)
- `FINANCIAL_OPERATIONS`: **244.504** (91,9%)
- `PAYMENT_STATEMENTS`: **182.433** (68,6%)
- `PAYMENT_MEANS`: **1** (0,0%)
- `TRANSACTIONS` / `REGISTRIES`: **0** (0,0%)

Drift mensal:
- 2024-09 a 2024-12: **0%** com `FINANCIAL_*` (provavel pipeline incompleto/legado).
- 2025-01: **29,18%** com `FINANCIAL_*`.
- 2025-02 em diante: **100%** com `FINANCIAL_*`.
- `PAYMENT_STATEMENTS`: estabiliza em ~**73–79%** desde 2025-02, com queda em 2026-01 (**67,32%**, mes parcial).
