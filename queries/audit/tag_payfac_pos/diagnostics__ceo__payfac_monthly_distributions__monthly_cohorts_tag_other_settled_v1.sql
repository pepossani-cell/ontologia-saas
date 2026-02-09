-- diagnostics__ceo__payfac_monthly_distributions__monthly_cohorts_tag_other_settled_v1.sql
-- Categoria: diagnostics
-- Descrição: Distribuições MENSAIS (Payfac-only) por coorte MENSAL após ativação (âncora = 2ª transação),
--            com painéis auxiliares baseados em "TAG outros (settled)".
--
-- Objetivo:
-- - Para cada coorte (mês da 2ª transação processed) e mês desde ativação (M0..),
--   calcular distribuições (p25/p50/p75) por clínica:
--   (1) volume de transações processed (tx_cnt)
--   (2) valor total (transaction_amount) no período (amount_sum)
-- - Para o mês corrente (incompleto), substituir MTD por "últimos 30 dias" (rolling) para coortes anteriores.
-- - Painel 3 (subset): restringir a clínicas com Payfac no período e evidência de settlement NÃO‑Capim na TAG no mesmo recorte.
-- - Painel 4 (desengajadas): dentre as clínicas sem Payfac no período, qual % tem settlement NÃO‑Capim na TAG no mesmo recorte.
--
-- Definições:
-- - Coorte mensal: DATE_TRUNC('month', second_tx_date)
-- - Ativação: 2ª transação processed (dedup por PAYFAC_TRANSACTION_ID)
-- - Mês: DATE_TRUNC('month', tx_date)
-- - month_index: meses desde DATE_TRUNC('month', second_tx_date)
-- - "TAG outros (settled)" no período: existe settlement não rejeitado > 0 com debtor != Capim no mesmo recorte (mês/rolling 30d).
WITH
params AS (
  SELECT
    CURRENT_DATE()::DATE AS asof_date,
    DATE_TRUNC('month', CURRENT_DATE())::DATE AS current_month_start,
    '2025-06-01'::DATE AS min_cohort_month,
    '40634135000123'::TEXT AS capim_debtor
),
payfac_dedup AS (
  SELECT
    t.PAYFAC_TRANSACTION_ID,
    t.CLINIC_ID,
    t.PAYFAC_TRANSACTION_CREATED_AT,
    t.PAYFAC_TRANSACTION_DATE::DATE AS tx_date,
    COALESCE(t.TRANSACTION_AMOUNT, 0)::NUMBER AS amount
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
    DATE_TRUNC('month', tx_date)::DATE AS second_tx_month_start
  FROM tx_ranked
  QUALIFY rn = 2
),
cohort_sizes AS (
  -- Tamanho canônico do coorte: nº de clínicas cuja ativação (2ª tx) caiu no mês.
  SELECT
    cohort_month_start,
    COUNT(DISTINCT CLINIC_ID)::NUMBER AS cohort_clinics_cnt
  FROM second_tx
  WHERE cohort_month_start >= (SELECT min_cohort_month FROM params)
  GROUP BY 1
),
payfac_clinics AS (
  -- Lista de clínicas Payfac (ativadas) para restringir scan TAG.
  SELECT DISTINCT
    s.CLINIC_ID,
    s.cohort_month_start,
    s.second_tx_month_start
  FROM second_tx s
  WHERE s.cohort_month_start >= (SELECT min_cohort_month FROM params)
),
tag_obligations AS (
  -- Mapeia obrigação → debtor por clínica; reduz scan à lista de clínicas Payfac.
  SELECT DISTINCT
    v.clinic_id,
    v.obligation_dlt_id,
    v.debtor::TEXT AS debtor
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 v
  JOIN payfac_clinics pc
    ON pc.clinic_id = v.clinic_id
  WHERE v.clinic_id IS NOT NULL
    AND v.obligation_dlt_id IS NOT NULL
    AND v.debtor IS NOT NULL
),
tag_settlements AS (
  -- Settlements não rejeitados (>0), agregados por clínica × mês × debtor.
  SELECT
    o.clinic_id,
    DATE_TRUNC('month', s.settlement_date::DATE)::DATE AS settlement_month_start,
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
tag_month_flags AS (
  SELECT
    clinic_id,
    settlement_month_start,
    MAX(IFF(debtor = (SELECT capim_debtor FROM params) AND amount_settled > 0, 1, 0))::NUMBER AS has_capim,
    MAX(IFF(debtor <> (SELECT capim_debtor FROM params) AND amount_settled > 0, 1, 0))::NUMBER AS has_non_capim
  FROM tag_settlements
  GROUP BY 1,2
),
tag_other_by_month AS (
  -- Evidência "outros (TAG, settled)" por clínica × month_index (mês cheio).
  SELECT
    pc.cohort_month_start,
    pc.CLINIC_ID,
    DATEDIFF('month', pc.second_tx_month_start, f.settlement_month_start)::NUMBER AS month_index,
    IFF(f.has_non_capim = 1, 1, 0)::NUMBER AS tag_other_settled_month,
    0::NUMBER AS is_last_30d
  FROM payfac_clinics pc
  JOIN tag_month_flags f
    ON f.clinic_id = pc.CLINIC_ID
  WHERE f.settlement_month_start >= pc.second_tx_month_start
),
events AS (
  SELECT
    s.cohort_month_start,
    s.second_tx_month_start,
    p.CLINIC_ID,
    DATE_TRUNC('month', p.tx_date)::DATE AS activity_month_start,
    DATEDIFF('month', s.second_tx_month_start, DATE_TRUNC('month', p.tx_date)::DATE)::NUMBER AS month_index,
    p.amount
  FROM payfac_dedup p
  JOIN second_tx s
    ON s.CLINIC_ID = p.CLINIC_ID
  WHERE DATE_TRUNC('month', p.tx_date)::DATE >= s.second_tx_month_start
    AND s.cohort_month_start >= (SELECT min_cohort_month FROM params)
),
clinic_month_raw AS (
  SELECT
    cohort_month_start,
    month_index,
    activity_month_start,
    CLINIC_ID,
    COUNT(*)::NUMBER AS tx_cnt,
    SUM(amount)::NUMBER AS amount_sum
  FROM events
  GROUP BY 1,2,3,4
),
-- Remove MTD (mês corrente) para coortes anteriores; será substituído por rolling 30d.
clinic_month AS (
  SELECT
    r.cohort_month_start,
    r.month_index,
    r.CLINIC_ID,
    r.tx_cnt,
    r.amount_sum,
    0::NUMBER AS is_last_30d
  FROM clinic_month_raw r
  CROSS JOIN params p
  WHERE NOT (
    r.activity_month_start = p.current_month_start
    AND r.cohort_month_start < p.current_month_start
    AND r.month_index >= 1
  )
),
month_index_current AS (
  SELECT
    s.cohort_month_start,
    s.second_tx_month_start,
    s.CLINIC_ID,
    DATEDIFF('month', s.second_tx_month_start, p.current_month_start)::NUMBER AS month_index
  FROM second_tx s
  CROSS JOIN params p
  WHERE s.cohort_month_start >= p.min_cohort_month
    AND s.cohort_month_start < p.current_month_start
    AND DATEDIFF('month', s.second_tx_month_start, p.current_month_start) >= 1
),
tag_last30d_flags AS (
  -- rolling 30d: flags em últimos 30 dias por clínica.
  SELECT
    m.cohort_month_start,
    m.CLINIC_ID,
    m.month_index,
    MAX(IFF(o.debtor = (SELECT capim_debtor FROM params), 1, 0))::NUMBER AS has_capim,
    MAX(IFF(o.debtor <> (SELECT capim_debtor FROM params), 1, 0))::NUMBER AS has_non_capim
  FROM month_index_current m
  JOIN tag_obligations o
    ON o.clinic_id = m.CLINIC_ID
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
    ON s._dlt_parent_id = o.obligation_dlt_id
  CROSS JOIN params p
  WHERE COALESCE(s.is_rejected, FALSE) = FALSE
    AND COALESCE(s.amount, 0) > 0
    AND s.settlement_date IS NOT NULL
    AND s.settlement_date::DATE >= DATEADD('day', -30, p.asof_date)
    AND s.settlement_date::DATE <= p.asof_date
  GROUP BY 1,2,3
),
tag_other_last30d AS (
  SELECT
    cohort_month_start,
    CLINIC_ID,
    month_index,
    IFF(has_non_capim = 1, 1, 0)::NUMBER AS tag_other_settled_month,
    1::NUMBER AS is_last_30d
  FROM tag_last30d_flags
),
tag_other_all AS (
  SELECT cohort_month_start, CLINIC_ID, month_index, tag_other_settled_month, is_last_30d
  FROM tag_other_by_month
  UNION ALL
  SELECT cohort_month_start, CLINIC_ID, month_index, tag_other_settled_month, is_last_30d
  FROM tag_other_last30d
),
clinic_last30d AS (
  SELECT
    m.cohort_month_start,
    m.month_index,
    m.CLINIC_ID,
    COUNT(*)::NUMBER AS tx_cnt,
    SUM(p.amount)::NUMBER AS amount_sum,
    1::NUMBER AS is_last_30d
  FROM month_index_current m
  JOIN payfac_dedup p
    ON p.CLINIC_ID = m.CLINIC_ID
  CROSS JOIN params pa
  WHERE p.tx_date >= DATEADD('day', -30, pa.asof_date)
    AND p.tx_date <= pa.asof_date
  GROUP BY 1,2,3,6
),
clinic_period AS (
  SELECT * FROM clinic_month
  UNION ALL
  SELECT * FROM clinic_last30d
),
agg AS (
  SELECT
    'cohort_month'::TEXT AS section,
    cohort_month_start,
    month_index,
    MAX(is_last_30d) AS is_last_30d,
    COUNT(DISTINCT CLINIC_ID)::NUMBER AS clinics_active,
    SUM(tx_cnt)::NUMBER AS tx_cnt_total,
    SUM(amount_sum)::NUMBER AS amount_sum_total,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY tx_cnt) AS tx_cnt_p25_per_clinic,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY tx_cnt) AS tx_cnt_p50_per_clinic,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY tx_cnt) AS tx_cnt_p75_per_clinic,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY amount_sum) AS amount_sum_p25_per_clinic,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY amount_sum) AS amount_sum_p50_per_clinic,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY amount_sum) AS amount_sum_p75_per_clinic,
    NULL::NUMBER AS clinics_disengaged_cnt,
    NULL::NUMBER AS clinics_disengaged_other_settled_cnt
  FROM clinic_period
  GROUP BY 1,2,3
),
clinic_period_other AS (
  -- Subconjunto: clínicas com Payfac no período e settlement NÃO‑Capim na TAG no MESMO recorte (mês/30d).
  SELECT
    cp.*
  FROM clinic_period cp
  JOIN tag_other_all toth
    ON toth.cohort_month_start = cp.cohort_month_start
   AND toth.CLINIC_ID = cp.CLINIC_ID
   AND toth.month_index = cp.month_index
   AND toth.is_last_30d = cp.is_last_30d
  WHERE toth.tag_other_settled_month = 1
),
agg_other AS (
  SELECT
    'cohort_month_tag_other_settled'::TEXT AS section,
    cohort_month_start,
    month_index,
    MAX(is_last_30d) AS is_last_30d,
    COUNT(DISTINCT CLINIC_ID)::NUMBER AS clinics_active,
    SUM(tx_cnt)::NUMBER AS tx_cnt_total,
    SUM(amount_sum)::NUMBER AS amount_sum_total,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY tx_cnt) AS tx_cnt_p25_per_clinic,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY tx_cnt) AS tx_cnt_p50_per_clinic,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY tx_cnt) AS tx_cnt_p75_per_clinic,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY amount_sum) AS amount_sum_p25_per_clinic,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY amount_sum) AS amount_sum_p50_per_clinic,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY amount_sum) AS amount_sum_p75_per_clinic,
    NULL::NUMBER AS clinics_disengaged_cnt,
    NULL::NUMBER AS clinics_disengaged_other_settled_cnt
  FROM clinic_period_other
  GROUP BY 1,2,3
),
active_clinics AS (
  -- Clínicas "retidas" no recorte (mês ou rolling 30d): usadas para definir o inverso (desengajadas).
  SELECT DISTINCT
    cohort_month_start,
    month_index,
    is_last_30d,
    CLINIC_ID
  FROM clinic_period
),
disengaged_other AS (
  -- Dentre as desengajadas (não ativas no Payfac no recorte), quantas têm settlement NÃO‑Capim na TAG.
  SELECT
    toth.cohort_month_start,
    toth.month_index,
    toth.is_last_30d,
    COUNT(DISTINCT toth.CLINIC_ID)::NUMBER AS clinics_disengaged_other_settled_cnt
  FROM tag_other_all toth
  LEFT JOIN active_clinics ac
    ON ac.cohort_month_start = toth.cohort_month_start
   AND ac.month_index = toth.month_index
   AND ac.is_last_30d = toth.is_last_30d
   AND ac.CLINIC_ID = toth.CLINIC_ID
  WHERE toth.tag_other_settled_month = 1
    AND ac.CLINIC_ID IS NULL
  GROUP BY 1,2,3
),
agg_disengaged AS (
  -- Painel 4: desengajadas (inverso das retidas) e % delas com "TAG outros (settled)".
  -- Obs: aqui não faz sentido reportar distribuições de volume/valor (não há transação Payfac no recorte).
  SELECT
    'cohort_month_disengaged'::TEXT AS section,
    a.cohort_month_start,
    a.month_index,
    a.is_last_30d,
    a.clinics_active,
    NULL::NUMBER AS tx_cnt_total,
    NULL::NUMBER AS amount_sum_total,
    NULL::NUMBER AS tx_cnt_p25_per_clinic,
    NULL::NUMBER AS tx_cnt_p50_per_clinic,
    NULL::NUMBER AS tx_cnt_p75_per_clinic,
    NULL::NUMBER AS amount_sum_p25_per_clinic,
    NULL::NUMBER AS amount_sum_p50_per_clinic,
    NULL::NUMBER AS amount_sum_p75_per_clinic,
    GREATEST(cs.cohort_clinics_cnt - a.clinics_active, 0)::NUMBER AS clinics_disengaged_cnt,
    COALESCE(d.clinics_disengaged_other_settled_cnt, 0)::NUMBER AS clinics_disengaged_other_settled_cnt
  FROM agg a
  JOIN cohort_sizes cs
    ON cs.cohort_month_start = a.cohort_month_start
  LEFT JOIN disengaged_other d
    ON d.cohort_month_start = a.cohort_month_start
   AND d.month_index = a.month_index
   AND d.is_last_30d = a.is_last_30d
),
out AS (
  SELECT
    a.*,
    cs.cohort_clinics_cnt
  FROM agg a
  JOIN cohort_sizes cs
    ON cs.cohort_month_start = a.cohort_month_start
  UNION ALL
  SELECT
    a.*,
    cs.cohort_clinics_cnt
  FROM agg_other a
  JOIN cohort_sizes cs
    ON cs.cohort_month_start = a.cohort_month_start
  UNION ALL
  SELECT
    a.*,
    cs.cohort_clinics_cnt
  FROM agg_disengaged a
  JOIN cohort_sizes cs
    ON cs.cohort_month_start = a.cohort_month_start
)
SELECT *
FROM out
ORDER BY
  section,
  cohort_month_start,
  month_index
;

