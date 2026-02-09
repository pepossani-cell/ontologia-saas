-- Metabase / Studies — TAG “só fora do mês” (freshness) — v1
--
-- Objetivo:
-- - Para clínicas com Capininha ativa no mês corrente (mês parcial),
--   caracterizar “TAG só fora” em dois eixos complementares:
--   - realizado (liquidação no mês) vs
--   - agenda (vencimento no mês).
--
-- Notas / guardrails:
-- - “Agenda no mês” não confirma liquidação; é presença por previsão.
-- - O eixo “realizado” deve usar apenas liquidação (não misturar com agenda).
-- - Mês parcial: mantém LAST_DAY(CURRENT_DATE()) como fim do mês.
--
-- Referências (repo):
-- - `docs/reference/TAG_RECEIVABLES_AGENDAS.md`
-- - `eda/tag_payfac_pos/DECISION_TREE.md`
-- - Plot relacionado: `eda/tag_payfac_pos/plots/02c__tag_only_outside__freshness__last_settlement_vs_last_due.png`

WITH params AS (
  SELECT
    CURRENT_DATE()::DATE AS asof_date,
    DATE_TRUNC('month', CURRENT_DATE())::DATE AS anchor_month,
    LAST_DAY(CURRENT_DATE())::DATE AS anchor_month_end
),

/* ------------------------------ Payfac (mês) ------------------------------ */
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
    SUM(p.transaction_amount)::NUMBER AS payfac_amount_sum_anchor_month,
    APPROX_PERCENTILE(p.transaction_amount, 0.50) AS payfac_amount_p50_anchor_month,
    APPROX_PERCENTILE(p.transaction_amount, 0.90) AS payfac_amount_p90_anchor_month,
    APPROX_PERCENTILE(p.installments, 0.50) AS payfac_installments_p50_anchor_month,
    APPROX_PERCENTILE(p.installments, 0.90) AS payfac_installments_p90_anchor_month
  FROM payfac_dedup p
  CROSS JOIN params par
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.status = 'processed'
    AND DATE_TRUNC('month', p.payfac_transaction_date)::DATE = par.anchor_month
  GROUP BY 1
),

/* ------------------------------- TAG (ever) ------------------------------- */
tag_ever_restricted AS (
  SELECT
    t.clinic_id,
    TRUE AS tag_has_ever_restricted
  FROM CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS t
  WHERE t.clinic_id IS NOT NULL
  GROUP BY 1
),
tag_ever_source_any AS (
  SELECT
    t.clinic_id,
    TRUE AS tag_has_ever_source_any
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS t
  WHERE t.clinic_id IS NOT NULL
  GROUP BY 1
),

/* -------------------------- TAG (snapshot metrics) ------------------------ */
tag_restricted_metrics AS (
  SELECT
    t.clinic_id,

    /* presença no mês (A) por liquidação (confirmado) */
    MAX(IFF(t.status = 'settled'
            AND t.settlement_date IS NOT NULL
            AND DATE_TRUNC('month', t.settlement_date)::DATE = (SELECT anchor_month FROM params),
            1, 0))::NUMBER AS tag_has_settled_in_anchor_month_any,
    MAX(IFF(t.status = 'settled'
            AND t.is_capim_pos = TRUE
            AND t.settlement_date IS NOT NULL
            AND DATE_TRUNC('month', t.settlement_date)::DATE = (SELECT anchor_month FROM params),
            1, 0))::NUMBER AS tag_has_settled_in_anchor_month_capimpos,

    /* presença no mês (B) por vencimento (agenda) */
    MAX(IFF(t.due_date IS NOT NULL
            AND DATE_TRUNC('month', t.due_date)::DATE = (SELECT anchor_month FROM params),
            1, 0))::NUMBER AS tag_has_due_in_anchor_month_any,
    MAX(IFF(t.status = 'total'
            AND t.due_date IS NOT NULL
            AND DATE_TRUNC('month', t.due_date)::DATE = (SELECT anchor_month FROM params),
            1, 0))::NUMBER AS tag_has_total_due_in_anchor_month,
    MAX(IFF(t.status = 'settled'
            AND t.due_date IS NOT NULL
            AND DATE_TRUNC('month', t.due_date)::DATE = (SELECT anchor_month FROM params),
            1, 0))::NUMBER AS tag_has_settled_due_in_anchor_month,

    /* último registro (A): settlement_date só faz sentido em settled */
    MAX(IFF(t.status = 'settled', t.settlement_date, NULL))::DATE AS tag_last_settlement_date_any,
    MAX(IFF(t.status = 'settled' AND t.is_capim_pos = TRUE, t.settlement_date, NULL))::DATE AS tag_last_settlement_date_capimpos,

    /* último registro (B): due_date em qualquer status (modo total/agenda incluído) */
    MAX(t.due_date)::DATE AS tag_last_due_date_any,
    MAX(IFF(t.is_capim_pos = TRUE, t.due_date, NULL))::DATE AS tag_last_due_date_capimpos
  FROM CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS t
  WHERE t.clinic_id IS NOT NULL
  GROUP BY 1
),

