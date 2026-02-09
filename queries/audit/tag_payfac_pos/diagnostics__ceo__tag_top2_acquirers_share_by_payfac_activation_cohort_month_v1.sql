-- diagnostics__ceo__tag_top2_acquirers_share_by_payfac_activation_cohort_month_v1.sql
-- Categoria: diagnostics
-- Descrição: Para cada coorte mensal (ativação Payfac = 2ª transação processed),
--            encontra as 2 credenciadoras (debtor) com maior share de URs observadas na TAG
--            em uma janela recente (últimos 30 dias; status='settled').
--
-- Saída:
-- - 1 linha por (cohort_month_start × metric × rank[1..2])
-- - metric = 'urs_cnt' (share por contagem) ou 'amount' (share por valor)
--
-- Notas:
-- - "UR" aqui é aproximada pelo grão tabular em `SOURCE_TAG_RECEIVABLES_AGENDAS` deduplicado.
-- - Janela: settlement_date em [asof-30d, asof], apenas status='settled'.
WITH
params AS (
  SELECT
    CURRENT_DATE()::DATE AS asof_date,
    30::NUMBER AS window_days,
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
    DATE_TRUNC('month', tx_date)::DATE AS cohort_month_start
  FROM tx_ranked
  QUALIFY rn = 2
),
cohorts AS (
  SELECT
    cohort_month_start,
    CLINIC_ID
  FROM second_tx
  WHERE cohort_month_start >= (SELECT min_cohort_month FROM params)
),
cohort_sizes AS (
  SELECT
    cohort_month_start,
    COUNT(DISTINCT CLINIC_ID)::NUMBER AS cohort_clinics_cnt
  FROM cohorts
  GROUP BY 1
),
tag_dedup AS (
  -- Dedup conservador (duplicatas exatas existem na SOURCE_STAGING)
  SELECT
    t.*
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS t
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY
      clinic_id,
      due_date,
      settlement_date,
      payment_scheme,
      amount,
      status,
      asset_holder,
      debtor,
      is_capim_pos,
      bank_account,
      doc_recipient,
      optin_request_timestamp
    ORDER BY optin_request_timestamp DESC
  ) = 1
),
tag_window AS (
  SELECT
    c.cohort_month_start,
    t.clinic_id,
    t.debtor::TEXT AS debtor,
    t.amount::NUMBER AS amount
  FROM tag_dedup t
  JOIN cohorts c
    ON c.CLINIC_ID = t.clinic_id
  CROSS JOIN params p
  WHERE t.status = 'settled'
    AND t.settlement_date IS NOT NULL
    AND t.settlement_date::DATE >= DATEADD('day', -p.window_days, p.asof_date)
    AND t.settlement_date::DATE <= p.asof_date
    AND t.debtor IS NOT NULL
),
debtor_dict AS (
  SELECT
    cnpj::TEXT AS debtor,
    debtor_name::TEXT AS debtor_name
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS
),
by_cohort_debtor AS (
  SELECT
    w.cohort_month_start,
    w.debtor,
    COALESCE(d.debtor_name, IFF(w.debtor = '40634135000123', 'CAPIM', w.debtor)) AS debtor_name,
    COUNT(*)::NUMBER AS urs_cnt,
    SUM(COALESCE(w.amount, 0))::NUMBER AS amount_sum
  FROM tag_window w
  LEFT JOIN debtor_dict d
    ON d.debtor = w.debtor
  GROUP BY 1,2,3
),
totals AS (
  SELECT
    cohort_month_start,
    SUM(urs_cnt)::NUMBER AS urs_cnt_total,
    SUM(amount_sum)::NUMBER AS amount_sum_total
  FROM by_cohort_debtor
  GROUP BY 1
),
shares AS (
  SELECT
    b.cohort_month_start,
    b.debtor,
    b.debtor_name,
    b.urs_cnt,
    b.amount_sum,
    t.urs_cnt_total,
    t.amount_sum_total,
    b.urs_cnt / NULLIF(t.urs_cnt_total, 0) AS share_urs_cnt,
    b.amount_sum / NULLIF(t.amount_sum_total, 0) AS share_amount
  FROM by_cohort_debtor b
  JOIN totals t
    ON t.cohort_month_start = b.cohort_month_start
),
rank_cnt AS (
  SELECT
    s.*,
    ROW_NUMBER() OVER (
      PARTITION BY s.cohort_month_start
      ORDER BY s.share_urs_cnt DESC NULLS LAST, s.urs_cnt DESC, s.amount_sum DESC, s.debtor_name ASC
    ) AS rnk
  FROM shares s
),
rank_amt AS (
  SELECT
    s.*,
    ROW_NUMBER() OVER (
      PARTITION BY s.cohort_month_start
      ORDER BY s.share_amount DESC NULLS LAST, s.amount_sum DESC, s.urs_cnt DESC, s.debtor_name ASC
    ) AS rnk
  FROM shares s
),
out AS (
  SELECT
    'urs_cnt'::TEXT AS metric,
    r.cohort_month_start,
    r.rnk AS rank,
    r.debtor,
    r.debtor_name,
    r.urs_cnt,
    r.amount_sum,
    r.urs_cnt_total,
    r.amount_sum_total,
    r.share_urs_cnt AS share
  FROM rank_cnt r
  WHERE r.rnk <= 2
  UNION ALL
  SELECT
    'amount'::TEXT AS metric,
    r.cohort_month_start,
    r.rnk AS rank,
    r.debtor,
    r.debtor_name,
    r.urs_cnt,
    r.amount_sum,
    r.urs_cnt_total,
    r.amount_sum_total,
    r.share_amount AS share
  FROM rank_amt r
  WHERE r.rnk <= 2
)
SELECT
  o.*,
  cs.cohort_clinics_cnt,
  (SELECT window_days FROM params) AS window_days,
  (SELECT asof_date FROM params) AS asof_date
FROM out o
LEFT JOIN cohort_sizes cs
  ON cs.cohort_month_start = o.cohort_month_start
ORDER BY
  metric,
  cohort_month_start,
  rank
;

