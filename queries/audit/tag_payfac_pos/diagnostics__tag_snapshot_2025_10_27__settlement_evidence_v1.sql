-- diagnostics__tag_snapshot_2025_10_27__settlement_evidence_v1.sql
-- Categoria: diagnostics
-- Descrição: Aprofundamento do retrato TAG (load mais próximo do fim de out/2025; esperado 2025-10-27)
--
-- Objetivo:
-- - Entender por que o % "clínicas com liquidação" fica baixo nesse retrato.
-- - Comparar definições alternativas de "evidência de liquidação":
--   A) soma de settlements NÃO rejeitados (amount) > 0           [atual no img09]
--   B) existe ao menos 1 settlement NÃO rejeitado (linha)        [indep. de amount]
--   C) header_settled_amount > 0 (no header/agenda)
--   D) obligation_settled_amount > 0 (na obrigação)
-- - Medir a concentração do “problema” por debtor e payment_scheme.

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
    l.load_id AS chosen_load_id,
    l.load_inserted_at AS chosen_load_inserted_at,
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
    a._dlt_id AS agenda_dlt_id,
    a.clinic_id,
    a.payment_scheme,
    a.debtor,
    COALESCE(a.settled_amount, 0)::NUMBER AS header_settled_amount
  FROM closest_load c
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA a
    ON a._dlt_load_id = c.chosen_load_id
  WHERE a._dlt_id IS NOT NULL
    AND a.clinic_id IS NOT NULL
),

obligations_in_load AS (
  SELECT
    o._dlt_id AS obligation_dlt_id,
    o._dlt_parent_id AS agenda_dlt_id,
    COALESCE(o.settled_amount, 0)::NUMBER AS obligation_settled_amount
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS o
  JOIN agenda_in_load a
    ON a.agenda_dlt_id = o._dlt_parent_id
  WHERE o._dlt_id IS NOT NULL
    AND o._dlt_parent_id IS NOT NULL
),

settlements AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    COALESCE(s.is_rejected, FALSE) AS is_rejected,
    s.settlement_date,
    s.amount
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  WHERE s._dlt_parent_id IS NOT NULL
),

settlement_agg_by_obligation AS (
  SELECT
    o.obligation_dlt_id,
    COUNT(*)::NUMBER AS settlement_rows_cnt,
    COUNT_IF(NOT s.is_rejected)::NUMBER AS non_rejected_rows_cnt,
    COUNT_IF(s.is_rejected)::NUMBER AS rejected_rows_cnt,
    COUNT_IF(NOT s.is_rejected AND s.amount IS NULL)::NUMBER AS non_rejected_amount_null_rows_cnt,
    COUNT_IF(NOT s.is_rejected AND COALESCE(s.amount, 0) = 0)::NUMBER AS non_rejected_amount_zero_rows_cnt,
    COUNT_IF(NOT s.is_rejected AND COALESCE(s.amount, 0) > 0)::NUMBER AS non_rejected_amount_pos_rows_cnt,
    SUM(IFF(NOT s.is_rejected, COALESCE(s.amount, 0), 0))::NUMBER AS non_rejected_amount_sum,
    MIN(IFF(NOT s.is_rejected, s.settlement_date, NULL))::DATE AS min_settlement_date_non_rejected,
    MAX(IFF(NOT s.is_rejected, s.settlement_date, NULL))::DATE AS max_settlement_date_non_rejected
  FROM obligations_in_load o
  LEFT JOIN settlements s
    ON s.obligation_dlt_id = o.obligation_dlt_id
  GROUP BY 1
),

clinic_level AS (
  SELECT
    a.clinic_id,
    a.payment_scheme,
    a.debtor,
    MAX(a.header_settled_amount)::NUMBER AS header_settled_amount,
    SUM(o.obligation_settled_amount)::NUMBER AS obligation_settled_amount_sum,
    COUNT(DISTINCT a.agenda_dlt_id)::NUMBER AS agendas_cnt,
    COUNT(DISTINCT o.obligation_dlt_id)::NUMBER AS obligations_cnt,
    SUM(COALESCE(sa.settlement_rows_cnt, 0))::NUMBER AS settlement_rows_cnt,
    SUM(COALESCE(sa.non_rejected_rows_cnt, 0))::NUMBER AS non_rejected_rows_cnt,
    SUM(COALESCE(sa.rejected_rows_cnt, 0))::NUMBER AS rejected_rows_cnt,
    SUM(COALESCE(sa.non_rejected_amount_null_rows_cnt, 0))::NUMBER AS non_rejected_amount_null_rows_cnt,
    SUM(COALESCE(sa.non_rejected_amount_zero_rows_cnt, 0))::NUMBER AS non_rejected_amount_zero_rows_cnt,
    SUM(COALESCE(sa.non_rejected_amount_pos_rows_cnt, 0))::NUMBER AS non_rejected_amount_pos_rows_cnt,
    SUM(COALESCE(sa.non_rejected_amount_sum, 0))::NUMBER AS non_rejected_amount_sum,
    MIN(sa.min_settlement_date_non_rejected)::DATE AS min_settlement_date_non_rejected,
    MAX(sa.max_settlement_date_non_rejected)::DATE AS max_settlement_date_non_rejected
  FROM agenda_in_load a
  LEFT JOIN obligations_in_load o
    ON o.agenda_dlt_id = a.agenda_dlt_id
  LEFT JOIN settlement_agg_by_obligation sa
    ON sa.obligation_dlt_id = o.obligation_dlt_id
  GROUP BY 1,2,3
),

