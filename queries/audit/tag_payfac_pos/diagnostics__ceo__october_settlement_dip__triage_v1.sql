-- diagnostics__ceo__october_settlement_dip__triage_v1.sql
-- Categoria: diagnostics
-- Descrição: Triage do "dip" de % com liquidação no retrato (mês de out/2025)
--
-- Objetivo:
-- - Explicar por que, no mês-alvo, muitas clínicas aparecem na TAG (agenda) mas a fração com liquidação (non-rejected > 0) é menor.
-- - Separar causas prováveis:
--   (1) "Ainda não liquidou" (timing do load vs settlement_date)
--   (2) "Sem linhas de liquidação" (join vazio em settlements)
--   (3) "Só rejeitadas" (existem settlements mas todas rejeitadas)
--
-- Observação:
-- - Usa DLT raw (agenda + obligations + settlements) para backfill completo.

WITH
params AS (
  SELECT '2025-10-01'::DATE AS month_start
),

month_window AS (
  SELECT
    month_start,
    LAST_DAY(month_start) AS month_end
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
    l.load_inserted_at AS closest_load_inserted_at,
    l.load_date AS closest_load_date,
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
    a.clinic_id
  FROM closest_load c
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA a
    ON a._dlt_load_id = c.closest_load_id
  WHERE a._dlt_id IS NOT NULL
    AND a.clinic_id IS NOT NULL
),

obligations_in_load AS (
  SELECT
    o._dlt_id AS obligation_dlt_id,
    o._dlt_parent_id AS agenda_dlt_id,
    o.due_date,
    o.expected_settlement_date
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS o
  JOIN agenda_in_load a
    ON a.agenda_dlt_id = o._dlt_parent_id
  WHERE o._dlt_id IS NOT NULL
    AND o._dlt_parent_id IS NOT NULL
),

-- NOTE: o nome correto da tabela de settlements no schema TAG é:
-- DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS
settlements_in_load_fix AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    s.settlement_date,
    COALESCE(s.is_rejected, FALSE) AS is_rejected,
    COALESCE(s.amount, 0) AS amount
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  WHERE s._dlt_parent_id IS NOT NULL
),

obligation_settlement_agg AS (
  SELECT
    o.agenda_dlt_id,
    o.obligation_dlt_id,
    MIN(IFF(NOT s.is_rejected, s.settlement_date, NULL))::DATE AS min_settlement_date_non_rejected,
    MAX(IFF(NOT s.is_rejected, s.settlement_date, NULL))::DATE AS max_settlement_date_non_rejected,
    SUM(IFF(NOT s.is_rejected, s.amount, 0))::NUMBER AS amount_sum_non_rejected,
    COUNT(*)::NUMBER AS settlement_rows_cnt,
    COUNT_IF(s.is_rejected)::NUMBER AS settlement_rejected_rows_cnt,
    COUNT_IF(NOT s.is_rejected)::NUMBER AS settlement_non_rejected_rows_cnt
  FROM obligations_in_load o
  LEFT JOIN settlements_in_load_fix s
    ON s.obligation_dlt_id = o.obligation_dlt_id
  GROUP BY 1,2
),

clinic_agg AS (
  SELECT
    a.clinic_id,
    COUNT(DISTINCT a.agenda_dlt_id)::NUMBER AS agendas_cnt,
    COUNT(DISTINCT o.obligation_dlt_id)::NUMBER AS obligations_cnt,
    SUM(COALESCE(os.amount_sum_non_rejected, 0))::NUMBER AS settlement_amount_sum_non_rejected,
    SUM(COALESCE(os.settlement_rows_cnt, 0))::NUMBER AS settlement_rows_cnt,
    SUM(COALESCE(os.settlement_non_rejected_rows_cnt, 0))::NUMBER AS settlement_non_rejected_rows_cnt,
    SUM(COALESCE(os.settlement_rejected_rows_cnt, 0))::NUMBER AS settlement_rejected_rows_cnt,
    MIN(os.min_settlement_date_non_rejected)::DATE AS min_settlement_date_non_rejected,
    MAX(os.max_settlement_date_non_rejected)::DATE AS max_settlement_date_non_rejected
  FROM agenda_in_load a
  LEFT JOIN obligations_in_load o
    ON o.agenda_dlt_id = a.agenda_dlt_id
  LEFT JOIN obligation_settlement_agg os
    ON os.agenda_dlt_id = a.agenda_dlt_id
   AND os.obligation_dlt_id = o.obligation_dlt_id
  GROUP BY 1
),

