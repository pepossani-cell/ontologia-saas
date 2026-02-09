-- diagnostics__ceo__payfac_deactivated_saas_signals_v1.sql
-- Categoria: diagnostics
-- Descrição: Sinais SaaS para clínicas Payfac "desativadas" vs "retidas" (sem PII)
--
-- Definições:
-- - Payfac base: CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS (status='processed')
-- - Última semana observada: max DATE_TRUNC('week', payfac_transaction_date) na base Payfac
-- - Elegibilidade (censura): clínicas com >= 3 semanas observáveis desde a 1ª transação (W0..W3)
-- - Segmentos:
--   - retained_payfac: transacionou na última semana observada
--   - deactivated_payfac: NÃO transacionou na última semana observada (mas é elegível)
--
-- Sinais SaaS:
-- - Fonte canônica (sem PII, mas contém colunas com PII que NÃO selecionamos): CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
-- - Proxies operacionais (SaaS "viva"): TIME_SLOTS (appointment) + PATIENTS (criados; separa import)
--   Janela usada: últimos 30 dias até o fim da última semana observada do Payfac.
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

classified AS (
  SELECT
    r.*,
    lw.last_week_start,
    lw.last_week_end,
    DATEDIFF('week', r.first_tx_week_start, lw.last_week_start)::NUMBER AS weeks_observable,
    IFF(DATEDIFF('week', r.first_tx_week_start, lw.last_week_start) >= 3, 1, 0) AS is_eligible,
    IFF(r.last_payfac_week_start = lw.last_week_start, 1, 0) AS is_active_last_week,
    DATEDIFF('week', r.last_payfac_week_start, lw.last_week_start)::NUMBER AS deactivated_age_weeks
  FROM clinic_payfac_rollup r
  CROSS JOIN payfac_last_week lw
),

payfac_segments AS (
  SELECT
    clinic_id,
    last_week_start,
    last_week_end,
    weeks_observable,
    is_active_last_week,
    deactivated_age_weeks,
    CASE
      WHEN is_eligible = 0 THEN 'censored_recent'
      WHEN is_active_last_week = 1 THEN 'retained_payfac'
      ELSE 'deactivated_payfac'
    END AS segment
  FROM classified
),

universe AS (
  SELECT *
  FROM payfac_segments
  WHERE segment IN ('retained_payfac', 'deactivated_payfac')
),

saas_clinics AS (
  SELECT
    c.CLINIC_ID,
    c.BUSINESS_SEGMENTATION,
    c.PRODUCT_SEGMENTATION,
    c.IS_INDEPENDENT_CLINIC,
    c.CLINIC_GROUP_ID,
    c.CLINIC_GROUP,
    c.INTEREST_CATEGORY,

    c.HAS_MANAGEMENT_ENABLED,
    c.HAS_FINANCE_ENABLED,
    c.FINANCE_ENABLED_AT,

    c.IS_SUBSCRIBER,
    c.WAS_SUBSCRIBER,
    c.SUBSCRIPTION_CYCLE_STATUS,
    c.MOST_RECENT_SUBSCRIPTION_STATUS,
    c.CURRENT_SUBSCRIPTION_PLAN_TYPE,
    c.MOST_RECENT_SUBSCRIPTION_START_DATE,
    c.MOST_RECENT_SUBSCRIPTION_END_DATE,
    c.MOST_RECENT_SUBSCRIPTION_CURRENT_PERIOD_STARTED_AT,
    c.MOST_RECENT_SUBSCRIPTION_CURRENT_PERIOD_ENDS_AT,
    c.IS_MOST_RECENT_SUBSCRIPTION_CANCELED,
    c.IS_MOST_RECENT_SUBSCRIPTION_CANCELED_AT_THE_PERIOD_END,
    c.HAS_REQUESTED_CANCELLATION,
    c.CANCELLATION_REQUESTED_ON_CAPIM_DASH_AT,
    c.CANCELLATION_REASON_REPORTED_ON_CAPIM_DASH,

    c.FIRST_ACTIVITY_AT,
    c.LAST_ACTIVITY_AT,
    c.FIRST_DASH_ACTIVITY_AT,
    c.LAST_DASH_ACTIVITY_AT,

    c.HAS_PARTNERSHIP_POS,
    c.HAS_CAPIM_POS,
    c.FIRST_POS_ORDER_CREATED_AT
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS c
),

