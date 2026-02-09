-- diagnostics__ceo__payfac_deactivated_saas_signals_temporal_v2.sql
-- Categoria: diagnostics
-- Descrição: Sinais SaaS temporalizados para clínicas Payfac desativadas vs retidas
--
-- Ideia:
-- Medir sinais operacionais SaaS (TIME_SLOTS/PATIENTS) em dois "as-of" por clínica:
-- - at_last_payfac: janela de 30d terminando no fim (domingo) da última semana Payfac da clínica
-- - at_now: janela de 30d terminando no fim (domingo) da última semana observada no Payfac (global)
--
-- Segmentos (Payfac):
-- - retained_payfac: transacionou na última semana observada (global)
-- - deactivated_payfac: NÃO transacionou na última semana observada (global)
--
-- Censura (comparabilidade):
-- - Exclui clínicas muito recentes no Payfac: exige >= 3 semanas observáveis desde a 1ª transação (W0..W3)
--
-- Fontes:
-- - Payfac: CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS (status='processed')
-- - SaaS operacional: CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS + PATIENTS (timezone -3; ver window__saas_operational_activity__v1.sql)
--
WITH
payfac_dedup AS (
  SELECT
    t.PAYFAC_TRANSACTION_ID,
    t.CLINIC_ID,
    t.PAYFAC_TRANSACTION_CREATED_AT,
    t.PAYFAC_TRANSACTION_DATE,
    t.STATUS
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS t
  WHERE t.CLINIC_ID IS NOT NULL
    AND t.PAYFAC_TRANSACTION_DATE IS NOT NULL
    AND t.STATUS = 'processed'
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY t.PAYFAC_TRANSACTION_ID
    ORDER BY t.PAYFAC_TRANSACTION_CREATED_AT DESC
  ) = 1
),

payfac_last_week AS (
  SELECT
    MAX(DATE_TRUNC('week', PAYFAC_TRANSACTION_DATE)::DATE) AS last_week_start,
    DATEADD('day', 6, MAX(DATE_TRUNC('week', PAYFAC_TRANSACTION_DATE)::DATE)) AS last_week_end
  FROM payfac_dedup
),

first_tx AS (
  SELECT
    CLINIC_ID,
    MIN(PAYFAC_TRANSACTION_DATE)::DATE AS first_tx_date
  FROM payfac_dedup
  GROUP BY 1
),

clinic_payfac_rollup AS (
  SELECT
    p.CLINIC_ID,
    DATE_TRUNC('week', f.first_tx_date)::DATE AS first_tx_week_start,
    MAX(DATE_TRUNC('week', p.PAYFAC_TRANSACTION_DATE)::DATE) AS last_payfac_week_start
  FROM payfac_dedup p
  JOIN first_tx f
    ON f.CLINIC_ID = p.CLINIC_ID
  GROUP BY 1,2
),

universe AS (
  SELECT
    r.clinic_id,
    r.first_tx_week_start,
    r.last_payfac_week_start,
    DATEADD('day', 6, r.last_payfac_week_start) AS last_payfac_week_end,
    lw.last_week_start AS global_last_week_start,
    lw.last_week_end AS global_last_week_end,
    DATEDIFF('week', r.first_tx_week_start, lw.last_week_start)::NUMBER AS weeks_observable,
    IFF(DATEDIFF('week', r.first_tx_week_start, lw.last_week_start) >= 3, 1, 0) AS is_eligible,
    IFF(r.last_payfac_week_start = lw.last_week_start, 1, 0) AS is_active_last_week,
    DATEDIFF('week', r.last_payfac_week_start, lw.last_week_start)::NUMBER AS deactivated_age_weeks,
    CASE
      WHEN IFF(DATEDIFF('week', r.first_tx_week_start, lw.last_week_start) >= 3, 1, 0) = 0 THEN 'censored_recent'
      WHEN r.last_payfac_week_start = lw.last_week_start THEN 'retained_payfac'
      ELSE 'deactivated_payfac'
    END AS segment
  FROM clinic_payfac_rollup r
  CROSS JOIN payfac_last_week lw
  WHERE IFF(DATEDIFF('week', r.first_tx_week_start, lw.last_week_start) >= 3, 1, 0) = 1
),