classify AS (
  SELECT
    c.*,
    IFF(settlement_amount_sum_non_rejected > 0, TRUE, FALSE) AS has_non_rejected_settlement_amount,
    IFF(settlement_rows_cnt > 0, TRUE, FALSE) AS has_any_settlement_row,
    IFF(settlement_non_rejected_rows_cnt > 0, TRUE, FALSE) AS has_non_rejected_settlement_row,
    IFF(settlement_rows_cnt > 0 AND settlement_non_rejected_rows_cnt = 0, TRUE, FALSE) AS only_rejected_settlements,
    IFF(obligations_cnt = 0, TRUE, FALSE) AS no_obligations_in_load,
    IFF(obligations_cnt > 0 AND settlement_rows_cnt = 0, TRUE, FALSE) AS obligations_but_no_settlements
  FROM clinic_agg c
),

summary AS (
  SELECT
    'summary'::TEXT AS section,
    (SELECT month_start FROM month_window) AS month_start,
    (SELECT month_end FROM month_window) AS month_end,
    (SELECT closest_load_date FROM closest_load) AS closest_load_date,
    (SELECT lag_days_to_month_end FROM closest_load) AS lag_days_to_month_end,
    NULL::DATE AS settlement_month,
    NULL::NUMBER AS non_rejected_settlement_rows_cnt,
    NULL::NUMBER AS non_rejected_settlement_amount_sum,
    COUNT(*)::NUMBER AS tag_clinics_cnt,
    COUNT_IF(has_non_rejected_settlement_amount)::NUMBER AS tag_clinics_with_settlement_cnt,
    ROUND(100 * tag_clinics_with_settlement_cnt / NULLIF(tag_clinics_cnt, 0), 4) AS pct_with_settlement,
    COUNT_IF(no_obligations_in_load)::NUMBER AS clinics_no_obligations_in_load_cnt,
    COUNT_IF(obligations_but_no_settlements)::NUMBER AS clinics_obligations_but_no_settlements_cnt,
    COUNT_IF(only_rejected_settlements)::NUMBER AS clinics_only_rejected_settlements_cnt,
    COUNT_IF(has_any_settlement_row AND NOT has_non_rejected_settlement_amount)::NUMBER AS clinics_settlement_rows_but_zero_amount_cnt,
    COUNT_IF(has_non_rejected_settlement_amount AND max_settlement_date_non_rejected > (SELECT month_end FROM month_window))::NUMBER
      AS clinics_with_settlement_after_month_end_cnt
  FROM classify
),

settlement_date_hist AS (
  SELECT
    'settlement_date_hist'::TEXT AS section,
    (SELECT month_start FROM month_window) AS month_start,
    (SELECT month_end FROM month_window) AS month_end,
    (SELECT closest_load_date FROM closest_load) AS closest_load_date,
    (SELECT lag_days_to_month_end FROM closest_load) AS lag_days_to_month_end,
    IFF(s.settlement_date IS NULL, NULL, DATE_TRUNC('month', s.settlement_date)::DATE) AS settlement_month,
    COUNT(*)::NUMBER AS non_rejected_settlement_rows_cnt,
    SUM(s.amount)::NUMBER AS non_rejected_settlement_amount_sum,
    NULL::NUMBER AS tag_clinics_cnt,
    NULL::NUMBER AS tag_clinics_with_settlement_cnt,
    NULL::NUMBER AS pct_with_settlement,
    NULL::NUMBER AS clinics_no_obligations_in_load_cnt,
    NULL::NUMBER AS clinics_obligations_but_no_settlements_cnt,
    NULL::NUMBER AS clinics_only_rejected_settlements_cnt,
    NULL::NUMBER AS clinics_settlement_rows_but_zero_amount_cnt,
    NULL::NUMBER AS clinics_with_settlement_after_month_end_cnt
  FROM obligation_settlement_agg os
  JOIN settlements_in_load_fix s
    ON s.obligation_dlt_id = os.obligation_dlt_id
  WHERE NOT s.is_rejected
  GROUP BY
    section,
    month_start,
    month_end,
    closest_load_date,
    lag_days_to_month_end,
    settlement_month
)

SELECT * FROM summary
UNION ALL
SELECT * FROM settlement_date_hist
ORDER BY section, month_start, settlement_month
;

