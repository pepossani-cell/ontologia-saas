---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: MIGRATION_SOLICITATIONS
domain: ONBOARDING
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2023-11-01"
  end: "2026-01-21"
  status: ACTIVE
total_records: 8018

direct_dependencies:
  - CLINICS           # clinic_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents:
  - MIGRATION_SOLICITATION_FILES # clinic_id (relação lógica)

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - funnel_dropoff           # 42% das solicitações estagnam em 'start'
  - hubspot_integration_gap  # Integração legada inativa
  - soft_delete_ignored      # Use discarded_at para filtrar

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/MIGRATION_SOLICITATIONS.md"
drill_down_triggers:
  - "análise de churn de softwares concorrentes (Simples Dental, Clinicorp)"
  - "taxa de sucesso por origem (Codental > Simples > Clinicorp)"
  - "gargalo de entrada (status start)"
---

# MIGRATION_SOLICITATIONS

> **Solicitações de Migração.** O funil de entrada técnica de novas clínicas vindas de concorrentes.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `migration_solicitations` |
| Query canônica | `queries/origin/dash_production_migration_solicitations.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por solicitação.
- **Funil Geral**:
  - `start`: 42% (Gargalo de entrada / abandono inicial).
  - `finished`: 29% (Sucesso).
  - Intermediários: `previous_software`, `confirm_dentists`.

---

## Inteligência Competitiva (Jan/2026)

| Software Origem | Volumetria | Taxa de Sucesso |
|-----------------|------------|-----------------|
| **Simples Dental**| 1.238 | 62.8% |
| **Clinicorp** | 744 | 59.1% |
| **Dental Office** | 196 | 45.9% |
| **Codental** | 113 | 69.0% |

> **Insight:** Migrações do *Codental* e *Google Agenda* são as mais bem-sucedidas proporcionalmente, enquanto *Dental Office* apresenta maior desafio (45% de sucesso).

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `clinic_id` | NUMBER | Y | 0% | FK para a clínica |
| `previous_software` | TEXT | Y | 50.8% | Sistema de origem |
| `step` | TEXT | Y | 19.5% | Etapa atual |

---

## Armadilhas / Guardrails

> [!WARNING]
> **Definição de Sucesso:**
> O status `finished` indica que o processo técnico encerrou, mas não garante que 100% dos dados foram importados (ver logs de arquivos).

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [MIGRATION_SOLICITATIONS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/MIGRATION_SOLICITATIONS.md).

Consulte o original se você precisar:
- [ ] **Lista Completa (Long Tail)**: mais de 50 softwares mapeados
- [ ] **Detalhes de Integração**: status de conexão (Hubspot, etc.)