windows AS (
  SELECT
    u.*,
    -- 30d até o fim da última semana Payfac da clínica
    DATEADD('day', -30, u.last_payfac_week_end)::DATE AS at_last_payfac_window_start,
    u.last_payfac_week_end::DATE AS at_last_payfac_window_end,
    -- 30d até o fim da última semana Payfac global
    DATEADD('day', -30, u.global_last_week_end)::DATE AS at_now_window_start,
    u.global_last_week_end::DATE AS at_now_window_end
  FROM universe u
  WHERE segment IN ('retained_payfac', 'deactivated_payfac')
),

overall_bounds AS (
  SELECT
    MIN(at_last_payfac_window_start) AS min_start,
    MAX(at_now_window_end) AS max_end
  FROM windows
),

time_slots_norm AS (
  SELECT
    t.clinic_id,
    t.patient_id,
    t.event_kind,
    t.status,
    t.discarded_at,
    DATEADD('hour', -3, t.start_date) AS time_slot_start_date_at
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  JOIN windows w
    ON w.clinic_id = t.clinic_id
  JOIN overall_bounds b
    ON 1=1
  WHERE t.clinic_id IS NOT NULL
    AND t.start_date IS NOT NULL
    AND DATEADD('hour', -3, t.start_date)::DATE BETWEEN b.min_start AND b.max_end
),

time_slots_agg AS (
  SELECT
    w.segment,
    w.clinic_id,
    -- at_last_payfac
    COUNT_IF(
      ts.event_kind = 'appointment'
      AND ts.discarded_at IS NULL
      AND ts.status IN ('confirmed', 'pending')
      AND ts.time_slot_start_date_at::DATE BETWEEN w.at_last_payfac_window_start AND w.at_last_payfac_window_end
    )::NUMBER AS appt_cnt_30d_at_last_payfac,
    COUNT(DISTINCT IFF(
      ts.event_kind = 'appointment'
      AND ts.discarded_at IS NULL
      AND ts.status IN ('confirmed', 'pending')
      AND ts.time_slot_start_date_at::DATE BETWEEN w.at_last_payfac_window_start AND w.at_last_payfac_window_end,
      ts.patient_id,
      NULL
    ))::NUMBER AS appt_distinct_patients_30d_at_last_payfac,
    -- at_now
    COUNT_IF(
      ts.event_kind = 'appointment'
      AND ts.discarded_at IS NULL
      AND ts.status IN ('confirmed', 'pending')
      AND ts.time_slot_start_date_at::DATE BETWEEN w.at_now_window_start AND w.at_now_window_end
    )::NUMBER AS appt_cnt_30d_at_now,
    COUNT(DISTINCT IFF(
      ts.event_kind = 'appointment'
      AND ts.discarded_at IS NULL
      AND ts.status IN ('confirmed', 'pending')
      AND ts.time_slot_start_date_at::DATE BETWEEN w.at_now_window_start AND w.at_now_window_end,
      ts.patient_id,
      NULL
    ))::NUMBER AS appt_distinct_patients_30d_at_now
  FROM windows w
  LEFT JOIN time_slots_norm ts
    ON ts.clinic_id = w.clinic_id
  GROUP BY 1,2
),

patients_norm AS (
  SELECT
    p.clinic_id,
    DATEADD('hour', -3, p.created_at) AS patient_created_at,
    p.creation_source,
    p.discarded_at
  FROM CAPIM_DATA.DASH_PRODUCTION.PATIENTS p
  JOIN windows w
    ON w.clinic_id = p.clinic_id
  JOIN overall_bounds b
    ON 1=1
  WHERE p.clinic_id IS NOT NULL
    AND p.created_at IS NOT NULL
    AND DATEADD('hour', -3, p.created_at)::DATE BETWEEN b.min_start AND b.max_end
),

