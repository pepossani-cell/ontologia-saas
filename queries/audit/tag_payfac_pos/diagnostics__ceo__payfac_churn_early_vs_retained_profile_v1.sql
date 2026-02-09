-- diagnostics__ceo__payfac_churn_early_vs_retained_profile_v1.sql
-- Categoria: diagnostics
-- Descrição: Perfil W0 — comparação entre clínicas que "churnam cedo" vs "retidas" (Payfac)
--
-- Definições:
-- - Unidade: clinic_id
-- - Considera apenas transações Payfac com status='processed'
-- - first_tx_date: 1ª transação ever (processed) da clínica
-- - W0: semana (DATE_TRUNC('week', first_tx_date)) da 1ª transação
-- - Última semana observada: max DATE_TRUNC('week', payfac_transaction_date) na base
--
-- Segmentos:
-- - churn_early_le_w2: clínica cujo max_week_index <= 2 (ou seja, não teve transação após W2)
-- - retained_last_week: clínica com transação na última semana observada (activity_week_start = last_week_start)
--
-- Guardrail (censura):
-- Para comparar churn cedo, restringimos a clínicas "elegíveis":
-- - DATEDIFF('week', first_tx_week_start, last_week_start) >= 3
-- (assim há pelo menos W0..W3 observáveis; coortes muito recentes ficam fora da comparação).
--
-- Métricas (todas em W0, por clínica):
-- - tx_cnt_w0: número de transações na semana W0
-- - amount_sum_w0: soma do valor transacionado na semana W0
-- - avg_ticket_w0: amount_sum_w0 / tx_cnt_w0
--
WITH
payfac_dedup AS (
  SELECT
    t.PAYFAC_TRANSACTION_ID,
    t.CLINIC_ID,
    t.PAYFAC_TRANSACTION_CREATED_AT,
    t.PAYFAC_TRANSACTION_DATE,
    t.TRANSACTION_AMOUNT,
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

last_week AS (
  SELECT
    MAX(DATE_TRUNC('week', PAYFAC_TRANSACTION_DATE)::DATE) AS last_week_start
  FROM payfac_dedup
),

first_tx AS (
  SELECT
    CLINIC_ID,
    MIN(PAYFAC_TRANSACTION_DATE)::DATE AS first_tx_date
  FROM payfac_dedup
  GROUP BY 1
),

events AS (
  SELECT
    p.CLINIC_ID,
    DATE_TRUNC('month', f.first_tx_date)::DATE AS cohort_month_start,
    DATE_TRUNC('week', f.first_tx_date)::DATE AS first_tx_week_start,
    DATE_TRUNC('week', p.PAYFAC_TRANSACTION_DATE)::DATE AS activity_week_start,
    p.TRANSACTION_AMOUNT
  FROM payfac_dedup p
  JOIN first_tx f
    ON f.CLINIC_ID = p.CLINIC_ID
),

clinic_week AS (
  SELECT
    cohort_month_start,
    first_tx_week_start,
    DATEDIFF('week', first_tx_week_start, activity_week_start)::NUMBER AS week_index,
    activity_week_start,
    CLINIC_ID,
    COUNT(*)::NUMBER AS tx_cnt_clinic_week,
    SUM(TRANSACTION_AMOUNT)::NUMBER AS amount_sum_clinic_week
  FROM events
  WHERE activity_week_start >= first_tx_week_start
  GROUP BY 1,2,3,4,5
),

clinic_rollup AS (
  SELECT
    cw.CLINIC_ID,
    cw.cohort_month_start,
    cw.first_tx_week_start,
    MAX(cw.week_index)::NUMBER AS max_week_index,
    MAX(IFF(cw.activity_week_start = (SELECT last_week_start FROM last_week), 1, 0))::NUMBER AS is_active_last_week,
    MAX(IFF(cw.week_index = 0, cw.tx_cnt_clinic_week, NULL))::NUMBER AS tx_cnt_w0,
    MAX(IFF(cw.week_index = 0, cw.amount_sum_clinic_week, NULL))::NUMBER AS amount_sum_w0
  FROM clinic_week cw
  GROUP BY 1,2,3
),

classified AS (
  SELECT
    r.*,
    (SELECT last_week_start FROM last_week) AS last_week_start,
    DATEDIFF('week', r.first_tx_week_start, (SELECT last_week_start FROM last_week))::NUMBER AS weeks_observable,
    IFF(DATEDIFF('week', r.first_tx_week_start, (SELECT last_week_start FROM last_week)) >= 3, 1, 0) AS is_eligible_for_early_churn,
    IFF(r.tx_cnt_w0 > 0, r.amount_sum_w0 / NULLIF(r.tx_cnt_w0, 0), NULL) AS avg_ticket_w0,
    CASE
      WHEN IFF(DATEDIFF('week', r.first_tx_week_start, (SELECT last_week_start FROM last_week)) >= 3, 1, 0) = 0 THEN 'censored_recent'
      WHEN r.is_active_last_week = 1 THEN 'retained_last_week'
      WHEN r.max_week_index <= 2 THEN 'churn_early_le_w2'
      ELSE 'inactive_not_early'
    END AS segment
  FROM clinic_rollup r
),

comparison_base AS (
  SELECT *
  FROM classified
  WHERE segment IN ('churn_early_le_w2', 'retained_last_week')
),

summary_overall AS (
  SELECT
    'summary_overall'::TEXT AS section,
    segment,
    COUNT(*)::NUMBER AS clinics,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY tx_cnt_w0) AS tx_cnt_w0_p50,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY amount_sum_w0) AS amount_sum_w0_p50,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY avg_ticket_w0) AS avg_ticket_w0_p50
  FROM comparison_base
  GROUP BY 1,2
),