/* -------------------------- CAPIM_POS (anticipation) ----------------------- */
capim_pos_by_clinic AS (
  SELECT
    clinic_id,
    COUNT(DISTINCT anticipation_type)::NUMBER AS anticipation_type_distinct_cnt,
    CASE
      WHEN COUNT(DISTINCT anticipation_type) = 0 THEN NULL
      WHEN COUNT(DISTINCT anticipation_type) = 1 THEN MIN(anticipation_type)::TEXT
      ELSE 'multiple'::TEXT
    END AS anticipation_type
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),

/* ------------------------------- Base (join) ------------------------------ */
base AS (
  SELECT
    p.clinic_id,
    p.payfac_tx_cnt_anchor_month,
    p.payfac_amount_sum_anchor_month,
    p.payfac_amount_p50_anchor_month,
    p.payfac_amount_p90_anchor_month,
    p.payfac_installments_p50_anchor_month,
    p.payfac_installments_p90_anchor_month,

    COALESCE(er.tag_has_ever_restricted, FALSE) AS tag_has_ever_restricted,
    COALESCE(es.tag_has_ever_source_any, FALSE) AS tag_has_ever_source_any,

    tm.tag_has_settled_in_anchor_month_any,
    tm.tag_has_settled_in_anchor_month_capimpos,
    tm.tag_has_due_in_anchor_month_any,
    tm.tag_has_total_due_in_anchor_month,
    tm.tag_has_settled_due_in_anchor_month,

    tm.tag_last_settlement_date_any,
    tm.tag_last_settlement_date_capimpos,
    tm.tag_last_due_date_any,
    tm.tag_last_due_date_capimpos,

    cp.anticipation_type,
    cp.anticipation_type_distinct_cnt
  FROM payfac_active_anchor_month p
  LEFT JOIN tag_ever_restricted er
    ON er.clinic_id = p.clinic_id
  LEFT JOIN tag_ever_source_any es
    ON es.clinic_id = p.clinic_id
  LEFT JOIN tag_restricted_metrics tm
    ON tm.clinic_id = p.clinic_id
  LEFT JOIN capim_pos_by_clinic cp
    ON cp.clinic_id = p.clinic_id
),

