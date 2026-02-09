-- reference__payfac_month_tx_distribution__new_vs_existing_v1.sql
-- Categoria: reference
-- Descrição: Distribuição de nº de transações Payfac (processed) por clínica por mês,
--            separando "novas na Payfac" (1ª processed da vida no mês) vs "recorrentes",
--            e incorporando a data da 1ª transação no mês.
--
-- Objetivo:
-- - Separar "novos integrantes da safra" (coorte mensal) de clínicas já ativas antes,
--   para evitar misturar perfis e distorcer cortes (>=k).
--
-- Notas:
-- - Contagem baseada em `status='processed'`.
-- - Grão base: clinic_id × mês (cohort_month).
WITH
params AS (
  SELECT
    '2025-09-01'::DATE AS min_month,
    '2025-12-01'::DATE AS max_month
),
payfac_tx AS (
  SELECT
    clinic_id,
    CAST(payfac_transaction_date AS DATE) AS tx_date
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
),
first_ever AS (
  SELECT
    clinic_id,
    MIN(tx_date) AS first_ever_tx_date
  FROM payfac_tx
  GROUP BY 1
),
by_clinic_month AS (
  SELECT
    DATE_TRUNC('month', tx_date)::DATE AS cohort_month,
    clinic_id,
    COUNT(*)::NUMBER AS n_transacoes,
    MIN(tx_date) AS first_tx_date_in_month
  FROM payfac_tx
  GROUP BY 1,2
),
windowed AS (
  SELECT
    bcm.cohort_month,
    bcm.clinic_id,
    bcm.n_transacoes,
    bcm.first_tx_date_in_month,
    fe.first_ever_tx_date,
    IFF(DATE_TRUNC('month', fe.first_ever_tx_date)::DATE = bcm.cohort_month, TRUE, FALSE) AS is_new_to_payfac_in_month,
    (DATEDIFF('day', DATE_TRUNC('month', bcm.first_tx_date_in_month)::DATE, bcm.first_tx_date_in_month) + 1)::NUMBER AS first_tx_day_in_month
  FROM by_clinic_month bcm
  JOIN first_ever fe
    ON fe.clinic_id = bcm.clinic_id
  WHERE bcm.cohort_month BETWEEN (SELECT min_month FROM params) AND (SELECT max_month FROM params)
),
per_month_segment_summary AS (
  SELECT
    'per_month_segment_summary'::TEXT AS section,
    cohort_month,
    IFF(is_new_to_payfac_in_month, 'new', 'existing')::TEXT AS segment,
    COUNT(*)::NUMBER AS clinics_active,
    MIN(n_transacoes)::NUMBER AS min_tx,
    APPROX_PERCENTILE(n_transacoes, 0.50)::NUMBER AS p50_tx,
    APPROX_PERCENTILE(n_transacoes, 0.75)::NUMBER AS p75_tx,
    APPROX_PERCENTILE(n_transacoes, 0.90)::NUMBER AS p90_tx,
    APPROX_PERCENTILE(n_transacoes, 0.95)::NUMBER AS p95_tx,
    MAX(n_transacoes)::NUMBER AS max_tx,
    ROUND(100 * COUNT_IF(n_transacoes >= 2) / NULLIF(clinics_active, 0), 2) AS pct_ge2,
    ROUND(100 * COUNT_IF(n_transacoes >= 3) / NULLIF(clinics_active, 0), 2) AS pct_ge3,
    ROUND(100 * COUNT_IF(n_transacoes >= 5) / NULLIF(clinics_active, 0), 2) AS pct_ge5,
    ROUND(100 * COUNT_IF(n_transacoes >= 10) / NULLIF(clinics_active, 0), 2) AS pct_ge10,
    ROUND(100 * COUNT_IF(n_transacoes >= 20) / NULLIF(clinics_active, 0), 2) AS pct_ge20,
    -- "quão cedo" entra no mês (mediana do dia da 1ª transação no mês)
    APPROX_PERCENTILE(first_tx_day_in_month, 0.50)::NUMBER AS p50_first_day,
    APPROX_PERCENTILE(first_tx_day_in_month, 0.75)::NUMBER AS p75_first_day,
    NULL::NUMBER AS first_tx_day_in_month,
    NULL::NUMBER AS clinics_in_bucket
  FROM windowed
  GROUP BY 1,2,3
),
overall_segment_summary AS (
  SELECT
    'overall_segment_summary'::TEXT AS section,
    NULL::DATE AS cohort_month,
    IFF(is_new_to_payfac_in_month, 'new', 'existing')::TEXT AS segment,
    COUNT(*)::NUMBER AS clinics_active,
    MIN(n_transacoes)::NUMBER AS min_tx,
    APPROX_PERCENTILE(n_transacoes, 0.50)::NUMBER AS p50_tx,
    APPROX_PERCENTILE(n_transacoes, 0.75)::NUMBER AS p75_tx,
    APPROX_PERCENTILE(n_transacoes, 0.90)::NUMBER AS p90_tx,
    APPROX_PERCENTILE(n_transacoes, 0.95)::NUMBER AS p95_tx,
    MAX(n_transacoes)::NUMBER AS max_tx,
    ROUND(100 * COUNT_IF(n_transacoes >= 2) / NULLIF(clinics_active, 0), 2) AS pct_ge2,
    ROUND(100 * COUNT_IF(n_transacoes >= 3) / NULLIF(clinics_active, 0), 2) AS pct_ge3,
    ROUND(100 * COUNT_IF(n_transacoes >= 5) / NULLIF(clinics_active, 0), 2) AS pct_ge5,
    ROUND(100 * COUNT_IF(n_transacoes >= 10) / NULLIF(clinics_active, 0), 2) AS pct_ge10,
    ROUND(100 * COUNT_IF(n_transacoes >= 20) / NULLIF(clinics_active, 0), 2) AS pct_ge20,
    APPROX_PERCENTILE(first_tx_day_in_month, 0.50)::NUMBER AS p50_first_day,
    APPROX_PERCENTILE(first_tx_day_in_month, 0.75)::NUMBER AS p75_first_day,
    NULL::NUMBER AS first_tx_day_in_month,
    NULL::NUMBER AS clinics_in_bucket
  FROM windowed
  GROUP BY 1,2,3
),
first_day_hist AS (
  SELECT
    'first_tx_day_hist'::TEXT AS section,
    cohort_month,
    IFF(is_new_to_payfac_in_month, 'new', 'existing')::TEXT AS segment,
    NULL::NUMBER AS clinics_active,
    NULL::NUMBER AS min_tx,
    NULL::NUMBER AS p50_tx,
    NULL::NUMBER AS p75_tx,
    NULL::NUMBER AS p90_tx,
    NULL::NUMBER AS p95_tx,
    NULL::NUMBER AS max_tx,
    NULL::NUMBER AS pct_ge2,
    NULL::NUMBER AS pct_ge3,
    NULL::NUMBER AS pct_ge5,
    NULL::NUMBER AS pct_ge10,
    NULL::NUMBER AS pct_ge20,
    NULL::NUMBER AS p50_first_day,
    NULL::NUMBER AS p75_first_day,
    first_tx_day_in_month::NUMBER AS first_tx_day_in_month,
    COUNT(*)::NUMBER AS clinics_in_bucket
  FROM windowed
  GROUP BY
    section,
    cohort_month,
    segment,
    first_tx_day_in_month
)
SELECT
  section,
  cohort_month,
  segment,
  clinics_active,
  min_tx,
  p50_tx,
  p75_tx,
  p90_tx,
  p95_tx,
  max_tx,
  pct_ge2,
  pct_ge3,
  pct_ge5,
  pct_ge10,
  pct_ge20,
  p50_first_day,
  p75_first_day,
  first_tx_day_in_month,
  clinics_in_bucket
FROM per_month_segment_summary

UNION ALL

SELECT
  section,
  cohort_month,
  segment,
  clinics_active,
  min_tx,
  p50_tx,
  p75_tx,
  p90_tx,
  p95_tx,
  max_tx,
  pct_ge2,
  pct_ge3,
  pct_ge5,
  pct_ge10,
  pct_ge20,
  p50_first_day,
  p75_first_day,
  first_tx_day_in_month,
  clinics_in_bucket
FROM overall_segment_summary

UNION ALL

SELECT
  section,
  cohort_month,
  segment,
  clinics_active,
  min_tx,
  p50_tx,
  p75_tx,
  p90_tx,
  p95_tx,
  max_tx,
  pct_ge2,
  pct_ge3,
  pct_ge5,
  pct_ge10,
  pct_ge20,
  p50_first_day,
  p75_first_day,
  first_tx_day_in_month,
  clinics_in_bucket
FROM first_day_hist
;

