-- Metabase / Studies — Buckets TAG (ever) × drilldown (mês corrente) — v1
--
-- Objetivo:
-- - Entregar um drilldown “explicável” para os buckets críticos do mês corrente:
--   - casos “TAG só fora” (por realizado) e
--   - casos “TAG ausente (histórico vazio)”.
-- - Inclui contexto de vida/uso (operacional/transacional) e “capacidade instalada” (cadastro POS),
--   mas mantém o guardrail: cadastro não é prova de uso.
--
-- Guardrails:
-- - BI-safe: sem `CAPIM_DATA_DEV`.
-- - Cadastro POS é snapshot (não usar como âncora/coorte).
--
-- Referências (repo):
-- - `docs/reference/TAG_RECEIVABLES_AGENDAS.md`
-- - `eda/tag_payfac_pos/DECISION_TREE.md`

WITH params AS (
  SELECT
    CURRENT_DATE()::DATE AS asof_date,
    DATE_TRUNC('month', CURRENT_DATE())::DATE AS anchor_month,
    LAST_DAY(CURRENT_DATE())::DATE AS anchor_month_end
),

/* ------------------------------- Payfac (base mês) ------------------------ */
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
    APPROX_PERCENTILE(p.installments, 0.50) AS payfac_installments_p50_anchor_month
  FROM payfac_dedup p
  CROSS JOIN params par
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.status = 'processed'
    AND DATE_TRUNC('month', p.payfac_transaction_date)::DATE = par.anchor_month
  GROUP BY 1
),
payfac_first_processed AS (
  SELECT
    clinic_id,
    MIN(payfac_transaction_date)::DATE AS clinic_first_payfac_processed_date
  FROM payfac_dedup
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
  GROUP BY 1
),

/* ------------------------------- TAG ever + buckets ----------------------- */
tag_ever_source_any AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS
  WHERE clinic_id IS NOT NULL
),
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
    COUNT_IF(t.status = 'total' AND t.amount > 0)::NUMBER AS tag_rows_total_amount_gt0
  FROM CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS t
  WHERE t.clinic_id IS NOT NULL
  GROUP BY 1
),

/* ------------------------------- Safras + SaaS bucket --------------------- */
clinic_dim AS (
  SELECT
    clinic_id,
    clinic_creation_date,
    first_subscription_start_date AS clinic_first_subscription_start_date,
    CASE
      WHEN COALESCE(is_subscriber, FALSE) THEN 'current'
      WHEN COALESCE(was_subscriber, FALSE) THEN 'ex'
      ELSE 'never'
    END AS clinic_saas_bucket
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
  WHERE clinic_id IS NOT NULL
),
clinics_ca AS (
  SELECT
    clinic_id,
    first_pos_order_created_at
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
  WHERE clinic_id IS NOT NULL
),
pos_registry_snapshot AS (
  SELECT
    pos.clinic_id,
    COUNT_IF(pos.discarded_at IS NULL AND pos.source <> 'capim')::NUMBER AS pos_registry_active_cnt_non_capim,
    COUNT(DISTINCT IFF(pos.discarded_at IS NULL AND pos.source <> 'capim', pos.source, NULL))::NUMBER
      AS pos_registry_distinct_sources_active_non_capim,
    LISTAGG(
      DISTINCT IFF(pos.discarded_at IS NULL AND pos.source <> 'capim', pos.source, NULL),
      ', '
    ) WITHIN GROUP (ORDER BY IFF(pos.discarded_at IS NULL AND pos.source <> 'capim', pos.source, NULL))
      AS pos_registry_sources_active_non_capim,
    MIN(DATEADD('hour', -3, pos.created_at)) AS pos_registry_first_created_at,
    MAX(DATEADD('hour', -3, pos.created_at)) AS pos_registry_last_created_at,
    MIN(IFF(pos.discarded_at IS NULL AND pos.source <> 'capim', DATEADD('hour', -3, pos.created_at), NULL))
      AS pos_registry_non_capim_active_first_created_at,
    MAX(IFF(pos.discarded_at IS NULL AND pos.source <> 'capim', DATEADD('hour', -3, pos.created_at), NULL))
      AS pos_registry_non_capim_active_last_created_at
  FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
  WHERE pos.clinic_id IS NOT NULL
    AND pos.source IS NOT NULL
  GROUP BY 1
),