/* -------------------------- Derivações / buckets -------------------------- */
derived AS (
  SELECT
    b.*,
    par.anchor_month,
    par.anchor_month_end,

    /* deltas (definição do plot): DATEDIFF('month', último_registro, fim_do_mês) */
    DATEDIFF('month', b.tag_last_settlement_date_any, par.anchor_month_end) AS delta_months_last_settlement_any,
    DATEDIFF('month', b.tag_last_settlement_date_capimpos, par.anchor_month_end) AS delta_months_last_settlement_capimpos,
    DATEDIFF('month', b.tag_last_due_date_any, par.anchor_month_end) AS delta_months_last_due_any,
    DATEDIFF('month', b.tag_last_due_date_capimpos, par.anchor_month_end) AS delta_months_last_due_capimpos,

    /* classe explícita: TAG existe mas nunca teve settled */
    IFF(b.tag_has_ever_source_any AND b.tag_last_settlement_date_any IS NULL, TRUE, FALSE) AS tag_never_settled_ever_source_any,
    IFF(b.tag_has_ever_restricted AND b.tag_last_settlement_date_any IS NULL, TRUE, FALSE) AS tag_never_settled_ever_restricted,

    /* buckets (mesmos cortes do gráfico) */
    CASE
      WHEN b.tag_last_settlement_date_any IS NULL THEN 'sem data'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, par.anchor_month_end) < 0 THEN '<0m (futuro)'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, par.anchor_month_end) BETWEEN 0 AND 1 THEN '0-1m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, par.anchor_month_end) BETWEEN 2 AND 3 THEN '2-3m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, par.anchor_month_end) BETWEEN 4 AND 6 THEN '4-6m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, par.anchor_month_end) BETWEEN 7 AND 12 THEN '7-12m'
      ELSE '13m+'
    END AS bucket_last_settlement_any,

    CASE
      WHEN b.tag_last_due_date_any IS NULL THEN 'sem data'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, par.anchor_month_end) < 0 THEN '<0m (futuro)'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, par.anchor_month_end) BETWEEN 0 AND 1 THEN '0-1m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, par.anchor_month_end) BETWEEN 2 AND 3 THEN '2-3m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, par.anchor_month_end) BETWEEN 4 AND 6 THEN '4-6m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, par.anchor_month_end) BETWEEN 7 AND 12 THEN '7-12m'
      ELSE '13m+'
    END AS bucket_last_due_any
  FROM base b
  CROSS JOIN params par
),

/* ---------------------------- “TAG só fora” ------------------------------- */
tag_only_outside_settlement_source_any AS (
  /* eixo (A): sem settled no mês, mas TAG existe (ever) */
  SELECT *
  FROM derived
  WHERE tag_has_ever_source_any
    AND tag_has_settled_in_anchor_month_any = 0
),
tag_only_outside_due_source_any AS (
  /* eixo (B): sem due_date no mês, mas TAG existe (ever) */
  SELECT *
  FROM derived
  WHERE tag_has_ever_source_any
    AND tag_has_due_in_anchor_month_any = 0
),

/* ------------------------------ Saídas ------------------------------------ */
out_summary_counts AS (
  SELECT
    'summary_counts'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    NULL::TEXT AS divergence_type,
    NULL::TEXT AS axis,
    NULL::TEXT AS bucket,
    NULL::TEXT AS anticipation_type,
    COUNT(*)::NUMBER AS clinics,
    COUNT(*)::NUMBER AS payfac_active_clinics,
    COUNT_IF(tag_has_ever_restricted)::NUMBER AS payfac_active_with_tag_ever_restricted,
    COUNT_IF(tag_has_ever_source_any)::NUMBER AS payfac_active_with_tag_ever_source_any,
    COUNT_IF(NOT tag_has_ever_source_any)::NUMBER AS payfac_active_tag_absent_source_any,
    COUNT_IF(NOT tag_has_ever_restricted)::NUMBER AS payfac_active_tag_absent_restricted,
    NULL::NUMBER AS clinic_id,
    NULL::NUMBER AS anticipation_type_distinct_cnt,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::NUMBER AS payfac_amount_p50_anchor_month,
    NULL::NUMBER AS payfac_installments_p50_anchor_month,
    NULL::BOOLEAN AS tag_has_ever_source_any,
    NULL::BOOLEAN AS tag_has_ever_restricted,
    NULL::NUMBER AS tag_has_settled_in_anchor_month_any,
    NULL::NUMBER AS tag_has_due_in_anchor_month_any,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any,
    NULL::NUMBER AS delta_months_last_settlement_any,
    NULL::NUMBER AS delta_months_last_due_any,
    NULL::TEXT AS bucket_last_settlement_any,
    NULL::TEXT AS bucket_last_due_any
  FROM derived
),