patients_agg AS (
  SELECT
    w.segment,
    w.clinic_id,
    -- at_last_payfac
    COUNT_IF(
      pn.discarded_at IS NULL
      AND pn.patient_created_at::DATE BETWEEN w.at_last_payfac_window_start AND w.at_last_payfac_window_end
    )::NUMBER AS patients_created_cnt_30d_at_last_payfac,
    COUNT_IF(
      pn.discarded_at IS NULL
      AND pn.patient_created_at::DATE BETWEEN w.at_last_payfac_window_start AND w.at_last_payfac_window_end
      AND pn.creation_source = 'csv_upload'
    )::NUMBER AS patients_created_import_cnt_30d_at_last_payfac,
    -- at_now
    COUNT_IF(
      pn.discarded_at IS NULL
      AND pn.patient_created_at::DATE BETWEEN w.at_now_window_start AND w.at_now_window_end
    )::NUMBER AS patients_created_cnt_30d_at_now,
    COUNT_IF(
      pn.discarded_at IS NULL
      AND pn.patient_created_at::DATE BETWEEN w.at_now_window_start AND w.at_now_window_end
      AND pn.creation_source = 'csv_upload'
    )::NUMBER AS patients_created_import_cnt_30d_at_now
  FROM windows w
  LEFT JOIN patients_norm pn
    ON pn.clinic_id = w.clinic_id
  GROUP BY 1,2
),

features AS (
  SELECT
    w.segment,
    w.clinic_id,
    w.last_payfac_week_start,
    w.last_payfac_week_end,
    w.global_last_week_start,
    w.global_last_week_end,
    w.deactivated_age_weeks,

    COALESCE(ts.appt_cnt_30d_at_last_payfac, 0)::NUMBER AS appt_cnt_30d_at_last_payfac,
    COALESCE(ts.appt_cnt_30d_at_now, 0)::NUMBER AS appt_cnt_30d_at_now,
    COALESCE(ts.appt_distinct_patients_30d_at_last_payfac, 0)::NUMBER AS appt_distinct_patients_30d_at_last_payfac,
    COALESCE(ts.appt_distinct_patients_30d_at_now, 0)::NUMBER AS appt_distinct_patients_30d_at_now,

    COALESCE(pa.patients_created_cnt_30d_at_last_payfac, 0)::NUMBER AS patients_created_cnt_30d_at_last_payfac,
    COALESCE(pa.patients_created_import_cnt_30d_at_last_payfac, 0)::NUMBER AS patients_created_import_cnt_30d_at_last_payfac,
    (COALESCE(pa.patients_created_cnt_30d_at_last_payfac, 0) - COALESCE(pa.patients_created_import_cnt_30d_at_last_payfac, 0))::NUMBER
      AS patients_created_non_import_cnt_30d_at_last_payfac,

    COALESCE(pa.patients_created_cnt_30d_at_now, 0)::NUMBER AS patients_created_cnt_30d_at_now,
    COALESCE(pa.patients_created_import_cnt_30d_at_now, 0)::NUMBER AS patients_created_import_cnt_30d_at_now,
    (COALESCE(pa.patients_created_cnt_30d_at_now, 0) - COALESCE(pa.patients_created_import_cnt_30d_at_now, 0))::NUMBER
      AS patients_created_non_import_cnt_30d_at_now,

    IFF(
      COALESCE(ts.appt_cnt_30d_at_last_payfac, 0) > 0
      OR ((COALESCE(pa.patients_created_cnt_30d_at_last_payfac, 0) - COALESCE(pa.patients_created_import_cnt_30d_at_last_payfac, 0)) > 0),
      TRUE,
      FALSE
    ) AS saas_alive_30d_at_last_payfac,
    IFF(
      COALESCE(ts.appt_cnt_30d_at_now, 0) > 0
      OR ((COALESCE(pa.patients_created_cnt_30d_at_now, 0) - COALESCE(pa.patients_created_import_cnt_30d_at_now, 0)) > 0),
      TRUE,
      FALSE
    ) AS saas_alive_30d_at_now
  FROM windows w
  LEFT JOIN time_slots_agg ts
    ON ts.segment = w.segment
   AND ts.clinic_id = w.clinic_id
  LEFT JOIN patients_agg pa
    ON pa.segment = w.segment
   AND pa.clinic_id = w.clinic_id
),