-- proxies operacionais (30d) — alinhado ao "fim" da última semana observada do Payfac
params AS (
  SELECT
    (SELECT last_week_end FROM payfac_last_week)::DATE AS window_end,
    30::NUMBER AS window_days,
    DATEADD('day', -30, (SELECT last_week_end FROM payfac_last_week))::DATE AS window_start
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
  JOIN universe u
    ON u.clinic_id = t.clinic_id
  WHERE t.clinic_id IS NOT NULL
),

time_slots_30d AS (
  SELECT
    ts.clinic_id,
    COUNT(*)::NUMBER AS saas_appointments_cnt_30d,
    COUNT(DISTINCT ts.patient_id)::NUMBER AS saas_distinct_patients_cnt_30d
  FROM time_slots_norm ts
  CROSS JOIN params p
  WHERE ts.event_kind = 'appointment'
    AND ts.discarded_at IS NULL
    AND ts.status IN ('confirmed', 'pending')
    AND ts.time_slot_start_date_at IS NOT NULL
    AND ts.time_slot_start_date_at::DATE BETWEEN p.window_start AND p.window_end
  GROUP BY 1
),

patients_norm AS (
  SELECT
    p.clinic_id,
    DATEADD('hour', -3, p.created_at) AS patient_created_at,
    p.creation_source,
    p.discarded_at
  FROM CAPIM_DATA.DASH_PRODUCTION.PATIENTS p
  JOIN universe u
    ON u.clinic_id = p.clinic_id
  WHERE p.clinic_id IS NOT NULL
),

patients_30d AS (
  SELECT
    pn.clinic_id,
    COUNT(*)::NUMBER AS saas_patients_created_cnt_30d,
    COUNT_IF(pn.creation_source = 'csv_upload')::NUMBER AS saas_patients_created_import_cnt_30d,
    (COUNT(*) - COUNT_IF(pn.creation_source = 'csv_upload'))::NUMBER AS saas_patients_created_non_import_cnt_30d
  FROM patients_norm pn
  CROSS JOIN params p
  WHERE pn.discarded_at IS NULL
    AND pn.patient_created_at IS NOT NULL
    AND pn.patient_created_at::DATE BETWEEN p.window_start AND p.window_end
  GROUP BY 1
),

features AS (
  SELECT
    u.segment,
    u.clinic_id,
    u.last_week_start,
    u.last_week_end,
    u.deactivated_age_weeks,

    sc.business_segmentation,
    sc.product_segmentation,
    sc.is_independent_clinic,
    sc.clinic_group_id,
    sc.clinic_group,
    sc.interest_category,

    sc.has_management_enabled,
    sc.has_finance_enabled,
    sc.finance_enabled_at,

    sc.is_subscriber,
    sc.was_subscriber,
    IFF(COALESCE(sc.was_subscriber, FALSE) = TRUE AND COALESCE(sc.is_subscriber, FALSE) = FALSE, TRUE, FALSE) AS is_ex_subscriber,
    sc.subscription_cycle_status,
    sc.most_recent_subscription_status,
    sc.current_subscription_plan_type,
    sc.is_most_recent_subscription_canceled,
    sc.is_most_recent_subscription_canceled_at_the_period_end,
    sc.has_requested_cancellation,
    sc.cancellation_requested_on_capim_dash_at,
    sc.cancellation_reason_reported_on_capim_dash,

    sc.first_activity_at,
    sc.last_activity_at,
    sc.first_dash_activity_at,
    sc.last_dash_activity_at,
    DATEDIFF('day', sc.last_activity_at::DATE, u.last_week_end)::NUMBER AS days_since_last_saas_activity,
    DATEDIFF('day', sc.last_dash_activity_at::DATE, u.last_week_end)::NUMBER AS days_since_last_dash_activity,

    sc.has_partnership_pos,
    sc.has_capim_pos,
    sc.first_pos_order_created_at,

    COALESCE(ts.saas_appointments_cnt_30d, 0)::NUMBER AS saas_appointments_cnt_30d,
    COALESCE(ts.saas_distinct_patients_cnt_30d, 0)::NUMBER AS saas_distinct_patients_cnt_30d,
    COALESCE(pt.saas_patients_created_cnt_30d, 0)::NUMBER AS saas_patients_created_cnt_30d,
    COALESCE(pt.saas_patients_created_import_cnt_30d, 0)::NUMBER AS saas_patients_created_import_cnt_30d,
    COALESCE(pt.saas_patients_created_non_import_cnt_30d, 0)::NUMBER AS saas_patients_created_non_import_cnt_30d,
    IFF(
      COALESCE(ts.saas_appointments_cnt_30d, 0) > 0
      OR COALESCE(pt.saas_patients_created_non_import_cnt_30d, 0) > 0,
      TRUE,
      FALSE
    ) AS saas_alive_30d
  FROM universe u
  LEFT JOIN saas_clinics sc
    ON sc.clinic_id = u.clinic_id
  LEFT JOIN time_slots_30d ts
    ON ts.clinic_id = u.clinic_id
  LEFT JOIN patients_30d pt
    ON pt.clinic_id = u.clinic_id
),

