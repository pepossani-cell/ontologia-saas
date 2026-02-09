-- reference__payfac_month_tx_distribution_v1.sql
-- Categoria: reference
-- Descrição: Distribuição de nº de transações Payfac (processed) por clínica por mês
--
-- Objetivo:
-- - Informar um corte "k" (>=k transações no mês) com base na distribuição observada,
--   evitando escolha arbitrária (ex.: >=3).
--
-- Notas:
-- - Contagem baseada em `status='processed'`.
-- - Grão: clinic_id × mês.
WITH
payfac_tx AS (
  SELECT
    clinic_id,
    CAST(payfac_transaction_date AS DATE) AS tx_date
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
),
by_clinic_month AS (
  SELECT
    DATE_TRUNC('month', tx_date)::DATE AS cohort_month,
    clinic_id,
    COUNT(*)::NUMBER AS n_transacoes
  FROM payfac_tx
  GROUP BY 1,2
),
windowed AS (
  SELECT *
  FROM by_clinic_month
  WHERE cohort_month >= '2025-09-01'::DATE
    AND cohort_month <= '2025-12-01'::DATE
),
per_month_summary AS (
  SELECT
    'per_month_summary'::TEXT AS section,
    cohort_month,
    COUNT(*)::NUMBER AS clinics_active,
    MIN(n_transacoes)::NUMBER AS min_tx,
    APPROX_PERCENTILE(n_transacoes, 0.50)::NUMBER AS p50_tx,
    APPROX_PERCENTILE(n_transacoes, 0.75)::NUMBER AS p75_tx,
    APPROX_PERCENTILE(n_transacoes, 0.90)::NUMBER AS p90_tx,
    APPROX_PERCENTILE(n_transacoes, 0.95)::NUMBER AS p95_tx,
    MAX(n_transacoes)::NUMBER AS max_tx,

    -- shares por cortes comuns (para escolha de k)
    ROUND(100 * COUNT_IF(n_transacoes >= 2) / NULLIF(clinics_active, 0), 2) AS pct_ge2,
    ROUND(100 * COUNT_IF(n_transacoes >= 3) / NULLIF(clinics_active, 0), 2) AS pct_ge3,
    ROUND(100 * COUNT_IF(n_transacoes >= 5) / NULLIF(clinics_active, 0), 2) AS pct_ge5,
    ROUND(100 * COUNT_IF(n_transacoes >= 10) / NULLIF(clinics_active, 0), 2) AS pct_ge10
  FROM windowed
  GROUP BY 1,2
),
overall_summary AS (
  SELECT
    'overall_summary'::TEXT AS section,
    NULL::DATE AS cohort_month,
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
    ROUND(100 * COUNT_IF(n_transacoes >= 10) / NULLIF(clinics_active, 0), 2) AS pct_ge10
  FROM windowed
)
SELECT *
FROM per_month_summary

UNION ALL

SELECT *
FROM overall_summary
;

