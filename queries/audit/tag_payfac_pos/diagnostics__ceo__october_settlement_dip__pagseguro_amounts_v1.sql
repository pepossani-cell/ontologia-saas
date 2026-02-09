-- diagnostics__ceo__october_settlement_dip__pagseguro_amounts_v1.sql
-- Categoria: diagnostics
-- Descrição: Verificar se o "dip" de out/2025 é puxado por amounts nulos/zero em settlements (PagSeguro)

WITH
params AS (
  SELECT
    '2025-10-01'::DATE AS month_start,
    '08561701000101'::TEXT AS debtor_cnpj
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

agenda_ps AS (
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
    AND a.debtor = (SELECT debtor_cnpj FROM params)
),

obligations AS (
  SELECT
    o._dlt_id AS obligation_dlt_id,
    o._dlt_parent_id AS agenda_dlt_id
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS o
  JOIN agenda_ps a
    ON a.agenda_dlt_id = o._dlt_parent_id
  WHERE o._dlt_id IS NOT NULL
    AND o._dlt_parent_id IS NOT NULL
),

settlements AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    COALESCE(s.is_rejected, FALSE) AS is_rejected,
    s.amount AS amount
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  WHERE s._dlt_parent_id IS NOT NULL
),

joined AS (
  SELECT
    a.payment_scheme,
    a.clinic_id,
    o.obligation_dlt_id,
    s.is_rejected,
    s.amount
  FROM agenda_ps a
  JOIN obligations o
    ON o.agenda_dlt_id = a.agenda_dlt_id
  LEFT JOIN settlements s
    ON s.obligation_dlt_id = o.obligation_dlt_id
),

out AS (
  SELECT
    'pagseguro_amounts'::TEXT AS section,
    (SELECT month_start FROM month_window) AS month_start,
    (SELECT closest_load_date FROM closest_load) AS closest_load_date,
    payment_scheme,
    COUNT(DISTINCT clinic_id)::NUMBER AS clinics_cnt,
    COUNT(DISTINCT obligation_dlt_id)::NUMBER AS obligations_cnt,
    COUNT(*)::NUMBER AS settlement_rows_cnt,
    COUNT_IF(NOT is_rejected)::NUMBER AS non_rejected_rows_cnt,
    COUNT_IF(is_rejected)::NUMBER AS rejected_rows_cnt,
    COUNT_IF(NOT is_rejected AND amount IS NULL)::NUMBER AS non_rejected_amount_null_rows_cnt,
    COUNT_IF(NOT is_rejected AND COALESCE(amount, 0) = 0)::NUMBER AS non_rejected_amount_zero_rows_cnt,
    SUM(IFF(NOT is_rejected, COALESCE(amount, 0), 0))::NUMBER AS non_rejected_amount_sum
  FROM joined
  GROUP BY 1,2,3,4
)

SELECT *
FROM out
ORDER BY clinics_cnt DESC
;

