-- diagnostics__ceo__monthly_tag_payfac_snapshot_v1.sql
-- Categoria: diagnostics
-- Descrição: Sumário mensal (CEO) — loads, clínicas Payfac, clínicas TAG e clínicas TAG com evidência de liquidação no load mais próximo do mês
--
-- Definições:
-- - Mês (eixo): mês calendário (DATE_TRUNC('month', ...))
-- - Payfac observadas no mês: clinic_id com >=1 transação processed no mês (PAYFAC_TRANSACTIONS.payfac_transaction_date)
-- - Loads no mês: loads do DLT raw (DLT_DATA.TAG._DLT_LOADS) que têm agenda (RECEIVABLES_AGENDA)
-- - Load "mais próximo do mês": load cuja data (load_date=CAST(inserted_at AS DATE)) minimiza |load_date - month_end|
-- - TAG observadas no load escolhido: clinic_id distintos na agenda do load
-- - Evidência de liquidação: soma de amounts não rejeitados > 0 (via settlements do load escolhido)
--
-- Fonte TAG (loads): DLT raw (DLT_DATA.TAG._DLT_LOADS + RECEIVABLES_AGENDA)
-- Fonte TAG (clínicas/liquidação por load): DLT raw (RECEIVABLES_AGENDA + OBLIGATIONS + SETTLEMENTS)
-- Fonte Payfac: CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS (status='processed')

WITH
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

min_available_month AS (
  SELECT DATE_TRUNC('month', MIN(load_date))::DATE AS min_month_start
  FROM loads
),

params AS (
  SELECT
    DATEDIFF(
      'month',
      (SELECT min_month_start FROM min_available_month),
      DATE_TRUNC('month', CURRENT_DATE()::DATE)
    )::NUMBER + 1 AS months_cnt
),

months AS (
  SELECT
    DATEADD('month', seq4(), (SELECT min_month_start FROM min_available_month))::DATE AS month_start
  FROM TABLE(GENERATOR(ROWCOUNT => 600))
  WHERE seq4() < (SELECT months_cnt FROM params)
),

month_window AS (
  SELECT
    month_start,
    LAST_DAY(month_start) AS month_end
  FROM months
),

loads_by_month AS (
  SELECT
    w.month_start,
    w.month_end,
    COUNT(DISTINCT IFF(l.load_date BETWEEN w.month_start AND w.month_end, l.load_id, NULL))::NUMBER AS loads_cnt_in_month
  FROM month_window w
  LEFT JOIN loads l
    ON l.load_date BETWEEN DATEADD('day', -10, w.month_start) AND DATEADD('day', 10, w.month_end)
  GROUP BY 1,2
),

closest_load AS (
  SELECT
    w.month_start,
    w.month_end,
    l.load_id AS closest_load_id,
    l.load_inserted_at AS closest_load_inserted_at,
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

payfac_month AS (
  SELECT
    DATE_TRUNC('month', payfac_transaction_date)::DATE AS month_start,
    COUNT(DISTINCT clinic_id)::NUMBER AS payfac_clinics_cnt
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
  GROUP BY 1
),

agenda_in_closest AS (
  SELECT
    c.month_start,
    a._dlt_id AS agenda_dlt_id,
    a.clinic_id
  FROM closest_load c
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA a
    ON a._dlt_load_id = c.closest_load_id
  WHERE a._dlt_id IS NOT NULL
    AND a.clinic_id IS NOT NULL
),

obligations AS (
  SELECT
    o._dlt_id AS obligation_dlt_id,
    o._dlt_parent_id AS agenda_dlt_id
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS o
  WHERE o._dlt_parent_id IS NOT NULL
),

obligations_in_closest AS (
  SELECT
    a.month_start,
    a.agenda_dlt_id,
    o.obligation_dlt_id
  FROM agenda_in_closest a
  JOIN obligations o
    ON o.agenda_dlt_id = a.agenda_dlt_id
),

settlements_agg_in_closest AS (
  SELECT
    o.month_start,
    o.agenda_dlt_id,
    SUM(IFF(NOT COALESCE(s.is_rejected, FALSE), s.amount, 0))::NUMBER AS settlement_amount_sum_non_rejected
  FROM obligations_in_closest o
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
    ON s._dlt_parent_id = o.obligation_dlt_id
  GROUP BY 1,2
),

clinic_settlement_by_month AS (
  SELECT
    a.month_start,
    a.clinic_id,
    SUM(COALESCE(sa.settlement_amount_sum_non_rejected, 0))::NUMBER AS settlement_amount_sum_non_rejected
  FROM agenda_in_closest a
  LEFT JOIN settlements_agg_in_closest sa
    ON sa.month_start = a.month_start
   AND sa.agenda_dlt_id = a.agenda_dlt_id
  GROUP BY 1,2
),

tag_in_closest AS (
  SELECT
    month_start,
    COUNT(DISTINCT clinic_id)::NUMBER AS tag_clinics_cnt,
    COUNT(DISTINCT IFF(settlement_amount_sum_non_rejected > 0, clinic_id, NULL))::NUMBER AS tag_clinics_with_settlement_cnt
  FROM clinic_settlement_by_month
  GROUP BY 1
),

out AS (
  SELECT
    'by_month'::TEXT AS section,
    w.month_start,
    w.month_end,
    COALESCE(lb.loads_cnt_in_month, 0)::NUMBER AS loads_cnt_in_month,
    c.closest_load_inserted_at,
    c.closest_load_date,
    COALESCE(p.payfac_clinics_cnt, 0)::NUMBER AS payfac_clinics_cnt,
    t.tag_clinics_cnt,
    t.tag_clinics_with_settlement_cnt,
    ROUND(100 * t.tag_clinics_with_settlement_cnt / NULLIF(t.tag_clinics_cnt, 0), 4) AS pct_tag_with_settlement_in_closest_load
  FROM month_window w
  LEFT JOIN loads_by_month lb
    ON lb.month_start = w.month_start
  LEFT JOIN closest_load c
    ON c.month_start = w.month_start
  LEFT JOIN payfac_month p
    ON p.month_start = w.month_start
  LEFT JOIN tag_in_closest t
    ON t.month_start = w.month_start
)

SELECT *
FROM out
ORDER BY month_start
;

