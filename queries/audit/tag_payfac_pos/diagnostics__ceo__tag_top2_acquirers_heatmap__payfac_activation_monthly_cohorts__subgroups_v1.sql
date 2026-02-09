-- diagnostics__ceo__tag_top2_acquirers_heatmap__payfac_activation_monthly_cohorts__subgroups_v1.sql
-- Categoria: diagnostics
-- Descrição:
--   Heatmaps (insumo) por coorte mensal de ativação Payfac (2ª tx processed) × month_index (M0..),
--   retornando Top 2 credenciadoras (debtor != Capim) por share de URs (proxy) na TAG, no mesmo recorte temporal,
--   restrito a dois subgrupos:
--     (A) recorrentes/ativas no Payfac no período, COM evidência de "outros (TAG, settled)" no mesmo período
--     (B) desengajadas no Payfac no período, COM evidência de "outros (TAG, settled)" no mesmo período
--
-- Saída:
-- - 1 linha por (group_key × metric × cohort_month_start × month_index × is_last_30d × rank[1..2])
-- - metric ∈ {'urs_cnt','amount'}; share é dentro do bucket+grupo.
--
-- Definições:
-- - Coorte Payfac: DATE_TRUNC('month', second_tx_date) com second_tx_date = 2ª transação processed (dedup por PAYFAC_TRANSACTION_ID).
-- - Payfac ativa no período: >=1 transação processed no mês (ou rolling 30d quando aplicável).
-- - "Outros (TAG, settled)" no período: existe settlement não rejeitado >0 com debtor != Capim.
-- - URs (proxy): COUNT DISTINCT obligation_dlt_id com settlement não rejeitado >0 no período (por debtor != Capim).
-- - Valor: soma de settlements não rejeitados (>0) no período (por debtor != Capim).
WITH
params AS (
  SELECT
    CURRENT_DATE()::DATE AS asof_date,
    DATE_TRUNC('month', CURRENT_DATE())::DATE AS current_month_start,
    30::NUMBER AS window_days,
    '2025-06-01'::DATE AS min_cohort_month,
    '40634135000123'::TEXT AS capim_debtor
),

