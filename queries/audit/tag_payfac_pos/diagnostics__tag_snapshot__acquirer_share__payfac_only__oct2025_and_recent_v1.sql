-- diagnostics__tag_snapshot__acquirer_share__payfac_only__oct2025_and_recent_v1.sql
-- Categoria: diagnostics
-- Descrição: Share de credenciadoras (devedor/CNPJ) no retrato TAG, restrito às clínicas Payfac no mês.
--            Compara out/2025 (load mais próximo do fim do mês) vs mês recente (jan/2026).
--
-- Definição de "evidência de liquidação" (alinhada ao img09):
-- - Soma de amounts NÃO rejeitados > 0 (via settlements)

WITH
params AS (
  SELECT
    '2025-10-01'::DATE AS base_month_start,
    '2026-01-01'::DATE AS compare_month_start
),

months AS (
  SELECT base_month_start AS month_start FROM params
  UNION ALL
  SELECT compare_month_start AS month_start FROM params
),

month_window AS (
  SELECT
    month_start,
    LAST_DAY(month_start) AS month_end
  FROM months
),

payfac_month_clinics AS (
  SELECT
    w.month_start,
    COUNT(DISTINCT t.clinic_id)::NUMBER AS payfac_clinics_cnt,
    ARRAY_AGG(DISTINCT t.clinic_id) AS _unused
  FROM month_window w
  JOIN CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS t
    ON t.status = 'processed'
   AND t.clinic_id IS NOT NULL
   AND t.payfac_transaction_date >= w.month_start
   AND t.payfac_transaction_date < DATEADD('day', 1, w.month_end)
  GROUP BY 1
),

payfac_clinics AS (
  SELECT DISTINCT
    w.month_start,
    t.clinic_id
  FROM month_window w
  JOIN CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS t
    ON t.status = 'processed'
   AND t.clinic_id IS NOT NULL
   AND t.payfac_transaction_date >= w.month_start
   AND t.payfac_transaction_date < DATEADD('day', 1, w.month_end)
),

agenda_load_ids AS (
  SELECT DISTINCT _dlt_load_id AS load_id
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA
  WHERE _dlt_load_id IS NOT NULL
),

loads AS (
  SELECT
    l.load_id,
    l.inserted_at AS load_inserted_at,
    CAST(l.inserted_at AS DATE) AS load_date
  FROM DLT_DATA.TAG._DLT_LOADS l
  JOIN agenda_load_ids a
    ON a.load_id = l.load_id
  WHERE LOWER(l.schema_name) LIKE 'tag_source_%'
),

closest_load AS (
  SELECT
    w.month_start,
    w.month_end,
    l.load_id AS chosen_load_id,
    l.load_date AS chosen_load_date,
    DATEDIFF('day', l.load_date, w.month_end) AS lag_days_to_month_end
  FROM month_window w
  JOIN loads l
    ON l.load_date BETWEEN DATEADD('day', -10, w.month_end) AND DATEADD('day', 10, DATEADD('day', 1, w.month_end))
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY w.month_start
    ORDER BY
      ABS(DATEDIFF('day', l.load_date, w.month_end)) ASC,
      l.load_date ASC,
      l.load_inserted_at ASC,
      l.load_id ASC
  ) = 1
),

agenda_in_load AS (
  SELECT
    c.month_start,
    c.chosen_load_date AS load_date,
    c.lag_days_to_month_end,
    a._dlt_id AS agenda_dlt_id,
    a.clinic_id,
    a.debtor
  FROM closest_load c
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA a
    ON a._dlt_load_id = c.chosen_load_id
  JOIN payfac_clinics p
    ON p.month_start = c.month_start
   AND p.clinic_id = a.clinic_id
  WHERE a._dlt_id IS NOT NULL
    AND a.clinic_id IS NOT NULL
    AND a.debtor IS NOT NULL
),

obligations AS (
  SELECT
    o._dlt_id AS obligation_dlt_id,
    o._dlt_parent_id AS agenda_dlt_id
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS o
  WHERE o._dlt_id IS NOT NULL
    AND o._dlt_parent_id IS NOT NULL
),

settlements_agg_by_obligation AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    SUM(IFF(NOT COALESCE(s.is_rejected, FALSE), COALESCE(s.amount, 0), 0))::NUMBER AS amount_sum_non_rejected
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  WHERE s._dlt_parent_id IS NOT NULL
  GROUP BY 1
),

clinic_debtor_amount AS (
  SELECT
    a.month_start,
    a.load_date,
    a.lag_days_to_month_end,
    a.clinic_id,
    a.debtor,
    SUM(COALESCE(sa.amount_sum_non_rejected, 0))::NUMBER AS amount_sum_non_rejected
  FROM agenda_in_load a
  JOIN obligations o
    ON o.agenda_dlt_id = a.agenda_dlt_id
  LEFT JOIN settlements_agg_by_obligation sa
    ON sa.obligation_dlt_id = o.obligation_dlt_id
  GROUP BY 1,2,3,4,5
),

