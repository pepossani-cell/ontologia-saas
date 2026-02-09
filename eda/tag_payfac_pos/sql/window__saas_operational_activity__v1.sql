-- Janela móvel (7d/15d/30d) — atividade operacional SaaS via TIME_SLOTS + PATIENTS
--
-- Motivação:
--   O módulo de negociação/POS pode ser subutilizado. Para inferir se a clínica está "viva"
--   no SaaS (operando), usamos proxies operacionais:
--   - agenda: TIME_SLOTS (event_kind='appointment') pelo start_date na janela
--   - cadastro: PATIENTS criados na janela (preferindo não-import)
--
-- Guardrails:
-- - TIME_SLOTS tem `birthday/blocked` e datas sentinela -> filtrar `event_kind='appointment'`
-- - TIME_SLOTS: usar `start_date` (não `created_at`) para evitar confundir importação histórica
-- - PATIENTS: excluir `creation_source='csv_upload'` (import) para reduzir ruído
--
WITH params AS (
  SELECT
    window_end,
    window_days,
    DATEADD('day', -window_days, window_end)::DATE AS window_start
  FROM (
    SELECT * FROM VALUES
      (CURRENT_DATE()::DATE, 7::NUMBER),
      (CURRENT_DATE()::DATE, 15::NUMBER),
      (CURRENT_DATE()::DATE, 30::NUMBER)
  ) v(window_end, window_days)
),

-- espelha o mínimo do `queries/origin/source_dash_time_slots.sql` (timezone -3)
time_slots_norm AS (
  SELECT
    t.clinic_id,
    t.patient_id,
    t.event_kind,
    t.status,
    t.discarded_at,
    DATEADD('hour', -3, t.start_date) AS time_slot_start_date_at,
    DATEADD('hour', -3, t.created_at) AS time_slot_created_at
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  WHERE t.clinic_id IS NOT NULL
),

time_slots_window AS (
  SELECT
    ts.clinic_id,
    p.window_days,
    COUNT(*)::NUMBER AS time_slots_appointments_cnt_window,
    COUNT(DISTINCT ts.patient_id)::NUMBER AS time_slots_distinct_patients_cnt_window
  FROM time_slots_norm ts
  CROSS JOIN params p
  WHERE ts.event_kind = 'appointment'
    AND ts.discarded_at IS NULL
    AND ts.status IN ('confirmed', 'pending')
    AND ts.time_slot_start_date_at IS NOT NULL
    -- janela pela data do atendimento (start_date), não pela criação
    AND ts.time_slot_start_date_at::DATE BETWEEN p.window_start AND p.window_end
  GROUP BY 1, 2
),

-- espelha o mínimo do `queries/origin/source_dash_patients.sql` (timezone -3)
patients_norm AS (
  SELECT
    p.clinic_id,
    DATEADD('hour', -3, p.created_at) AS patient_created_at,
    p.creation_source,
    p.discarded_at
  FROM CAPIM_DATA.DASH_PRODUCTION.PATIENTS p
  WHERE p.clinic_id IS NOT NULL
),

patients_window AS (
  SELECT
    pn.clinic_id,
    p.window_days,
    COUNT(*)::NUMBER AS patients_created_cnt_window,
    COUNT_IF(pn.creation_source = 'csv_upload')::NUMBER AS patients_created_import_cnt_window
  FROM patients_norm pn
  CROSS JOIN params p
  WHERE pn.discarded_at IS NULL
    AND pn.patient_created_at IS NOT NULL
    AND pn.patient_created_at::DATE BETWEEN p.window_start AND p.window_end
    -- "operacional" = preferir não-import (mantemos contagem de import separada)
  GROUP BY 1, 2
),

universe AS (
  SELECT clinic_id FROM time_slots_window
  UNION
  SELECT clinic_id FROM patients_window
)

SELECT
  u.clinic_id,
  p.window_end,
  p.window_days,
  COALESCE(ts.time_slots_appointments_cnt_window, 0) AS time_slots_appointments_cnt_window,
  COALESCE(ts.time_slots_distinct_patients_cnt_window, 0) AS time_slots_distinct_patients_cnt_window,
  COALESCE(pw.patients_created_cnt_window, 0) AS patients_created_cnt_window,
  COALESCE(pw.patients_created_import_cnt_window, 0) AS patients_created_import_cnt_window,
  -- proxy "clínica viva no SaaS": tem appointments na janela (preferido) ou criou pacientes não-import
  IFF(
    COALESCE(ts.time_slots_appointments_cnt_window, 0) > 0
    OR (COALESCE(pw.patients_created_cnt_window, 0) - COALESCE(pw.patients_created_import_cnt_window, 0)) > 0,
    TRUE,
    FALSE
  ) AS saas_alive_window
FROM universe u
CROSS JOIN params p
LEFT JOIN time_slots_window ts
  ON ts.clinic_id = u.clinic_id
 AND ts.window_days = p.window_days
LEFT JOIN patients_window pw
  ON pw.clinic_id = u.clinic_id
 AND pw.window_days = p.window_days
ORDER BY u.clinic_id, p.window_days;

