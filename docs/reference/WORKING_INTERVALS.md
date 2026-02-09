# WORKING_INTERVALS

Fonte: `capim_data.DASH_PRODUCTION.working_intervals`
Query canonica: `queries/origin/dash_production_working_intervals.sql`

## O que e
Faixas de horario de trabalho (dia da semana + hora inicial/final) vinculadas a `AVAILABILITIES`.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `working_interval_id`.
- **Chave primaria**: `working_interval_id` (origem: `working_intervals.id`).
- **Relacionamentos**:
  - `availability_id` (com `availabilities.id`)
  - `clinic_id`, `user_id`
- **Timestamps**:
  - `created_at`, `updated_at`
- **Horario**:
  - `weekday` (texto em ingles)
  - `start_time` e `end_time` (HH:MM)

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| START_TIME | TEXT | YES | 2 |
| END_TIME | TEXT | YES | 3 |
| WEEKDAY | TEXT | YES | 4 |
| CLINIC_ID | NUMBER | YES | 5 |
| USER_ID | NUMBER | YES | 6 |
| AVAILABILITY_ID | NUMBER | YES | 7 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 8 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 9 |

## Visao geral
- linhas: **30.852** (ids distintos = **30.852**)
- availabilities distintas: **5.782**
- clinicas distintas: **4.124**
- janela `created_at`: **2023-01-06** -> **2026-01-21**
- janela `updated_at`: **2023-01-06** -> **2026-01-21**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| availability_id | 0 | 0,00 |
| weekday | 0 | 0,00 |
| start_time | 0 | 0,00 |
| end_time | 0 | 0,00 |
| clinic_id | 0 | 0,00 |
| user_id | 0 | 0,00 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |

## Dominios (TEXT)
### WEEKDAY
| VALUE | CNT |
|---|---|
| monday | 6.969 |
| tuesday | 5.673 |
| wednesday | 5.205 |
| thursday | 5.015 |
| friday | 4.937 |
| saturday | 2.440 |
| sunday | 613 |

## Valores (horario)
- `start_time`: min **00:00**, max **22:30**
- `end_time`: min **00:01**, max **23:59**

## Relacao com AVAILABILITIES
- `working_intervals.availability_id` referencia `availabilities.id`.
- Cobertura: **8,02%** das availabilities possuem ao menos 1 intervalo (**5.782** de 72.128).

## Relacao com TIME_SLOTS (heuristica)
- Match por `clinic_id`, `user_id`, `weekday` (via `DAYOFWEEKISO`) e janela de horario.
- Resultado: **11,00%** dos `time_slots` caem dentro de um `working_interval`.
- Observacao: relacao inferida por regra, nao por FK.

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2023-01-01 | 216 |
| 2023-02-01 | 95 |
| 2023-03-01 | 91 |
| 2023-04-01 | 90 |
| 2023-05-01 | 149 |
| 2023-06-01 | 59 |
| 2023-07-01 | 190 |
| 2023-08-01 | 149 |
| 2023-09-01 | 180 |
| 2023-10-01 | 192 |
| 2023-11-01 | 507 |
| 2023-12-01 | 241 |
| 2024-01-01 | 738 |
| 2024-02-01 | 654 |
| 2024-03-01 | 1.012 |
| 2024-04-01 | 1.327 |
| 2024-05-01 | 1.182 |
| 2024-06-01 | 1.100 |
| 2024-07-01 | 1.263 |
| 2024-08-01 | 1.103 |
| 2024-09-01 | 1.016 |
| 2024-10-01 | 1.276 |
| 2024-11-01 | 1.315 |
| 2024-12-01 | 921 |
| 2025-01-01 | 1.223 |
| 2025-02-01 | 1.291 |
| 2025-03-01 | 970 |
| 2025-04-01 | 885 |
| 2025-05-01 | 972 |
| 2025-06-01 | 1.113 |
| 2025-07-01 | 1.311 |
| 2025-08-01 | 1.436 |
| 2025-09-01 | 1.549 |
| 2025-10-01 | 1.325 |
| 2025-11-01 | 1.484 |
| 2025-12-01 | 1.325 |
| 2026-01-01 | 902 |
