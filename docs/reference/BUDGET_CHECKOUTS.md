# BUDGET_CHECKOUTS

Fonte: `capim_data.DASH_PRODUCTION.budget_checkouts`
Query canônica: `queries/origin/dash_production_budget_checkouts.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| BUDGET_ID | NUMBER | YES | 2 |
| POINT_OF_SALE_ID | NUMBER | YES | 3 |
| CARD_BRAND | TEXT | YES | 4 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 5 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 6 |
| CLINIC_ID | NUMBER | YES | 7 |
| AUTOMATIC_SPLIT | BOOLEAN | YES | 12 |
| FINANCIAL_REGISTRY_ID | NUMBER | YES | 13 |
| PAYMENT_TYPE | TEXT | YES | 14 |

## Visao geral
- linhas: **151.788** (ids distintos = **151.788**)
- janela `created_at`: **2024-02-22** → **2026-01-16**
- janela `updated_at`: **2024-02-22** → **2026-01-16**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0.00 |
| budget_id | 0 | 0.00 |
| point_of_sale_id | 131.211 | 86.44 |
| card_brand | 131.212 | 86.44 |
| created_at | 0 | 0.00 |
| updated_at | 0 | 0.00 |
| clinic_id | 0 | 0.00 |
| automatic_split | 290 | 0.19 |
| financial_registry_id | 72.040 | 47.46 |
| payment_type | 15.825 | 10.43 |

## Dominios (TEXT)

### CARD_BRAND
| VALUE | CNT |
|---|---|
| <NULL> | 131.212 |
| mastercard | 12.740 |
| visa | 6.424 |
| elo | 1.089 |
| hipercard | 189 |
| amex | 71 |
| banrisul | 28 |
| hiper | 16 |
| credz | 9 |
| banescard | 5 |
| diners | 2 |
| mais | 2 |
| agiplan | 1 |

### PAYMENT_TYPE
| VALUE | CNT |
|---|---|
| remaining_balance | 133.118 |
| <NULL> | 15.825 |
| down_payment | 2.845 |

### AUTOMATIC_SPLIT
| VALUE | CNT |
|---|---|
| false | 151.498 |
| <NULL> | 290 |

Observacoes:
- `automatic_split` quase sempre **false**.
- `payment_type` concentra em **remaining_balance**.

## Relacoes diretas
Resumo das chaves e cobertura (detalhes em `RELATIONSHIPS_MAP.md`):

### Budget Checkouts ↔ Budgets
- `budget_checkouts.budget_id` → `budgets.id`
- Relacao **1:N** (um budget pode ter varios checkouts operacionais).

### Budget Checkouts ↔ Financial Registries
- `budget_checkouts.financial_registry_id` → `financial_registries.id`
- Relacao **N:1** (cada checkout aponta para um registry, quando presente).

### Budget Checkouts ↔ Points of Sale
- `budget_checkouts.point_of_sale_id` → `points_of_sale.id`
- Relacao **N:1** (cada checkout aponta para um POS, quando presente).

## Contexto com o metadata de budgets
Ha uma diferenca importante entre **intencao** e **execucao**:
- A view `BUDGETS_METADATA_CHECKOUTS_V1` descreve o checkout **planejado** no budget.
- A tabela `BUDGET_CHECKOUTS` descreve o checkout **executado**.

Achado operacional chave: a conversao para registros (`financial_registries`/`financial_operations`) e **fortemente determinada pelo `status` do budget**.  
Para detalhes, ver `docs/reference/BUDGETS_METADATA_CHECKOUTS_V1.md`.

## Observacoes — payment_type e geracao de financial_registries

### Achado (2026-01-22): Relacao entre `payment_type` e ausencia de finregs

Investigacao EDA sobre budgets finished sem `FINANCIAL_REGISTRIES` (source='budget', kind='revenue'):

**Distribuicao de `payment_type` em budgets COM vs SEM finreg:**
- Budgets **COM** finreg:
  - `remaining_balance`: **88,36%** (116.890 budgets)
  - `down_payment`: **1,80%** (2.383 budgets)
  - `NULL`: **9,84%** (13.014 budgets)
- Budgets **SEM** finreg:
  - `remaining_balance`: **99,48%** (7.809 budgets)
  - `down_payment`: **0,00%** (0 budgets)
  - `NULL`: **0,52%** (41 budgets)

**Conclusao:**
- Budgets com `payment_type = 'remaining_balance'` apresentam **taxa significativamente maior de ausencia de finregs** (99,48% dos budgets sem finreg sao `remaining_balance`).
- Budgets com `payment_type = 'down_payment'` **sempre geram finregs** (0% de ausencia observada).
- O problema de geracao de finregs concentra-se no fluxo de `remaining_balance`, possivelmente relacionado a:
  - Regras de negocio que bloqueiam criacao de finreg para `remaining_balance` em certas condicoes
  - Bug especifico no processamento de `remaining_balance` apos set/2025 (periodo onde o problema se intensifica)
  - Fluxo diferente que nao cria finreg corretamente

**Contexto temporal:**
- O problema se intensifica a partir de **set/2025**, com pico em **2025-09-07** (51,61% dos budgets finished sem finreg).
- Budgets sem finreg tendem a ter valores maiores (p50: R$ 1.099 vs R$ 296) e mais procedures (p50: 2 vs 1), sugerindo que budgets mais complexos sao mais afetados.

**Fonte da investigacao:**
- EDA: `eda/budget_procedure_approvals/scripts/deep_dive_budgets_without_finreg.py`
- Periodo analisado: desde o primeiro mes com dados de procedures (dinamico via `PROCEDURE_CHECKOUTS`)
