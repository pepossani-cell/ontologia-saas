-- diagnostics__ceo__october_candidate_loads__by_settlement_v1.sql
-- Categoria: diagnostics
-- Descrição: Out/2025 — comparar loads candidatos (±10d do fim do mês) por clínicas e % com liquidação (>0)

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

candidate_loads AS (
  SELECT
    l.load_id,
    l.load_inserted_at,
    l.load_date,
    ABS(DATEDIFF('day', l.load_date, w.month_end)) AS abs_days_to_month_end,
    DATEDIFF('day', l.load_date, w.month_end) AS signed_days_to_month_end
  FROM month_window w
  JOIN loads l
    ON l.load_date BETWEEN DATEADD('day', -10, w.month_end) AND DATEADD('day', 10, DATEADD('day', 1, w.month_end))
),

agenda AS (
  SELECT
    cl.load_id,
    cl.load_date,
    a._dlt_id AS agenda_dlt_id,
    a.clinic_id
  FROM candidate_loads cl
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA a
    ON a._dlt_load_id = cl.load_id
  WHERE a._dlt_id IS NOT NULL
    AND a.clinic_id IS NOT NULL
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

clinic_amount AS (
  SELECT
    a.load_id,
    a.load_date,
    a.clinic_id,
    SUM(COALESCE(sa.amount_sum_non_rejected, 0))::NUMBER AS settlement_amount_sum_non_rejected
  FROM agenda a
  JOIN obligations o
    ON o.agenda_dlt_id = a.agenda_dlt_id
  LEFT JOIN settlements_agg_by_obligation sa
    ON sa.obligation_dlt_id = o.obligation_dlt_id
  GROUP BY 1,2,3
),

out AS (
  SELECT
    'by_load'::TEXT AS section,
    (SELECT month_start FROM month_window) AS month_start,
    (SELECT month_end FROM month_window) AS month_end,
    cl.load_id,
    cl.load_date,
    cl.abs_days_to_month_end,
    cl.signed_days_to_month_end,
    COUNT(DISTINCT ca.clinic_id)::NUMBER AS tag_clinics_cnt,
    COUNT(DISTINCT IFF(ca.settlement_amount_sum_non_rejected > 0, ca.clinic_id, NULL))::NUMBER AS tag_clinics_with_settlement_cnt,
    ROUND(100 * tag_clinics_with_settlement_cnt / NULLIF(tag_clinics_cnt, 0), 4) AS pct_with_settlement
  FROM candidate_loads cl
  JOIN clinic_amount ca
    ON ca.load_id = cl.load_id
  GROUP BY 1,2,3,4,5,6,7
)

SELECT *
FROM out
ORDER BY abs_days_to_month_end ASC, load_date ASC
;

