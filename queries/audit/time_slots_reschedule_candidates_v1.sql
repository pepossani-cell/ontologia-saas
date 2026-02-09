/*
  TIME_SLOTS — inferência de "remarcação" (candidatos) v1

  Contexto:
  - Não existe um "reschedule_id" explícito na tabela TIME_SLOTS.
  - Esta query propõe uma heurística operacional para inferir quando uma consulta foi remarcada,
    usando apenas TIME_SLOTS.

  Heurística v1 (apenas event_kind='appointment'):
  - Para cada slot cancelado:
    - usa `updated_at` como proxy de "momento do cancelamento";
    - procura um novo slot (pending/confirmed) para o MESMO (clinic_id, patient_id)
      criado até 7 dias após o cancelamento,
      e com start_date próximo ao start_date original ([-3, +60] dias).
  - Seleciona o primeiro candidato por slot cancelado.

  Output:
  - métricas mensais (cohort_month do slot cancelado).

  Observação:
  - Query single-statement (compatível com runners baseados em pandas.read_sql).
*/

WITH base AS (
  SELECT
    id,
    clinic_id,
    patient_id,
    created_at,
    updated_at,
    start_date,
    end_date,
    status,
    event_kind
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS
  WHERE created_at IS NOT NULL
    AND clinic_id IS NOT NULL
    AND patient_id IS NOT NULL
    AND event_kind = 'appointment'
),
canceled AS (
  SELECT
    *,
    updated_at AS canceled_at_proxy
  FROM base
  WHERE status = 'canceled'
    AND updated_at IS NOT NULL
),
new_slots AS (
  SELECT *
  FROM base
  WHERE status IN ('pending', 'confirmed')
),
matched AS (
  SELECT
    c.id AS canceled_time_slot_id,
    c.clinic_id,
    c.patient_id,
    c.created_at AS canceled_created_at,
    c.canceled_at_proxy,
    c.start_date AS canceled_start_date,

    n.id AS next_time_slot_id,
    n.created_at AS next_created_at,
    n.start_date AS next_start_date,

    DATEDIFF('hour', c.canceled_at_proxy, n.created_at) AS hours_to_new_created,
    DATEDIFF('day', c.start_date, n.start_date) AS delta_start_days
  FROM canceled c
  JOIN new_slots n
    ON n.clinic_id = c.clinic_id
   AND n.patient_id = c.patient_id
   AND n.created_at >= c.canceled_at_proxy
   AND n.created_at <= DATEADD('day', 7, c.canceled_at_proxy)
   AND n.start_date >= DATEADD('day', -3, c.start_date)
   AND n.start_date <= DATEADD('day', 60, c.start_date)
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY c.id
    ORDER BY n.created_at ASC, ABS(DATEDIFF('day', c.start_date, n.start_date)) ASC, n.id
  ) = 1
),
monthly AS (
  SELECT
    DATE_TRUNC('month', c.canceled_at_proxy)::DATE AS cohort_month,
    COUNT(*)::NUMBER AS canceled_appointments,
    COUNT(m.canceled_time_slot_id)::NUMBER AS reschedule_candidates,
    DIV0(COUNT(m.canceled_time_slot_id), COUNT(*)) AS share_reschedule_candidates,
    APPROX_PERCENTILE(m.hours_to_new_created, 0.50)::FLOAT AS p50_hours_to_new_created,
    APPROX_PERCENTILE(m.hours_to_new_created, 0.90)::FLOAT AS p90_hours_to_new_created,
    APPROX_PERCENTILE(m.delta_start_days, 0.50)::FLOAT AS p50_delta_start_days,
    APPROX_PERCENTILE(m.delta_start_days, 0.90)::FLOAT AS p90_delta_start_days
  FROM canceled c
  LEFT JOIN matched m
    ON m.canceled_time_slot_id = c.id
  GROUP BY 1
)
SELECT *
FROM monthly
ORDER BY cohort_month;

