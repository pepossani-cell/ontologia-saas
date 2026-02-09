-- diagnostics__ceo__payfac_deactivated_saas_signals_temporal_v3.sql
-- Categoria: diagnostics
-- Descrição: Sinais SaaS temporalizados (distribuição + buckets por idade da desativação) — Payfac desativadas vs retidas
--
-- Saída (2 seções):
-- - section='segment_dist': p25/p50/p75 por segmento (retained_payfac vs deactivated_payfac), em dois tempos:
--     - janela 30d no último Payfac da clínica
--     - janela 30d agora (fim da última semana Payfac global)
-- - section='deactivated_age_buckets': mesma ideia, mas apenas para desativadas, segmentado por idade (semanas desde o último Payfac)
--
-- Guardrail de censura:
-- - mantém apenas clínicas com >= 3 semanas observáveis desde a 1ª transação (W0..W3)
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
    DATEADD('day', -30, u.last_payfac_week_end)::DATE AS at_last_payfac_window_start,
    u.last_payfac_week_end::DATE AS at_last_payfac_window_end,
    DATEADD('day', -30, u.global_last_week_end)::DATE AS at_now_window_start,
    u.global_last_week_end::DATE AS at_now_window_end,
    IFF(u.deactivated_age_weeks <= 4, '01_1-4w',
      IFF(u.deactivated_age_weeks <= 12, '02_5-12w', '03_13w+')
    ) AS deactivated_age_bucket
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
    w.deactivated_age_bucket,
    w.clinic_id,
    COUNT_IF(
      ts.event_kind = 'appointment'
      AND ts.discarded_at IS NULL
      AND ts.status IN ('confirmed', 'pending')
      AND ts.time_slot_start_date_at::DATE BETWEEN w.at_last_payfac_window_start AND w.at_last_payfac_window_end
    )::NUMBER AS appt_cnt_30d_at_last_payfac,
    COUNT_IF(
      ts.event_kind = 'appointment'
      AND ts.discarded_at IS NULL
      AND ts.status IN ('confirmed', 'pending')
      AND ts.time_slot_start_date_at::DATE BETWEEN w.at_now_window_start AND w.at_now_window_end
    )::NUMBER AS appt_cnt_30d_at_now
  FROM windows w
  LEFT JOIN time_slots_norm ts
    ON ts.clinic_id = w.clinic_id
  GROUP BY 1,2,3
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
    w.deactivated_age_bucket,
    w.clinic_id,
    (COUNT_IF(pn.discarded_at IS NULL
      AND pn.patient_created_at::DATE BETWEEN w.at_last_payfac_window_start AND w.at_last_payfac_window_end)
     - COUNT_IF(pn.discarded_at IS NULL
      AND pn.patient_created_at::DATE BETWEEN w.at_last_payfac_window_start AND w.at_last_payfac_window_end
      AND pn.creation_source = 'csv_upload')
    )::NUMBER AS patients_non_import_30d_at_last_payfac,
    (COUNT_IF(pn.discarded_at IS NULL
      AND pn.patient_created_at::DATE BETWEEN w.at_now_window_start AND w.at_now_window_end)
     - COUNT_IF(pn.discarded_at IS NULL
      AND pn.patient_created_at::DATE BETWEEN w.at_now_window_start AND w.at_now_window_end
      AND pn.creation_source = 'csv_upload')
    )::NUMBER AS patients_non_import_30d_at_now
  FROM windows w
  LEFT JOIN patients_norm pn
    ON pn.clinic_id = w.clinic_id
  GROUP BY 1,2,3
),

features AS (
  SELECT
    w.segment,
    w.deactivated_age_bucket,
    w.clinic_id,
    w.deactivated_age_weeks,
    w.last_payfac_week_start,
    w.last_payfac_week_end,
    w.global_last_week_start,
    w.global_last_week_end,
    COALESCE(ts.appt_cnt_30d_at_last_payfac, 0)::NUMBER AS appt_cnt_30d_at_last_payfac,
    COALESCE(ts.appt_cnt_30d_at_now, 0)::NUMBER AS appt_cnt_30d_at_now,
    COALESCE(pa.patients_non_import_30d_at_last_payfac, 0)::NUMBER AS patients_non_import_30d_at_last_payfac,
    COALESCE(pa.patients_non_import_30d_at_now, 0)::NUMBER AS patients_non_import_30d_at_now
  FROM windows w
  LEFT JOIN time_slots_agg ts
    ON ts.segment = w.segment
   AND ts.deactivated_age_bucket = w.deactivated_age_bucket
   AND ts.clinic_id = w.clinic_id
  LEFT JOIN patients_agg pa
    ON pa.segment = w.segment
   AND pa.deactivated_age_bucket = w.deactivated_age_bucket
   AND pa.clinic_id = w.clinic_id
),

segment_dist AS (
  SELECT
    'segment_dist'::TEXT AS section,
    segment,
    NULL::TEXT AS deactivated_age_bucket,
    COUNT(*)::NUMBER AS clinics,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY appt_cnt_30d_at_last_payfac) AS appt_p25_last,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY appt_cnt_30d_at_last_payfac) AS appt_p50_last,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY appt_cnt_30d_at_last_payfac) AS appt_p75_last,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY appt_cnt_30d_at_now) AS appt_p25_now,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY appt_cnt_30d_at_now) AS appt_p50_now,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY appt_cnt_30d_at_now) AS appt_p75_now,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY patients_non_import_30d_at_last_payfac) AS pat_p25_last,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY patients_non_import_30d_at_last_payfac) AS pat_p50_last,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY patients_non_import_30d_at_last_payfac) AS pat_p75_last,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY patients_non_import_30d_at_now) AS pat_p25_now,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY patients_non_import_30d_at_now) AS pat_p50_now,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY patients_non_import_30d_at_now) AS pat_p75_now,
    MIN(global_last_week_start) AS global_last_week_start,
    MIN(global_last_week_end) AS global_last_week_end
  FROM features
  GROUP BY 1,2
),

deactivated_age_buckets AS (
  SELECT
    'deactivated_age_buckets'::TEXT AS section,
    'deactivated_payfac'::TEXT AS segment,
    deactivated_age_bucket,
    COUNT(*)::NUMBER AS clinics,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY appt_cnt_30d_at_last_payfac) AS appt_p25_last,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY appt_cnt_30d_at_last_payfac) AS appt_p50_last,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY appt_cnt_30d_at_last_payfac) AS appt_p75_last,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY appt_cnt_30d_at_now) AS appt_p25_now,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY appt_cnt_30d_at_now) AS appt_p50_now,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY appt_cnt_30d_at_now) AS appt_p75_now,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY patients_non_import_30d_at_last_payfac) AS pat_p25_last,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY patients_non_import_30d_at_last_payfac) AS pat_p50_last,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY patients_non_import_30d_at_last_payfac) AS pat_p75_last,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY patients_non_import_30d_at_now) AS pat_p25_now,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY patients_non_import_30d_at_now) AS pat_p50_now,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY patients_non_import_30d_at_now) AS pat_p75_now,
    MIN(global_last_week_start) AS global_last_week_start,
    MIN(global_last_week_end) AS global_last_week_end
  FROM features
  WHERE segment = 'deactivated_payfac'
  GROUP BY 1,2,3
)

SELECT * FROM segment_dist
UNION ALL
SELECT * FROM deactivated_age_buckets
ORDER BY section, segment, deactivated_age_bucket
;