classified AS (
  SELECT
    c.*,
    IFF(non_rejected_amount_sum > 0, 1, 0) AS has_settlement_A_amount_pos,
    IFF(non_rejected_rows_cnt > 0, 1, 0) AS has_settlement_B_any_non_rejected_row,
    IFF(header_settled_amount > 0, 1, 0) AS has_settlement_C_header_settled_amount_pos,
    IFF(obligation_settled_amount_sum > 0, 1, 0) AS has_settlement_D_obligation_settled_amount_pos,
    IFF(rejected_rows_cnt > 0 AND non_rejected_rows_cnt = 0, 1, 0) AS only_rejected_rows,
    IFF(obligations_cnt > 0 AND settlement_rows_cnt = 0, 1, 0) AS obligations_but_no_settlement_rows,
    IFF(non_rejected_rows_cnt > 0 AND non_rejected_amount_sum = 0, 1, 0) AS non_rejected_rows_but_zero_amount_sum
  FROM clinic_level c
),

-- Grão certo para o KPI do CEO: clinic_id (indep. de debtor/payment_scheme).
classified_by_clinic AS (
  SELECT
    clinic_id,
    MAX(has_settlement_A_amount_pos)::NUMBER AS has_settlement_A_amount_pos,
    MAX(has_settlement_B_any_non_rejected_row)::NUMBER AS has_settlement_B_any_non_rejected_row,
    MAX(has_settlement_C_header_settled_amount_pos)::NUMBER AS has_settlement_C_header_settled_amount_pos,
    MAX(has_settlement_D_obligation_settled_amount_pos)::NUMBER AS has_settlement_D_obligation_settled_amount_pos,
    MAX(only_rejected_rows)::NUMBER AS only_rejected_rows,
    MAX(obligations_but_no_settlement_rows)::NUMBER AS obligations_but_no_settlement_rows,
    MAX(non_rejected_rows_but_zero_amount_sum)::NUMBER AS non_rejected_rows_but_zero_amount_sum,
    SUM(non_rejected_amount_zero_rows_cnt)::NUMBER AS non_rejected_amount_zero_rows_cnt,
    SUM(non_rejected_amount_pos_rows_cnt)::NUMBER AS non_rejected_amount_pos_rows_cnt
  FROM classified
  GROUP BY 1
),

summary AS (
  SELECT
    'summary'::TEXT AS section,
    (SELECT month_start FROM month_window) AS month_start,
    (SELECT month_end FROM month_window) AS month_end,
    (SELECT chosen_load_date FROM closest_load) AS load_date,
    (SELECT lag_days_to_month_end FROM closest_load) AS lag_days_to_month_end,
    NULL::TEXT AS payment_scheme,
    NULL::TEXT AS debtor,
    NULL::TEXT AS debtor_name,
    COUNT(*)::NUMBER AS clinics_cnt,
    COUNT_IF(has_settlement_A_amount_pos = 1)::NUMBER AS clinics_A_amount_pos_cnt,
    ROUND(100 * clinics_A_amount_pos_cnt / NULLIF(clinics_cnt, 0), 4) AS pct_A_amount_pos,
    COUNT_IF(has_settlement_B_any_non_rejected_row = 1)::NUMBER AS clinics_B_any_non_rejected_row_cnt,
    ROUND(100 * clinics_B_any_non_rejected_row_cnt / NULLIF(clinics_cnt, 0), 4) AS pct_B_any_non_rejected_row,
    COUNT_IF(has_settlement_C_header_settled_amount_pos = 1)::NUMBER AS clinics_C_header_settled_amount_pos_cnt,
    ROUND(100 * clinics_C_header_settled_amount_pos_cnt / NULLIF(clinics_cnt, 0), 4) AS pct_C_header_settled_amount_pos,
    COUNT_IF(has_settlement_D_obligation_settled_amount_pos = 1)::NUMBER AS clinics_D_obligation_settled_amount_pos_cnt,
    ROUND(100 * clinics_D_obligation_settled_amount_pos_cnt / NULLIF(clinics_cnt, 0), 4) AS pct_D_obligation_settled_amount_pos,
    COUNT_IF(only_rejected_rows = 1)::NUMBER AS clinics_only_rejected_rows_cnt,
    COUNT_IF(obligations_but_no_settlement_rows = 1)::NUMBER AS clinics_obligations_but_no_settlement_rows_cnt,
    COUNT_IF(non_rejected_rows_but_zero_amount_sum = 1)::NUMBER AS clinics_non_rejected_rows_but_zero_amount_sum_cnt,
    SUM(non_rejected_amount_zero_rows_cnt)::NUMBER AS non_rejected_amount_zero_rows_cnt,
    SUM(non_rejected_amount_pos_rows_cnt)::NUMBER AS non_rejected_amount_pos_rows_cnt
  FROM classified_by_clinic
),

