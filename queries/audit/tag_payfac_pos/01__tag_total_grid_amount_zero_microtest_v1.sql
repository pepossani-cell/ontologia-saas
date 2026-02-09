-- Audit — TAG `total` grid (amount=0) — micro teste — v1
--
-- Objetivo:
-- - Caracterizar o padrão de `status='total'` com `amount=0` (grid/placeholder),
--   no contexto de clínicas com Capininha ativa no mês.
--
-- Saídas:
-- - `sample_clinics`: amostra pequena de clínicas elegíveis
-- - `grid_profile`: distribuição do grid por mês de vencimento × esquema
--
-- Referências (repo):
-- - `docs/reference/TAG_RECEIVABLES_AGENDAS.md` (seção de “grid amount=0”)

WITH params AS (
  SELECT
    DATE_TRUNC('month', CURRENT_DATE())::DATE AS anchor_month,
    LAST_DAY(CURRENT_DATE())::DATE AS anchor_month_end
),

/* Payfac: universo + volume (mês parcial; processed; dedupe) */
payfac_dedup AS (
  SELECT
    p.payfac_transaction_id,
    p.clinic_id,
    p.payfac_transaction_created_at,
    p.payfac_transaction_date,
    p.transaction_amount,
    p.installments,
    p.status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY p.payfac_transaction_id
    ORDER BY p.payfac_transaction_created_at DESC
  ) = 1
),
payfac_active_anchor_month AS (
  SELECT
    p.clinic_id,
    COUNT(*)::NUMBER AS payfac_tx_cnt_anchor_month,
    SUM(p.transaction_amount)::NUMBER AS payfac_amount_sum_anchor_month
  FROM payfac_dedup p
  CROSS JOIN params par
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.status = 'processed'
    AND DATE_TRUNC('month', p.payfac_transaction_date)::DATE = par.anchor_month
  GROUP BY 1
),

/* TAG ever (histórico) */
tag_ever_source_any AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS
  WHERE clinic_id IS NOT NULL
),

/* TAG snapshot: identifica grid-only e "never settled" */
tag_restricted_total_profile AS (
  SELECT
    t.clinic_id,
    COUNT_IF(t.status = 'settled')::NUMBER AS restricted_rows_settled,
    COUNT_IF(t.status = 'total')::NUMBER AS restricted_rows_total,
    COUNT_IF(t.status = 'total' AND t.amount > 0)::NUMBER AS restricted_rows_total_amount_gt0,
    MIN(IFF(t.status = 'total', t.due_date, NULL))::DATE AS restricted_min_due_date_total,
    MAX(IFF(t.status = 'total', t.due_date, NULL))::DATE AS restricted_max_due_date_total,
    COUNT(DISTINCT IFF(t.status = 'total', t.due_date, NULL))::NUMBER AS restricted_due_dates_distinct_total,
    COUNT(DISTINCT IFF(t.status = 'total', t.payment_scheme, NULL))::NUMBER AS restricted_payment_schemes_distinct_total
  FROM CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS t
  WHERE t.clinic_id IS NOT NULL
  GROUP BY 1
),

eligible AS (
  SELECT
    p.clinic_id,
    p.payfac_tx_cnt_anchor_month,
    p.payfac_amount_sum_anchor_month,
    rp.restricted_rows_settled,
    rp.restricted_rows_total,
    rp.restricted_rows_total_amount_gt0,
    rp.restricted_min_due_date_total,
    rp.restricted_max_due_date_total,
    rp.restricted_due_dates_distinct_total,
    rp.restricted_payment_schemes_distinct_total
  FROM payfac_active_anchor_month p
  JOIN tag_ever_source_any e
    ON e.clinic_id = p.clinic_id
  LEFT JOIN tag_restricted_total_profile rp
    ON rp.clinic_id = p.clinic_id
  WHERE COALESCE(rp.restricted_rows_settled, 0) = 0
    AND COALESCE(rp.restricted_rows_total, 0) > 0
    AND COALESCE(rp.restricted_rows_total_amount_gt0, 0) = 0
),

sample_clinics AS (
  SELECT *
  FROM eligible
  QUALIFY ROW_NUMBER() OVER (
    ORDER BY payfac_tx_cnt_anchor_month DESC, payfac_amount_sum_anchor_month DESC, clinic_id ASC
  ) <= 10
),

grid_profile AS (
  SELECT
    t.clinic_id,
    DATE_TRUNC('month', t.due_date)::DATE AS due_month,
    t.payment_scheme,
    COUNT(*)::NUMBER AS rows_cnt
  FROM CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS t
  JOIN sample_clinics s
    ON s.clinic_id = t.clinic_id
  WHERE t.status = 'total'
    AND t.amount = 0
    AND t.due_date IS NOT NULL
    AND t.payment_scheme IS NOT NULL
  GROUP BY 1,2,3
),

out_sample AS (
  SELECT
    'sample_clinics'::TEXT AS section,
    s.clinic_id,
    s.payfac_tx_cnt_anchor_month,
    s.payfac_amount_sum_anchor_month,
    s.restricted_rows_total,
    s.restricted_due_dates_distinct_total,
    s.restricted_payment_schemes_distinct_total,
    s.restricted_min_due_date_total,
    s.restricted_max_due_date_total,
    NULL::DATE AS due_month,
    NULL::TEXT AS payment_scheme,
    NULL::NUMBER AS rows_cnt
  FROM sample_clinics s
),
out_profile AS (
  SELECT
    'grid_profile'::TEXT AS section,
    p.clinic_id,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::NUMBER AS restricted_rows_total,
    NULL::NUMBER AS restricted_due_dates_distinct_total,
    NULL::NUMBER AS restricted_payment_schemes_distinct_total,
    NULL::DATE AS restricted_min_due_date_total,
    NULL::DATE AS restricted_max_due_date_total,
    p.due_month,
    p.payment_scheme,
    p.rows_cnt
  FROM grid_profile p
)

SELECT * FROM out_sample
UNION ALL
SELECT * FROM out_profile
ORDER BY section, clinic_id, due_month, payment_scheme
;

