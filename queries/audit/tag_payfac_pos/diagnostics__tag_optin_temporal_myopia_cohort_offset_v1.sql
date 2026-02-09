-- diagnostics__tag_optin_temporal_myopia_cohort_offset_v1.sql
-- Categoria: diagnostics
-- Descrição: Coortes pelo 1º opt-in (M) e composição de liquidações em M±X (Capim vs Stone/PagarMe vs Outros)
--
-- Objetivo:
-- - Persistir o diagnóstico de “miopia temporal assimétrica”:
--   ao alinhar clínicas pelo mês do 1º opt-in, medir como a composição de liquidações (settlement)
--   se distribui no tempo relativo (antes vs depois do opt-in) por grupo de credenciadora.
--
-- Definições (canônicas para este diagnóstico):
-- - Coorte (M): mês do 1º opt-in por clínica em DLT_DATA.TAG.OPTIN_REQUESTS
--   - first_optin_at = MIN(optin_response:createdAt) por clinic_id
-- - Fenômeno: liquidação não rejeitada no DLT TAG (nível obrigação)
--   - unidade contada: obrigação (unique_id × obligation_key) com settlement (min_settlement_date_non_rejected) não nulo
--   - settlement_month = DATE_TRUNC('month', settlement_date)
-- - Tempo relativo: month_distance = settlement_month − first_optin_month (em meses; negativo=antes)
--
-- Grupos (por debtor):
-- - Capim: debtor=40634135000123
-- - Stone/PagarMe: debtors 16501555000157 e 18727053000174
-- - Outros: demais debtors
--
-- Observação:
-- - OPTIN_REQUESTS modela um “Grant” de consentimento do lojista para a Capim (beneficiary/requester=40634135000123).
--   Não é um opt-in “por credenciadora”; use apenas como âncora temporal de observabilidade.
--
WITH
params AS (
  SELECT
    18::NUMBER AS x_months,
    '2025-09-01'::DATE AS min_first_optin_month
),

optin AS (
  SELECT
    clinic_id,
    MIN(TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT)) AS first_optin_at
  FROM DLT_DATA.TAG.OPTIN_REQUESTS
  WHERE optin_response IS NOT NULL
    AND TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT) IS NOT NULL
  GROUP BY 1
),

cohort_sizes AS (
  SELECT
    DATE_TRUNC('month', first_optin_at)::DATE AS first_optin_month,
    COUNT(DISTINCT clinic_id)::NUMBER AS cohort_clinics_cnt
  FROM optin
  WHERE first_optin_at IS NOT NULL
    AND DATE_TRUNC('month', first_optin_at)::DATE >= (SELECT min_first_optin_month FROM params)
  GROUP BY 1
),

latest_tag_clinics AS (
  SELECT DISTINCT
    clinic_id
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE is_latest_load = TRUE
    AND clinic_id IS NOT NULL
),

cohort_sizes_latest_tag AS (
  SELECT
    DATE_TRUNC('month', o.first_optin_at)::DATE AS first_optin_month,
    COUNT(DISTINCT o.clinic_id)::NUMBER AS cohort_clinics_in_latest_tag_cnt
  FROM optin o
  JOIN latest_tag_clinics lt
    ON lt.clinic_id = o.clinic_id
  WHERE o.first_optin_at IS NOT NULL
    AND DATE_TRUNC('month', o.first_optin_at)::DATE >= (SELECT min_first_optin_month FROM params)
  GROUP BY 1
),

cohort_urs_latest_tag AS (
  /* URs/obrigações (proxy operacional) presentes no retrato mais recente da TAG (latest load) */
  SELECT
    DATE_TRUNC('month', o.first_optin_at)::DATE AS first_optin_month,
    COUNT(
      DISTINCT CONCAT(o2.unique_id::TEXT, '|', o2.obligation_key::TEXT)
    )::NUMBER AS cohort_urs_in_latest_tag_cnt
  FROM optin o
  JOIN CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 o2
    ON o2.clinic_id = o.clinic_id
   AND o2.is_latest_load = TRUE
  WHERE o.first_optin_at IS NOT NULL
    AND DATE_TRUNC('month', o.first_optin_at)::DATE >= (SELECT min_first_optin_month FROM params)
    AND o2.unique_id IS NOT NULL
    AND o2.obligation_key IS NOT NULL
  GROUP BY 1
),

obligations_settled AS (
  SELECT
    d.clinic_id,
    d.debtor,
    d.debtor_name,
    d.unique_id,
    d.obligation_key,
    MIN(d.min_settlement_date_non_rejected) AS settlement_date
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 d
  WHERE d.min_settlement_date_non_rejected IS NOT NULL
  GROUP BY 1,2,3,4,5
),

joined AS (
  SELECT
    o.clinic_id,
    o.debtor,
    o.debtor_name,
    o.unique_id,
    o.obligation_key,
    o.settlement_date,
    DATE_TRUNC('month', o.settlement_date)::DATE AS settlement_month,
    op.first_optin_at,
    DATE_TRUNC('month', op.first_optin_at)::DATE AS first_optin_month,
    DATEDIFF(
      'month',
      DATE_TRUNC('month', op.first_optin_at)::DATE,
      DATE_TRUNC('month', o.settlement_date)::DATE
    ) AS month_offset,
    CASE
      WHEN o.debtor = '40634135000123' THEN 'capim'
      WHEN o.debtor IN ('16501555000157', '18727053000174') THEN 'stone_pagarme'
      ELSE 'other'
    END AS debtor_group
  FROM obligations_settled o
  JOIN optin op
    ON op.clinic_id = o.clinic_id
  WHERE op.first_optin_at IS NOT NULL
    AND DATE_TRUNC('month', op.first_optin_at)::DATE >= (SELECT min_first_optin_month FROM params)
),

windowed AS (
  SELECT *
  FROM joined
  WHERE month_offset BETWEEN -(SELECT x_months FROM params) AND (SELECT x_months FROM params)
),

agg AS (
  SELECT
    first_optin_month,
    month_offset,
    debtor_group,
    COUNT(*)::NUMBER AS urs_cnt
  FROM windowed
  GROUP BY 1,2,3
),

tot AS (
  SELECT
    first_optin_month,
    month_offset,
    SUM(urs_cnt)::NUMBER AS urs_total_cnt
  FROM agg
  GROUP BY 1,2
),

out AS (
  SELECT
    'cohort_offset'::TEXT AS section,
    a.first_optin_month,
    a.month_offset,
    a.debtor_group,
    a.urs_cnt,
    t.urs_total_cnt,
    (a.urs_cnt / NULLIF(t.urs_total_cnt, 0))::FLOAT AS urs_share,
    cs.cohort_clinics_cnt,
    csl.cohort_clinics_in_latest_tag_cnt,
    cul.cohort_urs_in_latest_tag_cnt
  FROM agg a
  JOIN tot t
    ON t.first_optin_month = a.first_optin_month
   AND t.month_offset = a.month_offset
  LEFT JOIN cohort_sizes cs
    ON cs.first_optin_month = a.first_optin_month
  LEFT JOIN cohort_sizes_latest_tag csl
    ON csl.first_optin_month = a.first_optin_month
  LEFT JOIN cohort_urs_latest_tag cul
    ON cul.first_optin_month = a.first_optin_month
)

SELECT *
FROM out
ORDER BY first_optin_month, month_offset, debtor_group
;

