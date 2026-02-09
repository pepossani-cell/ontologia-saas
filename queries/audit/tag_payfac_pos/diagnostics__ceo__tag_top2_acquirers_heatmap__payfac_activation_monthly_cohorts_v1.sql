-- diagnostics__ceo__tag_top2_acquirers_heatmap__payfac_activation_monthly_cohorts_v1.sql
-- Categoria: diagnostics
-- Descrição:
--   Heatmaps (insumo) por coorte mensal de ativação Payfac (2ª tx processed) × month_index (M0..),
--   retornando Top 2 credenciadoras (debtor) por share de URs (proxy) na TAG, no mesmo recorte temporal.
--
-- Saída:
-- - 1 linha por (metric × cohort_month_start × month_index × is_last_30d × rank[1..2])
-- - metric ∈ {'urs_cnt','amount'}
-- - share é dentro do "bucket" (coorte×month_index×is_last_30d), isto é, entre debtors observados na TAG no período.
--
-- Definições:
-- - Coorte (Payfac): DATE_TRUNC('month', second_tx_date) onde second_tx_date é a 2ª transação processed (dedup por PAYFAC_TRANSACTION_ID).
-- - Período TAG: settlement_date (confirmado; status settled no nível de settlements) por mês (DATE_TRUNC('month')).
-- - URs (proxy): count DISTINCT obligation_dlt_id com settlement não rejeitado > 0 no período (por debtor).
-- - Valor: sum(amount) de settlements não rejeitados (>0) no período (por debtor).
-- - Para o mês corrente (incompleto), substituir MTD por "últimos 30 dias" (rolling) para coortes anteriores.
WITH
params AS (
  SELECT
    CURRENT_DATE()::DATE AS asof_date,
    DATE_TRUNC('month', CURRENT_DATE())::DATE AS current_month_start,
    '2025-06-01'::DATE AS min_cohort_month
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
tag_obligations AS (
  -- Reduce scan: apenas obrigações de clínicas Payfac; mapeia obrigação -> debtor.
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
  -- Agrega por obrigação×mês×debtor para contar URs (proxy) por obrigação (não por linhas de settlement).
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
    COALESCE(d.debtor_name, IFF(m.debtor = '40634135000123', 'CAPIM', m.debtor)) AS debtor_name,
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
tag_last30d AS (
  SELECT
    m.cohort_month_start,
    m.second_tx_month_start,
    m.CLINIC_ID AS clinic_id,
    o.debtor,
    COALESCE(d.debtor_name, IFF(o.debtor = '40634135000123', 'CAPIM', o.debtor)) AS debtor_name,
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
    AND s.settlement_date::DATE >= DATEADD('day', -30, p.asof_date)
    AND s.settlement_date::DATE <= p.asof_date
  GROUP BY 1,2,3,4,5,6,7
),
tag_period AS (
  SELECT * FROM tag_monthly
  UNION ALL
  SELECT * FROM tag_last30d
),
cell_totals AS (
  SELECT
    cohort_month_start,
    month_index,
    is_last_30d,
    SUM(urs_cnt)::NUMBER AS urs_cnt_total,
    SUM(amount_sum)::NUMBER AS amount_sum_total
  FROM tag_period
  GROUP BY 1,2,3
),
cell_shares AS (
  SELECT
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
  FROM tag_period p
  JOIN cell_totals t
    ON t.cohort_month_start = p.cohort_month_start
   AND t.month_index = p.month_index
   AND t.is_last_30d = p.is_last_30d
),
rank_cnt AS (
  SELECT
    s.*,
    ROW_NUMBER() OVER (
      PARTITION BY s.cohort_month_start, s.month_index, s.is_last_30d
      ORDER BY s.share_urs_cnt DESC NULLS LAST, s.urs_cnt DESC, s.amount_sum DESC, s.debtor_name ASC
    ) AS rnk
  FROM cell_shares s
),
rank_amt AS (
  SELECT
    s.*,
    ROW_NUMBER() OVER (
      PARTITION BY s.cohort_month_start, s.month_index, s.is_last_30d
      ORDER BY s.share_amount DESC NULLS LAST, s.amount_sum DESC, s.urs_cnt DESC, s.debtor_name ASC
    ) AS rnk
  FROM cell_shares s
),
out AS (
  SELECT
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
  (SELECT asof_date FROM params) AS asof_date
FROM out o
LEFT JOIN cohort_sizes cs
  ON cs.cohort_month_start = o.cohort_month_start
ORDER BY
  metric,
  cohort_month_start,
  month_index,
  is_last_30d,
  rank
;

