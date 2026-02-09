---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: FINANCIAL_REGISTRIES
domain: FINANCEIRO
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2022-11-11"
  end: "2026-01-29"
  status: ACTIVE
total_records: 5945626

direct_dependencies:
  - CLINICS           # clinic_id
  - USERS             # dentist_id, user_id
  - BUDGETS           # budget_id
  - PROCEDURES        # procedure_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents:
  - FINANCIAL_OPERATIONS # via financial_registry_id (Geralmente 1:1, exceto legado/carnê)
  - BUDGETS              # financial_registry_id (em BUDGETS)

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - orphaned_operations     # 39k ops sem registry (pico Jan-Fev/2024)
  - multiplicity_drift      # Legado (até Jun/2023) era 1:N pesado; hoje estável ~1:1 (exceto carnê)
  - missing_revenue_finregs # 7.8k Budgets Finished sem finreg de receita (especialmente set/2025+)
  - outstanding_balance_nulls # Alta nulidade em outstanding_balance antes de Out/2025
  - sentinel_timestamps      # finished_at com datas 0001-... e 4052-...

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/FINANCIAL_REGISTRIES.md"
drill_down_triggers:
  - "distribuição por SOURCE e CATEGORY"
  - "investigação de budgets sem finregs de receita"
  - "drift histórico da multiplicidade Registry x Operations"
---

# FINANCIAL_REGISTRIES

> **Evento canônico financeiro.** Representa o "fato" (receita ou despesa) que gera parcelas ou operações.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `financial_registries` |
| Query canônica | `queries/origin/dash_production_financial_registries.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por `id`
- **Papel Ontológico**: Cabeçalho de transação. Um registro agrupa uma ou mais `FINANCIAL_OPERATIONS`.
- **KIND**: `revenue` (receita) ou `expense` (despesa).
- **SOURCE**: Indica a origem do fato (ex: `budget`, `procedure`, `financial_control`).

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `clinic_id` | NUMBER | Y | 0% | FK para clínica |
| `kind` | TEXT | Y | 0.15% | `revenue` ou `expense` |
| `status` | TEXT | Y | 0% | `finished`, `pending`, `canceled` |
| `amount` | NUMBER | Y | 0% | Valor total em centavos |
| `outstanding_balance`| NUMBER | Y | **13.9%** | Saldo em aberto (estabiliza após Out/2025) |
| `budget_id` | NUMBER | Y | 95.0% | FK para orçamento (quando source='budget') |
| `source` | TEXT | Y | 0% | Origem do registro |

---

## Armadilhas / Guardrails

> [!WARNING]
> **Cardinalidade Registry 1 : N Operations:**
> Embora o padrão atual seja ~1:1, a multiplicidade é alta em `payment_book` (carnê) e no período legado (até Jun/2023). **Nunca assuma 1:1 sem filtrar o contexto.**

> [!DANGER]
> **Gaps de Faturamento (Budgets sem Finregs):**
> Existe um problema conhecido onde budgets `finished` de `remaining_balance` não geram registros de receita, afetando ~7.8k registros desde Set/2025.

> [!CAUTION]
> **Datas Sentinela:**
> `finished_at` possui valores inválidos (`0001-...`). Filtrar antes de cálculos de tempo.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de registros | ~5.9M |
| Clínicas distintas | ~10.5K |
| Período | 2022-11-11 → 2026-01-29 |
| Share Revenue | ~73% |
| Share Expense | ~26% |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação inicial via Snowflake. Janelas temporais e stats confirmados. |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [FINANCIAL_REGISTRIES.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/FINANCIAL_REGISTRIES.md).

Consulte o original se você precisar:
- [ ] **Hierarquia de categorias**: lista completa de TOP 30 `CATEGORY`
- [ ] **Análise de drift detalhada**: tabelas de multiplicidade por mês
- [ ] **Investigação de budgets sem finreg**: detalhes técnicos da falha de faturamento
