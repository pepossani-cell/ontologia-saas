-- diagnostics__payfac_cohort_month_observability__mode_a__due_vs_header_expected_v1.sql
-- Categoria: diagnostics
-- Descrição: coorte Payfac por mês (modo A) — efeito de usar due_date (obrigação) vs expected_settlement_date (header)
--
-- Âncora temporal:
-- - Eixo X = mês da transação Payfac `status='processed'` (coorte do mês).
-- - Load0(M) = primeiro load (inserted_at) com data > fim de M, dentro da view `DLT_TAG_RECEIVABLES_ENRICHED_V1`.
--
-- Métricas (no Load0 do mês):
-- - Div(due_obrig) = existe obrigação com due_date em M e liquidação não rejeitada > 0, com credenciadora≠Capim
-- - Div(header_exp) = existe agenda (header) com header_expected_settlement_date em M e liquidação não rejeitada > 0, com credenciadora≠Capim
--
-- Observação:
-- - `header_expected_settlement_date` é um atributo do header (posição/ativo) e pode divergir do due_date de obrigações.
-- - TAG é observação parcial; ausência não implica ausência do fenômeno.
WITH
params AS (
  SELECT
    '40634135000123'::TEXT AS capim_debtor,
    45::NUMBER AS max_load0_lag_days
),
loads AS (
  SELECT
    load_inserted_at,
    CAST(load_inserted_at AS DATE) AS load_date
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  GROUP BY 1
),
payfac_tx AS (
  SELECT
    clinic_id,
    CAST(payfac_transaction_date AS DATE) AS tx_date
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
),
payfac_by_month AS (
  SELECT
    DATE_TRUNC('month', tx_date)::DATE AS cohort_month,
    clinic_id,
    COUNT(*)::NUMBER AS n_transacoes
  FROM payfac_tx
  GROUP BY 1,2
),
cohorts AS (
  SELECT
    cohort_month,
    LAST_DAY(cohort_month)::DATE AS cohort_month_end,
    DATE_TRUNC('month', cohort_month)::DATE AS month_start,
    LAST_DAY(cohort_month)::DATE AS month_end
  FROM payfac_by_month
  GROUP BY 1,2,3,4
),
load0_by_month AS (
  SELECT
    c.cohort_month,
    c.cohort_month_end,
    c.month_start,
    c.month_end,
    MIN(l.load_inserted_at) AS load0_inserted_at
  FROM cohorts c
  JOIN loads l
    ON l.load_date > c.cohort_month_end
  GROUP BY 1,2,3,4
),
load0_filtered AS (
  SELECT
    cohort_month,
    cohort_month_end,
    month_start,
    month_end,
    load0_inserted_at,
    DATEDIFF('day', cohort_month_end, CAST(load0_inserted_at AS DATE))::NUMBER AS load0_lag_days
  FROM load0_by_month
  WHERE DATEDIFF('day', cohort_month_end, CAST(load0_inserted_at AS DATE)) <= (SELECT max_load0_lag_days FROM params)
),
universes AS (
  SELECT
    m.cohort_month,
    m.month_start,
    m.month_end,
    m.load0_inserted_at,
    'payfac_month_any'::TEXT AS payfac_universe,
    p.clinic_id
  FROM load0_filtered m
  JOIN payfac_by_month p
    ON p.cohort_month = m.cohort_month
  WHERE p.n_transacoes >= 1

  UNION ALL

  SELECT
    m.cohort_month,
    m.month_start,
    m.month_end,
    m.load0_inserted_at,
    'payfac_month_k3'::TEXT AS payfac_universe,
    p.clinic_id
  FROM load0_filtered m
  JOIN payfac_by_month p
    ON p.cohort_month = m.cohort_month
  WHERE p.n_transacoes >= 3
),
tag_obligations_load0 AS (
  SELECT
    load_inserted_at,
    clinic_id,
    debtor::TEXT AS debtor,
    header_expected_settlement_date,
    obligation_dlt_id,
    due_date,
    settlement_amount_sum_non_rejected
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE clinic_id IS NOT NULL
    AND obligation_dlt_id IS NOT NULL
),
div_due_obligation_month AS (
  SELECT DISTINCT
    u.cohort_month,
    u.load0_inserted_at,
    u.payfac_universe,
    u.clinic_id
  FROM universes u
  JOIN tag_obligations_load0 o
    ON o.load_inserted_at = u.load0_inserted_at
   AND o.clinic_id = u.clinic_id
  WHERE o.debtor <> (SELECT capim_debtor FROM params)
    AND COALESCE(o.settlement_amount_sum_non_rejected, 0) > 0
    AND o.due_date IS NOT NULL
    AND CAST(o.due_date AS DATE) BETWEEN u.month_start AND u.month_end
),
div_header_expected_month AS (
  SELECT DISTINCT
    u.cohort_month,
    u.load0_inserted_at,
    u.payfac_universe,
    u.clinic_id
  FROM universes u
  JOIN tag_obligations_load0 o
    ON o.load_inserted_at = u.load0_inserted_at
   AND o.clinic_id = u.clinic_id
  WHERE o.debtor <> (SELECT capim_debtor FROM params)
    AND COALESCE(o.settlement_amount_sum_non_rejected, 0) > 0
    AND o.header_expected_settlement_date IS NOT NULL
    AND CAST(o.header_expected_settlement_date AS DATE) BETWEEN u.month_start AND u.month_end
),
out AS (
  SELECT
    'due_vs_header_expected'::TEXT AS section,
    u.cohort_month,
    u.month_end AS cohort_month_end,
    u.load0_inserted_at,
    u.payfac_universe,
    COUNT(DISTINCT u.clinic_id)::NUMBER AS payfac_clinics_cnt,

    COUNT(DISTINCT IFF(due.clinic_id IS NOT NULL, u.clinic_id, NULL))::NUMBER AS div_due_obligation_month_cnt,
    ROUND(100 * div_due_obligation_month_cnt / NULLIF(payfac_clinics_cnt, 0), 4) AS pct_div_due_obligation_month,

    COUNT(DISTINCT IFF(hdr.clinic_id IS NOT NULL, u.clinic_id, NULL))::NUMBER AS div_header_expected_month_cnt,
    ROUND(100 * div_header_expected_month_cnt / NULLIF(payfac_clinics_cnt, 0), 4) AS pct_div_header_expected_month
  FROM universes u
  LEFT JOIN div_due_obligation_month due
    ON due.cohort_month = u.cohort_month
   AND due.load0_inserted_at = u.load0_inserted_at
   AND due.payfac_universe = u.payfac_universe
   AND due.clinic_id = u.clinic_id
  LEFT JOIN div_header_expected_month hdr
    ON hdr.cohort_month = u.cohort_month
   AND hdr.load0_inserted_at = u.load0_inserted_at
   AND hdr.payfac_universe = u.payfac_universe
   AND hdr.clinic_id = u.clinic_id
  GROUP BY 1,2,3,4,5
)
SELECT *
FROM out
ORDER BY cohort_month, payfac_universe
;

