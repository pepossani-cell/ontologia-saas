---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: PATIENTS
domain: CADASTRO
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2022-07-28"
  end: "2026-01-29"
  status: ACTIVE
total_records: 7059122

direct_dependencies:
  - CLINICS             # clinic_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents:
  - BUDGETS             # patient_id
  - PROCEDURES          # patient_id
  - TIME_SLOTS          # patient_id

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - pii_masked              # Campos PII (cpf, email, phone) podem estar mascarados
  - birthdate_sparse        # birthdate e gender não são obrigatórios
  - clinic_scope            # Cada paciente pertence a uma clínica (contexto)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/PATIENTS.md"
drill_down_triggers:
  - "taxas de preenchimento detalhadas"
  - "campos de contato mascarados"
  - "queries de auditoria SQL"
---

# PATIENTS

> **Cadastro de pacientes por clínica.** Cada linha representa um paciente no contexto de uma clínica (`clinic_id`).

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `patients` |
| Query canônica | `queries/origin/source_dash_patients.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por `patient_id` (`patients.id`)
- **Escopo**: paciente no contexto de uma clínica (`clinic_id`)
- **PII/LGPD**: campos de contato podem estar **mascarados** na fonte canônica

---

## Campos Críticos

| Campo | Tipo | Nullable | Fill % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 100% | PK |
| `clinic_id` | NUMBER | Y | ~100% | FK para clínica |
| `name` | TEXT | Y | ~100% | Nome do paciente |
| `cpf` | TEXT | Y | **44%** | CPF (pode estar mascarado) |
| `email` | TEXT | Y | **85%** | Email |
| `phone` | TEXT | Y | **98%** | Telefone principal |
| `birthdate` | DATE | Y | Esparso | Data de nascimento |
| `gender` | TEXT | Y | Esparso | Gênero |
| `discarded_at` | TIMESTAMP_NTZ | Y | 4.93% | Data de descarte |

---

## Armadilhas / Guardrails

> [!CAUTION]
> **Campos PII podem estar mascarados:**
> `cpf`, `email`, `phone` podem conter placeholders (`*****`) na fonte canônica.
> Definição operacional: "preenchido" = `TRIM(campo) <> ''`, mesmo que mascarado.

> [!WARNING]
> **`birthdate` e `gender` são opcionais:**
> NÃO assumir que estão preenchidos. Verificar taxa de nulos antes de usar em análises demográficas.

> [!NOTE]
> **Escopo por clínica:**
> Cada paciente pertence a uma clínica. Para análises cross-clinic, considerar deduplicação por CPF (quando disponível).

---

## Taxas de Preenchimento (resumo)

| Campo | Preenchido |
|-------|------------|
| `cpf` | 44% |
| `email` | 85% |
| `phone` | 98% |
| `identity_document` | 87% |
| `contact_phone` | 85% |

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de registros | ~7.06M |
| Clínicas distintas | ~19.6K |
| Período | 2022-07-28 → 2026-01-29 |
| Descartados (`discarded_at` IS NOT NULL) | 4.93% |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação inicial via Snowflake. Janelas temporais e stats confirmados. |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [PATIENTS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/PATIENTS.md).

Consulte o original se você precisar:
- [ ] **Taxas de preenchimento detalhadas**: por campo, incluindo mascarados
- [ ] **Schema completo**: 37 colunas com tipos e posições
- [ ] **Queries de auditoria (SQL inline)**: para reproduzir análises
