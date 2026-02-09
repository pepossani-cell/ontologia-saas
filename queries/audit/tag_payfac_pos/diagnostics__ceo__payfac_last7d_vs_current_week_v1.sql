-- diagnostics__ceo__payfac_last7d_vs_current_week_v1.sql
-- Categoria: diagnostics
-- Descrição: Validação do ajuste "últimos 7 dias" no heatmap semanal.
--
-- Objetivo:
-- - Comparar, por coorte mensal (mês da 2ª transação), a retenção:
--   (A) na semana corrente (parcial; week_start = DATE_TRUNC('week', CURRENT_DATE()))
--   vs
--   (B) nos últimos 7 dias (rolling; CURRENT_DATE()-7..CURRENT_DATE()).
-- - Os dois números podem divergir porque "7d" cruza fronteira de semanas.
WITH
params AS (
  SELECT
    CURRENT_DATE()::DATE AS asof_date,
    DATE_TRUNC('week', CURRENT_DATE())::DATE AS current_week_start
),
payfac_dedup AS (
  SELECT
    t.PAYFAC_TRANSACTION_ID,
    t.CLINIC_ID,
    t.PAYFAC_TRANSACTION_CREATED_AT,
    t.PAYFAC_TRANSACTION_DATE::DATE AS tx_date
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS t
  WHERE t.CLINIC_ID IS NOT NULL
    AND t.PAYFAC_TRANSACTION_DATE IS NOT NULL
    AND t.STATUS = 'processed'
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY t.PAYFAC_TRANSACTION_ID
    ORDER BY t.PAYFAC_TRANSACTION_CREATED_AT DESC
  ) = 1
),
tx_ranked AS (
  SELECT
    p.CLINIC_ID,
    p.tx_date,
    p.PAYFAC_TRANSACTION_CREATED_AT,
    p.PAYFAC_TRANSACTION_ID,
    ROW_NUMBER() OVER (
      PARTITION BY p.CLINIC_ID
      ORDER BY p.tx_date ASC, p.PAYFAC_TRANSACTION_CREATED_AT ASC, p.PAYFAC_TRANSACTION_ID ASC
    ) AS rn
  FROM payfac_dedup p
),
second_tx AS (
  SELECT
    CLINIC_ID,
    tx_date AS second_tx_date,
    DATE_TRUNC('month', tx_date)::DATE AS cohort_month_start,
    DATE_TRUNC('week', tx_date)::DATE AS second_tx_week_start
  FROM tx_ranked
  QUALIFY rn = 2
),
cohort_sizes AS (
  SELECT
    cohort_month_start,
    COUNT(DISTINCT clinic_id)::NUMBER AS cohort_size
  FROM second_tx
  GROUP BY 1
),
week_index_current AS (
  SELECT
    s.cohort_month_start,
    s.second_tx_week_start,
    s.clinic_id,
    DATEDIFF('week', s.second_tx_week_start, p.current_week_start)::NUMBER AS week_index
  FROM second_tx s
  CROSS JOIN params p
  WHERE DATEDIFF('week', s.second_tx_week_start, p.current_week_start) >= 1
),
active_current_week AS (
  SELECT DISTINCT
    w.cohort_month_start,
    w.week_index,
    w.clinic_id
  FROM week_index_current w
  JOIN payfac_dedup p
    ON p.clinic_id = w.clinic_id
  CROSS JOIN params pa
  WHERE DATE_TRUNC('week', p.tx_date)::DATE = pa.current_week_start
    AND p.tx_date <= pa.asof_date
),
active_last7d AS (
  SELECT DISTINCT
    w.cohort_month_start,
    w.week_index,
    w.clinic_id
  FROM week_index_current w
  JOIN payfac_dedup p
    ON p.clinic_id = w.clinic_id
  CROSS JOIN params pa
  WHERE p.tx_date >= DATEADD('day', -7, pa.asof_date)
    AND p.tx_date <= pa.asof_date
),
counts AS (
  SELECT
    w.cohort_month_start,
    w.week_index,
    c.cohort_size,
    COUNT(DISTINCT cw.clinic_id)::NUMBER AS active_current_week_cnt,
    COUNT(DISTINCT l7.clinic_id)::NUMBER AS active_last7d_cnt
  FROM (SELECT DISTINCT cohort_month_start, week_index, clinic_id FROM week_index_current) w
  JOIN cohort_sizes c
    ON c.cohort_month_start = w.cohort_month_start
  LEFT JOIN active_current_week cw
    ON cw.cohort_month_start = w.cohort_month_start
   AND cw.week_index = w.week_index
   AND cw.clinic_id = w.clinic_id
  LEFT JOIN active_last7d l7
    ON l7.cohort_month_start = w.cohort_month_start
   AND l7.week_index = w.week_index
   AND l7.clinic_id = w.clinic_id
  GROUP BY 1,2,3
),
out AS (
  SELECT
    'compare'::TEXT AS section,
    cohort_month_start,
    week_index,
    cohort_size,
    active_current_week_cnt,
    active_last7d_cnt,
    ROUND(100 * active_current_week_cnt / NULLIF(cohort_size, 0), 6) AS retention_current_week_pct,
    ROUND(100 * active_last7d_cnt / NULLIF(cohort_size, 0), 6) AS retention_last7d_pct,
    ROUND(retention_last7d_pct - retention_current_week_pct, 6) AS delta_pp_last7d_minus_current_week
  FROM counts
)
SELECT *
FROM out
ORDER BY cohort_month_start, week_index
;