clinic_has_settlement AS (
  SELECT
    month_start,
    clinic_id,
    SUM(amount_sum_non_rejected)::NUMBER AS clinic_amount_sum_non_rejected
  FROM clinic_debtor_amount
  GROUP BY 1,2
),

debtor_dict AS (
  SELECT
    cnpj::TEXT AS debtor,
    debtor_name
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS
),

by_month_debtor AS (
  SELECT
    'by_month_debtor'::TEXT AS section,
    c.month_start,
    c.load_date,
    c.lag_days_to_month_end,
    c.debtor,
    COALESCE(d.debtor_name, c.debtor) AS debtor_name,
    COUNT(DISTINCT IFF(c.amount_sum_non_rejected > 0, c.clinic_id, NULL))::NUMBER AS clinics_with_settlement_cnt,
    SUM(IFF(c.amount_sum_non_rejected > 0, c.amount_sum_non_rejected, 0))::NUMBER AS amount_sum_non_rejected,
    NULL::NUMBER AS share_amount,
    NULL::NUMBER AS share_clinics
  FROM clinic_debtor_amount c
  LEFT JOIN debtor_dict d
    ON d.debtor = c.debtor
  GROUP BY 1,2,3,4,5,6
),

totals AS (
  SELECT
    month_start,
    COUNT(DISTINCT IFF(clinic_amount_sum_non_rejected > 0, clinic_id, NULL))::NUMBER AS clinics_with_settlement_total_cnt
  FROM clinic_has_settlement
  GROUP BY 1
),

totals_amount AS (
  SELECT
    month_start,
    SUM(amount_sum_non_rejected)::NUMBER AS amount_sum_non_rejected_total
  FROM by_month_debtor
  GROUP BY 1
),

by_month_debtor_final AS (
  SELECT
    b.section,
    b.month_start,
    b.load_date,
    b.lag_days_to_month_end,
    b.debtor,
    b.debtor_name,
    b.clinics_with_settlement_cnt,
    b.amount_sum_non_rejected,
    ROUND(100 * b.amount_sum_non_rejected / NULLIF(ta.amount_sum_non_rejected_total, 0), 4) AS share_amount,
    ROUND(100 * b.clinics_with_settlement_cnt / NULLIF(t.clinics_with_settlement_total_cnt, 0), 4) AS share_clinics
  FROM by_month_debtor b
  LEFT JOIN totals t
    ON t.month_start = b.month_start
  LEFT JOIN totals_amount ta
    ON ta.month_start = b.month_start
),

oct AS (
  SELECT *
  FROM by_month_debtor_final
  WHERE month_start = (SELECT base_month_start FROM params)
),

recent AS (
  SELECT *
  FROM by_month_debtor_final
  WHERE month_start = (SELECT compare_month_start FROM params)
),

oct_vs_recent_missing AS (
  SELECT
    'oct_vs_recent_missing'::TEXT AS section,
    o.month_start,
    o.load_date,
    o.lag_days_to_month_end,
    o.debtor,
    o.debtor_name,
    o.share_amount AS share_amount_oct,
    o.share_clinics AS share_clinics_oct,
    COALESCE(r.amount_sum_non_rejected, 0)::NUMBER AS amount_sum_non_rejected_recent
  FROM oct o
  LEFT JOIN recent r
    ON r.debtor = o.debtor
  WHERE COALESCE(r.amount_sum_non_rejected, 0) = 0
  QUALIFY ROW_NUMBER() OVER (ORDER BY o.amount_sum_non_rejected DESC) <= 25
)

SELECT
  section,
  month_start,
  load_date,
  lag_days_to_month_end,
  debtor,
  debtor_name,
  clinics_with_settlement_cnt,
  amount_sum_non_rejected,
  share_amount,
  share_clinics,
  NULL::NUMBER AS amount_sum_non_rejected_recent
FROM by_month_debtor_final

UNION ALL

SELECT
  section,
  month_start,
  load_date,
  lag_days_to_month_end,
  debtor,
  debtor_name,
  NULL::NUMBER AS clinics_with_settlement_cnt,
  NULL::NUMBER AS amount_sum_non_rejected,
  share_amount_oct AS share_amount,
  share_clinics_oct AS share_clinics,
  amount_sum_non_rejected_recent
FROM oct_vs_recent_missing

ORDER BY section, month_start, COALESCE(amount_sum_non_rejected, amount_sum_non_rejected_recent) DESC
;