segment_summary AS (
  SELECT
    'segment_summary'::TEXT AS section,
    segment,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * AVG(IFF(is_subscriber = TRUE, 1, 0)), 2) AS pct_is_subscriber,
    ROUND(100 * AVG(IFF(is_ex_subscriber = TRUE, 1, 0)), 2) AS pct_is_ex_subscriber,
    ROUND(100 * AVG(IFF(has_requested_cancellation = TRUE, 1, 0)), 2) AS pct_has_requested_cancellation,
    ROUND(100 * AVG(IFF(has_finance_enabled = TRUE, 1, 0)), 2) AS pct_has_finance_enabled,
    ROUND(100 * AVG(IFF(has_management_enabled = TRUE, 1, 0)), 2) AS pct_has_management_enabled,
    ROUND(100 * AVG(IFF(has_capim_pos = TRUE, 1, 0)), 2) AS pct_has_capim_pos,
    ROUND(100 * AVG(IFF(saas_alive_30d = TRUE, 1, 0)), 2) AS pct_saas_alive_30d,

    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY saas_appointments_cnt_30d) AS saas_appointments_cnt_30d_p50,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY saas_patients_created_non_import_cnt_30d) AS saas_patients_created_non_import_cnt_30d_p50,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY days_since_last_saas_activity) AS days_since_last_saas_activity_p50,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY days_since_last_dash_activity) AS days_since_last_dash_activity_p50,

    MIN(last_week_start) AS last_week_start,
    MIN(last_week_end) AS last_week_end
  FROM features
  GROUP BY 1,2
),

deactivated_age_buckets AS (
  SELECT
    'deactivated_age_buckets'::TEXT AS section,
    IFF(deactivated_age_weeks <= 4, '01_1-4w',
      IFF(deactivated_age_weeks <= 12, '02_5-12w', '03_13w+')
    ) AS deactivated_age_bucket,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * AVG(IFF(is_subscriber = TRUE, 1, 0)), 2) AS pct_is_subscriber,
    ROUND(100 * AVG(IFF(has_requested_cancellation = TRUE, 1, 0)), 2) AS pct_has_requested_cancellation,
    ROUND(100 * AVG(IFF(saas_alive_30d = TRUE, 1, 0)), 2) AS pct_saas_alive_30d,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY saas_appointments_cnt_30d) AS saas_appointments_cnt_30d_p50,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY days_since_last_saas_activity) AS days_since_last_saas_activity_p50,
    MIN(last_week_start) AS last_week_start,
    MIN(last_week_end) AS last_week_end
  FROM features
  WHERE segment = 'deactivated_payfac'
  GROUP BY 1,2
),

-- Amostra para drilldown (sem PII)
clinic_drilldown AS (
  SELECT
    'clinic_drilldown'::TEXT AS section,
    segment,
    clinic_id,
    deactivated_age_weeks,
    business_segmentation,
    interest_category,
    is_subscriber,
    was_subscriber,
    is_ex_subscriber,
    has_requested_cancellation,
    most_recent_subscription_status,
    subscription_cycle_status,
    current_subscription_plan_type,
    days_since_last_saas_activity,
    days_since_last_dash_activity,
    saas_alive_30d,
    saas_appointments_cnt_30d,
    saas_patients_created_non_import_cnt_30d
  FROM features
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY segment
    ORDER BY deactivated_age_weeks DESC NULLS LAST, clinic_id
  ) <= 200
)

,

