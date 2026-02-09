-- diagnostics__divide_balcao__competitor_and_installments__segments_v1.sql
-- Categoria: diagnostics
-- Descrição: Clínicas com evidência de divisão (TAG) — comparar, mês a mês:
--            baseline (recorrentes) vs transição (reativadas + desativadas).
--            Saídas:
--            (1) share por credenciadora na TAG (por valor liquidado)
--            (2) distribuição de parcelamento no crédito (Payfac; por valor)
--
-- Regras de grupo (mês M):
-- - baseline: continuing (transacionou em M e em M-1)
-- - transition: reactivated (transacionou em M, não em M-1, mas já tinha antes) OU
--               deactivated (não transacionou em M, mas transacionou em M-1)
--
-- Nota (Payfac, para desativadas):
-- - Para parcelamento/valor Payfac, desativadas usam o mês M-1 por definição.
WITH
params AS (
  SELECT
    '40634135000123'::TEXT AS capim_debtor,
    '2025-09-01'::DATE AS min_month,
    45::NUMBER AS max_load0_lag_days,
    4::NUMBER AS top_n_competitors
),

loads AS (
  SELECT
    load_inserted_at,
    CAST(load_inserted_at AS DATE) AS load_date
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  GROUP BY 1
),
latest_load AS (
  SELECT
    MAX(load_inserted_at) AS latest_load_inserted_at,
    MAX(load_date) AS latest_load_date
  FROM loads
),
effective_max_month AS (
  SELECT
    DATE_TRUNC('month', latest_load_date)::DATE AS max_month,
    latest_load_inserted_at,
    latest_load_date
  FROM latest_load
),

