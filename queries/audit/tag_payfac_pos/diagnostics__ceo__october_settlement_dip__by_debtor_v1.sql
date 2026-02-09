-- diagnostics__ceo__october_settlement_dip__by_debtor_v1.sql
-- Categoria: diagnostics
-- Descrição: Quebra do "dip" (out/2025) por devedor/arranjo — onde concentram as clínicas sem liquidação não-rejeitada

WITH
params AS (
  SELECT '2025-10-01'::DATE AS month_start
),

month_window AS (
  SELECT month_start, LAST_DAY(month_start) AS month_end
  FROM params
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
    l.load_id AS closest_load_id,
    l.load_date AS closest_load_date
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
    a._dlt_id AS agenda_dlt_id,
    a.clinic_id,
    a.payment_scheme,
    a.debtor
  FROM closest_load c
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA a
    ON a._dlt_load_id = c.closest_load_id
  WHERE a._dlt_id IS NOT NULL
    AND a.clinic_id IS NOT NULL
),

obligations_in_load AS (
  SELECT
    o._dlt_id AS obligation_dlt_id,
    o._dlt_parent_id AS agenda_dlt_id
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS o
  JOIN agenda_in_load a
    ON a.agenda_dlt_id = o._dlt_parent_id
  WHERE o._dlt_id IS NOT NULL
    AND o._dlt_parent_id IS NOT NULL
),

settlements_agg_by_obligation AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    SUM(IFF(NOT COALESCE(s.is_rejected, FALSE), COALESCE(s.amount, 0), 0))::NUMBER AS amount_sum_non_rejected,
    COUNT(*)::NUMBER AS settlement_rows_cnt,
    COUNT_IF(COALESCE(s.is_rejected, FALSE))::NUMBER AS settlement_rejected_rows_cnt
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  WHERE s._dlt_parent_id IS NOT NULL
  GROUP BY 1
),

clinic_amount AS (
  SELECT
    a.clinic_id,
    a.payment_scheme,
    a.debtor,
    SUM(COALESCE(sa.amount_sum_non_rejected, 0))::NUMBER AS settlement_amount_sum_non_rejected,
    SUM(COALESCE(sa.settlement_rows_cnt, 0))::NUMBER AS settlement_rows_cnt,
    SUM(COALESCE(sa.settlement_rejected_rows_cnt, 0))::NUMBER AS settlement_rejected_rows_cnt
  FROM agenda_in_load a
  LEFT JOIN obligations_in_load o
    ON o.agenda_dlt_id = a.agenda_dlt_id
  LEFT JOIN settlements_agg_by_obligation sa
    ON sa.obligation_dlt_id = o.obligation_dlt_id
  GROUP BY 1,2,3
),

debtor_dict AS (
  SELECT
    cnpj::TEXT AS debtor,
    debtor_name
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS
),

out AS (
  SELECT
    'by_debtor'::TEXT AS section,
    (SELECT month_start FROM month_window) AS month_start,
    (SELECT closest_load_date FROM closest_load) AS closest_load_date,
    ca.payment_scheme,
    ca.debtor,
    COALESCE(d.debtor_name, ca.debtor) AS debtor_name,
    COUNT(DISTINCT ca.clinic_id)::NUMBER AS clinics_cnt,
    COUNT(DISTINCT IFF(ca.settlement_amount_sum_non_rejected > 0, ca.clinic_id, NULL))::NUMBER AS clinics_with_settlement_cnt,
    COUNT(DISTINCT IFF(ca.settlement_amount_sum_non_rejected <= 0, ca.clinic_id, NULL))::NUMBER AS clinics_without_settlement_cnt,
    ROUND(100 * clinics_without_settlement_cnt / NULLIF(clinics_cnt, 0), 4) AS pct_without_settlement,
    SUM(ca.settlement_rows_cnt)::NUMBER AS settlement_rows_cnt,
    SUM(ca.settlement_rejected_rows_cnt)::NUMBER AS settlement_rejected_rows_cnt
  FROM clinic_amount ca
  LEFT JOIN debtor_dict d
    ON d.debtor = ca.debtor
  GROUP BY 1,2,3,4,5,6
)

SELECT *
FROM out
QUALIFY ROW_NUMBER() OVER (ORDER BY clinics_without_settlement_cnt DESC, clinics_cnt DESC) <= 25
;