out_segment_summary AS (
  SELECT
    section,
    segment,
    NULL::TEXT AS deactivated_age_bucket,
    NULL::NUMBER AS clinic_id,
    NULL::NUMBER AS deactivated_age_weeks,
    clinics,
    pct_is_subscriber,
    pct_is_ex_subscriber,
    pct_has_requested_cancellation,
    pct_has_finance_enabled,
    pct_has_management_enabled,
    pct_has_capim_pos,
    pct_saas_alive_30d,
    saas_appointments_cnt_30d_p50,
    saas_patients_created_non_import_cnt_30d_p50,
    days_since_last_saas_activity_p50,
    days_since_last_dash_activity_p50,
    last_week_start,
    last_week_end,
    NULL::TEXT AS business_segmentation,
    NULL::TEXT AS interest_category,
    NULL::BOOLEAN AS is_subscriber,
    NULL::BOOLEAN AS was_subscriber,
    NULL::BOOLEAN AS is_ex_subscriber,
    NULL::BOOLEAN AS has_requested_cancellation,
    NULL::TEXT AS most_recent_subscription_status,
    NULL::TEXT AS subscription_cycle_status,
    NULL::TEXT AS current_subscription_plan_type,
    NULL::NUMBER AS days_since_last_saas_activity,
    NULL::NUMBER AS days_since_last_dash_activity,
    NULL::BOOLEAN AS saas_alive_30d,
    NULL::NUMBER AS saas_appointments_cnt_30d,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_30d
  FROM segment_summary
),

out_deactivated_age_buckets AS (
  SELECT
    section,
    'deactivated_payfac'::TEXT AS segment,
    deactivated_age_bucket,
    NULL::NUMBER AS clinic_id,
    NULL::NUMBER AS deactivated_age_weeks,
    clinics,
    pct_is_subscriber,
    NULL::NUMBER AS pct_is_ex_subscriber,
    pct_has_requested_cancellation,
    NULL::NUMBER AS pct_has_finance_enabled,
    NULL::NUMBER AS pct_has_management_enabled,
    NULL::NUMBER AS pct_has_capim_pos,
    pct_saas_alive_30d,
    saas_appointments_cnt_30d_p50,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_30d_p50,
    days_since_last_saas_activity_p50,
    NULL::NUMBER AS days_since_last_dash_activity_p50,
    last_week_start,
    last_week_end,
    NULL::TEXT AS business_segmentation,
    NULL::TEXT AS interest_category,
    NULL::BOOLEAN AS is_subscriber,
    NULL::BOOLEAN AS was_subscriber,
    NULL::BOOLEAN AS is_ex_subscriber,
    NULL::BOOLEAN AS has_requested_cancellation,
    NULL::TEXT AS most_recent_subscription_status,
    NULL::TEXT AS subscription_cycle_status,
    NULL::TEXT AS current_subscription_plan_type,
    NULL::NUMBER AS days_since_last_saas_activity,
    NULL::NUMBER AS days_since_last_dash_activity,
    NULL::BOOLEAN AS saas_alive_30d,
    NULL::NUMBER AS saas_appointments_cnt_30d,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_30d
  FROM deactivated_age_buckets
),

out_clinic_drilldown AS (
  SELECT
    section,
    segment,
    NULL::TEXT AS deactivated_age_bucket,
    clinic_id,
    deactivated_age_weeks,
    NULL::NUMBER AS clinics,
    NULL::NUMBER AS pct_is_subscriber,
    NULL::NUMBER AS pct_is_ex_subscriber,
    NULL::NUMBER AS pct_has_requested_cancellation,
    NULL::NUMBER AS pct_has_finance_enabled,
    NULL::NUMBER AS pct_has_management_enabled,
    NULL::NUMBER AS pct_has_capim_pos,
    NULL::NUMBER AS pct_saas_alive_30d,
    NULL::NUMBER AS saas_appointments_cnt_30d_p50,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_30d_p50,
    NULL::NUMBER AS days_since_last_saas_activity_p50,
    NULL::NUMBER AS days_since_last_dash_activity_p50,
    NULL::DATE AS last_week_start,
    NULL::DATE AS last_week_end,
    business_segmentation,
    interest_category,
    is_subscriber,
    was_subscriber,
    is_ex_subscriber,
    has_requested_cancellation,
    most_recent_subscription_status,
    subscription_cycle_status,
    current_subscription_plan_type,
    days_since_last_saas_activity,
    days_since_last_dash_activity,
    saas_alive_30d,
    saas_appointments_cnt_30d,
    saas_patients_created_non_import_cnt_30d
  FROM clinic_drilldown
)

SELECT * FROM out_segment_summary
UNION ALL
SELECT * FROM out_deactivated_age_buckets
UNION ALL
SELECT * FROM out_clinic_drilldown
ORDER BY section, segment, deactivated_age_bucket, clinic_id
;

