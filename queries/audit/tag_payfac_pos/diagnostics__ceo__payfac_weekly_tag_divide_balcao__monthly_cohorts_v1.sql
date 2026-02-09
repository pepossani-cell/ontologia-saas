-- diagnostics__ceo__payfac_weekly_tag_divide_balcao__monthly_cohorts_v1.sql
-- Categoria: diagnostics
-- Descrição:
--   Heatmap auxiliar (CEO) para explicar "divide balcão" na TAG ao longo das semanas desde ativação Payfac.
--   Coortes são MENSAIS (mês da 2ª transação Payfac = ativação).
--
-- Saídas (por coorte mensal × week_index):
-- - (A) Entre clínicas Payfac-ativas na semana: % com evidência de "divide balcão" na TAG na mesma semana.
-- - (B) Entre clínicas Payfac desativadas (ativas em W, inativas em W+1): % com evidência de "divide balcão" na TAG (na semana W).
--
-- Definições:
-- - Payfac ativo na semana: >=1 transação Payfac com status='processed' na semana (DATE_TRUNC('week')).
-- - Ativação Payfac: 2ª transação processed (dedup por PAYFAC_TRANSACTION_ID).
-- - week_index: semanas desde DATE_TRUNC('week', second_tx_date).
-- - Evidência TAG de divide balcão (na semana): existe settlement não rejeitado > 0
--   (i) com debtor Capim e (ii) com debtor != Capim, ambos na mesma semana.
-- - Semana corrente (incompleta): substituímos a semana corrente por "últimos 7 dias" (rolling) para o painel (A).
--   Para o painel (B), desativação W→W+1 não é definida na semana corrente; retornamos NULL.
WITH
params AS (
  SELECT
    '40634135000123'::TEXT AS capim_debtor,
    CURRENT_DATE()::DATE AS asof_date,
    DATE_TRUNC('week', CURRENT_DATE())::DATE AS current_week_start,
    '2025-06-01'::DATE AS min_cohort_month
),

-- =========================
-- Payfac: 2ª transação + atividade semanal
-- =========================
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

payfac_active_week_raw AS (
  SELECT
    s.cohort_month_start,
    p.CLINIC_ID,
    DATE_TRUNC('week', p.tx_date)::DATE AS activity_week_start,
    DATEDIFF('week', s.second_tx_week_start, DATE_TRUNC('week', p.tx_date)::DATE)::NUMBER AS week_index
  FROM payfac_dedup p
  JOIN second_tx s
    ON s.CLINIC_ID = p.CLINIC_ID
  WHERE DATE_TRUNC('week', p.tx_date)::DATE >= s.second_tx_week_start
),

-- Remove semana corrente parcial para week_index>=1; será substituída por "últimos 7 dias" (rolling) no painel (A).
payfac_active_week AS (
  SELECT DISTINCT
    r.cohort_month_start,
    r.CLINIC_ID,
    r.week_index,
    0::NUMBER AS is_last_7d
  FROM payfac_active_week_raw r
  CROSS JOIN params p
  WHERE r.cohort_month_start >= p.min_cohort_month
    AND NOT (r.activity_week_start = p.current_week_start AND r.week_index >= 1)
),

-- rolling 7d: mapeia cada clínica para o week_index da semana corrente (relativo à 2ª tx) e marca se teve tx nos últimos 7 dias.
week_index_current AS (
  SELECT
    s.cohort_month_start,
    s.second_tx_week_start,
    s.CLINIC_ID,
    DATEDIFF('week', s.second_tx_week_start, p.current_week_start)::NUMBER AS week_index
  FROM second_tx s
  CROSS JOIN params p
  WHERE s.cohort_month_start >= p.min_cohort_month
    AND DATEDIFF('week', s.second_tx_week_start, p.current_week_start) >= 1
),

payfac_last7d_active AS (
  SELECT
    w.cohort_month_start,
    w.CLINIC_ID,
    w.week_index,
    1::NUMBER AS is_last_7d
  FROM week_index_current w
  JOIN payfac_dedup p
    ON p.CLINIC_ID = w.CLINIC_ID
  CROSS JOIN params pa
  WHERE p.tx_date >= DATEADD('day', -7, pa.asof_date)
    AND p.tx_date <= pa.asof_date
  GROUP BY 1,2,3,4
),

