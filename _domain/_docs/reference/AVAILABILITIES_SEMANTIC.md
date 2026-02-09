---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: AVAILABILITIES
domain: AGENDA
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2023-01-06"
  end: "2026-01-21"
  status: ACTIVE
total_records: 72128

direct_dependencies:
  - CLINICS           # clinic_id
  - USERS             # user_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents:
  - WORKING_INTERVALS

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - adoption_gap             # Apenas ~8% das configurações possuem intervalos definidos (WORKING_INTERVALS)
  - default_state_illusion   # Status 'draft' (65%) pode indicar configuração abandonada ou padrão do sistema
  - implicit_scheduler       # A maioria das clínicas opera sem 'grade fechada', permitindo agendamento livre

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/AVAILABILITIES.md"
drill_down_triggers:
  - "taxa de configuração de agenda (working_intervals coverage)"
  - "análise de antecedência mínima/máxima (scheduling window)"
  - "identificação de dentistas com agenda bloqueada"
---

# AVAILABILITIES

> **Configuração de Agenda.** Define as regras gerais de disponibilidade (antecedência mínima) e serve como pai para os intervalos de trabalho.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `availabilities` |
| Query canônica | `queries/origin/dash_production_availabilities.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por configuração de usuário.
- **Propósito**: Estabelecer limites ("não agendar para daqui a 1 hora") e vincular a grade horária.
- **Relacionamento**: Agenda é propriedade do `user_id` (dentista), mas pertence à `clinic_id`.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `clinic_id` | NUMBER | Y | 0% | FK para a clínica |
| `user_id` | NUMBER | Y | 0% | FK para o dentista |
| `min_hours_in_advance` | NUMBER | Y | 0% | Antecedência mínima (em horas) |
| `max_hours_in_advance` | NUMBER | Y | 0% | Janela futura máxima (em horas) |
| `status` | TEXT | Y | 0% | `draft`, `active`, `deactivated` |

---

## Armadilhas / Guardrails

> [!WARNING]
> **Grade Vazia:**
> Ter um registro aqui não significa ter horários disponíveis. Você deve fazer join com `WORKING_INTERVALS` para saber *quando* o dentista atende. Apenas 8% têm essa configuração detalhada.

> [!NOTE]
> **Status Draft:**
> A maioria (65%) está como `draft`, o que sugere que o sistema cria o registro automaticamente no onboarding, mas o usuário nunca o ativa/personaliza.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de Configurações | ~72K |
| Usuários Distintos | ~72K |
| Taxa de Uso Real (com Intervalos) | ~8% |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [AVAILABILITIES.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/AVAILABILITIES.md).

Consulte o original se você precisar:
- [ ] **Estatísticas de Janela**: distribuição de min/max hours
- [ ] **Drift Temporal**: criação de configs por mês
