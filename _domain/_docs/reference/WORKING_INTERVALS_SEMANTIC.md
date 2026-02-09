---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: WORKING_INTERVALS
domain: AGENDA
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2023-01-06"
  end: "2026-01-21"
  status: ACTIVE
total_records: 30852

direct_dependencies:
  - AVAILABILITIES      # availability_id
  - CLINICS             # clinic_id
  - USERS               # user_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents:
  - TIME_SLOTS          # Validação lógica de "dentro do horário" (não FK)

failure_modes:
  - low_utilization          # Apenas ~8% dos usuários usam essa feature de grade fechada ('blocked schedule')
  - english_day_names        # Dias da semana em inglês ('monday', etc.), requer tradução para displays
  - overlapping_intervals    # Não há constraint de banco impedindo intervalos sobrepostos (requer validação lógica)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/WORKING_INTERVALS.md"
drill_down_triggers:
  - "mapeamento de capacidade produtiva (horas ofertadas)"
  - "análise de ocupação (slots ocupados / slots ofertados)"
  - "distribuição de atendimento por dia da semana"
---

# WORKING_INTERVALS

> **Grade de Horários.** Define os blocos de tempo em que um dentista atende regularmente (ex: "Segunda das 09:00 às 18:00").

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `working_intervals` |
| Query canônica | `queries/origin/dash_production_working_intervals.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por bloco de horário recorrente (Dia + Início/Fim).
- **Recorrência**: Semanal. Um registro "Monday" vale para todas as segundas-feiras.
- **Uso**: Serve para bloquear visualmente a agenda fora desses horários ou impedir agendamentos inválidos.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `availability_id` | NUMBER | Y | 0% | FK para a config pai |
| `weekday` | TEXT | Y | 0% | Dia (`monday`, `tuesday`...) |
| `start_time` | TEXT | Y | 0% | Hora início (HH:MM) |
| `end_time` | TEXT | Y | 0% | Hora fim (HH:MM) |

---

## Armadilhas / Guardrails

> [!CAUTION]
> **Grade Aberta (Padrão):**
> A ausência de registros aqui não impede agendamentos na maioria das configurações do SaaS. Apenas define restrições explícitas. Se a tabela estiver vazia para um usuário, assuma "Agenda Aberta" ou "Sem Configuração", dependendo da regra de negócio específica da clínica.

> [!NOTE]
> **Impacto em TIME_SLOTS:**
> Apenas 11% dos agendamentos caem dentro de um intervalo definido aqui. Isso reforça que a feature é opcional/pouco usada.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de Intervalos | ~30K |
| Usuários Configurados | ~5.7K |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [WORKING_INTERVALS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/WORKING_INTERVALS.md).

Consulte o original se você precisar:
- [ ] **Distribuição por Dia**: qual o dia mais ofertado?
- [ ] **Limites de Horário**: min/max time observados
