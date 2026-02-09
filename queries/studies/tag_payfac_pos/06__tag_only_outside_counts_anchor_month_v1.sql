-- Metabase / Studies — TAG “só fora do mês” (contagens) — v1
--
-- Objetivo:
-- - Números “de painel” para o mês corrente (mês parcial):
--   - clínicas com Capininha ativa no mês
--   - presença histórica na TAG (“ever”)
--   - ausência histórica na TAG
--   - “não aparece no mês” por realizado vs por agenda vs ambos
-- - Decompor o caso “nunca liquidou” em:
--   - agenda com valor (indicativo de recebíveis) vs
--   - grid/placeholder (agenda sem valor constituído).
--
-- Referências (repo):
-- - `docs/reference/TAG_RECEIVABLES_AGENDAS.md`
-- - `eda/tag_payfac_pos/DECISION_TREE.md`

WITH params AS (
  SELECT
    DATE_TRUNC('month', CURRENT_DATE())::DATE AS anchor_month,
    LAST_DAY(CURRENT_DATE())::DATE AS anchor_month_end
),

/* Payfac: universo */
payfac_dedup AS (
  SELECT
    p.payfac_transaction_id,
    p.clinic_id,
    p.payfac_transaction_created_at,
    p.payfac_transaction_date,
    p.status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY p.payfac_transaction_id
    ORDER BY p.payfac_transaction_created_at DESC
  ) = 1
),
payfac_active_anchor_month AS (
  SELECT DISTINCT p.clinic_id
  FROM payfac_dedup p
  CROSS JOIN params par
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.status = 'processed'
    AND DATE_TRUNC('month', p.payfac_transaction_date)::DATE = par.anchor_month
),

/* TAG ever (histórico) */
tag_ever_source_any AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS
  WHERE clinic_id IS NOT NULL
),

/* TAG snapshot metrics (RESTRICTED) */
tag_restricted_metrics AS (
  SELECT
    t.clinic_id,
    MAX(IFF(t.status = 'settled'
            AND t.settlement_date IS NOT NULL
            AND DATE_TRUNC('month', t.settlement_date)::DATE = (SELECT anchor_month FROM params),
            1, 0))::NUMBER AS tag_has_settled_in_anchor_month_any,
    MAX(IFF(t.due_date IS NOT NULL
            AND DATE_TRUNC('month', t.due_date)::DATE = (SELECT anchor_month FROM params),
            1, 0))::NUMBER AS tag_has_due_in_anchor_month_any,
    MAX(IFF(t.status = 'settled', t.settlement_date, NULL))::DATE AS tag_last_settlement_date_any,
    MAX(t.due_date)::DATE AS tag_last_due_date_any,
    COUNT_IF(t.status = 'total')::NUMBER AS tag_rows_total,
    COUNT_IF(t.status = 'total' AND t.amount > 0)::NUMBER AS tag_rows_total_amount_gt0,
    SUM(IFF(t.status = 'total', t.amount, 0))::NUMBER AS tag_amount_sum_total
  FROM CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS t
  WHERE t.clinic_id IS NOT NULL
  GROUP BY 1
),

base AS (
  SELECT
    p.clinic_id,
    IFF(e.clinic_id IS NOT NULL, TRUE, FALSE) AS tag_has_ever_source_any,
    tm.tag_has_settled_in_anchor_month_any,
    tm.tag_has_due_in_anchor_month_any,
    tm.tag_last_settlement_date_any,
    tm.tag_last_due_date_any,
    tm.tag_rows_total,
    tm.tag_rows_total_amount_gt0,
    tm.tag_amount_sum_total
  FROM payfac_active_anchor_month p
  LEFT JOIN tag_ever_source_any e
    ON e.clinic_id = p.clinic_id
  LEFT JOIN tag_restricted_metrics tm
    ON tm.clinic_id = p.clinic_id
),

flags AS (
  SELECT
    b.*,
    /* candidates: “não aparece no mês”, condicionados a TAG ever */
    IFF(tag_has_ever_source_any AND COALESCE(tag_has_settled_in_anchor_month_any, 0) = 0, TRUE, FALSE) AS tag_not_in_month_by_settlement,
    IFF(tag_has_ever_source_any AND COALESCE(tag_has_due_in_anchor_month_any, 0) = 0, TRUE, FALSE) AS tag_not_in_month_by_due,
    IFF(tag_has_ever_source_any
        AND COALESCE(tag_has_settled_in_anchor_month_any, 0) = 0
        AND COALESCE(tag_has_due_in_anchor_month_any, 0) = 0,
        TRUE, FALSE) AS tag_not_in_month_by_both,
    /* bucket “sem data” no eixo settlement (never settled no snapshot) */
    IFF(tag_has_ever_source_any AND tag_last_settlement_date_any IS NULL, TRUE, FALSE) AS tag_never_settled_snapshot,
    IFF(tag_has_ever_source_any AND tag_last_settlement_date_any IS NULL AND COALESCE(tag_rows_total_amount_gt0,0) > 0, TRUE, FALSE) AS tag_never_settled_snapshot_total_has_value,
    IFF(tag_has_ever_source_any AND tag_last_settlement_date_any IS NULL AND COALESCE(tag_rows_total,0) > 0 AND COALESCE(tag_rows_total_amount_gt0,0) = 0, TRUE, FALSE) AS tag_never_settled_snapshot_total_is_grid
  FROM base b
),

summary AS (
  SELECT
    (SELECT anchor_month FROM params) AS anchor_month,
    COUNT(*)::NUMBER AS payfac_active_clinics,
    COUNT_IF(tag_has_ever_source_any)::NUMBER AS payfac_active_tag_ever_source_any,
    COUNT_IF(NOT tag_has_ever_source_any)::NUMBER AS payfac_active_tag_absent_source_any,
    COUNT_IF(tag_not_in_month_by_settlement)::NUMBER AS payfac_active_tag_not_in_month_by_settlement,
    COUNT_IF(tag_not_in_month_by_due)::NUMBER AS payfac_active_tag_not_in_month_by_due,
    COUNT_IF(tag_not_in_month_by_both)::NUMBER AS payfac_active_tag_not_in_month_by_both,
    COUNT_IF(tag_never_settled_snapshot)::NUMBER AS payfac_active_tag_never_settled_snapshot,
    COUNT_IF(tag_never_settled_snapshot_total_has_value)::NUMBER AS payfac_active_tag_never_settled_snapshot_total_has_value,
    COUNT_IF(tag_never_settled_snapshot_total_is_grid)::NUMBER AS payfac_active_tag_never_settled_snapshot_total_is_grid
  FROM flags
)

SELECT * FROM summary
;