time_slots_month AS (
  SELECT
    t.clinic_id,
    COUNT_IF(t.event_kind = 'appointment')::NUMBER AS saas_appointments_cnt_anchor_month
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  JOIN payfac_active_anchor_month p
    ON p.clinic_id = t.clinic_id
  CROSS JOIN params par
  WHERE t.clinic_id IS NOT NULL
    AND t.start_date IS NOT NULL
    AND DATE_TRUNC('month', DATEADD('hour', -3, t.start_date))::DATE = par.anchor_month
  GROUP BY 1
),
patients_month AS (
  SELECT
    p.clinic_id,
    COUNT_IF(p.creation_source <> 'csv_upload' OR p.creation_source IS NULL)::NUMBER AS saas_patients_created_non_import_cnt_anchor_month
  FROM CAPIM_DATA.DASH_PRODUCTION.PATIENTS p
  JOIN payfac_active_anchor_month u
    ON u.clinic_id = p.clinic_id
  CROSS JOIN params par
  WHERE p.clinic_id IS NOT NULL
    AND p.created_at IS NOT NULL
    AND DATE_TRUNC('month', DATEADD('hour', -3, p.created_at))::DATE = par.anchor_month
  GROUP BY 1
),

finreg_pos_month AS (
  SELECT
    fr.clinic_id,
    COUNT(*)::NUMBER AS finreg_pos_cnt_anchor_month,
    SUM(fr.amount)::NUMBER AS finreg_pos_amount_sum_anchor_month
  FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  JOIN payfac_active_anchor_month p
    ON p.clinic_id = fr.clinic_id
  CROSS JOIN params par
  WHERE fr.clinic_id IS NOT NULL
    AND fr.created_at IS NOT NULL
    AND DATE_TRUNC('month', DATEADD('hour', -3, fr.created_at))::DATE = par.anchor_month
    AND fr.registry_type = 'point_of_sale'
    AND fr.status IN ('finished', 'pending')
  GROUP BY 1
),

base AS (
  SELECT
    p.clinic_id,
    p.payfac_tx_cnt_anchor_month,
    p.payfac_amount_sum_anchor_month,
    p.payfac_amount_p50_anchor_month,
    p.payfac_installments_p50_anchor_month,

    IFF(te.clinic_id IS NOT NULL, TRUE, FALSE) AS tag_has_ever_source_any,
    tm.tag_has_settled_in_anchor_month_any,
    tm.tag_has_due_in_anchor_month_any,
    tm.tag_last_settlement_date_any,
    tm.tag_last_due_date_any,
    tm.tag_rows_total,
    tm.tag_rows_total_amount_gt0,

    cd.clinic_creation_date,
    cd.clinic_first_subscription_start_date,
    cd.clinic_saas_bucket,
    ca.first_pos_order_created_at,
    fp.clinic_first_payfac_processed_date,

    COALESCE(ts.saas_appointments_cnt_anchor_month, 0) AS saas_appointments_cnt_anchor_month,
    COALESCE(pa.saas_patients_created_non_import_cnt_anchor_month, 0) AS saas_patients_created_non_import_cnt_anchor_month,

    COALESCE(fr.finreg_pos_cnt_anchor_month, 0) AS finreg_pos_cnt_anchor_month,
    COALESCE(fr.finreg_pos_amount_sum_anchor_month, 0) AS finreg_pos_amount_sum_anchor_month,

    COALESCE(ps.pos_registry_active_cnt_non_capim, 0) AS pos_registry_active_cnt_non_capim,
    COALESCE(ps.pos_registry_distinct_sources_active_non_capim, 0) AS pos_registry_distinct_sources_active_non_capim,
    ps.pos_registry_sources_active_non_capim,
    ps.pos_registry_first_created_at,
    ps.pos_registry_last_created_at,
    ps.pos_registry_non_capim_active_first_created_at,
    ps.pos_registry_non_capim_active_last_created_at
  FROM payfac_active_anchor_month p
  LEFT JOIN tag_ever_source_any te
    ON te.clinic_id = p.clinic_id
  LEFT JOIN tag_restricted_metrics tm
    ON tm.clinic_id = p.clinic_id
  LEFT JOIN clinic_dim cd
    ON cd.clinic_id = p.clinic_id
  LEFT JOIN clinics_ca ca
    ON ca.clinic_id = p.clinic_id
  LEFT JOIN pos_registry_snapshot ps
    ON ps.clinic_id = p.clinic_id
  LEFT JOIN payfac_first_processed fp
    ON fp.clinic_id = p.clinic_id
  LEFT JOIN time_slots_month ts
    ON ts.clinic_id = p.clinic_id
  LEFT JOIN patients_month pa
    ON pa.clinic_id = p.clinic_id
  LEFT JOIN finreg_pos_month fr
    ON fr.clinic_id = p.clinic_id
),