out_ever_divergences AS (
  SELECT
    'ever_divergences'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    CASE
      WHEN tag_has_ever_source_any AND tag_has_ever_restricted THEN 'ever_both'
      WHEN tag_has_ever_source_any AND NOT tag_has_ever_restricted THEN 'ever_only_source_staging'
      WHEN NOT tag_has_ever_source_any AND tag_has_ever_restricted THEN 'ever_only_restricted'
      ELSE 'ever_neither'
    END AS divergence_type,
    NULL::TEXT AS axis,
    NULL::TEXT AS bucket,
    NULL::TEXT AS anticipation_type,
    COUNT(*)::NUMBER AS clinics,
    NULL::NUMBER AS payfac_active_clinics,
    NULL::NUMBER AS payfac_active_with_tag_ever_restricted,
    NULL::NUMBER AS payfac_active_with_tag_ever_source_any,
    NULL::NUMBER AS payfac_active_tag_absent_source_any,
    NULL::NUMBER AS payfac_active_tag_absent_restricted,
    NULL::NUMBER AS clinic_id,
    NULL::NUMBER AS anticipation_type_distinct_cnt,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::NUMBER AS payfac_amount_p50_anchor_month,
    NULL::NUMBER AS payfac_installments_p50_anchor_month,
    NULL::BOOLEAN AS tag_has_ever_source_any,
    NULL::BOOLEAN AS tag_has_ever_restricted,
    NULL::NUMBER AS tag_has_settled_in_anchor_month_any,
    NULL::NUMBER AS tag_has_due_in_anchor_month_any,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any,
    NULL::NUMBER AS delta_months_last_settlement_any,
    NULL::NUMBER AS delta_months_last_due_any,
    NULL::TEXT AS bucket_last_settlement_any,
    NULL::TEXT AS bucket_last_due_any
  FROM derived
  GROUP BY 1,2,3
),

out_dist_tag_only_outside_settlement AS (
  SELECT
    'dist_tag_only_outside'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    NULL::TEXT AS divergence_type,
    'settlement_date'::TEXT AS axis,
    bucket_last_settlement_any::TEXT AS bucket,
    COALESCE(anticipation_type, '<null>')::TEXT AS anticipation_type,
    COUNT(*)::NUMBER AS clinics,
    NULL::NUMBER AS payfac_active_clinics,
    NULL::NUMBER AS payfac_active_with_tag_ever_restricted,
    NULL::NUMBER AS payfac_active_with_tag_ever_source_any,
    NULL::NUMBER AS payfac_active_tag_absent_source_any,
    NULL::NUMBER AS payfac_active_tag_absent_restricted,
    NULL::NUMBER AS clinic_id,
    NULL::NUMBER AS anticipation_type_distinct_cnt,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::NUMBER AS payfac_amount_p50_anchor_month,
    NULL::NUMBER AS payfac_installments_p50_anchor_month,
    NULL::BOOLEAN AS tag_has_ever_source_any,
    NULL::BOOLEAN AS tag_has_ever_restricted,
    NULL::NUMBER AS tag_has_settled_in_anchor_month_any,
    NULL::NUMBER AS tag_has_due_in_anchor_month_any,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any,
    NULL::NUMBER AS delta_months_last_settlement_any,
    NULL::NUMBER AS delta_months_last_due_any,
    NULL::TEXT AS bucket_last_settlement_any,
    NULL::TEXT AS bucket_last_due_any
  FROM tag_only_outside_settlement_source_any
  GROUP BY 1,2,4,5,6
),

