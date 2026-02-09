-- diagnostics__optin_vs_payfac_second_tx_lag_v1.sql
-- Categoria: diagnostics
-- Descrição: Diagnóstico do "lag" entre 1º opt-in (DLT TAG) e a 2ª transação Payfac (processed, dedup).
--
-- Objetivo:
-- - Repetir o diagnóstico anterior (1ª transação) usando a 2ª transação Payfac como "ativação efetiva".
-- - Reportar a distribuição de Δmeses = payfac_second_tx_month - first_optin_month.
--
-- Universos:
-- - optin_all: todas as clínicas com first_optin_at (DLT_DATA.TAG.OPTIN_REQUESTS)
-- - optin_with_capim_tag: subset das clínicas de optin_all que têm evidência de Capim na TAG (settlement > 0 em algum momento)
WITH
params AS (
  SELECT
    '40634135000123'::TEXT AS capim_debtor
),
optin AS (
  SELECT
    clinic_id,
    MIN(TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT)) AS first_optin_at
  FROM DLT_DATA.TAG.OPTIN_REQUESTS
  WHERE optin_response IS NOT NULL
    AND TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT) IS NOT NULL
    AND clinic_id IS NOT NULL
  GROUP BY 1
),
optin_month AS (
  SELECT
    clinic_id,
    first_optin_at,
    DATE_TRUNC('month', first_optin_at)::DATE AS first_optin_month
  FROM optin
),
payfac_tx_dedup AS (
  -- Guardrail do repo: há duplicatas exatas; dedup por payfac_transaction_id.
  SELECT
    clinic_id,
    CAST(payfac_transaction_date AS DATE) AS tx_date,
    payfac_transaction_id
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
  QUALIFY ROW_NUMBER() OVER (PARTITION BY payfac_transaction_id ORDER BY payfac_transaction_date) = 1
),
payfac_second_tx AS (
  SELECT
    clinic_id,
    tx_date AS payfac_second_tx_date,
    DATE_TRUNC('month', tx_date)::DATE AS payfac_second_tx_month
  FROM payfac_tx_dedup
  QUALIFY ROW_NUMBER() OVER (PARTITION BY clinic_id ORDER BY tx_date, payfac_transaction_id) = 2
),
tag_capim_any AS (
  -- Evidência de Capim na TAG em qualquer tempo (para focar no universo relevante do "divide balcão").
  SELECT
    clinic_id,
    MAX(
      IFF(
        debtor::TEXT = (SELECT capim_debtor FROM params)
        AND COALESCE(settlement_amount_sum_non_rejected, 0) > 0,
        1,
        0
      )
    )::NUMBER AS has_capim_any
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE clinic_id IS NOT NULL
    AND debtor IS NOT NULL
  GROUP BY 1
),
base AS (
  SELECT
    om.clinic_id,
    om.first_optin_month,
    ps.payfac_second_tx_month,
    IFF(
      ps.payfac_second_tx_month IS NULL,
      NULL,
      DATEDIFF('month', om.first_optin_month, ps.payfac_second_tx_month)
    )::NUMBER AS diff_months_payfac_minus_optin,
    COALESCE(tc.has_capim_any, 0)::NUMBER AS has_capim_any
  FROM optin_month om
  LEFT JOIN payfac_second_tx ps
    ON ps.clinic_id = om.clinic_id
  LEFT JOIN tag_capim_any tc
    ON tc.clinic_id = om.clinic_id
),
bucketed AS (
  SELECT
    clinic_id,
    IFF(has_capim_any = 1, 'optin_with_capim_tag', 'optin_all') AS universe_primary,
    first_optin_month,
    payfac_second_tx_month,
    diff_months_payfac_minus_optin,
    CASE
      WHEN payfac_second_tx_month IS NULL THEN 'no_second_payfac_tx'
      WHEN diff_months_payfac_minus_optin <= -12 THEN 'payfac_12m+_before_optin'
      WHEN diff_months_payfac_minus_optin BETWEEN -11 AND -4 THEN 'payfac_4-11m_before_optin'
      WHEN diff_months_payfac_minus_optin BETWEEN -3 AND -1 THEN 'payfac_1-3m_before_optin'
      WHEN diff_months_payfac_minus_optin = 0 THEN 'same_month'
      WHEN diff_months_payfac_minus_optin BETWEEN 1 AND 3 THEN 'payfac_1-3m_after_optin'
      WHEN diff_months_payfac_minus_optin BETWEEN 4 AND 11 THEN 'payfac_4-11m_after_optin'
      ELSE 'payfac_12m+_after_optin'
    END AS lag_bucket
  FROM base
),
dist_by_universe AS (
  SELECT
    'dist'::TEXT AS section,
    universe_primary AS universe,
    lag_bucket,
    COUNT(*)::NUMBER AS clinics_cnt,
    (COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (PARTITION BY universe_primary), 0))::FLOAT AS clinics_share,
    NULL::NUMBER AS cnt_second_payfac,
    NULL::NUMBER AS cnt_same_month,
    NULL::NUMBER AS cnt_before_optin,
    NULL::NUMBER AS cnt_after_optin
  FROM bucketed
  GROUP BY 1,2,3
),
summary_by_universe AS (
  SELECT
    'summary'::TEXT AS section,
    universe_primary AS universe,
    NULL::TEXT AS lag_bucket,
    COUNT(*)::NUMBER AS clinics_cnt,
    NULL::FLOAT AS clinics_share,
    COUNT_IF(payfac_second_tx_month IS NOT NULL)::NUMBER AS cnt_second_payfac,
    COUNT_IF(diff_months_payfac_minus_optin = 0)::NUMBER AS cnt_same_month,
    COUNT_IF(diff_months_payfac_minus_optin < 0)::NUMBER AS cnt_before_optin,
    COUNT_IF(diff_months_payfac_minus_optin > 0)::NUMBER AS cnt_after_optin
  FROM bucketed
  GROUP BY 1,2
),
out AS (
  SELECT * FROM summary_by_universe
  UNION ALL
  SELECT * FROM dist_by_universe
)
SELECT *
FROM out
ORDER BY
  section,
  universe,
  CASE lag_bucket
    WHEN 'no_second_payfac_tx' THEN 0
    WHEN 'payfac_12m+_before_optin' THEN 1
    WHEN 'payfac_4-11m_before_optin' THEN 2
    WHEN 'payfac_1-3m_before_optin' THEN 3
    WHEN 'same_month' THEN 4
    WHEN 'payfac_1-3m_after_optin' THEN 5
    WHEN 'payfac_4-11m_after_optin' THEN 6
    WHEN 'payfac_12m+_after_optin' THEN 7
    ELSE 99
  END
;

