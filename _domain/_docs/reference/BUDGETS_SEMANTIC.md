---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: BUDGETS
domain: NEGOCIAÇÃO
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2022-08-05"
  end: "2026-01-29"
  status: ACTIVE
total_records: 465816

direct_dependencies:
  - PATIENTS          # patient_id
  - USERS             # approved_by_user_id, created_by_user_id, dentist_id
  - REVENUES          # revenue_id
  - REGISTRIES        # financial_registry_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents:
  - BUDGETED_PROCEDURES
  - PROCEDURE_CHECKOUTS

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents:
  - BUDGETS_METADATA_PROCEDURES_V1   # View em POSSANI_SANDBOX
  - BUDGETS_METADATA_CHECKOUTS_V1    # View em POSSANI_SANDBOX

failure_modes:
  - drift_temporal_status    # STATUS mudou semanticamente ao longo do tempo
  - metadata_evolution       # METADATA (VARIANT) evoluiu significativamente
  - amounts_in_centavos      # TOTAL_AMOUNT, DISCOUNT_AMOUNT em centavos (dividir por 100)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/BUDGETS.md"
drill_down_triggers:
  - "paths do METADATA (VARIANT)"
  - "drift temporal por mês"
  - "valores top-N por coluna TEXT"
  - "queries de auditoria SQL"
---

# BUDGETS

> **Orçamentos criados no SaaS Capim.** Entidade central do módulo de negociação.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `budgets` |
| Query canônica | `queries/origin/dash_production_budgets.sql` |

---

## Fontes Relacionadas (METADATA)

> [!TIP]
> Preferir views de metadata para análises de procedimentos e checkouts:
> - Procedimentos: [BUDGETS_METADATA_PROCEDURES_V1](BUDGETS_METADATA_PROCEDURES_V1.md)
> - Checkouts: [BUDGETS_METADATA_CHECKOUTS_V1](BUDGETS_METADATA_CHECKOUTS_V1.md)
> - ADR: `docs/adr/0001-use-budgets-metadata-over-budgeted-procedures.md`

---

## Campos Críticos

| Campo | Tipo | Nullable | Descrição |
|-------|------|----------|-----------|
| `id` | NUMBER | N | PK |
| `clinic_id` | NUMBER | N | FK para clínica |
| `patient_id` | NUMBER | N | FK para paciente |
| `status` | TEXT | Y | Estado do orçamento (ver armadilhas) |
| `total_amount` | NUMBER | Y | Valor total **em centavos** |
| `discount_amount` | NUMBER | Y | Desconto **em centavos** |
| `metadata` | VARIANT | Y | JSON com procedimentos, checkouts, commissions |
| `created_at` | TIMESTAMP_NTZ | N | Data de criação |
| `discarded_at` | TIMESTAMP_NTZ | Y | Data de descarte (89% NULL) |

---

## Armadilhas / Guardrails

> [!WARNING]
> **STATUS mudou ao longo do tempo:**
> - `pending`: desde 2022-08 (primeiro)
> - `finished`: desde 2022-09
> - `draft`: cresce forte a partir de 2024-06/07
> - `created`: só ganha peso a partir de 2025-05
> - `analyzing`: raro (~323 registros)

> [!WARNING]
> **AMOUNTS em centavos:**
> - `total_amount`, `discount_amount`, `outstanding_balance` são inteiros em centavos
> - Dividir por 100 para obter valor em reais

> [!WARNING]
> **METADATA evoluiu:**
> - `procedure_commissions`: ~0% até 2024-05 → ~100% em 2024-08
> - `checkouts` e `last_step`: quase ausentes até 2024-11 → ~100% a partir de 2025-03

---

## Distribuição de STATUS

| Status | Contagem | % |
|--------|----------|---|
| finished | 257.224 | 57% |
| pending | 77.298 | 17% |
| draft | 72.350 | 16% |
| created | 41.843 | 9% |
| NULL | 2.904 | <1% |
| analyzing | 323 | <0.1% |

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de registros | 465.816 |
| Período | 2022-08-05 → 2026-01-29 |
| Nulls em `patient_id` | 0% |
| Nulls em `clinic_id` | 0% |
| Nulls em `status` | 0.64% |
| Nulls em `metadata` | 0.11% |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação inicial via Snowflake. Janelas temporais e stats confirmados. |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [BUDGETS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/BUDGETS.md).

Consulte o original se você precisar:
- [ ] **Paths do METADATA (VARIANT)**: 500+ paths documentados
- [ ] **Drift temporal mês-a-mês**: tabela com todos os meses desde 2022
- [ ] **Valores top-N por coluna TEXT**: STATUS, OBSERVATIONS, TITLE, etc.
- [ ] **Queries de auditoria (SQL inline)**: para reproduzir análises
- [ ] **Schema completo**: 33 colunas com stats detalhados