debtor_dict AS (
  SELECT
    cnpj::TEXT AS debtor,
    debtor_name
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS
),

by_debtor AS (
  SELECT
    'by_debtor'::TEXT AS section,
    (SELECT month_start FROM month_window) AS month_start,
    (SELECT month_end FROM month_window) AS month_end,
    (SELECT chosen_load_date FROM closest_load) AS load_date,
    (SELECT lag_days_to_month_end FROM closest_load) AS lag_days_to_month_end,
    c.payment_scheme,
    c.debtor,
    COALESCE(d.debtor_name, c.debtor) AS debtor_name,
    COUNT(DISTINCT c.clinic_id)::NUMBER AS clinics_cnt,
    COUNT(DISTINCT IFF(has_settlement_A_amount_pos = 1, c.clinic_id, NULL))::NUMBER AS clinics_A_amount_pos_cnt,
    ROUND(100 * clinics_A_amount_pos_cnt / NULLIF(clinics_cnt, 0), 4) AS pct_A_amount_pos,
    COUNT(DISTINCT IFF(has_settlement_B_any_non_rejected_row = 1, c.clinic_id, NULL))::NUMBER AS clinics_B_any_non_rejected_row_cnt,
    ROUND(100 * clinics_B_any_non_rejected_row_cnt / NULLIF(clinics_cnt, 0), 4) AS pct_B_any_non_rejected_row,
    COUNT(DISTINCT IFF(has_settlement_C_header_settled_amount_pos = 1, c.clinic_id, NULL))::NUMBER AS clinics_C_header_settled_amount_pos_cnt,
    ROUND(100 * clinics_C_header_settled_amount_pos_cnt / NULLIF(clinics_cnt, 0), 4) AS pct_C_header_settled_amount_pos,
    COUNT(DISTINCT IFF(has_settlement_D_obligation_settled_amount_pos = 1, c.clinic_id, NULL))::NUMBER AS clinics_D_obligation_settled_amount_pos_cnt,
    ROUND(100 * clinics_D_obligation_settled_amount_pos_cnt / NULLIF(clinics_cnt, 0), 4) AS pct_D_obligation_settled_amount_pos,
    COUNT(DISTINCT IFF(only_rejected_rows = 1, c.clinic_id, NULL))::NUMBER AS clinics_only_rejected_rows_cnt,
    COUNT(DISTINCT IFF(obligations_but_no_settlement_rows = 1, c.clinic_id, NULL))::NUMBER AS clinics_obligations_but_no_settlement_rows_cnt,
    COUNT(DISTINCT IFF(non_rejected_rows_but_zero_amount_sum = 1, c.clinic_id, NULL))::NUMBER AS clinics_non_rejected_rows_but_zero_amount_sum_cnt,
    SUM(non_rejected_amount_zero_rows_cnt)::NUMBER AS non_rejected_amount_zero_rows_cnt,
    SUM(non_rejected_amount_pos_rows_cnt)::NUMBER AS non_rejected_amount_pos_rows_cnt
  FROM classified c
  LEFT JOIN debtor_dict d
    ON d.debtor = c.debtor
  GROUP BY 1,2,3,4,5,6,7,8
  QUALIFY ROW_NUMBER() OVER (ORDER BY clinics_cnt DESC) <= 30
)

SELECT * FROM summary
UNION ALL
SELECT * FROM by_debtor
ORDER BY section, clinics_cnt DESC
;

