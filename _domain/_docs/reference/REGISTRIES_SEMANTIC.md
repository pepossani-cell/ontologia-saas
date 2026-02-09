---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: REGISTRIES
domain: FINANCEIRO
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2023-02-03"
  end: "2026-01-29"
  status: ACTIVE
total_records: 49649

direct_dependencies:
  - CLINICS             # clinic_id
  - TRANSACTIONS        # transaction_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents:
  - BUDGETS             # financial_registry_id

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - minimal_schema      # Tabela minimalista: sem amount, status, kind
  - late_start          # Dados começam em 2023-02 (não 2022)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/REGISTRIES.md"
drill_down_triggers:
  - "perfil de nulos por coluna"
  - "queries de auditoria SQL"
---

# REGISTRIES

> **Registros financeiros mínimos.** Vincula transações à trilha operacional via `transaction_id`.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `registries` |
| Query canônica | `queries/origin/dash_production_registries.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por `registry_id` (`registries.id`)
- **O que é**: registro financeiro mínimo que vincula transações
- **Propósito**: trilha operacional via `transaction_id`

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `clinic_id` | NUMBER | Y | 0% | FK para clínica |
| `source` | TEXT | Y | 0% | Origem do registro |
| `external_id` | TEXT | Y | 0% | ID externo |
| `transaction_id` | NUMBER | Y | **0.87%** | FK para transação (principal vínculo) |
| `created_at` | TIMESTAMP_NTZ | Y | 0% | Data de criação |

---

## Armadilhas / Guardrails

> [!NOTE]
> **Schema minimalista:**
> Esta tabela NÃO contém `amount`, `status` ou `kind`. Para dados financeiros detalhados, use `TRANSACTIONS` ou `BUDGETS`.

> [!WARNING]
> **Início tardio (2023-02):**
> Dados começam em fevereiro de 2023, diferente de outras entidades que começam em 2022.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de registros | ~49.6K |
| Período | 2023-02-03 → 2026-01-29 |
| Nulls em `transaction_id` | 0.87% |
| Nulls em demais campos | 0% |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação inicial via Snowflake. Janelas temporais e stats confirmados. |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [REGISTRIES.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/REGISTRIES.md).

Consulte o original se você precisar:
- [ ] **Perfil de nulos por coluna**: tabela completa
- [ ] **Queries de auditoria (SQL inline)**: para reproduzir análises
