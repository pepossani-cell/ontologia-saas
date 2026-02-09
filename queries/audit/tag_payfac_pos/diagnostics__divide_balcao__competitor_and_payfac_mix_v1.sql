-- diagnostics__divide_balcao__competitor_and_payfac_mix_v1.sql
-- Categoria: diagnostics
-- Descrição: Para clínicas com evidência de divisão (liquidação no mês com credenciadora≠Capim),
--            calcular, mês a mês:
--            (1) share Capim vs concorrentes (top N + Outros) na TAG (por valor liquidado),
--            (2) share crédito vs débito vs pix na Payfac (por valor transacionado),
--            (3) distribuição de parcelamento no crédito (Payfac; por valor).
--
-- Observações:
-- - TAG é observação parcial; ausência não implica ausência do fenômeno.
-- - Shares por valor (amount), não por contagem.
-- - Mix Payfac considera `payment_method in ('credit','debit','pix')`.
WITH
params AS (
  SELECT
    '40634135000123'::TEXT AS capim_debtor,
    '2025-09-01'::DATE AS min_month,
    45::NUMBER AS max_load0_lag_days,
    6::NUMBER AS top_n_competitors
),

-- Loads "confiáveis" disponíveis na view enriquecida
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

-- Payfac base (mês)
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
payfac_months AS (
  SELECT DISTINCT
    DATE_TRUNC('month', tx_date)::DATE AS cohort_month
  FROM payfac_tx
  WHERE DATE_TRUNC('month', tx_date)::DATE BETWEEN (SELECT min_month FROM params) AND (SELECT max_month FROM effective_max_month)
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

-- Clínicas com evidência de divisão no mês (sinal: credenciadora≠Capim com liquidação no mês)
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

-- (1) TAG: valor liquidado por "credenciadora" (debtor) dentro das clínicas com divisão
tag_settlements_by_debtor AS (
  SELECT
    m.cohort_month,
    m.is_partial_month,
    m.month_end,
    m.load0_inserted_at,
    o.debtor,
    COALESCE(d.debtor_name, IFF(o.debtor = (SELECT capim_debtor FROM params), 'Capim', NULL)) AS debtor_name,
    SUM(COALESCE(s.amount, 0))::NUMBER AS amount_settled
  FROM load0_filtered m
  JOIN divide_clinics_month dc
    ON dc.cohort_month = m.cohort_month
   AND dc.load0_inserted_at = m.load0_inserted_at
  JOIN tag_obligations_load0 o
    ON o.load_inserted_at = m.load0_inserted_at
   AND o.clinic_id = dc.clinic_id
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
    ON s._dlt_parent_id = o.obligation_dlt_id
  LEFT JOIN debtor_dict d
    ON d.debtor = o.debtor
  WHERE COALESCE(s.is_rejected, FALSE) = FALSE
    AND COALESCE(s.amount, 0) > 0
    AND s.settlement_date IS NOT NULL
    AND CAST(s.settlement_date AS DATE) BETWEEN m.month_start AND m.month_end
  GROUP BY 1,2,3,4,5,6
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
    CASE
      WHEN t.debtor = (SELECT capim_debtor FROM params) THEN 'Capim'
      WHEN tc.debtor IS NOT NULL THEN tc.debtor_name
      ELSE 'Outros'
    END AS bucket,
    SUM(t.amount_settled) AS amount_settled
  FROM tag_settlements_by_debtor t
  LEFT JOIN top_competitors tc
    ON tc.debtor = t.debtor
  GROUP BY 1,2,3,4,5
),
tag_competitor_share AS (
  SELECT
    'competitor_share'::TEXT AS section,
    cohort_month,
    is_partial_month,
    month_end,
    load0_inserted_at,
    bucket AS category,
    amount_settled,
    SUM(amount_settled) OVER (PARTITION BY cohort_month) AS total_amount,
    IFF(total_amount > 0, amount_settled / total_amount, NULL) AS share
  FROM tag_competitor_buckets
),

-- (2) Payfac: crédito vs débito (somente cartão) dentro das clínicas com divisão
payfac_payment_method AS (
  SELECT
    m.cohort_month,
    m.is_partial_month,
    SUM(IFF(t.payment_method_norm = 'credit', t.transaction_amount, 0)) AS amount_credit,
    SUM(IFF(t.payment_method_norm = 'debit', t.transaction_amount, 0)) AS amount_debit,
    SUM(IFF(t.payment_method_norm = 'pix', t.transaction_amount, 0)) AS amount_pix
  FROM load0_filtered m
  JOIN divide_clinics_month dc
    ON dc.cohort_month = m.cohort_month
   AND dc.load0_inserted_at = m.load0_inserted_at
  JOIN payfac_tx t
    ON t.clinic_id = dc.clinic_id
   AND DATE_TRUNC('month', t.tx_date)::DATE = m.cohort_month
  WHERE t.payment_method_norm IN ('credit', 'debit', 'pix')
  GROUP BY 1,2
),
payfac_payment_method_long AS (
  SELECT
    'payment_method_share'::TEXT AS section,
    cohort_month,
    is_partial_month,
    NULL::DATE AS month_end,
    NULL::TIMESTAMP_NTZ AS load0_inserted_at,
    'Crédito'::TEXT AS category,
    amount_credit AS amount,
    (amount_credit + amount_debit + amount_pix) AS total_amount,
    IFF(total_amount > 0, amount_credit / total_amount, NULL) AS share
  FROM payfac_payment_method

  UNION ALL

  SELECT
    'payment_method_share'::TEXT AS section,
    cohort_month,
    is_partial_month,
    NULL::DATE AS month_end,
    NULL::TIMESTAMP_NTZ AS load0_inserted_at,
    'Débito'::TEXT AS category,
    amount_debit AS amount,
    (amount_credit + amount_debit + amount_pix) AS total_amount,
    IFF(total_amount > 0, amount_debit / total_amount, NULL) AS share
  FROM payfac_payment_method

  UNION ALL

  SELECT
    'payment_method_share'::TEXT AS section,
    cohort_month,
    is_partial_month,
    NULL::DATE AS month_end,
    NULL::TIMESTAMP_NTZ AS load0_inserted_at,
    'Pix'::TEXT AS category,
    amount_pix AS amount,
    (amount_credit + amount_debit + amount_pix) AS total_amount,
    IFF(total_amount > 0, amount_pix / total_amount, NULL) AS share
  FROM payfac_payment_method
),

-- (3) Payfac: parcelamento no crédito (shares por valor)
credit_installments AS (
  SELECT
    m.cohort_month,
    m.is_partial_month,
    CASE
      WHEN t.installments <= 1 THEN '1x'
      WHEN t.installments BETWEEN 2 AND 3 THEN '2-3x'
      WHEN t.installments BETWEEN 4 AND 6 THEN '4-6x'
      WHEN t.installments BETWEEN 7 AND 12 THEN '7-12x'
      ELSE '13x+'
    END AS bucket,
    SUM(t.transaction_amount) AS amount
  FROM load0_filtered m
  JOIN divide_clinics_month dc
    ON dc.cohort_month = m.cohort_month
   AND dc.load0_inserted_at = m.load0_inserted_at
  JOIN payfac_tx t
    ON t.clinic_id = dc.clinic_id
   AND DATE_TRUNC('month', t.tx_date)::DATE = m.cohort_month
  WHERE t.payment_method_norm = 'credit'
  GROUP BY 1,2,3
),
credit_installments_share AS (
  SELECT
    'credit_installments_share'::TEXT AS section,
    cohort_month,
    is_partial_month,
    NULL::DATE AS month_end,
    NULL::TIMESTAMP_NTZ AS load0_inserted_at,
    bucket AS category,
    amount,
    SUM(amount) OVER (PARTITION BY cohort_month) AS total_amount,
    IFF(total_amount > 0, amount / total_amount, NULL) AS share
  FROM credit_installments
)

SELECT * FROM tag_competitor_share
UNION ALL
SELECT * FROM payfac_payment_method_long
UNION ALL
SELECT * FROM credit_installments_share
ORDER BY section, cohort_month, category
;

