---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: BUDGET_CHECKOUTS
domain: ORÇAMENTO
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2024-02-22"
  end: "2026-01-29"
  status: ACTIVE
total_records: 151788

direct_dependencies:
  - BUDGETS             # budget_id
  - FINANCIAL_REGISTRIES # financial_registry_id
  - POINTS_OF_SALE      # point_of_sale_id
  - CLINICS              # clinic_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - incomplete_finreg_generation # Budgets 'remaining_balance' falham na geração de finreg (especialmente pós Set/2025)
  - multiplicity_1_to_N         # Um budget pode ter múltiplos eventos de checkout executados
  - sparse_pos_data             # card_brand e POS_id têm 86% de nulidade (sinaliza checkout manual/outros meios)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/BUDGET_CHECKOUTS.md"
drill_down_triggers:
  - "relação entre payment_type e registros financeiros"
  - "análise de uso de terminais POS nos orçamentos"
  - "investigação de falhas de faturamento em 'remaining_balance'"
---

# BUDGET_CHECKOUTS

> **Execução de Checkout do Orçamento.** Representa o ato transacional ou o gatilho de pagamento associado a um orçamento.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `budget_checkouts` |
| Query canônica | `queries/origin/dash_production_budget_checkouts.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por evento de execução.
- **Papel Ontológico**: É o elo entre o **plano** de tratamento e o **caixa** (ou lançamento financeiro). Diferente do metadata (intenção), esta tabela registra o **fato executado**.
- **PAYMENT_TYPE**:
  - `down_payment`: Entrada/Sinal.
  - `remaining_balance`: Saldo remanescente.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `budget_id` | NUMBER | Y | 0% | FK para o orçamento |
| `financial_registry_id` | NUMBER | Y | **47.4%** | FK para o registro financeiro gerado |
| `payment_type` | TEXT | Y | 10.4% | Tipo de pagamento (`down_payment` vs `remaining_balance`) |
| `point_of_sale_id` | NUMBER | Y | 86.4% | FK para o terminal POS utilizado |
| `card_brand` | TEXT | Y | 86.4% | Bandeira de cartão utilizada no checkout |

---

## Armadilhas / Guardrails

> [!DANGER]
> **Gap em Remaining Balance:**
> Budgets com `payment_type = 'remaining_balance'` possuem uma taxa de falha elevada na geração de `financial_registries`. **Auditório obrigatório** para análises de receita.

> [!WARNING]
> **Multiplicidade (1:N):**
> Um único orçamento pode ter múltiplos `budget_checkouts`. Não deduplique sem considerar o contexto do `payment_type`.

> [!IMPORTANT]
> **Intenção vs Execução:**
> Não confunda esta tabela com a view `BUDGETS_METADATA_CHECKOUTS_V1`. O metadata descreve o *planejado*; esta tabela descreve o *realizado*.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de Checkouts | ~151K |
| Período | Fev/2024 → Jan/2026 |
| Share 'remaining_balance' | ~87% |
| Geradora de FinReg | ~52.5% (dos checkouts) |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação de fluxo financeiro identificou forte correlação entre ausência de finreg e o tipo `remaining_balance`. |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [BUDGET_CHECKOUTS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/BUDGET_CHECKOUTS.md).

Consulte o original se você precisar:
- [ ] **Top 10 `card_brand`**: frequências detalhadas por bandeira
- [ ] **Investigação de falha de faturamento**: detalhes técnicos sobre budgets `finished` sem receita
- [ ] **Queries de auditoria**: SQL para verificar `automatic_split`
