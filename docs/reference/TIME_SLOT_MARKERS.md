# TIME_SLOT_MARKERS

Fonte: `capim_data.DASH_PRODUCTION.time_slot_markers`
Query canonica: `queries/origin/dash_production_time_slot_markers.sql`

## O que e
Vinculos entre eventos de agenda (`time_slots`) e marcadores (`markers`).

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `time_slot_marker_id`.
- **Chave primaria**: `time_slot_marker_id` (origem: `time_slot_markers.id`).
- **Relacionamentos**:
  - `time_slot_id`
  - `marker_id`
- **Timestamps**:
  - `created_at`, `updated_at`
- **Cardinalidade**:
  - um `time_slot` pode ter **multiplos** markers.
  - um `marker` pode ser usado em **multiplos** slots.

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| TIME_SLOT_ID | NUMBER | YES | 2 |
| MARKER_ID | NUMBER | YES | 3 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 4 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 5 |

## Visao geral
- linhas: **913.103** (ids distintos = **913.103**)
- janela `created_at`: **2024-09-09** -> **2026-01-21**
- janela `updated_at`: **2024-09-09** -> **2026-01-21**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| time_slot_id | 0 | 0,00 |
| marker_id | 0 | 0,00 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |

## Observacoes
- cobertura: **5,00%** dos `time_slots` possuem ao menos um marker (834.238 de 16.687.474).
- multi-marcacao: **8,40%** dos `time_slots` marcados tem mais de um marker.
