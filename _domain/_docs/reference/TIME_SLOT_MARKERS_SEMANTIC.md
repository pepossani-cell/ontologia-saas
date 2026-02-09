---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: TIME_SLOT_MARKERS
domain: AGENDA
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2024-09-09"
  end: "2026-01-21"
  status: ACTIVE
total_records: 913103

direct_dependencies:
  - TIME_SLOTS        # time_slot_id
  - MARKERS           # marker_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - sparse_usage             # Apenas ~5% dos agendamentos (TIME_SLOTS) possuem vínculo nesta tabela
  - short_history            # Janela de dados começa em Set/2024 (aparente corte de retenção ou feature nova)
  - multi_tagging_complexity # 8.4% dos slots marcados têm >1 marcador, exigindo agregação para análise flat

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/TIME_SLOT_MARKERS.md"
drill_down_triggers:
  - "perfil de agendamentos etiquetados (Urgent vs Standard)"
  - "taxa de uso de marcadores por clínica"
---

# TIME_SLOT_MARKERS

> **Vínculo Agenda-Marcador.** Tabela associativa (N:N) que liga etiquetas aos agendamentos.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `time_slot_markers` |
| Query canônica | `queries/origin/dash_production_time_slot_markers.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por associação (Agendamento X Marcador).
- **Cardinalidade**: Um agendamento pode ter vários marcadores (ex: "Cadeira 1" E "Avaliação").

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `time_slot_id` | NUMBER | Y | 0% | FK para o agendamento |
| `marker_id` | NUMBER | Y | 0% | FK para a etiqueta |

---

## Armadilhas / Guardrails

> [!WARNING]
> **Janela Curta:**
> Dados anteriores a Set/2024 não constam nesta tabela (ou a feature não existia/não era populada assim). Cuidado com análises históricas longas.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de Vínculos | ~913K |
| Agendamentos com Marcador | ~5% |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [TIME_SLOT_MARKERS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/TIME_SLOT_MARKERS.md).

Consulte o original se você precisar:
- [ ] **Estatísticas de Multi-Marcação**: distribuição de tags por slot
