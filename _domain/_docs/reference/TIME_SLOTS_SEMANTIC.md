---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: TIME_SLOTS
domain: AGENDA
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2022-07-28"
  end: "2026-01-29"
  status: ACTIVE
total_records: 16662406

direct_dependencies:
  - PATIENTS          # patient_id
  - USERS             # user_id
  - CLINICS           # clinic_id
  - DEALS             # deal_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents:
  - PROCEDURES        # via time_slot_id (esparso!)

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - sentinel_dates          # Datas 0001-... e 8888-... em start_date/end_date
  - duration_anomalies      # Duração negativa ou absurdamente alta
  - attended_tri_state      # attended é NULL (não informado), não assumir FALSE
  - import_spikes           # Picos de criação indicam migração de sistemas legados
  - event_kind_distortion   # Birthday automático distorce métricas de ocupação
  - timezone_normalization   # source_dash_time_slots.sql aplica -3h

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/TIME_SLOTS.md"
drill_down_triggers:
  - "heurística de remarcação (reschedule)"
  - "detecção robusta de importação em massa"
  - "distribuição de volume por clínica/dia"
  - "drift temporal detalhado por event_kind"
---

# TIME_SLOTS

> **Entidade central de agenda.** Registra consultas (`appointment`), aniversários (`birthday`) e bloqueios (`blocked`).

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `time_slots` |
| Query canônica | `queries/origin/source_dash_time_slots.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por `id`
- **Tipos de Evento (`event_kind`)**:
  - `appointment`: Consulta agendada (atendimento real).
  - `birthday`: Automático (calendário do paciente). Distorce volumetria se não filtrado.
  - `blocked`: Bloqueio de horário.
- **Status e Presença**:
  - `status`: `confirmed`, `pending`, `canceled`.
  - `attended`: `TRUE` (compareceu), `FALSE` (no-show), `NULL` (não informado). **~88% NULL**.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `start_date` | TIMESTAMP | Y | ~0% | Início do evento (ver sentinelas) |
| `end_date` | TIMESTAMP | Y | ~0% | Fim do evento (ver sentinelas) |
| `event_kind` | TEXT | Y | 0% | `appointment`, `birthday`, `blocked` |
| `status` | TEXT | Y | 0% | `confirmed`, `pending`, `canceled` |
| `attended` | BOOLEAN | Y | **87.6%** | Proxy de comparecimento clínica |
| `patient_id` | NUMBER | Y | 6.4% | FK para paciente |
| `user_id` | NUMBER | Y | 43.7% | FK para profissional (esparso) |
| `clinic_id` | NUMBER | Y | 0% | FK para clínica |

---

## Armadilhas / Guardrails

> [!CAUTION]
> **SEMPRE segmentar importado vs natural:**
> Dados migrados de outros sistemas geram picos falsos. Use a heurística de `created_at` vs `start_date`.

> [!WARNING]
> **Datas Sentinela:**
> `start_date` e `end_date` possuem valores `0001-...` ou `8888-...`. Filtrar antes de cálculos.

> [!WARNING]
> **Distorção por Aniversários:**
> Dezembro concentra ~80% de `event_kind = 'birthday'`. Para métricas de ocupação/produtividade, **filtrar sempre** `event_kind = 'appointment'`.

> [!WARNING]
> **Duração:**
> Existem durações negativas ou inconsistentes. Validar `end_date > start_date`.

---

## Distribuição de STATUS e EVENT_KIND

| Status | Share | | Event Kind | Share |
|--------|-------|-|------------|-------|
| confirmed | 70% | | appointment | 54% |
| pending | 24% | | birthday | 44% |
| canceled | 6% | | blocked | 2.6% |

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de registros | ~16.6M |
| Período | 2022-07-28 → 2026-01-29 |
| Nulls em `patient_id` | 6.42% |
| Nulls em `attended` | 87.60% |
| Nulls em `user_id` | 43.67% |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação inicial via Snowflake. Janelas temporais e stats confirmados. |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [TIME_SLOTS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/TIME_SLOTS.md).

Consulte o original se você precisar:
- [ ] **Heurística de remarcação (reschedule)**: critérios v1 de candidatos
- [ ] **Detecção robusta de importação**: SQL para cálculo de robust_z (Z-score por clínica)
- [ ] **Distribuições por faixa**: centis de slots por dia para definir cortes de outliers
- [ ] **Queries de auditoria (SQL inline)**: para reproduzir as análises sugeridas
