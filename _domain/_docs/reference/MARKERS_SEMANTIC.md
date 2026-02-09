---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: MARKERS
domain: AGENDA
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2024-08-23"
  end: "2026-01-21"
  status: ACTIVE
total_records: 112252

direct_dependencies:
  - CLINICS           # clinic_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents:
  - TIME_SLOT_MARKERS # Ligação N:N com a agenda

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - clutter_names            # Nomes livres geram poluição ("Consulta", "consulta", "1 consulta")
  - default_dominance        # ~82% dos marcadores são apenas "Cirurgia" ou "Cadeira 1" (provisionamento automático)
  - low_utilization_slots    # Apenas ~5% dos agendamentos usam marcadores efetivamente

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/MARKERS.md"
drill_down_triggers:
  - "análise de uso de salas/cadeiras (Cadeira 1, Cadeira 2)"
  - "segmentação por tipo de atendimento (Avaliação vs Retorno)"
  - "mapeamento de especialidades via marker"
---

# MARKERS

> **Etiquetas de Agenda.** Classificadores visuais para agendamentos, usados para distinguir tipo de consulta, status ou recurso físico (sala/cadeira).

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `markers` |
| Query canônica | `queries/origin/dash_production_markers.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por etiqueta cadastrada na clínica.
- **Top 2 (Padrão)**:
  1. `Cirurgia` (~46k)
  2. `Cadeira 1` (~46k)
  - *Quase toda clínica nova nasce com esses dois marcadores.*
- **Cauda Longa**: Avaliação, Ortodontia, Limpeza, Retorno.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `name` | TEXT | Y | 0% | Nome (Título da etiqueta) |
| `color` | TEXT | Y | 0% | Cor Hex para UI |
| `clinic_id` | NUMBER | Y | 0% | FK para a clínica |

---

## Armadilhas / Guardrails

> [!WARNING]
> **Use para Insights Qualitativos:**
> O campo `name` é a melhor fonte para entender a "modalidade" real da consulta ("Avaliação", "Retorno"), já que `CHECKOUTS` muitas vezes só tem o procedimento técnico.

> [!NOTE]
> **Baixa Adesão:**
> Apesar de existirem muitos marcadores cadastrados (padrão do sistema), o uso real no dia-a-dia (`TIME_SLOT_MARKERS`) é baixo (5%). Não dependa disso para métricas vitais.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de Marcadores | ~112K |
| Clínicas com Marcadores | ~46K |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [MARKERS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/MARKERS.md).

Consulte o original se você precisar:
- [ ] **Top 30 Nomes**: lista completa de termos frequentes
- [ ] **Provisionamento**: análise de tempo entre criação da clínica e criação do marker