-- =========================
-- Payfac: 2ª transação + atividade mensal / rolling 30d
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
    DATE_TRUNC('month', tx_date)::DATE AS second_tx_month_start
  FROM tx_ranked
  QUALIFY rn = 2
),
cohort_sizes AS (
  SELECT
    cohort_month_start,
    COUNT(DISTINCT CLINIC_ID)::NUMBER AS cohort_clinics_cnt
  FROM second_tx
  WHERE cohort_month_start >= (SELECT min_cohort_month FROM params)
  GROUP BY 1
),
payfac_clinics AS (
  SELECT DISTINCT
    s.CLINIC_ID,
    s.cohort_month_start,
    s.second_tx_month_start
  FROM second_tx s
  WHERE s.cohort_month_start >= (SELECT min_cohort_month FROM params)
),
events AS (
  SELECT
    s.cohort_month_start,
    s.second_tx_month_start,
    p.CLINIC_ID,
    DATE_TRUNC('month', p.tx_date)::DATE AS activity_month_start,
    DATEDIFF('month', s.second_tx_month_start, DATE_TRUNC('month', p.tx_date)::DATE)::NUMBER AS month_index
  FROM payfac_dedup p
  JOIN second_tx s
    ON s.CLINIC_ID = p.CLINIC_ID
  WHERE DATE_TRUNC('month', p.tx_date)::DATE >= s.second_tx_month_start
    AND s.cohort_month_start >= (SELECT min_cohort_month FROM params)
),
active_month_raw AS (
  SELECT DISTINCT
    cohort_month_start,
    second_tx_month_start,
    CLINIC_ID,
    activity_month_start,
    month_index
  FROM events
),
-- Remove MTD (mês corrente) para coortes anteriores; será substituído por rolling 30d.
active_month AS (
  SELECT
    r.cohort_month_start,
    r.second_tx_month_start,
    r.CLINIC_ID,
    r.month_index,
    0::NUMBER AS is_last_30d
  FROM active_month_raw r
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
active_last30d AS (
  SELECT DISTINCT
    m.cohort_month_start,
    m.second_tx_month_start,
    m.CLINIC_ID,
    m.month_index,
    1::NUMBER AS is_last_30d
  FROM month_index_current m
  JOIN payfac_dedup p
    ON p.CLINIC_ID = m.CLINIC_ID
  CROSS JOIN params pa
  WHERE p.tx_date >= DATEADD('day', -pa.window_days, pa.asof_date)
    AND p.tx_date <= pa.asof_date
),
active_period AS (
  SELECT cohort_month_start, month_index, is_last_30d, CLINIC_ID FROM active_month
  UNION ALL
  SELECT cohort_month_start, month_index, is_last_30d, CLINIC_ID FROM active_last30d
),

-- =========================
-- TAG: "outros (settled)" por período + métricas por debtor (debtor != Capim)
-- =========================
tag_obligations AS (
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
    AND v.debtor::TEXT <> (SELECT capim_debtor FROM params)
),
debtor_dict AS (
  SELECT
    cnpj::TEXT AS debtor,
    debtor_name::TEXT AS debtor_name
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS
),
tag_settlements_raw AS (
  SELECT
    o.clinic_id,
    o.obligation_dlt_id,
    o.debtor,
    s.settlement_date::DATE AS settlement_date,
    COALESCE(s.amount, 0)::NUMBER AS amount
  FROM tag_obligations o
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
    ON s._dlt_parent_id = o.obligation_dlt_id
  CROSS JOIN params p
  WHERE COALESCE(s.is_rejected, FALSE) = FALSE
    AND COALESCE(s.amount, 0) > 0
    AND s.settlement_date IS NOT NULL
    AND s.settlement_date::DATE <= p.asof_date
),
tag_monthly_obligation_debtor AS (
  SELECT
    r.clinic_id,
    r.obligation_dlt_id,
    r.debtor,
    DATE_TRUNC('month', r.settlement_date)::DATE AS settlement_month_start,
    SUM(r.amount)::NUMBER AS amount_sum_non_rejected
  FROM tag_settlements_raw r
  GROUP BY 1,2,3,4
),
tag_monthly AS (
  SELECT
    pc.cohort_month_start,
    pc.second_tx_month_start,
    m.clinic_id,
    m.debtor,
    COALESCE(d.debtor_name, m.debtor) AS debtor_name,
    DATEDIFF('month', pc.second_tx_month_start, m.settlement_month_start)::NUMBER AS month_index,
    0::NUMBER AS is_last_30d,
    COUNT(DISTINCT m.obligation_dlt_id)::NUMBER AS urs_cnt,
    SUM(m.amount_sum_non_rejected)::NUMBER AS amount_sum
  FROM tag_monthly_obligation_debtor m
  JOIN payfac_clinics pc
    ON pc.clinic_id = m.clinic_id
  LEFT JOIN debtor_dict d
    ON d.debtor = m.debtor
  CROSS JOIN params p
  WHERE m.settlement_month_start >= pc.second_tx_month_start
    AND NOT (
      m.settlement_month_start = p.current_month_start
      AND pc.cohort_month_start < p.current_month_start
      AND DATEDIFF('month', pc.second_tx_month_start, p.current_month_start) >= 1
    )
  GROUP BY 1,2,3,4,5,6,7
),
tag_last30d AS (
  SELECT
    m.cohort_month_start,
    m.second_tx_month_start,
    m.CLINIC_ID AS clinic_id,
    o.debtor,
    COALESCE(d.debtor_name, o.debtor) AS debtor_name,
    m.month_index,
    1::NUMBER AS is_last_30d,
    COUNT(DISTINCT o.obligation_dlt_id)::NUMBER AS urs_cnt,
    SUM(COALESCE(s.amount, 0))::NUMBER AS amount_sum
  FROM month_index_current m
  JOIN tag_obligations o
    ON o.clinic_id = m.CLINIC_ID
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
    ON s._dlt_parent_id = o.obligation_dlt_id
  LEFT JOIN debtor_dict d
    ON d.debtor = o.debtor
  CROSS JOIN params p
  WHERE COALESCE(s.is_rejected, FALSE) = FALSE
    AND COALESCE(s.amount, 0) > 0
    AND s.settlement_date IS NOT NULL
    AND s.settlement_date::DATE >= DATEADD('day', -p.window_days, p.asof_date)
    AND s.settlement_date::DATE <= p.asof_date
  GROUP BY 1,2,3,4,5,6,7
),
tag_period AS (
  SELECT cohort_month_start, month_index, is_last_30d, clinic_id, debtor, debtor_name, urs_cnt, amount_sum
  FROM tag_monthly
  UNION ALL
  SELECT cohort_month_start, month_index, is_last_30d, clinic_id, debtor, debtor_name, urs_cnt, amount_sum
  FROM tag_last30d
),
tag_other_clinics AS (
  -- "sinal de divisão de balcão" (nesta versão) == presença de debtors != Capim com settlement>0 no período
  SELECT DISTINCT
    cohort_month_start,
    month_index,
    is_last_30d,
    clinic_id
  FROM tag_period
),

-- =========================
-- Subgrupos: recorrentes c/ sinal (A) e desengajadas c/ sinal (B)
-- =========================
recurring_with_signal AS (
  SELECT
    'recorrentes_com_outros_tag'::TEXT AS group_key,
    a.cohort_month_start,
    a.month_index,
    a.is_last_30d,
    a.CLINIC_ID AS clinic_id
  FROM active_period a
  JOIN tag_other_clinics t
    ON t.cohort_month_start = a.cohort_month_start
   AND t.month_index = a.month_index
   AND t.is_last_30d = a.is_last_30d
   AND t.clinic_id = a.CLINIC_ID
),
disengaged_with_signal AS (
  SELECT
    'desengajadas_com_outros_tag'::TEXT AS group_key,
    t.cohort_month_start,
    t.month_index,
    t.is_last_30d,
    t.clinic_id
  FROM tag_other_clinics t
  LEFT JOIN active_period a
    ON a.cohort_month_start = t.cohort_month_start
   AND a.month_index = t.month_index
   AND a.is_last_30d = t.is_last_30d
   AND a.CLINIC_ID = t.clinic_id
  WHERE a.CLINIC_ID IS NULL
),
group_members AS (
  SELECT * FROM recurring_with_signal
  UNION ALL
  SELECT * FROM disengaged_with_signal
),
subgroup_sizes AS (
  SELECT
    group_key,
    cohort_month_start,
    month_index,
    is_last_30d,
    COUNT(DISTINCT clinic_id)::NUMBER AS subgroup_clinics_cnt
  FROM group_members
  GROUP BY 1,2,3,4
),

-- =========================
-- Shares por debtor dentro do bucket+grupo
-- =========================
tag_in_group AS (
  SELECT
    gm.group_key,
    tp.cohort_month_start,
    tp.month_index,
    tp.is_last_30d,
    tp.debtor,
    tp.debtor_name,
    SUM(tp.urs_cnt)::NUMBER AS urs_cnt,
    SUM(tp.amount_sum)::NUMBER AS amount_sum
  FROM tag_period tp
  JOIN group_members gm
    ON gm.cohort_month_start = tp.cohort_month_start
   AND gm.month_index = tp.month_index
   AND gm.is_last_30d = tp.is_last_30d
   AND gm.clinic_id = tp.clinic_id
  GROUP BY 1,2,3,4,5,6
),
cell_totals AS (
  SELECT
    group_key,
    cohort_month_start,
    month_index,
    is_last_30d,
    SUM(urs_cnt)::NUMBER AS urs_cnt_total,
    SUM(amount_sum)::NUMBER AS amount_sum_total
  FROM tag_in_group
  GROUP BY 1,2,3,4
),
cell_shares AS (
  SELECT
    p.group_key,
    p.cohort_month_start,
    p.month_index,
    p.is_last_30d,
    p.debtor,
    p.debtor_name,
    p.urs_cnt,
    p.amount_sum,
    t.urs_cnt_total,
    t.amount_sum_total,
    p.urs_cnt / NULLIF(t.urs_cnt_total, 0) AS share_urs_cnt,
    p.amount_sum / NULLIF(t.amount_sum_total, 0) AS share_amount
  FROM tag_in_group p
  JOIN cell_totals t
    ON t.group_key = p.group_key
   AND t.cohort_month_start = p.cohort_month_start
   AND t.month_index = p.month_index
   AND t.is_last_30d = p.is_last_30d
),
rank_cnt AS (
  SELECT
    s.*,
    ROW_NUMBER() OVER (
      PARTITION BY s.group_key, s.cohort_month_start, s.month_index, s.is_last_30d
      ORDER BY s.share_urs_cnt DESC NULLS LAST, s.urs_cnt DESC, s.amount_sum DESC, s.debtor_name ASC
    ) AS rnk
  FROM cell_shares s
),
rank_amt AS (
  SELECT
    s.*,
    ROW_NUMBER() OVER (
      PARTITION BY s.group_key, s.cohort_month_start, s.month_index, s.is_last_30d
      ORDER BY s.share_amount DESC NULLS LAST, s.amount_sum DESC, s.urs_cnt DESC, s.debtor_name ASC
    ) AS rnk
  FROM cell_shares s
),
out AS (
  SELECT
    group_key,
    'urs_cnt'::TEXT AS metric,
    cohort_month_start,
    month_index,
    is_last_30d,
    rnk AS rank,
    debtor,
    debtor_name,
    urs_cnt,
    amount_sum,
    urs_cnt_total,
    amount_sum_total,
    share_urs_cnt AS share
  FROM rank_cnt
  WHERE rnk <= 2
  UNION ALL
  SELECT
    group_key,
    'amount'::TEXT AS metric,
    cohort_month_start,
    month_index,
    is_last_30d,
    rnk AS rank,
    debtor,
    debtor_name,
    urs_cnt,
    amount_sum,
    urs_cnt_total,
    amount_sum_total,
    share_amount AS share
  FROM rank_amt
  WHERE rnk <= 2
)
SELECT
  o.*,
  cs.cohort_clinics_cnt,
  sg.subgroup_clinics_cnt,
  (SELECT window_days FROM params) AS window_days,
  (SELECT asof_date FROM params) AS asof_date
FROM out o
LEFT JOIN cohort_sizes cs
  ON cs.cohort_month_start = o.cohort_month_start
LEFT JOIN subgroup_sizes sg
  ON sg.group_key = o.group_key
 AND sg.cohort_month_start = o.cohort_month_start
 AND sg.month_index = o.month_index
 AND sg.is_last_30d = o.is_last_30d
ORDER BY
  group_key,
  metric,
  cohort_month_start,
  month_index,
  is_last_30d,
  rank
;