out_dist_tag_only_outside_due AS (
  SELECT
    'dist_tag_only_outside'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    NULL::TEXT AS divergence_type,
    'due_date'::TEXT AS axis,
    bucket_last_due_any::TEXT AS bucket,
    COALESCE(anticipation_type, '<null>')::TEXT AS anticipation_type,
    COUNT(*)::NUMBER AS clinics,
    NULL::NUMBER AS payfac_active_clinics,
    NULL::NUMBER AS payfac_active_with_tag_ever_restricted,
    NULL::NUMBER AS payfac_active_with_tag_ever_source_any,
    NULL::NUMBER AS payfac_active_tag_absent_source_any,
    NULL::NUMBER AS payfac_active_tag_absent_restricted,
    NULL::NUMBER AS clinic_id,
    NULL::NUMBER AS anticipation_type_distinct_cnt,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::NUMBER AS payfac_amount_p50_anchor_month,
    NULL::NUMBER AS payfac_installments_p50_anchor_month,
    NULL::BOOLEAN AS tag_has_ever_source_any,
    NULL::BOOLEAN AS tag_has_ever_restricted,
    NULL::NUMBER AS tag_has_settled_in_anchor_month_any,
    NULL::NUMBER AS tag_has_due_in_anchor_month_any,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any,
    NULL::NUMBER AS delta_months_last_settlement_any,
    NULL::NUMBER AS delta_months_last_due_any,
    NULL::TEXT AS bucket_last_settlement_any,
    NULL::TEXT AS bucket_last_due_any
  FROM tag_only_outside_due_source_any
  GROUP BY 1,2,4,5,6
),

out_drilldown_priority AS (
  /*
  Lista de exploração (prioridade sugerida):
    (i) settlement bucket = '13m+'
    (ii) due bucket = '<0m (futuro)'
    (iii) settlement bucket = 'sem data' (never_settled_ever)
    (iv) settlement bucket = '7-12m' (comparativo)
  */
  SELECT
    'drilldown_priority'::TEXT AS section,
    d.anchor_month,
    NULL::TEXT AS divergence_type,
    NULL::TEXT AS axis,
    NULL::TEXT AS bucket,
    COALESCE(d.anticipation_type, '<null>')::TEXT AS anticipation_type,
    NULL::NUMBER AS clinics,
    NULL::NUMBER AS payfac_active_clinics,
    NULL::NUMBER AS payfac_active_with_tag_ever_restricted,
    NULL::NUMBER AS payfac_active_with_tag_ever_source_any,
    NULL::NUMBER AS payfac_active_tag_absent_source_any,
    NULL::NUMBER AS payfac_active_tag_absent_restricted,
    d.clinic_id,
    d.anticipation_type_distinct_cnt,
    d.payfac_tx_cnt_anchor_month,
    d.payfac_amount_sum_anchor_month,
    d.payfac_amount_p50_anchor_month,
    d.payfac_installments_p50_anchor_month,
    d.tag_has_ever_source_any,
    d.tag_has_ever_restricted,
    d.tag_has_settled_in_anchor_month_any,
    d.tag_has_due_in_anchor_month_any,
    d.tag_last_settlement_date_any,
    d.tag_last_due_date_any,
    d.delta_months_last_settlement_any,
    d.delta_months_last_due_any,
    d.bucket_last_settlement_any,
    d.bucket_last_due_any
  FROM derived d
  WHERE d.bucket_last_settlement_any IN ('13m+', '7-12m', 'sem data')
     OR d.bucket_last_due_any = '<0m (futuro)'
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY
      IFF(d.bucket_last_settlement_any IN ('13m+', '7-12m', 'sem data'), d.bucket_last_settlement_any, d.bucket_last_due_any),
      COALESCE(d.anticipation_type, '<null>')
    ORDER BY
      /* mais antigo primeiro no eixo settlement */
      d.delta_months_last_settlement_any DESC NULLS LAST,
      /* depois maior recência futura no eixo due (mais negativo primeiro) */
      d.delta_months_last_due_any ASC NULLS LAST,
      d.payfac_tx_cnt_anchor_month DESC,
      d.clinic_id ASC
  ) <= 50
)

SELECT * FROM out_summary_counts
UNION ALL
SELECT * FROM out_ever_divergences
UNION ALL
SELECT * FROM out_dist_tag_only_outside_settlement
UNION ALL
SELECT * FROM out_dist_tag_only_outside_due
UNION ALL
SELECT * FROM out_drilldown_priority
ORDER BY
  section,
  anchor_month,
  axis,
  bucket,
  divergence_type,
  anticipation_type,
  clinics DESC NULLS LAST,
  clinic_id
;

