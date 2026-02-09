---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: CLINIC_ACCREDITATIONS
domain: ONBOARDING
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2022-03-03"
  end: "2026-01-22"
  status: ACTIVE
total_records: 20316

direct_dependencies:
  - CLINICS           # clinic_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents:
  - SOURCE_FINANCE_ACCREDITATIONS # Fonte espelho (raw staging)

failure_modes:
  - sla_variability          # Aprovados levam 16h (mediana), Reprovados levam ~12 dias (limbo de análise)
  - banking_data_missing     # Status "Concluido" pode esconder falta de dados bancários (Zombie Status)
  - partner_risk_block       # Maior causa de rejeição (36%) é restrição no CPF dos sócios, não no CNPJ

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/CLINIC_ACCREDITATIONS.md"
drill_down_triggers:
  - "taxa de aprovação real (excluindo pendentes)"
  - "análise de SLA (tempo de esteira)"
  - "perfil de risco (PF vs PJ)"
---

# CLINIC_ACCREDITATIONS

> **Credenciamento Financeiro (Analítico).** O funil de habilitação de risco da clínica.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `CAPIM_ANALYTICS` |
| Table | `CLINIC_ACCREDITATIONS` |
| Query canônica | `queries/origin/capim_analytics_clinic_accreditations.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por tentativa.
- **SLA de Aprovação**:
  - **Caminho Feliz**: Mediana de **16 horas**. O sistema aprova rápido quem está limpo.
  - **Caminho de Risco**: Mediana de **12 dias** (303h) para reprovação. Casos complexos travam a esteira.

---

## Motivos de Rejeição (Pareto Jan/2026)

1.  **Restrições dos Sócios**: ~36% (CPF negativado/inválido).
2.  **Dados Inválidos**: ~16% (Erro de digitação/Divergência RF).
3.  **Duplicidade**: ~14% (Clínica já cadastrada).
4.  **Restrição PJ**: ~7% (CNPJ negativado).

> **Insight:** O risco de crédito está concentrado na Pessoa Física (sócios), refletindo a natureza de pequenos negócios da base.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `clinic_accreditation_id` | TEXT | N | 0% | PK (UUID) |
| `is_accreditation_approved` | BOOLEAN | N | 0% | Flag final |
| `rejection_reason` | TEXT | Y | 85% | Motivo detalhado |
| `accreditation_requested_at` | TIMESTAMP | Y | 20% | Início da análise |
| `accreditation_approved_at` | TIMESTAMP | Y | 35% | Fim da análise (Sucesso) |

---

## Armadilhas / Guardrails

> [!WARNING]
> **Status "Zumbi":**
> Filtre por `is_accreditation_approved = TRUE` E `bank_account IS NOT NULL` para garantir que a clínica pode transacionar. A aprovação de risco não garante setup bancário.

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [CLINIC_ACCREDITATIONS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/CLINIC_ACCREDITATIONS.md).

Consulte o original se você precisar:
- [ ] **Estatísticas de Step Detalhadas**: onde o usuário desiste (liveness, dados pessoais)