payfac_active_week_plus AS (
  SELECT * FROM payfac_active_week
  UNION ALL
  SELECT * FROM payfac_last7d_active
),

payfac_active_cnt AS (
  SELECT
    cohort_month_start,
    week_index,
    MAX(is_last_7d) AS is_last_7d,
    COUNT(DISTINCT CLINIC_ID)::NUMBER AS payfac_active_clinics_cnt
  FROM payfac_active_week_plus
  GROUP BY 1,2
),

-- =========================
-- TAG: evidência de divide balcão por clínica×semana (settlements)
-- =========================
payfac_clinics AS (
  SELECT DISTINCT
    CLINIC_ID,
    cohort_month_start,
    second_tx_week_start
  FROM second_tx
  WHERE cohort_month_start >= (SELECT min_cohort_month FROM params)
),

tag_obligations AS (
  -- Reduce scan: apenas obrigações de clínicas Payfac (lista acima), dedup por obligation_dlt_id + debtor.
  SELECT DISTINCT
    v.clinic_id,
    v.obligation_dlt_id,
    v.debtor::TEXT AS debtor
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 v
  JOIN payfac_clinics pc
    ON pc.CLINIC_ID = v.clinic_id
  WHERE v.clinic_id IS NOT NULL
    AND v.obligation_dlt_id IS NOT NULL
    AND v.debtor IS NOT NULL
),

tag_settlements AS (
  SELECT
    o.clinic_id,
    DATE_TRUNC('week', s.settlement_date::DATE)::DATE AS settlement_week_start,
    o.debtor,
    SUM(COALESCE(s.amount, 0))::NUMBER AS amount_settled
  FROM tag_obligations o
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
    ON s._dlt_parent_id = o.obligation_dlt_id
  CROSS JOIN params p
  WHERE COALESCE(s.is_rejected, FALSE) = FALSE
    AND COALESCE(s.amount, 0) > 0
    AND s.settlement_date IS NOT NULL
    AND s.settlement_date::DATE <= p.asof_date
  GROUP BY 1,2,3
),

tag_week_flags AS (
  SELECT
    ts.clinic_id,
    ts.settlement_week_start,
    MAX(IFF(ts.debtor = (SELECT capim_debtor FROM params) AND ts.amount_settled > 0, 1, 0))::NUMBER AS has_capim,
    MAX(IFF(ts.debtor <> (SELECT capim_debtor FROM params) AND ts.amount_settled > 0, 1, 0))::NUMBER AS has_non_capim
  FROM tag_settlements ts
  GROUP BY 1,2
),

tag_divide_by_week AS (
  SELECT
    pc.cohort_month_start,
    pc.CLINIC_ID,
    DATEDIFF('week', pc.second_tx_week_start, f.settlement_week_start)::NUMBER AS week_index,
    IFF(f.has_capim = 1 AND f.has_non_capim = 1, 1, 0)::NUMBER AS tag_divide_balcao_week
  FROM payfac_clinics pc
  JOIN tag_week_flags f
    ON f.clinic_id = pc.CLINIC_ID
  WHERE f.settlement_week_start >= pc.second_tx_week_start
),

-- rolling 7d (TAG): divide balcão em últimos 7 dias por clínica
tag_last7d_flags AS (
  SELECT
    pc.cohort_month_start,
    pc.CLINIC_ID,
    DATEDIFF('week', pc.second_tx_week_start, (SELECT current_week_start FROM params))::NUMBER AS week_index,
    MAX(IFF(o.debtor = (SELECT capim_debtor FROM params), 1, 0))::NUMBER AS has_capim,
    MAX(IFF(o.debtor <> (SELECT capim_debtor FROM params), 1, 0))::NUMBER AS has_non_capim
  FROM payfac_clinics pc
  JOIN tag_obligations o
    ON o.clinic_id = pc.CLINIC_ID
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
    ON s._dlt_parent_id = o.obligation_dlt_id
  CROSS JOIN params p
  WHERE COALESCE(s.is_rejected, FALSE) = FALSE
    AND COALESCE(s.amount, 0) > 0
    AND s.settlement_date IS NOT NULL
    AND s.settlement_date::DATE >= DATEADD('day', -7, p.asof_date)
    AND s.settlement_date::DATE <= p.asof_date
    AND DATEDIFF('week', pc.second_tx_week_start, p.current_week_start) >= 1
  GROUP BY 1,2,3
),