payfac_tx AS (
  SELECT
    clinic_id,
    CAST(payfac_transaction_date AS DATE) AS tx_date,
    LOWER(COALESCE(payment_method, '')) AS payment_method_norm,
    COALESCE(installments, 1)::NUMBER AS installments,
    COALESCE(transaction_amount, 0)::NUMBER AS transaction_amount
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
payfac_by_month AS (
  SELECT
    DATE_TRUNC('month', tx_date)::DATE AS cohort_month,
    clinic_id,
    COUNT(*)::NUMBER AS n_transacoes
  FROM payfac_tx
  GROUP BY 1,2
),
payfac_months AS (
  SELECT DISTINCT
    cohort_month
  FROM payfac_by_month
  WHERE cohort_month BETWEEN (SELECT min_month FROM params) AND (SELECT max_month FROM effective_max_month)
),
months AS (
  SELECT
    m.cohort_month,
    DATE_TRUNC('month', m.cohort_month)::DATE AS month_start,
    IFF(
      m.cohort_month = (SELECT max_month FROM effective_max_month),
      DATEADD('day', -1, (SELECT latest_load_date FROM effective_max_month))::DATE,
      LAST_DAY(m.cohort_month)::DATE
    ) AS month_end_effective,
    IFF(m.cohort_month = (SELECT max_month FROM effective_max_month), TRUE, FALSE) AS is_partial_month
  FROM payfac_months m
),

load0_by_month AS (
  SELECT
    m.cohort_month,
    m.month_start,
    m.month_end_effective AS month_end,
    m.is_partial_month,
    MIN(l.load_inserted_at) AS load0_inserted_at
  FROM months m
  JOIN loads l
    ON l.load_date > m.month_end_effective
  GROUP BY 1,2,3,4
),
load0_filtered AS (
  SELECT
    cohort_month,
    month_start,
    month_end,
    is_partial_month,
    load0_inserted_at,
    DATEDIFF('day', month_end, CAST(load0_inserted_at AS DATE))::NUMBER AS load0_lag_days
  FROM load0_by_month
  WHERE DATEDIFF('day', month_end, CAST(load0_inserted_at AS DATE)) <= (SELECT max_load0_lag_days FROM params)
),

debtor_dict AS (
  SELECT
    cnpj::TEXT AS debtor,
    debtor_name
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS
),

tag_obligations_load0 AS (
  SELECT
    load_inserted_at,
    clinic_id,
    debtor::TEXT AS debtor,
    obligation_dlt_id
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE clinic_id IS NOT NULL
    AND obligation_dlt_id IS NOT NULL
),

divide_clinics_month AS (
  SELECT DISTINCT
    m.cohort_month,
    m.month_start,
    m.month_end,
    m.is_partial_month,
    m.load0_inserted_at,
    o.clinic_id
  FROM load0_filtered m
  JOIN tag_obligations_load0 o
    ON o.load_inserted_at = m.load0_inserted_at
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
    ON s._dlt_parent_id = o.obligation_dlt_id
  WHERE o.debtor <> (SELECT capim_debtor FROM params)
    AND COALESCE(s.is_rejected, FALSE) = FALSE
    AND COALESCE(s.amount, 0) > 0
    AND s.settlement_date IS NOT NULL
    AND CAST(s.settlement_date AS DATE) BETWEEN m.month_start AND m.month_end
),

all_pairs AS (
  SELECT
    cohort_month,
    clinic_id
  FROM payfac_by_month
  WHERE cohort_month BETWEEN (SELECT min_month FROM params) AND (SELECT max_month FROM effective_max_month)

  UNION

  SELECT
    DATEADD('month', 1, cohort_month)::DATE AS cohort_month,
    clinic_id
  FROM payfac_by_month
  WHERE cohort_month < (SELECT max_month FROM effective_max_month)
    AND cohort_month >= (SELECT min_month FROM params)
),

clinic_month_segment AS (
  SELECT
    m.cohort_month,
    m.month_start,
    m.month_end,
    m.is_partial_month,
    m.load0_inserted_at,
    p.clinic_id,
    COALESCE(curr.n_transacoes, 0)::NUMBER AS n_current,
    COALESCE(prev.n_transacoes, 0)::NUMBER AS n_prev,
    fe.first_ever_tx_date,
    CASE
      WHEN COALESCE(curr.n_transacoes, 0) > 0 AND COALESCE(prev.n_transacoes, 0) > 0
        THEN 'continuing'
      WHEN COALESCE(curr.n_transacoes, 0) > 0 AND COALESCE(prev.n_transacoes, 0) = 0 AND fe.first_ever_tx_date < m.month_start
        THEN 'reactivated'
      WHEN COALESCE(curr.n_transacoes, 0) = 0 AND COALESCE(prev.n_transacoes, 0) > 0
        THEN 'deactivated'
      ELSE NULL
    END AS segment,
    CASE
      WHEN segment = 'continuing' THEN 'baseline'
      WHEN segment = 'deactivated' THEN 'deactivated'
      WHEN segment = 'reactivated' THEN 'reactivated'
      ELSE NULL
    END AS group_label,
    IFF(segment = 'deactivated', DATEADD('month', -1, m.cohort_month)::DATE, m.cohort_month) AS effective_payfac_month
  FROM load0_filtered m
  JOIN all_pairs p
    ON p.cohort_month = m.cohort_month
  JOIN first_ever fe
    ON fe.clinic_id = p.clinic_id
  LEFT JOIN payfac_by_month curr
    ON curr.cohort_month = m.cohort_month
   AND curr.clinic_id = p.clinic_id
  LEFT JOIN payfac_by_month prev
    ON prev.cohort_month = DATEADD('month', -1, m.cohort_month)::DATE
   AND prev.clinic_id = p.clinic_id
  WHERE group_label IS NOT NULL
),

base_divide AS (
  SELECT
    dc.cohort_month,
    dc.month_end,
    dc.is_partial_month,
    dc.load0_inserted_at,
    s.group_label,
    s.segment,
    s.effective_payfac_month,
    dc.clinic_id
  FROM divide_clinics_month dc
  JOIN clinic_month_segment s
    ON s.cohort_month = dc.cohort_month
   AND s.load0_inserted_at = dc.load0_inserted_at
   AND s.clinic_id = dc.clinic_id
),

-- TAG: valor liquidado por debtor dentro dos grupos
tag_settlements_by_debtor AS (
  SELECT
    b.cohort_month,
    b.is_partial_month,
    b.month_end,
    b.load0_inserted_at,
    b.group_label,
    o.debtor,
    COALESCE(d.debtor_name, IFF(o.debtor = (SELECT capim_debtor FROM params), 'Capim', NULL)) AS debtor_name,
    SUM(COALESCE(s.amount, 0))::NUMBER AS amount_settled
  FROM base_divide b
  JOIN tag_obligations_load0 o
    ON o.load_inserted_at = b.load0_inserted_at
   AND o.clinic_id = b.clinic_id
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
    ON s._dlt_parent_id = o.obligation_dlt_id
  LEFT JOIN debtor_dict d
    ON d.debtor = o.debtor
  WHERE COALESCE(s.is_rejected, FALSE) = FALSE
    AND COALESCE(s.amount, 0) > 0
    AND s.settlement_date IS NOT NULL
    AND CAST(s.settlement_date AS DATE) BETWEEN b.cohort_month AND b.month_end
  GROUP BY 1,2,3,4,5,6,7
),
top_competitors AS (
  SELECT
    debtor,
    COALESCE(debtor_name, debtor) AS debtor_name,
    SUM(amount_settled) AS amount_total,
    ROW_NUMBER() OVER (ORDER BY SUM(amount_settled) DESC) AS rn
  FROM tag_settlements_by_debtor
  WHERE debtor <> (SELECT capim_debtor FROM params)
  GROUP BY 1,2
  QUALIFY rn <= (SELECT top_n_competitors FROM params)
),
tag_competitor_buckets AS (
  SELECT
    t.cohort_month,
    t.is_partial_month,
    t.month_end,
    t.load0_inserted_at,
    t.group_label,
    CASE
      WHEN t.debtor = (SELECT capim_debtor FROM params) THEN 'Capim'
      WHEN tc.debtor IS NOT NULL THEN tc.debtor_name
      ELSE 'Outros'
    END AS bucket,
    SUM(t.amount_settled) AS amount_settled
  FROM tag_settlements_by_debtor t
  LEFT JOIN top_competitors tc
    ON tc.debtor = t.debtor
  GROUP BY 1,2,3,4,5,6
),
competitor_share AS (
  SELECT
    'competitor_share_seg'::TEXT AS section,
    cohort_month,
    is_partial_month,
    month_end,
    load0_inserted_at,
    group_label,
    bucket AS category,
    amount_settled AS amount,
    SUM(amount_settled) OVER (PARTITION BY cohort_month, group_label) AS total_amount,
    IFF(total_amount > 0, amount_settled / total_amount, NULL) AS share
  FROM tag_competitor_buckets
),

-- Payfac: parcelamento crédito por grupo
credit_installments AS (
  SELECT
    b.cohort_month,
    b.is_partial_month,
    b.month_end,
    b.load0_inserted_at,
    b.group_label,
    CASE
      WHEN t.installments <= 1 THEN '1x'
      WHEN t.installments BETWEEN 2 AND 3 THEN '2-3x'
      WHEN t.installments BETWEEN 4 AND 6 THEN '4-6x'
      WHEN t.installments BETWEEN 7 AND 12 THEN '7-12x'
      ELSE '13x+'
    END AS bucket,
    SUM(t.transaction_amount) AS amount
  FROM base_divide b
  JOIN payfac_tx t
    ON t.clinic_id = b.clinic_id
   AND DATE_TRUNC('month', t.tx_date)::DATE = b.effective_payfac_month
  WHERE t.payment_method_norm = 'credit'
  GROUP BY 1,2,3,4,5,6
),
credit_installments_share AS (
  SELECT
    'credit_installments_share_seg'::TEXT AS section,
    cohort_month,
    is_partial_month,
    month_end,
    load0_inserted_at,
    group_label,
    bucket AS category,
    amount,
    SUM(amount) OVER (PARTITION BY cohort_month, group_label) AS total_amount,
    IFF(total_amount > 0, amount / total_amount, NULL) AS share
  FROM credit_installments
),

clinics_cnt AS (
  SELECT
    'clinics_cnt_seg'::TEXT AS section,
    cohort_month,
    MAX(is_partial_month) AS is_partial_month,
    MAX(month_end) AS month_end,
    MAX(load0_inserted_at) AS load0_inserted_at,
    group_label,
    'Clínicas'::TEXT AS category,
    COUNT(DISTINCT clinic_id)::NUMBER AS amount,
    NULL::NUMBER AS total_amount,
    NULL::FLOAT AS share
  FROM base_divide
  GROUP BY 1,2,6,7
),

-- Volume total do grupo (inclui clínicas sem evidência de divisão)
clinics_cnt_total_by_segment AS (
  SELECT
    'clinics_cnt_total_seg'::TEXT AS section,
    s.cohort_month,
    MAX(s.is_partial_month) AS is_partial_month,
    MAX(s.month_end) AS month_end,
    MAX(s.load0_inserted_at) AS load0_inserted_at,
    s.group_label,
    s.segment AS category,
    COUNT(DISTINCT s.clinic_id)::NUMBER AS amount,
    NULL::NUMBER AS total_amount,
    NULL::FLOAT AS share
  FROM clinic_month_segment s
  WHERE s.group_label IS NOT NULL
    AND s.segment IS NOT NULL
  GROUP BY 1,2,6,7
),

-- Volume com evidência de divisão (por segmento específico)
clinics_cnt_divide_by_segment AS (
  SELECT
    'clinics_cnt_divide_seg'::TEXT AS section,
    b.cohort_month,
    MAX(b.is_partial_month) AS is_partial_month,
    MAX(b.month_end) AS month_end,
    MAX(b.load0_inserted_at) AS load0_inserted_at,
    b.group_label,
    b.segment AS category,
    COUNT(DISTINCT b.clinic_id)::NUMBER AS amount,
    NULL::NUMBER AS total_amount,
    NULL::FLOAT AS share
  FROM base_divide b
  GROUP BY 1,2,6,7
)

SELECT * FROM competitor_share
UNION ALL
SELECT * FROM credit_installments_share
UNION ALL
SELECT * FROM clinics_cnt
UNION ALL
SELECT * FROM clinics_cnt_total_by_segment
UNION ALL
SELECT * FROM clinics_cnt_divide_by_segment
ORDER BY section, group_label, cohort_month, category
;