summary_by_cohort_month AS (
  SELECT
    'summary_by_cohort_month'::TEXT AS section,
    cohort_month_start,
    segment,
    COUNT(*)::NUMBER AS clinics,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY tx_cnt_w0) AS tx_cnt_w0_p50,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY amount_sum_w0) AS amount_sum_w0_p50,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY avg_ticket_w0) AS avg_ticket_w0_p50
  FROM comparison_base
  GROUP BY 1,2,3
),

segment_counts AS (
  SELECT
    'segment_counts'::TEXT AS section,
    segment,
    COUNT(*)::NUMBER AS clinics,
    MIN(last_week_start) AS last_week_start,
    MIN(weeks_observable) AS weeks_observable_min,
    MAX(weeks_observable) AS weeks_observable_max
  FROM classified
  GROUP BY 1,2
),

out_summary_overall AS (
  SELECT
    section,
    NULL::DATE AS cohort_month_start,
    segment,
    clinics,
    tx_cnt_w0_p50,
    amount_sum_w0_p50,
    avg_ticket_w0_p50,
    (SELECT last_week_start FROM last_week) AS last_week_start,
    NULL::NUMBER AS weeks_observable_min,
    NULL::NUMBER AS weeks_observable_max
  FROM summary_overall
),

out_summary_by_cohort_month AS (
  SELECT
    section,
    cohort_month_start,
    segment,
    clinics,
    tx_cnt_w0_p50,
    amount_sum_w0_p50,
    avg_ticket_w0_p50,
    (SELECT last_week_start FROM last_week) AS last_week_start,
    NULL::NUMBER AS weeks_observable_min,
    NULL::NUMBER AS weeks_observable_max
  FROM summary_by_cohort_month
),

out_segment_counts AS (
  SELECT
    section,
    NULL::DATE AS cohort_month_start,
    segment,
    clinics,
    NULL::NUMBER AS tx_cnt_w0_p50,
    NULL::NUMBER AS amount_sum_w0_p50,
    NULL::NUMBER AS avg_ticket_w0_p50,
    last_week_start,
    weeks_observable_min,
    weeks_observable_max
  FROM segment_counts
)

SELECT * FROM out_summary_overall
UNION ALL
SELECT * FROM out_summary_by_cohort_month
UNION ALL
SELECT * FROM out_segment_counts
ORDER BY section, cohort_month_start, segment
;