derived AS (
  SELECT
    b.*,
    (SELECT anchor_month FROM params) AS anchor_month,
    (SELECT anchor_month_end FROM params) AS anchor_month_end,
    (SELECT asof_date FROM params) AS asof_date,
    IFF(b.saas_appointments_cnt_anchor_month > 0 OR b.saas_patients_created_non_import_cnt_anchor_month > 0, TRUE, FALSE) AS saas_alive_anchor_month,
    IFF(b.finreg_pos_cnt_anchor_month > 0, TRUE, FALSE) AS saas_has_finreg_pos_anchor_month,
    IFF(b.pos_registry_active_cnt_non_capim > 0, TRUE, FALSE) AS saas_has_pos_registry_non_capim_active,

    CASE
      WHEN b.tag_last_settlement_date_any IS NULL THEN 'sem data'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) < 0 THEN '<0m (futuro)'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 0 AND 1 THEN '0-1m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 2 AND 3 THEN '2-3m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 4 AND 6 THEN '4-6m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 7 AND 12 THEN '7-12m'
      ELSE '13m+'
    END AS bucket_last_settlement_any,

    IFF(b.tag_has_ever_source_any AND COALESCE(b.tag_has_settled_in_anchor_month_any, 0) = 0, TRUE, FALSE) AS tag_only_outside_settlement,
    DATE_TRUNC('month', b.clinic_creation_date)::DATE AS cohort_month_clinic_created,
    DATE_TRUNC('month', b.clinic_first_subscription_start_date)::DATE AS cohort_month_first_subscription,
    DATE_TRUNC('month', DATEADD('hour', -3, b.first_pos_order_created_at))::DATE AS cohort_month_pos_order_created,
    DATE_TRUNC('month', b.clinic_first_payfac_processed_date)::DATE AS cohort_month_first_payfac_processed
  FROM base b
),

drilldown AS (
  SELECT
    'drilldown'::TEXT AS section,
    d.anchor_month,
    d.bucket_last_settlement_any AS bucket,
    d.clinic_id,
    d.clinic_saas_bucket,
    d.cohort_month_clinic_created,
    d.cohort_month_first_subscription,
    d.cohort_month_pos_order_created,
    d.cohort_month_first_payfac_processed,
    d.payfac_tx_cnt_anchor_month,
    d.payfac_amount_sum_anchor_month,
    d.saas_alive_anchor_month,
    d.saas_appointments_cnt_anchor_month,
    d.saas_patients_created_non_import_cnt_anchor_month,
    d.finreg_pos_cnt_anchor_month,
    d.finreg_pos_amount_sum_anchor_month,
    d.pos_registry_active_cnt_non_capim,
    d.pos_registry_distinct_sources_active_non_capim,
    d.pos_registry_sources_active_non_capim,
    d.pos_registry_first_created_at,
    d.pos_registry_last_created_at,
    d.pos_registry_non_capim_active_first_created_at,
    d.pos_registry_non_capim_active_last_created_at,
    d.tag_rows_total,
    d.tag_rows_total_amount_gt0,
    d.tag_last_settlement_date_any,
    d.tag_last_due_date_any
  FROM derived d
  WHERE d.tag_only_outside_settlement
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY d.bucket_last_settlement_any
    ORDER BY d.payfac_tx_cnt_anchor_month DESC, d.payfac_amount_sum_anchor_month DESC, d.clinic_id ASC
  ) <= 20
),

drilldown_tag_absent AS (
  SELECT
    'drilldown_tag_absent'::TEXT AS section,
    d.anchor_month,
    'TAG ausente (ever=0)'::TEXT AS bucket,
    d.clinic_id,
    d.clinic_saas_bucket,
    d.cohort_month_clinic_created,
    d.cohort_month_first_subscription,
    d.cohort_month_pos_order_created,
    d.cohort_month_first_payfac_processed,
    d.payfac_tx_cnt_anchor_month,
    d.payfac_amount_sum_anchor_month,
    d.saas_alive_anchor_month,
    d.saas_appointments_cnt_anchor_month,
    d.saas_patients_created_non_import_cnt_anchor_month,
    d.finreg_pos_cnt_anchor_month,
    d.finreg_pos_amount_sum_anchor_month,
    d.pos_registry_active_cnt_non_capim,
    d.pos_registry_distinct_sources_active_non_capim,
    d.pos_registry_sources_active_non_capim,
    d.pos_registry_first_created_at,
    d.pos_registry_last_created_at,
    d.pos_registry_non_capim_active_first_created_at,
    d.pos_registry_non_capim_active_last_created_at,
    d.tag_rows_total,
    d.tag_rows_total_amount_gt0,
    d.tag_last_settlement_date_any,
    d.tag_last_due_date_any
  FROM derived d
  WHERE NOT d.tag_has_ever_source_any
  QUALIFY ROW_NUMBER() OVER (
    ORDER BY d.payfac_tx_cnt_anchor_month DESC, d.payfac_amount_sum_anchor_month DESC, d.clinic_id ASC
  ) <= 25
),

out AS (
  SELECT * FROM drilldown
  UNION ALL
  SELECT * FROM drilldown_tag_absent
)

SELECT *
FROM out
ORDER BY
  section,
  bucket,
  clinic_saas_bucket,
  payfac_tx_cnt_anchor_month DESC NULLS LAST,
  payfac_amount_sum_anchor_month DESC NULLS LAST,
  clinic_id
;