tag_divide_last7d AS (
  SELECT
    cohort_month_start,
    CLINIC_ID,
    week_index,
    IFF(has_capim = 1 AND has_non_capim = 1, 1, 0)::NUMBER AS tag_divide_balcao_week,
    1::NUMBER AS is_last_7d
  FROM tag_last7d_flags
),

tag_divide_all AS (
  SELECT cohort_month_start, CLINIC_ID, week_index, tag_divide_balcao_week, 0::NUMBER AS is_last_7d
  FROM tag_divide_by_week
  UNION ALL
  SELECT cohort_month_start, CLINIC_ID, week_index, tag_divide_balcao_week, is_last_7d
  FROM tag_divide_last7d
),

-- =========================
-- Painel A: % entre ativas
-- =========================
active_joined AS (
  SELECT
    a.cohort_month_start,
    a.week_index,
    a.is_last_7d,
    a.CLINIC_ID,
    MAX(COALESCE(t.tag_divide_balcao_week, 0))::NUMBER AS tag_divide_balcao_week
  FROM payfac_active_week_plus a
  LEFT JOIN tag_divide_all t
    ON t.cohort_month_start = a.cohort_month_start
   AND t.CLINIC_ID = a.CLINIC_ID
   AND t.week_index = a.week_index
   AND t.is_last_7d = a.is_last_7d
  GROUP BY 1,2,3,4
),

active_agg AS (
  SELECT
    'active'::TEXT AS section,
    cohort_month_start,
    week_index,
    MAX(is_last_7d) AS is_last_7d,
    COUNT(DISTINCT CLINIC_ID)::NUMBER AS clinics_cnt,
    COUNT(DISTINCT IFF(tag_divide_balcao_week = 1, CLINIC_ID, NULL))::NUMBER AS clinics_tag_divide_cnt,
    ROUND(100 * clinics_tag_divide_cnt / NULLIF(clinics_cnt, 0), 6) AS pct_tag_divide
  FROM active_joined
  GROUP BY 1,2,3
),

-- =========================
-- Painel B: desativadas W→W+1
-- =========================
active_pairs AS (
  SELECT DISTINCT
    cohort_month_start,
    CLINIC_ID,
    week_index,
    is_last_7d
  FROM payfac_active_week_plus
  WHERE is_last_7d = 0  -- desativação não é definida para rolling 7d
),

deactivated AS (
  SELECT
    a.cohort_month_start,
    a.CLINIC_ID,
    a.week_index,
    0::NUMBER AS is_last_7d
  FROM active_pairs a
  LEFT JOIN active_pairs b
    ON b.cohort_month_start = a.cohort_month_start
   AND b.CLINIC_ID = a.CLINIC_ID
   AND b.week_index = a.week_index + 1
   AND b.is_last_7d = 0
  WHERE b.CLINIC_ID IS NULL
),

deactivated_joined AS (
  SELECT
    d.cohort_month_start,
    d.week_index,
    d.is_last_7d,
    d.CLINIC_ID,
    MAX(COALESCE(t.tag_divide_balcao_week, 0))::NUMBER AS tag_divide_balcao_week
  FROM deactivated d
  LEFT JOIN tag_divide_all t
    ON t.cohort_month_start = d.cohort_month_start
   AND t.CLINIC_ID = d.CLINIC_ID
   AND t.week_index = d.week_index
   AND t.is_last_7d = 0
  GROUP BY 1,2,3,4
),

deactivated_agg AS (
  SELECT
    'deactivated_w_to_wplus1'::TEXT AS section,
    cohort_month_start,
    week_index,
    0::NUMBER AS is_last_7d,
    COUNT(DISTINCT CLINIC_ID)::NUMBER AS clinics_cnt,
    COUNT(DISTINCT IFF(tag_divide_balcao_week = 1, CLINIC_ID, NULL))::NUMBER AS clinics_tag_divide_cnt,
    ROUND(100 * clinics_tag_divide_cnt / NULLIF(clinics_cnt, 0), 6) AS pct_tag_divide
  FROM deactivated_joined
  GROUP BY 1,2,3
),

out AS (
  SELECT * FROM active_agg
  UNION ALL
  SELECT * FROM deactivated_agg
)
SELECT *
FROM out
ORDER BY section, cohort_month_start, week_index
;

