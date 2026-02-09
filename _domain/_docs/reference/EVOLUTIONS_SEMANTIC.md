---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: EVOLUTIONS
domain: CLÍNICO
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2025-06-23"
  end: "2026-01-29"
  status: ACTIVE
total_records: 62400

direct_dependencies:
  - CLINICS           # clinic_id
  - PATIENTS          # patient_id
  - USERS             # user_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - free_text_semantic_overlap   # Conteúdo pode misturar clínico, financeiro e agenda
  - late_start_2025             # Entidade nova, dados começam em Junho/2025

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/EVOLUTIONS.md"
drill_down_triggers:
  - "classificação heurística de temas (conteúdo)"
  - "termos usados na busca de categorias"
---

# EVOLUTIONS

> **Evoluções clínicas em texto livre.** Registro narrativo do histórico do paciente.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `evolutions` |
| Query canônica | `queries/origin/dash_production_evolutions.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por `id`
- **Conteúdo**: Campo aberto (`content`). 100% preenchido.
- **Categorização Heurística (Frequência)**:
  - 65% Clínico/Procedimento
  - 14% Agenda/Comparecimento
  - 4% Financeiro/Orçamento
  - 4% Condição de Saúde

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `clinic_id` | NUMBER | Y | 0% | FK para clínica |
| `patient_id` | NUMBER | Y | 0% | FK para paciente |
| `user_id` | NUMBER | Y | 0% | Profissional que registrou |
| `content` | TEXT | Y | 0% | Texto livre da evolução |
| `created_at` | TIMESTAMP_NTZ | Y | 0% | Data de registro |

---

## Armadilhas / Guardrails

> [!WARNING]
> **Entidade "Jovem" (Junho 2025):**
> Diferente de PROCEDURES/BUDGETS, esta tabela só possui histórico a partir de meados de 2025.

> [!NOTE]
> **Conteúdo Polivalente:**
> Embora o propósito seja clínico, o campo `content` é frequentemente usado para notas de cobrança ou recados de agenda.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de registros | ~62.4K |
| Clínicas distintas | ~1.7K |
| Período | 2025-06-23 → 2026-01-29 |
| Nulls em `content` | 0% |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação inicial via Snowflake. Janelas temporais e stats confirmados. |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [EVOLUTIONS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/EVOLUTIONS.md).

Consulte o original se você precisar:
- [ ] **Classificação heurística completa**: distribuição por tema e período
- [ ] **Lista de termos/keywords**: para replicar filtros de conteúdo
- [ ] **Queries de auditoria (SQL inline)**: para reproduzir as análises
