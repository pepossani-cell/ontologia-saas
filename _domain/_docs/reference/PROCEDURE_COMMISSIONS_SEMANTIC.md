---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: PROCEDURE_COMMISSIONS
domain: FINANCEIRO
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2023-11-29"
  end: "2026-01-29"
  status: ACTIVE
total_records: 12712

direct_dependencies:
  - CLINICS           # clinic_id
  - PROCEDURE_TYPES   # procedure_type_id
  - USERS             # user_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - percentage_scale_drift    # Mudança brusca em Jan/2025: passou de 0-1 para 1-100
  - non_exclusive_mechanics   # amount e percentage podem coexistir (~61% dos casos)
  - trinca_duplicity          # 11 casos de (clinic, type, user) duplicados (bug técnico)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/PROCEDURE_COMMISSIONS.md"
drill_down_triggers:
  - "definição de regras de repasse por dentista"
  - "análise de tabelas de comissão por clínica"
---

# PROCEDURE_COMMISSIONS

> **Configuração de Repasse.** Define as regras de comissionamento (valor fixo ou percentual) para combinações de dentista, clínica e tipo de procedimento.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `procedure_commissions` |
| Query canônica | `queries/origin/dash_production_procedure_commissions.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por regra de comissão configurada.
- **Mecânica**: 
  - `amount`: Valor fixo em centavos.
  - `percentage`: Fator de repasse sobre o valor do procedimento.
- **Relacionamento**: É a tabela de "preços" de repasse. Quando um procedimento é realizado, o sistema consulta esta tabela para gerar o registro em `COMMISSIONS`.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `user_id` | NUMBER | Y | 0% | Beneficiário da regra (Dentista) |
| `procedure_type_id` | NUMBER | Y | 0% | Tipo de procedimento alvo |
| `amount` | NUMBER | Y | 0% | Valor fixo (centavos) |
| `percentage` | NUMBER | Y | 38.8% | Percentual (escala variável, ver Guardrails) |

---

## Armadilhas / Guardrails

> [!DANGER]
> **DRIFT DE ESCALA (PERCENTAGE):**
> Regras criadas até 2024-12 usam escala **0-1** (ex: 0.3 = 30%). Regras a partir de 2025-01 usam escala **1-100** (ex: 30 = 30%). Qualquer cálculo deve normalizar essas escalas antes de operar.

> [!WARNING]
> **Não-Exclusividade:**
> Se `amount` e `percentage` estiverem preenchidos, a lógica de negócio dominante no código do SaaS deve ser consultada para determinar se são somados ou se um tem prioridade (provável soma/misto).

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de Regras | ~12.7K |
| Janela Temporal | Nov/2023 → Jan/2026 |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [PROCEDURE_COMMISSIONS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/PROCEDURE_COMMISSIONS.md).

Consulte o original se você precisar:
- [ ] **Estatísticas de Percentage**: distribuição de valores por período
- [ ] **Identificação de Duplicatas**: lista das 11 trincas duplicadas
- [ ] **Análise de integridade**: match rates com USERS e CLINICS
