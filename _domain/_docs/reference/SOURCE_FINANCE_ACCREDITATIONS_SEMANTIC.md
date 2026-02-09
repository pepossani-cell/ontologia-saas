---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: SOURCE_FINANCE_ACCREDITATIONS
domain: ONBOARDING
grain: finance_accreditation_id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2023-06-19"
  end: "2026-01-22"
  status: ACTIVE
total_records: 15230

direct_dependencies:
  - CLINICS           # clinic_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents:
  - CLINIC_ACCREDITATIONS # Versão analítica derivada

failure_modes:
  - sensitive_data_exposure  # Contém CPF, Email e Telefone de sócios sem máscara (RAW)
  - score_sparseness         # Scores de crédito (pos_score, capim_score) são nulos em >80% dos casos
  - restriction_nulls        # Dados de restrição (Serasa/SCR) têm baixíssima cobertura (>98% nulo)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/SOURCE_FINANCE_ACCREDITATIONS.md"
drill_down_triggers:
  - "consulta de PII de sócios (CPF, Contato)"
  - "análise de scores de crédito (POS Score, Capim Score)"
  - "investigação de restrições detalhadas"
---

# SOURCE_FINANCE_ACCREDITATIONS

> **Credenciamento Financeiro (Raw/Staging).** Fonte bruta do processo de KYC. Contém os dados sensíveis e scores técnicos que alimentam a visão analítica.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `SOURCE_STAGING` |
| Table | `SOURCE_FINANCE_ACCREDITATIONS` |
| Query canônica | `queries/origin/source_staging_source_finance_accreditations.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por `finance_accreditation_id`.
- **Propósito**: Armazenar os dados cadastrais completos, incluindo PII (Personal Identifiable Information) dos sócios e scores de risco.
- **Relacionamento**: É o "backstage" da tabela `CLINIC_ACCREDITATIONS`.

---

## Campos Críticos (Diferenciais)

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `finance_accreditation_id` | NUMBER | N | 0% | PK |
| `clinic_id` | NUMBER | Y | 0% | FK para a clínica |
| `finance_products` | TEXT | Y | 0.5% | Produtos (`["BNPL"]`, `["POS"]`) |
| `legal_member_cpf` | TEXT | Y | 10% | **PII (Sensível)**: CPF do Sócio |
| `legal_member_email` | TEXT | Y | 5.6% | **PII (Sensível)**: Email do Sócio |
| `capim_score` | TEXT | Y | 29% | Score interno de risco |
| `pos_score` | TEXT | Y | 80% | Score específico para POS |

---

## Armadilhas / Guardrails

> [!DANGER]
> **DADOS SENSÍVEIS:**
> Mantenha esta tabela restrita (`Restricted Access`). Não exponha `legal_member_cpf` ou contatos em dashboards públicos. Use `CLINIC_ACCREDITATIONS` para análises gerais.

> [!WARNING]
> **Baixa Cobertura de Score:**
> Os campos de score de crédito (`pos_score`, `pos_pld_score`) são preenchidos apenas em fluxos muito recentes ou específicos. Não use como filtro global.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de Registros | ~15K |
| CPFs preenchidos | ~90% |
| Janela Temporal | Jun/2023 → Jan/2026 |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [SOURCE_FINANCE_ACCREDITATIONS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/SOURCE_FINANCE_ACCREDITATIONS.md).

Consulte o original se você precisar:
- [ ] **Schema Completo**: lista de todos os campos de verificação
- [ ] **Estatísticas de Score**: distribuição de scores aprovados