segment_summary AS (
  SELECT
    'segment_summary'::TEXT AS section,
    segment,
    COUNT(*)::NUMBER AS clinics,

    ROUND(100 * AVG(IFF(saas_alive_30d_at_last_payfac = TRUE, 1, 0)), 2) AS pct_saas_alive_30d_at_last_payfac,
    ROUND(100 * AVG(IFF(saas_alive_30d_at_now = TRUE, 1, 0)), 2) AS pct_saas_alive_30d_at_now,

    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY appt_cnt_30d_at_last_payfac) AS appt_cnt_30d_at_last_payfac_p50,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY appt_cnt_30d_at_now) AS appt_cnt_30d_at_now_p50,

    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY patients_created_non_import_cnt_30d_at_last_payfac) AS patients_non_import_30d_at_last_payfac_p50,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY patients_created_non_import_cnt_30d_at_now) AS patients_non_import_30d_at_now_p50,

    -- deltas (now - last_payfac) — em retidas tende a ser 0 porque os "as-of" são iguais
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY (appt_cnt_30d_at_now - appt_cnt_30d_at_last_payfac)) AS appt_cnt_30d_delta_p50,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY (patients_created_non_import_cnt_30d_at_now - patients_created_non_import_cnt_30d_at_last_payfac)) AS patients_non_import_30d_delta_p50,

    MIN(global_last_week_start) AS global_last_week_start,
    MIN(global_last_week_end) AS global_last_week_end
  FROM features
  GROUP BY 1,2
),

clinic_drilldown AS (
  SELECT
    'clinic_drilldown'::TEXT AS section,
    segment,
    clinic_id,
    deactivated_age_weeks,
    last_payfac_week_start,
    last_payfac_week_end,
    global_last_week_start,
    global_last_week_end,
    appt_cnt_30d_at_last_payfac,
    appt_cnt_30d_at_now,
    patients_created_non_import_cnt_30d_at_last_payfac,
    patients_created_non_import_cnt_30d_at_now,
    saas_alive_30d_at_last_payfac,
    saas_alive_30d_at_now
  FROM features
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY segment
    ORDER BY deactivated_age_weeks DESC NULLS LAST, clinic_id
  ) <= 200
),

out_segment_summary AS (
  SELECT
    section,
    segment,
    NULL::NUMBER AS clinic_id,
    NULL::NUMBER AS deactivated_age_weeks,
    NULL::DATE AS last_payfac_week_start,
    NULL::DATE AS last_payfac_week_end,
    global_last_week_start,
    global_last_week_end,
    clinics,
    pct_saas_alive_30d_at_last_payfac,
    pct_saas_alive_30d_at_now,
    appt_cnt_30d_at_last_payfac_p50,
    appt_cnt_30d_at_now_p50,
    patients_non_import_30d_at_last_payfac_p50,
    patients_non_import_30d_at_now_p50,
    appt_cnt_30d_delta_p50,
    patients_non_import_30d_delta_p50,
    NULL::NUMBER AS appt_cnt_30d_at_last_payfac,
    NULL::NUMBER AS appt_cnt_30d_at_now,
    NULL::NUMBER AS patients_created_non_import_cnt_30d_at_last_payfac,
    NULL::NUMBER AS patients_created_non_import_cnt_30d_at_now,
    NULL::BOOLEAN AS saas_alive_30d_at_last_payfac,
    NULL::BOOLEAN AS saas_alive_30d_at_now
  FROM segment_summary
),

out_clinic_drilldown AS (
  SELECT
    section,
    segment,
    clinic_id,
    deactivated_age_weeks,
    last_payfac_week_start,
    last_payfac_week_end,
    global_last_week_start,
    global_last_week_end,
    NULL::NUMBER AS clinics,
    NULL::NUMBER AS pct_saas_alive_30d_at_last_payfac,
    NULL::NUMBER AS pct_saas_alive_30d_at_now,
    NULL::NUMBER AS appt_cnt_30d_at_last_payfac_p50,
    NULL::NUMBER AS appt_cnt_30d_at_now_p50,
    NULL::NUMBER AS patients_non_import_30d_at_last_payfac_p50,
    NULL::NUMBER AS patients_non_import_30d_at_now_p50,
    NULL::NUMBER AS appt_cnt_30d_delta_p50,
    NULL::NUMBER AS patients_non_import_30d_delta_p50,
    appt_cnt_30d_at_last_payfac,
    appt_cnt_30d_at_now,
    patients_created_non_import_cnt_30d_at_last_payfac,
    patients_created_non_import_cnt_30d_at_now,
    saas_alive_30d_at_last_payfac,
    saas_alive_30d_at_now
  FROM clinic_drilldown
)

SELECT * FROM out_segment_summary
UNION ALL
SELECT * FROM out_clinic_drilldown
ORDER BY section, segment, clinic_id
;

