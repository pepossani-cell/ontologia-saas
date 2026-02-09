# AVAILABILITIES

Fonte: `capim_data.DASH_PRODUCTION.availabilities`
Query canonica: `queries/origin/dash_production_availabilities.sql`

## O que e
Config de disponibilidade (restricoes de agendamento) por usuario/clinica.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `availability_id`.
- **Chave primaria**: `availability_id` (origem: `availabilities.id`).
- **Relacionamentos**:
  - `clinic_id`
  - `user_id`
- **Timestamps**:
  - `created_at`, `updated_at`
- **Campos de janela**:
  - `min_hours_in_advance`, `max_hours_in_advance` (horas de antecedencia).
- **Dimensao de dia/horario**:
  - nao esta em `AVAILABILITIES`; aparece em `DASH_PRODUCTION.WORKING_INTERVALS` (campos `weekday`, `start_time`, `end_time`).

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| MAX_HOURS_IN_ADVANCE | NUMBER | YES | 2 |
| MIN_HOURS_IN_ADVANCE | NUMBER | YES | 3 |
| CLINIC_ID | NUMBER | YES | 4 |
| USER_ID | NUMBER | YES | 5 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 6 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 7 |
| STATUS | TEXT | YES | 8 |

## Visao geral
- linhas: **72.128** (ids distintos = **72.128**)
- clinicas distintas: **45.487**
- janela `created_at`: **2023-01-06** -> **2026-01-21**
- janela `updated_at`: **2023-01-06** -> **2026-01-21**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| max_hours_in_advance | 0 | 0,00 |
| min_hours_in_advance | 0 | 0,00 |
| clinic_id | 0 | 0,00 |
| user_id | 0 | 0,00 |
| status | 0 | 0,00 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |

## Dominios (TEXT)
### STATUS
| VALUE | CNT |
|---|---|
| draft | 65.669 |
| active | 4.903 |
| deactivated | 1.556 |

## Relacao com WORKING_INTERVALS
- `WORKING_INTERVALS.availability_id` referencia `availabilities.id`.
- Query canonica de intervals: `queries/origin/dash_production_working_intervals.sql`.
- Cobertura: **8,02%** das availabilities tem ao menos 1 working interval (**5.782** de 72.128).
- `weekday` usa valores em ingles (monday...sunday).
- `start_time`/`end_time` variam de **00:00** a **23:59**.
 
## Relacao com TIME_SLOTS (via WORKING_INTERVALS)
- Match por `clinic_id`, `user_id`, `weekday` e janela de horario.
- Resultado: **11,00%** dos `time_slots` caem dentro de um `working_interval`.
- Observacao: relacao inferida por regra, nao por FK.

## Valores (janela de antecedencia)
- `min_hours_in_advance`: min **0**, max **312**
- `max_hours_in_advance`: min **24**, max **23.976**

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2023-01-01 | 5.490 |
| 2023-02-01 | 393 |
| 2023-03-01 | 501 |
| 2023-04-01 | 1.100 |
| 2023-05-01 | 1.402 |
| 2023-06-01 | 949 |
| 2023-07-01 | 1.410 |
| 2023-08-01 | 1.507 |
| 2023-09-01 | 1.426 |
| 2023-10-01 | 1.575 |
| 2023-11-01 | 1.699 |
| 2023-12-01 | 1.058 |
| 2024-01-01 | 1.956 |
| 2024-02-01 | 1.703 |
| 2024-03-01 | 1.808 |
| 2024-04-01 | 1.994 |
| 2024-05-01 | 1.937 |
| 2024-06-01 | 1.911 |
| 2024-07-01 | 2.383 |
| 2024-08-01 | 2.356 |
| 2024-09-01 | 2.322 |
| 2024-10-01 | 2.019 |
| 2024-11-01 | 2.316 |
| 2024-12-01 | 1.465 |
| 2025-01-01 | 2.837 |
| 2025-02-01 | 2.730 |
| 2025-03-01 | 2.785 |
| 2025-04-01 | 2.666 |
| 2025-05-01 | 2.499 |
| 2025-06-01 | 2.147 |
| 2025-07-01 | 2.043 |
| 2025-08-01 | 2.074 |
| 2025-09-01 | 2.202 |
| 2025-10-01 | 1.990 |
| 2025-11-01 | 2.404 |
| 2025-12-01 | 1.482 |
| 2026-01-01 | 1.589 |
