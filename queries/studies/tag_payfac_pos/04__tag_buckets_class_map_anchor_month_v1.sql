-- Metabase / Studies — Buckets TAG (ever) × SaaS + safras + assinatura + finreg POS (mês corrente) — v1
--
-- Objetivo:
-- - Mês corrente (mês parcial) com duas noções em paralelo:
--   - “realizado” (liquidação no mês) e
--   - “agenda” (vencimento no mês).
-- - Universo: clínicas com Capininha ativa no mês corrente.
-- - Produzir agregados estáveis para painel:
--   - `class_map` (eixo realizado vs agenda; inclui TAG ausente histórico)
--   - `class_map_by_saas_bucket` (quebra current/ex/never)
--   - `bucket_summary` e `cohort_month_summary` (contexto por bucket e por safra)
--   - `pos_registry_source_mix` (mix de fontes não-Capim ativas no cadastro)
--
-- Guardrails:
-- - Cadastro de maquininha no SaaS é sinal SNAPSHOT de capacidade instalada (não é âncora temporal).
-- - “Agenda no mês” não confirma liquidação.
--
-- Referências (repo):
-- - `docs/reference/TAG_RECEIVABLES_AGENDAS.md`
-- - `eda/tag_payfac_pos/README.md`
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
  /* Âncora: primeira transação processed (por transaction_date) */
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
  /* BI-safe: derivar bucket current/ex/never a partir de flags de assinatura. */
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
  /* Fonte canônica do first_pos_order_created_at (snapshot; BI-safe) */
  SELECT
    clinic_id,
    first_pos_order_created_at
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
  WHERE clinic_id IS NOT NULL
),
pos_registry_snapshot AS (
  /* Cadastro POS (SaaS) como sinal SNAPSHOT (não é âncora temporal). */
  SELECT
    pos.clinic_id,
    COUNT(*)::NUMBER AS pos_registry_total_cnt,
    COUNT_IF(pos.discarded_at IS NULL)::NUMBER AS pos_registry_active_cnt,
    COUNT(DISTINCT pos.source)::NUMBER AS pos_registry_distinct_sources_total,
    COUNT(DISTINCT IFF(pos.discarded_at IS NULL, pos.source, NULL))::NUMBER AS pos_registry_distinct_sources_active,
    COUNT_IF(pos.discarded_at IS NULL AND pos.source = 'capim')::NUMBER AS pos_registry_active_cnt_capim,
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
    /* Contexto: quando o "não‑Capim ativo" apareceu (não é âncora; é descritivo). */
    MIN(IFF(pos.discarded_at IS NULL AND pos.source <> 'capim', DATEADD('hour', -3, pos.created_at), NULL))
      AS pos_registry_non_capim_active_first_created_at,
    MAX(IFF(pos.discarded_at IS NULL AND pos.source <> 'capim', DATEADD('hour', -3, pos.created_at), NULL))
      AS pos_registry_non_capim_active_last_created_at
  FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
  WHERE pos.clinic_id IS NOT NULL
    AND pos.source IS NOT NULL
  GROUP BY 1
),

/* ------------------------------- SaaS operacional (mês) ------------------- */
time_slots_month AS (
  SELECT
    t.clinic_id,
    COUNT_IF(t.event_kind = 'appointment')::NUMBER AS saas_appointments_cnt_anchor_month,
    COUNT(DISTINCT IFF(t.event_kind='appointment', t.patient_id, NULL))::NUMBER AS saas_appointments_distinct_patients_anchor_month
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
    COUNT(*)::NUMBER AS saas_patients_created_cnt_anchor_month,
    COUNT_IF(p.creation_source = 'csv_upload')::NUMBER AS saas_patients_created_import_cnt_anchor_month,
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

/* ------------------------------- FINREG POS (mês) ------------------------- */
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

/* ------------------------------- Base join -------------------------------- */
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
    COALESCE(ts.saas_appointments_distinct_patients_anchor_month, 0) AS saas_appointments_distinct_patients_anchor_month,
    COALESCE(pa.saas_patients_created_cnt_anchor_month, 0) AS saas_patients_created_cnt_anchor_month,
    COALESCE(pa.saas_patients_created_import_cnt_anchor_month, 0) AS saas_patients_created_import_cnt_anchor_month,
    COALESCE(pa.saas_patients_created_non_import_cnt_anchor_month, 0) AS saas_patients_created_non_import_cnt_anchor_month,

    COALESCE(fr.finreg_pos_cnt_anchor_month, 0) AS finreg_pos_cnt_anchor_month,
    COALESCE(fr.finreg_pos_amount_sum_anchor_month, 0) AS finreg_pos_amount_sum_anchor_month,

    COALESCE(ps.pos_registry_total_cnt, 0) AS pos_registry_total_cnt,
    COALESCE(ps.pos_registry_active_cnt, 0) AS pos_registry_active_cnt,
    COALESCE(ps.pos_registry_distinct_sources_total, 0) AS pos_registry_distinct_sources_total,
    COALESCE(ps.pos_registry_distinct_sources_active, 0) AS pos_registry_distinct_sources_active,
    COALESCE(ps.pos_registry_active_cnt_capim, 0) AS pos_registry_active_cnt_capim,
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

    /* flags */
    IFF(b.saas_appointments_cnt_anchor_month > 0 OR b.saas_patients_created_non_import_cnt_anchor_month > 0, TRUE, FALSE) AS saas_alive_anchor_month,
    IFF(b.finreg_pos_cnt_anchor_month > 0, TRUE, FALSE) AS saas_has_finreg_pos_anchor_month,
    IFF(b.pos_registry_active_cnt_non_capim > 0, TRUE, FALSE) AS saas_has_pos_registry_non_capim_active,
    IFF(b.pos_registry_distinct_sources_active_non_capim >= 2, TRUE, FALSE) AS saas_has_pos_registry_non_capim_multi_source_active,

    /* contexto (não âncora): quão antigo é o primeiro cadastro não‑Capim ativo */
    DATEDIFF('month', b.pos_registry_non_capim_active_first_created_at::DATE, (SELECT asof_date FROM params))
      AS age_months_since_pos_registry_non_capim_active_first_created,
    IFF(b.pos_registry_non_capim_active_first_created_at IS NOT NULL
        AND DATEDIFF('month', b.pos_registry_non_capim_active_first_created_at::DATE, (SELECT asof_date FROM params)) BETWEEN 0 AND 2,
        TRUE, FALSE) AS pos_registry_non_capim_active_first_created_recent_0_2m,

    /* buckets TAG (comparar com fim do mês, mas cohort ages serão as-of CURRENT_DATE) */
    CASE
      WHEN b.tag_last_settlement_date_any IS NULL THEN 'sem data'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) < 0 THEN '<0m (futuro)'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 0 AND 1 THEN '0-1m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 2 AND 3 THEN '2-3m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 4 AND 6 THEN '4-6m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 7 AND 12 THEN '7-12m'
      ELSE '13m+'
    END AS bucket_last_settlement_any,

    CASE
      WHEN b.tag_last_due_date_any IS NULL THEN 'sem data'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) < 0 THEN '<0m (futuro)'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 0 AND 1 THEN '0-1m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 2 AND 3 THEN '2-3m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 4 AND 6 THEN '4-6m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 7 AND 12 THEN '7-12m'
      ELSE '13m+'
    END AS bucket_last_due_any,

    IFF(b.tag_has_ever_source_any AND COALESCE(b.tag_has_settled_in_anchor_month_any, 0) = 0, TRUE, FALSE) AS tag_only_outside_settlement,
    IFF(b.tag_has_ever_source_any AND COALESCE(b.tag_has_due_in_anchor_month_any, 0) = 0, TRUE, FALSE) AS tag_only_outside_due,

    /* cohorts (month) */
    DATE_TRUNC('month', b.clinic_creation_date)::DATE AS cohort_month_clinic_created,
    DATE_TRUNC('month', b.clinic_first_subscription_start_date)::DATE AS cohort_month_first_subscription,
    DATE_TRUNC('month', DATEADD('hour', -3, b.first_pos_order_created_at))::DATE AS cohort_month_pos_order_created,
    DATE_TRUNC('month', b.clinic_first_payfac_processed_date)::DATE AS cohort_month_first_payfac_processed,

    /* ages (meses) as-of CURRENT_DATE() */
    DATEDIFF('month', b.clinic_creation_date, (SELECT asof_date FROM params)) AS age_months_since_clinic_created,
    DATEDIFF('month', b.clinic_first_subscription_start_date, (SELECT asof_date FROM params)) AS age_months_since_first_subscription,
    DATEDIFF('month', DATEADD('hour', -3, b.first_pos_order_created_at)::DATE, (SELECT asof_date FROM params)) AS age_months_since_pos_order_created,
    DATEDIFF('month', b.clinic_first_payfac_processed_date, (SELECT asof_date FROM params)) AS age_months_since_first_payfac_processed
  FROM base b
),

totals AS (
  SELECT
    COUNT(*)::NUMBER AS payfac_active_clinics
  FROM payfac_active_anchor_month
),

class_labels AS (
  /* Classe por eixo (inclui TAG no mês) para usar em mix. */
  SELECT
    d.clinic_id,
    'settlement_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_settled_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (settled)'
      ELSE 'TAG só fora (settlement) | ' || d.bucket_last_settlement_any
    END AS class_bucket
  FROM derived d

  UNION ALL

  SELECT
    d.clinic_id,
    'due_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_due_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (due)'
      ELSE 'TAG só fora (due) | ' || d.bucket_last_due_any
    END AS class_bucket
  FROM derived d
),

pos_registry_source_mix AS (
  /* Long: axis × class × pos_source (non-capim active in registry snapshot) */
  WITH exploded AS (
    SELECT
      cl.axis,
      cl.class_bucket,
      cl.clinic_id,
      TRIM(f.value::TEXT) AS pos_source
    FROM class_labels cl
    JOIN derived d
      ON d.clinic_id = cl.clinic_id
    , LATERAL FLATTEN(input => SPLIT(COALESCE(d.pos_registry_sources_active_non_capim, ''), ', ')) f
    WHERE TRIM(f.value::TEXT) <> ''
  ),
  class_totals AS (
    SELECT
      axis,
      class_bucket,
      COUNT(DISTINCT clinic_id)::NUMBER AS class_clinics
    FROM class_labels
    GROUP BY 1,2
  )
  SELECT
    'pos_registry_source_mix'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    '__ALL__'::TEXT AS clinic_saas_bucket,
    e.axis,
    e.class_bucket AS bucket,
    COUNT(DISTINCT e.clinic_id)::NUMBER AS clinics,
    ROUND(100 * COUNT(DISTINCT e.clinic_id) / NULLIF((SELECT payfac_active_clinics FROM totals), 0), 2) AS pct_of_payfac_active,
    /* aqui usamos pct_saas_alive como "share dentro da classe", para evitar expandir schema */
    ROUND(100 * COUNT(DISTINCT e.clinic_id) / NULLIF(ct.class_clinics, 0), 2) AS pct_saas_alive,
    NULL::FLOAT AS pct_has_finreg_pos,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active_ge2,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_multi_source_active,
    NULL::FLOAT AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    NULL::FLOAT AS p50_finreg_pos_cnt,
    NULL::FLOAT AS p50_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p95_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_distinct_sources_active_non_capim,
    NULL::FLOAT AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p50_payfac_tx,
    NULL::FLOAT AS p50_appointments,
    NULL::FLOAT AS p50_patients_non_import,
    NULL::FLOAT AS p50_age_months_clinic_created,
    NULL::FLOAT AS p50_age_months_first_subscription,
    NULL::FLOAT AS p50_age_months_pos_order_created,
    NULL::FLOAT AS p50_age_months_first_payfac_processed,
    e.pos_source AS cohort_kind,
    NULL::DATE AS cohort_month,
    NULL::NUMBER AS clinic_id,
    NULL::DATE AS cohort_month_clinic_created,
    NULL::DATE AS cohort_month_first_subscription,
    NULL::DATE AS cohort_month_pos_order_created,
    NULL::DATE AS cohort_month_first_payfac_processed,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::BOOLEAN AS saas_alive_anchor_month,
    NULL::NUMBER AS saas_appointments_cnt_anchor_month,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_amount_sum_anchor_month,
    NULL::NUMBER AS pos_registry_active_cnt_non_capim,
    NULL::NUMBER AS pos_registry_distinct_sources_active_non_capim,
    NULL::TEXT AS pos_registry_sources_active_non_capim,
    NULL::TIMESTAMP_NTZ AS pos_registry_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_last_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_last_created_at,
    NULL::NUMBER AS tag_rows_total,
    NULL::NUMBER AS tag_rows_total_amount_gt0,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any
  FROM exploded e
  JOIN class_totals ct
    ON ct.axis = e.axis
   AND ct.class_bucket = e.class_bucket
  GROUP BY 1,2,3,4,5, ct.class_clinics, e.pos_source
),

/* ------------------------------ mapa de classes (com TAG ausente) --------- */
class_map AS (
  /* eixo settlement_date: (TAG ausente) vs (TAG no mês) vs (TAG só fora | bucket) */
  SELECT
    'class_map'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    '__ALL__'::TEXT AS clinic_saas_bucket,
    'settlement_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_settled_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (settled)'
      ELSE 'TAG só fora (settlement) | ' || d.bucket_last_settlement_any
    END AS bucket,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * COUNT(*) / NULLIF((SELECT payfac_active_clinics FROM totals), 0), 2) AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    ROUND(100 * AVG(IFF(d.saas_has_pos_registry_non_capim_active, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active,
    ROUND(100 * AVG(IFF(d.pos_registry_active_cnt_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active_ge2,
    ROUND(100 * AVG(IFF(d.pos_registry_distinct_sources_active_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_multi_source_active,
    ROUND(100 * AVG(IFF(d.pos_registry_non_capim_active_first_created_recent_0_2m, 1, 0)), 2)
      AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.50) AS p50_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.90) AS p90_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.95) AS p95_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_distinct_sources_active_non_capim, 0.90) AS p90_pos_registry_distinct_sources_active_non_capim,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.50)
      AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.90)
      AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  GROUP BY 1,2,3,4,5

  UNION ALL

  /* eixo due_date: (TAG ausente) vs (TAG no mês) vs (TAG só fora | bucket) */
  SELECT
    'class_map'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    '__ALL__'::TEXT AS clinic_saas_bucket,
    'due_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_due_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (due)'
      ELSE 'TAG só fora (due) | ' || d.bucket_last_due_any
    END AS bucket,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * COUNT(*) / NULLIF((SELECT payfac_active_clinics FROM totals), 0), 2) AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    ROUND(100 * AVG(IFF(d.saas_has_pos_registry_non_capim_active, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active,
    ROUND(100 * AVG(IFF(d.pos_registry_active_cnt_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active_ge2,
    ROUND(100 * AVG(IFF(d.pos_registry_distinct_sources_active_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_multi_source_active,
    ROUND(100 * AVG(IFF(d.pos_registry_non_capim_active_first_created_recent_0_2m, 1, 0)), 2)
      AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.50) AS p50_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.90) AS p90_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.95) AS p95_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_distinct_sources_active_non_capim, 0.90) AS p90_pos_registry_distinct_sources_active_non_capim,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.50)
      AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.90)
      AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  GROUP BY 1,2,3,4,5
),

class_map_by_saas_bucket AS (
  /* Mesmo mapa, mas quebrado por clinic_saas_bucket (snapshot). */
  SELECT
    'class_map_by_saas_bucket'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    COALESCE(d.clinic_saas_bucket, '__NULL__') AS clinic_saas_bucket,
    'settlement_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_settled_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (settled)'
      ELSE 'TAG só fora (settlement) | ' || d.bucket_last_settlement_any
    END AS bucket,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * COUNT(*) / NULLIF((SELECT payfac_active_clinics FROM totals), 0), 2) AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    ROUND(100 * AVG(IFF(d.saas_has_pos_registry_non_capim_active, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active,
    ROUND(100 * AVG(IFF(d.pos_registry_active_cnt_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active_ge2,
    ROUND(100 * AVG(IFF(d.pos_registry_distinct_sources_active_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_multi_source_active,
    ROUND(100 * AVG(IFF(d.pos_registry_non_capim_active_first_created_recent_0_2m, 1, 0)), 2)
      AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.50) AS p50_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.90) AS p90_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.95) AS p95_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_distinct_sources_active_non_capim, 0.90) AS p90_pos_registry_distinct_sources_active_non_capim,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.50)
      AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.90)
      AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  GROUP BY 1,2,3,4,5

  UNION ALL

  SELECT
    'class_map_by_saas_bucket'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    COALESCE(d.clinic_saas_bucket, '__NULL__') AS clinic_saas_bucket,
    'due_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_due_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (due)'
      ELSE 'TAG só fora (due) | ' || d.bucket_last_due_any
    END AS bucket,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * COUNT(*) / NULLIF((SELECT payfac_active_clinics FROM totals), 0), 2) AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    ROUND(100 * AVG(IFF(d.saas_has_pos_registry_non_capim_active, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active,
    ROUND(100 * AVG(IFF(d.pos_registry_active_cnt_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active_ge2,
    ROUND(100 * AVG(IFF(d.pos_registry_distinct_sources_active_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_multi_source_active,
    ROUND(100 * AVG(IFF(d.pos_registry_non_capim_active_first_created_recent_0_2m, 1, 0)), 2)
      AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.50) AS p50_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.90) AS p90_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.95) AS p95_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_distinct_sources_active_non_capim, 0.90) AS p90_pos_registry_distinct_sources_active_non_capim,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.50)
      AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.90)
      AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  GROUP BY 1,2,3,4,5
),

/* ------------------------------ summaries (bucket) ------------------------ */
bucket_summary AS (
  SELECT
    'bucket_summary'::TEXT AS section,
    d.anchor_month,
    d.clinic_saas_bucket,
    'settlement_date'::TEXT AS axis,
    d.bucket_last_settlement_any AS bucket,
    COUNT(*)::NUMBER AS clinics,
    NULL::FLOAT AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active_ge2,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_multi_source_active,
    NULL::FLOAT AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    NULL::FLOAT AS p50_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p95_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_distinct_sources_active_non_capim,
    NULL::FLOAT AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  WHERE d.tag_has_ever_source_any
  GROUP BY 1,2,3,4,5

  UNION ALL

  SELECT
    'bucket_summary'::TEXT AS section,
    d.anchor_month,
    d.clinic_saas_bucket,
    'due_date'::TEXT AS axis,
    d.bucket_last_due_any AS bucket,
    COUNT(*)::NUMBER AS clinics,
    NULL::FLOAT AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active_ge2,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_multi_source_active,
    NULL::FLOAT AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    NULL::FLOAT AS p50_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p95_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_distinct_sources_active_non_capim,
    NULL::FLOAT AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  WHERE d.tag_has_ever_source_any
  GROUP BY 1,2,3,4,5
),

/* ------------------------------ cohort month summaries (long) ------------- */
cohort_long AS (
  SELECT
    d.*,
    'clinic_created'::TEXT AS cohort_kind,
    d.cohort_month_clinic_created AS cohort_month
  FROM derived d
  UNION ALL
  SELECT
    d.*,
    'first_subscription'::TEXT AS cohort_kind,
    d.cohort_month_first_subscription AS cohort_month
  FROM derived d
  UNION ALL
  SELECT
    d.*,
    'pos_order_created'::TEXT AS cohort_kind,
    d.cohort_month_pos_order_created AS cohort_month
  FROM derived d
  UNION ALL
  SELECT
    d.*,
    'first_payfac_processed'::TEXT AS cohort_kind,
    d.cohort_month_first_payfac_processed AS cohort_month
  FROM derived d
),

cohort_month_summary AS (
  SELECT
    'cohort_month_summary'::TEXT AS section,
    c.anchor_month,
    c.cohort_kind,
    c.cohort_month,
    c.clinic_saas_bucket,
    'settlement_date'::TEXT AS axis,
    c.bucket_last_settlement_any AS bucket,
    COUNT(*)::NUMBER AS clinics,
    NULL::FLOAT AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(c.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(c.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active_ge2,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_multi_source_active,
    NULL::FLOAT AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    NULL::FLOAT AS p50_finreg_pos_cnt,
    NULL::FLOAT AS p50_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p95_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_distinct_sources_active_non_capim,
    NULL::FLOAT AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(c.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    NULL::FLOAT AS p50_appointments,
    NULL::FLOAT AS p50_patients_non_import,
    NULL::FLOAT AS p50_age_months_clinic_created,
    NULL::FLOAT AS p50_age_months_first_subscription,
    NULL::FLOAT AS p50_age_months_pos_order_created,
    NULL::FLOAT AS p50_age_months_first_payfac_processed
  FROM cohort_long c
  WHERE c.tag_has_ever_source_any
    AND c.cohort_month IS NOT NULL
  GROUP BY 1,2,3,4,5,6,7

  UNION ALL

  SELECT
    'cohort_month_summary'::TEXT AS section,
    c.anchor_month,
    c.cohort_kind,
    c.cohort_month,
    c.clinic_saas_bucket,
    'due_date'::TEXT AS axis,
    c.bucket_last_due_any AS bucket,
    COUNT(*)::NUMBER AS clinics,
    NULL::FLOAT AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(c.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(c.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active_ge2,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_multi_source_active,
    NULL::FLOAT AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    NULL::FLOAT AS p50_finreg_pos_cnt,
    NULL::FLOAT AS p50_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p95_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_distinct_sources_active_non_capim,
    NULL::FLOAT AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(c.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    NULL::FLOAT AS p50_appointments,
    NULL::FLOAT AS p50_patients_non_import,
    NULL::FLOAT AS p50_age_months_clinic_created,
    NULL::FLOAT AS p50_age_months_first_subscription,
    NULL::FLOAT AS p50_age_months_pos_order_created,
    NULL::FLOAT AS p50_age_months_first_payfac_processed
  FROM cohort_long c
  WHERE c.tag_has_ever_source_any
    AND c.cohort_month IS NOT NULL
  GROUP BY 1,2,3,4,5,6,7
),

/* ------------------------------ Output (schema comum) --------------------- */
out AS (
  SELECT
    section,
    anchor_month,
    clinic_saas_bucket,
    axis,
    bucket,
    clinics,
    pct_of_payfac_active,
    pct_saas_alive,
    pct_has_finreg_pos,
    pct_has_pos_registry_non_capim_active,
    pct_has_pos_registry_non_capim_active_ge2,
    pct_has_pos_registry_non_capim_multi_source_active,
    pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    p50_finreg_pos_cnt,
    p50_pos_registry_active_cnt_non_capim,
    p90_pos_registry_active_cnt_non_capim,
    p95_pos_registry_active_cnt_non_capim,
    p90_pos_registry_distinct_sources_active_non_capim,
    p50_age_months_since_pos_registry_non_capim_active_first_created,
    p90_age_months_since_pos_registry_non_capim_active_first_created,
    p50_payfac_tx,
    p50_appointments,
    p50_patients_non_import,
    p50_age_months_clinic_created,
    p50_age_months_first_subscription,
    p50_age_months_pos_order_created,
    p50_age_months_first_payfac_processed,
    NULL::TEXT AS cohort_kind,
    NULL::DATE AS cohort_month,
    NULL::NUMBER AS clinic_id,
    NULL::DATE AS cohort_month_clinic_created,
    NULL::DATE AS cohort_month_first_subscription,
    NULL::DATE AS cohort_month_pos_order_created,
    NULL::DATE AS cohort_month_first_payfac_processed,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::BOOLEAN AS saas_alive_anchor_month,
    NULL::NUMBER AS saas_appointments_cnt_anchor_month,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_amount_sum_anchor_month,
    NULL::NUMBER AS pos_registry_active_cnt_non_capim,
    NULL::NUMBER AS pos_registry_distinct_sources_active_non_capim,
    NULL::TEXT AS pos_registry_sources_active_non_capim,
    NULL::TIMESTAMP_NTZ AS pos_registry_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_last_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_last_created_at,
    NULL::NUMBER AS tag_rows_total,
    NULL::NUMBER AS tag_rows_total_amount_gt0,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any
  FROM bucket_summary

  UNION ALL

  SELECT
    section,
    anchor_month,
    clinic_saas_bucket,
    axis,
    bucket,
    clinics,
    pct_of_payfac_active,
    pct_saas_alive,
    pct_has_finreg_pos,
    pct_has_pos_registry_non_capim_active,
    pct_has_pos_registry_non_capim_active_ge2,
    pct_has_pos_registry_non_capim_multi_source_active,
    pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    p50_finreg_pos_cnt,
    p50_pos_registry_active_cnt_non_capim,
    p90_pos_registry_active_cnt_non_capim,
    p95_pos_registry_active_cnt_non_capim,
    p90_pos_registry_distinct_sources_active_non_capim,
    p50_age_months_since_pos_registry_non_capim_active_first_created,
    p90_age_months_since_pos_registry_non_capim_active_first_created,
    p50_payfac_tx,
    NULL::FLOAT AS p50_appointments,
    NULL::FLOAT AS p50_patients_non_import,
    NULL::FLOAT AS p50_age_months_clinic_created,
    NULL::FLOAT AS p50_age_months_first_subscription,
    NULL::FLOAT AS p50_age_months_pos_order_created,
    NULL::FLOAT AS p50_age_months_first_payfac_processed,
    cohort_kind,
    cohort_month,
    NULL::NUMBER AS clinic_id,
    NULL::DATE AS cohort_month_clinic_created,
    NULL::DATE AS cohort_month_first_subscription,
    NULL::DATE AS cohort_month_pos_order_created,
    NULL::DATE AS cohort_month_first_payfac_processed,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::BOOLEAN AS saas_alive_anchor_month,
    NULL::NUMBER AS saas_appointments_cnt_anchor_month,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_amount_sum_anchor_month,
    NULL::NUMBER AS pos_registry_active_cnt_non_capim,
    NULL::NUMBER AS pos_registry_distinct_sources_active_non_capim,
    NULL::TEXT AS pos_registry_sources_active_non_capim,
    NULL::TIMESTAMP_NTZ AS pos_registry_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_last_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_last_created_at,
    NULL::NUMBER AS tag_rows_total,
    NULL::NUMBER AS tag_rows_total_amount_gt0,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any
  FROM cohort_month_summary

  UNION ALL

  SELECT
    section,
    anchor_month,
    clinic_saas_bucket,
    axis,
    bucket,
    clinics,
    pct_of_payfac_active,
    pct_saas_alive,
    pct_has_finreg_pos,
    pct_has_pos_registry_non_capim_active,
    pct_has_pos_registry_non_capim_active_ge2,
    pct_has_pos_registry_non_capim_multi_source_active,
    pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    p50_finreg_pos_cnt,
    p50_pos_registry_active_cnt_non_capim,
    p90_pos_registry_active_cnt_non_capim,
    p95_pos_registry_active_cnt_non_capim,
    p90_pos_registry_distinct_sources_active_non_capim,
    p50_age_months_since_pos_registry_non_capim_active_first_created,
    p90_age_months_since_pos_registry_non_capim_active_first_created,
    p50_payfac_tx,
    p50_appointments,
    p50_patients_non_import,
    p50_age_months_clinic_created,
    p50_age_months_first_subscription,
    p50_age_months_pos_order_created,
    p50_age_months_first_payfac_processed,
    NULL::TEXT AS cohort_kind,
    NULL::DATE AS cohort_month,
    NULL::NUMBER AS clinic_id,
    NULL::DATE AS cohort_month_clinic_created,
    NULL::DATE AS cohort_month_first_subscription,
    NULL::DATE AS cohort_month_pos_order_created,
    NULL::DATE AS cohort_month_first_payfac_processed,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::BOOLEAN AS saas_alive_anchor_month,
    NULL::NUMBER AS saas_appointments_cnt_anchor_month,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_amount_sum_anchor_month,
    NULL::NUMBER AS pos_registry_active_cnt_non_capim,
    NULL::NUMBER AS pos_registry_distinct_sources_active_non_capim,
    NULL::TEXT AS pos_registry_sources_active_non_capim,
    NULL::TIMESTAMP_NTZ AS pos_registry_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_last_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_last_created_at,
    NULL::NUMBER AS tag_rows_total,
    NULL::NUMBER AS tag_rows_total_amount_gt0,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any
  FROM class_map

  UNION ALL

  SELECT
    section,
    anchor_month,
    clinic_saas_bucket,
    axis,
    bucket,
    clinics,
    pct_of_payfac_active,
    pct_saas_alive,
    pct_has_finreg_pos,
    pct_has_pos_registry_non_capim_active,
    pct_has_pos_registry_non_capim_active_ge2,
    pct_has_pos_registry_non_capim_multi_source_active,
    pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    p50_finreg_pos_cnt,
    p50_pos_registry_active_cnt_non_capim,
    p90_pos_registry_active_cnt_non_capim,
    p95_pos_registry_active_cnt_non_capim,
    p90_pos_registry_distinct_sources_active_non_capim,
    p50_age_months_since_pos_registry_non_capim_active_first_created,
    p90_age_months_since_pos_registry_non_capim_active_first_created,
    p50_payfac_tx,
    p50_appointments,
    p50_patients_non_import,
    p50_age_months_clinic_created,
    p50_age_months_first_subscription,
    p50_age_months_pos_order_created,
    p50_age_months_first_payfac_processed,
    NULL::TEXT AS cohort_kind,
    NULL::DATE AS cohort_month,
    NULL::NUMBER AS clinic_id,
    NULL::DATE AS cohort_month_clinic_created,
    NULL::DATE AS cohort_month_first_subscription,
    NULL::DATE AS cohort_month_pos_order_created,
    NULL::DATE AS cohort_month_first_payfac_processed,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::BOOLEAN AS saas_alive_anchor_month,
    NULL::NUMBER AS saas_appointments_cnt_anchor_month,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_amount_sum_anchor_month,
    NULL::NUMBER AS pos_registry_active_cnt_non_capim,
    NULL::NUMBER AS pos_registry_distinct_sources_active_non_capim,
    NULL::TEXT AS pos_registry_sources_active_non_capim,
    NULL::TIMESTAMP_NTZ AS pos_registry_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_last_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_last_created_at,
    NULL::NUMBER AS tag_rows_total,
    NULL::NUMBER AS tag_rows_total_amount_gt0,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any
  FROM class_map_by_saas_bucket

  UNION ALL

  SELECT
    section,
    anchor_month,
    clinic_saas_bucket,
    axis,
    bucket,
    clinics,
    pct_of_payfac_active,
    pct_saas_alive,
    pct_has_finreg_pos,
    pct_has_pos_registry_non_capim_active,
    pct_has_pos_registry_non_capim_active_ge2,
    pct_has_pos_registry_non_capim_multi_source_active,
    pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    p50_finreg_pos_cnt,
    p50_pos_registry_active_cnt_non_capim,
    p90_pos_registry_active_cnt_non_capim,
    p95_pos_registry_active_cnt_non_capim,
    p90_pos_registry_distinct_sources_active_non_capim,
    p50_age_months_since_pos_registry_non_capim_active_first_created,
    p90_age_months_since_pos_registry_non_capim_active_first_created,
    p50_payfac_tx,
    p50_appointments,
    p50_patients_non_import,
    p50_age_months_clinic_created,
    p50_age_months_first_subscription,
    p50_age_months_pos_order_created,
    p50_age_months_first_payfac_processed,
    cohort_kind,
    cohort_month,
    clinic_id,
    cohort_month_clinic_created,
    cohort_month_first_subscription,
    cohort_month_pos_order_created,
    cohort_month_first_payfac_processed,
    payfac_tx_cnt_anchor_month,
    payfac_amount_sum_anchor_month,
    saas_alive_anchor_month,
    saas_appointments_cnt_anchor_month,
    saas_patients_created_non_import_cnt_anchor_month,
    finreg_pos_cnt_anchor_month,
    finreg_pos_amount_sum_anchor_month,
    pos_registry_active_cnt_non_capim,
    pos_registry_distinct_sources_active_non_capim,
    pos_registry_sources_active_non_capim,
    pos_registry_first_created_at,
    pos_registry_last_created_at,
    pos_registry_non_capim_active_first_created_at,
    pos_registry_non_capim_active_last_created_at,
    tag_rows_total,
    tag_rows_total_amount_gt0,
    tag_last_settlement_date_any,
    tag_last_due_date_any
  FROM pos_registry_source_mix
)

SELECT *
FROM out
ORDER BY
  section,
  axis,
  bucket,
  clinic_saas_bucket,
  cohort_kind,
  cohort_month,
  clinics DESC NULLS LAST,
  clinic_id
;

-- Metabase / Studies — Buckets TAG (ever) × SaaS + safras + assinatura + finreg POS (mês corrente) — v1
--
-- Objetivo:
-- - Mês corrente (mês parcial) com duas noções em paralelo:
--   - “realizado” (liquidação no mês) e
--   - “agenda” (vencimento no mês).
-- - Universo: clínicas com Capininha ativa no mês corrente.
-- - Produzir agregados estáveis para painel:
--   - `class_map` (eixo realizado vs agenda; inclui TAG ausente histórico)
--   - `class_map_by_saas_bucket` (quebra current/ex/never)
--   - `bucket_summary` e `cohort_month_summary` (contexto por bucket e por safra)
--   - `pos_registry_source_mix` (mix de fontes não-Capim ativas no cadastro)
--
-- Guardrails:
-- - Cadastro de maquininha no SaaS é sinal SNAPSHOT de capacidade instalada (não é âncora temporal).
-- - “Agenda no mês” não confirma liquidação.
--
-- Referências (repo):
-- - `docs/reference/TAG_RECEIVABLES_AGENDAS.md`
-- - `eda/tag_payfac_pos/README.md`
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
  /* Âncora: primeira transação processed (por transaction_date) */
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
  /* BI-safe: derivar bucket current/ex/never a partir de flags de assinatura. */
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
  /* Fonte canônica do first_pos_order_created_at (snapshot; BI-safe) */
  SELECT
    clinic_id,
    first_pos_order_created_at
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
  WHERE clinic_id IS NOT NULL
),
pos_registry_snapshot AS (
  /* Cadastro POS (SaaS) como sinal SNAPSHOT (não é âncora temporal). */
  SELECT
    pos.clinic_id,
    COUNT(*)::NUMBER AS pos_registry_total_cnt,
    COUNT_IF(pos.discarded_at IS NULL)::NUMBER AS pos_registry_active_cnt,
    COUNT(DISTINCT pos.source)::NUMBER AS pos_registry_distinct_sources_total,
    COUNT(DISTINCT IFF(pos.discarded_at IS NULL, pos.source, NULL))::NUMBER AS pos_registry_distinct_sources_active,
    COUNT_IF(pos.discarded_at IS NULL AND pos.source = 'capim')::NUMBER AS pos_registry_active_cnt_capim,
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
    /* Contexto: quando o "não‑Capim ativo" apareceu (não é âncora; é descritivo). */
    MIN(IFF(pos.discarded_at IS NULL AND pos.source <> 'capim', DATEADD('hour', -3, pos.created_at), NULL))
      AS pos_registry_non_capim_active_first_created_at,
    MAX(IFF(pos.discarded_at IS NULL AND pos.source <> 'capim', DATEADD('hour', -3, pos.created_at), NULL))
      AS pos_registry_non_capim_active_last_created_at
  FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
  WHERE pos.clinic_id IS NOT NULL
    AND pos.source IS NOT NULL
  GROUP BY 1
),

/* ------------------------------- SaaS operacional (mês) ------------------- */
time_slots_month AS (
  SELECT
    t.clinic_id,
    COUNT_IF(t.event_kind = 'appointment')::NUMBER AS saas_appointments_cnt_anchor_month,
    COUNT(DISTINCT IFF(t.event_kind='appointment', t.patient_id, NULL))::NUMBER AS saas_appointments_distinct_patients_anchor_month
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
    COUNT(*)::NUMBER AS saas_patients_created_cnt_anchor_month,
    COUNT_IF(p.creation_source = 'csv_upload')::NUMBER AS saas_patients_created_import_cnt_anchor_month,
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

/* ------------------------------- FINREG POS (mês) ------------------------- */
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

/* ------------------------------- Base join -------------------------------- */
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
    COALESCE(ts.saas_appointments_distinct_patients_anchor_month, 0) AS saas_appointments_distinct_patients_anchor_month,
    COALESCE(pa.saas_patients_created_cnt_anchor_month, 0) AS saas_patients_created_cnt_anchor_month,
    COALESCE(pa.saas_patients_created_import_cnt_anchor_month, 0) AS saas_patients_created_import_cnt_anchor_month,
    COALESCE(pa.saas_patients_created_non_import_cnt_anchor_month, 0) AS saas_patients_created_non_import_cnt_anchor_month,

    COALESCE(fr.finreg_pos_cnt_anchor_month, 0) AS finreg_pos_cnt_anchor_month,
    COALESCE(fr.finreg_pos_amount_sum_anchor_month, 0) AS finreg_pos_amount_sum_anchor_month,

    COALESCE(ps.pos_registry_total_cnt, 0) AS pos_registry_total_cnt,
    COALESCE(ps.pos_registry_active_cnt, 0) AS pos_registry_active_cnt,
    COALESCE(ps.pos_registry_distinct_sources_total, 0) AS pos_registry_distinct_sources_total,
    COALESCE(ps.pos_registry_distinct_sources_active, 0) AS pos_registry_distinct_sources_active,
    COALESCE(ps.pos_registry_active_cnt_capim, 0) AS pos_registry_active_cnt_capim,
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

    /* flags */
    IFF(b.saas_appointments_cnt_anchor_month > 0 OR b.saas_patients_created_non_import_cnt_anchor_month > 0, TRUE, FALSE) AS saas_alive_anchor_month,
    IFF(b.finreg_pos_cnt_anchor_month > 0, TRUE, FALSE) AS saas_has_finreg_pos_anchor_month,
    IFF(b.pos_registry_active_cnt_non_capim > 0, TRUE, FALSE) AS saas_has_pos_registry_non_capim_active,
    IFF(b.pos_registry_distinct_sources_active_non_capim >= 2, TRUE, FALSE) AS saas_has_pos_registry_non_capim_multi_source_active,

    /* contexto (não âncora): quão antigo é o primeiro cadastro não‑Capim ativo */
    DATEDIFF('month', b.pos_registry_non_capim_active_first_created_at::DATE, (SELECT asof_date FROM params))
      AS age_months_since_pos_registry_non_capim_active_first_created,
    IFF(b.pos_registry_non_capim_active_first_created_at IS NOT NULL
        AND DATEDIFF('month', b.pos_registry_non_capim_active_first_created_at::DATE, (SELECT asof_date FROM params)) BETWEEN 0 AND 2,
        TRUE, FALSE) AS pos_registry_non_capim_active_first_created_recent_0_2m,

    /* buckets TAG (comparar com fim do mês, mas cohort ages serão as-of CURRENT_DATE) */
    CASE
      WHEN b.tag_last_settlement_date_any IS NULL THEN 'sem data'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) < 0 THEN '<0m (futuro)'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 0 AND 1 THEN '0-1m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 2 AND 3 THEN '2-3m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 4 AND 6 THEN '4-6m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 7 AND 12 THEN '7-12m'
      ELSE '13m+'
    END AS bucket_last_settlement_any,

    CASE
      WHEN b.tag_last_due_date_any IS NULL THEN 'sem data'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) < 0 THEN '<0m (futuro)'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 0 AND 1 THEN '0-1m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 2 AND 3 THEN '2-3m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 4 AND 6 THEN '4-6m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 7 AND 12 THEN '7-12m'
      ELSE '13m+'
    END AS bucket_last_due_any,

    IFF(b.tag_has_ever_source_any AND COALESCE(b.tag_has_settled_in_anchor_month_any, 0) = 0, TRUE, FALSE) AS tag_only_outside_settlement,
    IFF(b.tag_has_ever_source_any AND COALESCE(b.tag_has_due_in_anchor_month_any, 0) = 0, TRUE, FALSE) AS tag_only_outside_due,

    /* cohorts (month) */
    DATE_TRUNC('month', b.clinic_creation_date)::DATE AS cohort_month_clinic_created,
    DATE_TRUNC('month', b.clinic_first_subscription_start_date)::DATE AS cohort_month_first_subscription,
    DATE_TRUNC('month', DATEADD('hour', -3, b.first_pos_order_created_at))::DATE AS cohort_month_pos_order_created,
    DATE_TRUNC('month', b.clinic_first_payfac_processed_date)::DATE AS cohort_month_first_payfac_processed,

    /* ages (meses) as-of CURRENT_DATE() */
    DATEDIFF('month', b.clinic_creation_date, (SELECT asof_date FROM params)) AS age_months_since_clinic_created,
    DATEDIFF('month', b.clinic_first_subscription_start_date, (SELECT asof_date FROM params)) AS age_months_since_first_subscription,
    DATEDIFF('month', DATEADD('hour', -3, b.first_pos_order_created_at)::DATE, (SELECT asof_date FROM params)) AS age_months_since_pos_order_created,
    DATEDIFF('month', b.clinic_first_payfac_processed_date, (SELECT asof_date FROM params)) AS age_months_since_first_payfac_processed
  FROM base b
),

totals AS (
  SELECT
    COUNT(*)::NUMBER AS payfac_active_clinics
  FROM payfac_active_anchor_month
),

class_labels AS (
  /* Classe por eixo (inclui TAG no mês) para usar em mix. */
  SELECT
    d.clinic_id,
    'settlement_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_settled_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (settled)'
      ELSE 'TAG só fora (settlement) | ' || d.bucket_last_settlement_any
    END AS class_bucket
  FROM derived d

  UNION ALL

  SELECT
    d.clinic_id,
    'due_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_due_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (due)'
      ELSE 'TAG só fora (due) | ' || d.bucket_last_due_any
    END AS class_bucket
  FROM derived d
),

pos_registry_source_mix AS (
  /* Long: axis × class × pos_source (non-capim active in registry snapshot) */
  WITH exploded AS (
    SELECT
      cl.axis,
      cl.class_bucket,
      cl.clinic_id,
      TRIM(f.value::TEXT) AS pos_source
    FROM class_labels cl
    JOIN derived d
      ON d.clinic_id = cl.clinic_id
    , LATERAL FLATTEN(input => SPLIT(COALESCE(d.pos_registry_sources_active_non_capim, ''), ', ')) f
    WHERE TRIM(f.value::TEXT) <> ''
  ),
  class_totals AS (
    SELECT
      axis,
      class_bucket,
      COUNT(DISTINCT clinic_id)::NUMBER AS class_clinics
    FROM class_labels
    GROUP BY 1,2
  )
  SELECT
    'pos_registry_source_mix'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    '__ALL__'::TEXT AS clinic_saas_bucket,
    e.axis,
    e.class_bucket AS bucket,
    COUNT(DISTINCT e.clinic_id)::NUMBER AS clinics,
    ROUND(100 * COUNT(DISTINCT e.clinic_id) / NULLIF((SELECT payfac_active_clinics FROM totals), 0), 2) AS pct_of_payfac_active,
    /* aqui usamos pct_saas_alive como "share dentro da classe", para evitar expandir schema */
    ROUND(100 * COUNT(DISTINCT e.clinic_id) / NULLIF(ct.class_clinics, 0), 2) AS pct_saas_alive,
    NULL::FLOAT AS pct_has_finreg_pos,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active_ge2,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_multi_source_active,
    NULL::FLOAT AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    NULL::FLOAT AS p50_finreg_pos_cnt,
    NULL::FLOAT AS p50_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p95_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_distinct_sources_active_non_capim,
    NULL::FLOAT AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p50_payfac_tx,
    NULL::FLOAT AS p50_appointments,
    NULL::FLOAT AS p50_patients_non_import,
    NULL::FLOAT AS p50_age_months_clinic_created,
    NULL::FLOAT AS p50_age_months_first_subscription,
    NULL::FLOAT AS p50_age_months_pos_order_created,
    NULL::FLOAT AS p50_age_months_first_payfac_processed,
    e.pos_source AS cohort_kind,
    NULL::DATE AS cohort_month,
    NULL::NUMBER AS clinic_id,
    NULL::DATE AS cohort_month_clinic_created,
    NULL::DATE AS cohort_month_first_subscription,
    NULL::DATE AS cohort_month_pos_order_created,
    NULL::DATE AS cohort_month_first_payfac_processed,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::BOOLEAN AS saas_alive_anchor_month,
    NULL::NUMBER AS saas_appointments_cnt_anchor_month,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_amount_sum_anchor_month,
    NULL::NUMBER AS pos_registry_active_cnt_non_capim,
    NULL::NUMBER AS pos_registry_distinct_sources_active_non_capim,
    NULL::TEXT AS pos_registry_sources_active_non_capim,
    NULL::TIMESTAMP_NTZ AS pos_registry_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_last_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_last_created_at,
    NULL::NUMBER AS tag_rows_total,
    NULL::NUMBER AS tag_rows_total_amount_gt0,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any
  FROM exploded e
  JOIN class_totals ct
    ON ct.axis = e.axis
   AND ct.class_bucket = e.class_bucket
  GROUP BY 1,2,3,4,5, ct.class_clinics, e.pos_source
),

/* ------------------------------ mapa de classes (com TAG ausente) --------- */
class_map AS (
  /* eixo settlement_date: (TAG ausente) vs (TAG no mês) vs (TAG só fora | bucket) */
  SELECT
    'class_map'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    '__ALL__'::TEXT AS clinic_saas_bucket,
    'settlement_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_settled_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (settled)'
      ELSE 'TAG só fora (settlement) | ' || d.bucket_last_settlement_any
    END AS bucket,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * COUNT(*) / NULLIF((SELECT payfac_active_clinics FROM totals), 0), 2) AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    ROUND(100 * AVG(IFF(d.saas_has_pos_registry_non_capim_active, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active,
    ROUND(100 * AVG(IFF(d.pos_registry_active_cnt_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active_ge2,
    ROUND(100 * AVG(IFF(d.pos_registry_distinct_sources_active_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_multi_source_active,
    ROUND(100 * AVG(IFF(d.pos_registry_non_capim_active_first_created_recent_0_2m, 1, 0)), 2)
      AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.50) AS p50_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.90) AS p90_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.95) AS p95_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_distinct_sources_active_non_capim, 0.90) AS p90_pos_registry_distinct_sources_active_non_capim,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.50)
      AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.90)
      AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  GROUP BY 1,2,3,4,5

  UNION ALL

  /* eixo due_date: (TAG ausente) vs (TAG no mês) vs (TAG só fora | bucket) */
  SELECT
    'class_map'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    '__ALL__'::TEXT AS clinic_saas_bucket,
    'due_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_due_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (due)'
      ELSE 'TAG só fora (due) | ' || d.bucket_last_due_any
    END AS bucket,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * COUNT(*) / NULLIF((SELECT payfac_active_clinics FROM totals), 0), 2) AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    ROUND(100 * AVG(IFF(d.saas_has_pos_registry_non_capim_active, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active,
    ROUND(100 * AVG(IFF(d.pos_registry_active_cnt_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active_ge2,
    ROUND(100 * AVG(IFF(d.pos_registry_distinct_sources_active_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_multi_source_active,
    ROUND(100 * AVG(IFF(d.pos_registry_non_capim_active_first_created_recent_0_2m, 1, 0)), 2)
      AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.50) AS p50_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.90) AS p90_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.95) AS p95_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_distinct_sources_active_non_capim, 0.90) AS p90_pos_registry_distinct_sources_active_non_capim,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.50)
      AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.90)
      AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  GROUP BY 1,2,3,4,5
),

class_map_by_saas_bucket AS (
  /* Mesmo mapa, mas quebrado por clinic_saas_bucket (snapshot). */
  SELECT
    'class_map_by_saas_bucket'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    COALESCE(d.clinic_saas_bucket, '__NULL__') AS clinic_saas_bucket,
    'settlement_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_settled_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (settled)'
      ELSE 'TAG só fora (settlement) | ' || d.bucket_last_settlement_any
    END AS bucket,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * COUNT(*) / NULLIF((SELECT payfac_active_clinics FROM totals), 0), 2) AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    ROUND(100 * AVG(IFF(d.saas_has_pos_registry_non_capim_active, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active,
    ROUND(100 * AVG(IFF(d.pos_registry_active_cnt_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active_ge2,
    ROUND(100 * AVG(IFF(d.pos_registry_distinct_sources_active_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_multi_source_active,
    ROUND(100 * AVG(IFF(d.pos_registry_non_capim_active_first_created_recent_0_2m, 1, 0)), 2)
      AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.50) AS p50_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.90) AS p90_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.95) AS p95_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_distinct_sources_active_non_capim, 0.90) AS p90_pos_registry_distinct_sources_active_non_capim,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.50)
      AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.90)
      AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  GROUP BY 1,2,3,4,5

  UNION ALL

  SELECT
    'class_map_by_saas_bucket'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    COALESCE(d.clinic_saas_bucket, '__NULL__') AS clinic_saas_bucket,
    'due_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_due_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (due)'
      ELSE 'TAG só fora (due) | ' || d.bucket_last_due_any
    END AS bucket,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * COUNT(*) / NULLIF((SELECT payfac_active_clinics FROM totals), 0), 2) AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    ROUND(100 * AVG(IFF(d.saas_has_pos_registry_non_capim_active, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active,
    ROUND(100 * AVG(IFF(d.pos_registry_active_cnt_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active_ge2,
    ROUND(100 * AVG(IFF(d.pos_registry_distinct_sources_active_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_multi_source_active,
    ROUND(100 * AVG(IFF(d.pos_registry_non_capim_active_first_created_recent_0_2m, 1, 0)), 2)
      AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.50) AS p50_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.90) AS p90_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.95) AS p95_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_distinct_sources_active_non_capim, 0.90) AS p90_pos_registry_distinct_sources_active_non_capim,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.50)
      AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.90)
      AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  GROUP BY 1,2,3,4,5
),

/* ------------------------------ summaries (bucket) ------------------------ */
bucket_summary AS (
  SELECT
    'bucket_summary'::TEXT AS section,
    d.anchor_month,
    d.clinic_saas_bucket,
    'settlement_date'::TEXT AS axis,
    d.bucket_last_settlement_any AS bucket,
    COUNT(*)::NUMBER AS clinics,
    NULL::FLOAT AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active_ge2,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_multi_source_active,
    NULL::FLOAT AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    NULL::FLOAT AS p50_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p95_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_distinct_sources_active_non_capim,
    NULL::FLOAT AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  WHERE d.tag_has_ever_source_any
  GROUP BY 1,2,3,4,5

  UNION ALL

  SELECT
    'bucket_summary'::TEXT AS section,
    d.anchor_month,
    d.clinic_saas_bucket,
    'due_date'::TEXT AS axis,
    d.bucket_last_due_any AS bucket,
    COUNT(*)::NUMBER AS clinics,
    NULL::FLOAT AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active_ge2,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_multi_source_active,
    NULL::FLOAT AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    NULL::FLOAT AS p50_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p95_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_distinct_sources_active_non_capim,
    NULL::FLOAT AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  WHERE d.tag_has_ever_source_any
  GROUP BY 1,2,3,4,5
),

/* ------------------------------ cohort month summaries (long) ------------- */
cohort_long AS (
  SELECT
    d.*,
    'clinic_created'::TEXT AS cohort_kind,
    d.cohort_month_clinic_created AS cohort_month
  FROM derived d
  UNION ALL
  SELECT
    d.*,
    'first_subscription'::TEXT AS cohort_kind,
    d.cohort_month_first_subscription AS cohort_month
  FROM derived d
  UNION ALL
  SELECT
    d.*,
    'pos_order_created'::TEXT AS cohort_kind,
    d.cohort_month_pos_order_created AS cohort_month
  FROM derived d
  UNION ALL
  SELECT
    d.*,
    'first_payfac_processed'::TEXT AS cohort_kind,
    d.cohort_month_first_payfac_processed AS cohort_month
  FROM derived d
),

cohort_month_summary AS (
  SELECT
    'cohort_month_summary'::TEXT AS section,
    c.anchor_month,
    c.cohort_kind,
    c.cohort_month,
    c.clinic_saas_bucket,
    'settlement_date'::TEXT AS axis,
    c.bucket_last_settlement_any AS bucket,
    COUNT(*)::NUMBER AS clinics,
    NULL::FLOAT AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(c.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(c.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active_ge2,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_multi_source_active,
    NULL::FLOAT AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    NULL::FLOAT AS p50_finreg_pos_cnt,
    NULL::FLOAT AS p50_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p95_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_distinct_sources_active_non_capim,
    NULL::FLOAT AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(c.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx
  FROM cohort_long c
  WHERE c.tag_has_ever_source_any
    AND c.cohort_month IS NOT NULL
  GROUP BY 1,2,3,4,5,6,7

  UNION ALL

  SELECT
    'cohort_month_summary'::TEXT AS section,
    c.anchor_month,
    c.cohort_kind,
    c.cohort_month,
    c.clinic_saas_bucket,
    'due_date'::TEXT AS axis,
    c.bucket_last_due_any AS bucket,
    COUNT(*)::NUMBER AS clinics,
    NULL::FLOAT AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(c.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(c.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active_ge2,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_multi_source_active,
    NULL::FLOAT AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    NULL::FLOAT AS p50_finreg_pos_cnt,
    NULL::FLOAT AS p50_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p95_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_distinct_sources_active_non_capim,
    NULL::FLOAT AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(c.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx
  FROM cohort_long c
  WHERE c.tag_has_ever_source_any
    AND c.cohort_month IS NOT NULL
  GROUP BY 1,2,3,4,5,6,7
),

/* ------------------------------ Output (schema comum) --------------------- */
out AS (
  SELECT
    section,
    anchor_month,
    clinic_saas_bucket,
    axis,
    bucket,
    clinics,
    pct_of_payfac_active,
    pct_saas_alive,
    pct_has_finreg_pos,
    pct_has_pos_registry_non_capim_active,
    pct_has_pos_registry_non_capim_active_ge2,
    pct_has_pos_registry_non_capim_multi_source_active,
    pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    p50_finreg_pos_cnt,
    p50_pos_registry_active_cnt_non_capim,
    p90_pos_registry_active_cnt_non_capim,
    p95_pos_registry_active_cnt_non_capim,
    p90_pos_registry_distinct_sources_active_non_capim,
    p50_age_months_since_pos_registry_non_capim_active_first_created,
    p90_age_months_since_pos_registry_non_capim_active_first_created,
    p50_payfac_tx,
    p50_appointments,
    p50_patients_non_import,
    p50_age_months_clinic_created,
    p50_age_months_first_subscription,
    p50_age_months_pos_order_created,
    p50_age_months_first_payfac_processed,
    NULL::TEXT AS cohort_kind,
    NULL::DATE AS cohort_month,
    NULL::NUMBER AS clinic_id,
    NULL::DATE AS cohort_month_clinic_created,
    NULL::DATE AS cohort_month_first_subscription,
    NULL::DATE AS cohort_month_pos_order_created,
    NULL::DATE AS cohort_month_first_payfac_processed,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::BOOLEAN AS saas_alive_anchor_month,
    NULL::NUMBER AS saas_appointments_cnt_anchor_month,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_amount_sum_anchor_month,
    NULL::NUMBER AS pos_registry_active_cnt_non_capim,
    NULL::NUMBER AS pos_registry_distinct_sources_active_non_capim,
    NULL::TEXT AS pos_registry_sources_active_non_capim,
    NULL::TIMESTAMP_NTZ AS pos_registry_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_last_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_last_created_at,
    NULL::NUMBER AS tag_rows_total,
    NULL::NUMBER AS tag_rows_total_amount_gt0,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any
  FROM bucket_summary

  UNION ALL

  SELECT
    section,
    anchor_month,
    clinic_saas_bucket,
    axis,
    bucket,
    clinics,
    pct_of_payfac_active,
    pct_saas_alive,
    pct_has_finreg_pos,
    pct_has_pos_registry_non_capim_active,
    pct_has_pos_registry_non_capim_active_ge2,
    pct_has_pos_registry_non_capim_multi_source_active,
    pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    p50_finreg_pos_cnt,
    p50_pos_registry_active_cnt_non_capim,
    p90_pos_registry_active_cnt_non_capim,
    p95_pos_registry_active_cnt_non_capim,
    p90_pos_registry_distinct_sources_active_non_capim,
    p50_age_months_since_pos_registry_non_capim_active_first_created,
    p90_age_months_since_pos_registry_non_capim_active_first_created,
    p50_payfac_tx,
    NULL::FLOAT AS p50_appointments,
    NULL::FLOAT AS p50_patients_non_import,
    NULL::FLOAT AS p50_age_months_clinic_created,
    NULL::FLOAT AS p50_age_months_first_subscription,
    NULL::FLOAT AS p50_age_months_pos_order_created,
    NULL::FLOAT AS p50_age_months_first_payfac_processed,
    cohort_kind,
    cohort_month,
    NULL::NUMBER AS clinic_id,
    NULL::DATE AS cohort_month_clinic_created,
    NULL::DATE AS cohort_month_first_subscription,
    NULL::DATE AS cohort_month_pos_order_created,
    NULL::DATE AS cohort_month_first_payfac_processed,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::BOOLEAN AS saas_alive_anchor_month,
    NULL::NUMBER AS saas_appointments_cnt_anchor_month,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_amount_sum_anchor_month,
    NULL::NUMBER AS pos_registry_active_cnt_non_capim,
    NULL::NUMBER AS pos_registry_distinct_sources_active_non_capim,
    NULL::TEXT AS pos_registry_sources_active_non_capim,
    NULL::TIMESTAMP_NTZ AS pos_registry_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_last_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_last_created_at,
    NULL::NUMBER AS tag_rows_total,
    NULL::NUMBER AS tag_rows_total_amount_gt0,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any
  FROM cohort_month_summary

  UNION ALL

  SELECT
    section,
    anchor_month,
    clinic_saas_bucket,
    axis,
    bucket,
    clinics,
    pct_of_payfac_active,
    pct_saas_alive,
    pct_has_finreg_pos,
    pct_has_pos_registry_non_capim_active,
    pct_has_pos_registry_non_capim_active_ge2,
    pct_has_pos_registry_non_capim_multi_source_active,
    pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    p50_finreg_pos_cnt,
    p50_pos_registry_active_cnt_non_capim,
    p90_pos_registry_active_cnt_non_capim,
    p95_pos_registry_active_cnt_non_capim,
    p90_pos_registry_distinct_sources_active_non_capim,
    p50_age_months_since_pos_registry_non_capim_active_first_created,
    p90_age_months_since_pos_registry_non_capim_active_first_created,
    p50_payfac_tx,
    p50_appointments,
    p50_patients_non_import,
    p50_age_months_clinic_created,
    p50_age_months_first_subscription,
    p50_age_months_pos_order_created,
    p50_age_months_first_payfac_processed,
    NULL::TEXT AS cohort_kind,
    NULL::DATE AS cohort_month,
    NULL::NUMBER AS clinic_id,
    NULL::DATE AS cohort_month_clinic_created,
    NULL::DATE AS cohort_month_first_subscription,
    NULL::DATE AS cohort_month_pos_order_created,
    NULL::DATE AS cohort_month_first_payfac_processed,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::BOOLEAN AS saas_alive_anchor_month,
    NULL::NUMBER AS saas_appointments_cnt_anchor_month,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_amount_sum_anchor_month,
    NULL::NUMBER AS pos_registry_active_cnt_non_capim,
    NULL::NUMBER AS pos_registry_distinct_sources_active_non_capim,
    NULL::TEXT AS pos_registry_sources_active_non_capim,
    NULL::TIMESTAMP_NTZ AS pos_registry_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_last_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_last_created_at,
    NULL::NUMBER AS tag_rows_total,
    NULL::NUMBER AS tag_rows_total_amount_gt0,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any
  FROM class_map

  UNION ALL

  SELECT
    section,
    anchor_month,
    clinic_saas_bucket,
    axis,
    bucket,
    clinics,
    pct_of_payfac_active,
    pct_saas_alive,
    pct_has_finreg_pos,
    pct_has_pos_registry_non_capim_active,
    pct_has_pos_registry_non_capim_active_ge2,
    pct_has_pos_registry_non_capim_multi_source_active,
    pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    p50_finreg_pos_cnt,
    p50_pos_registry_active_cnt_non_capim,
    p90_pos_registry_active_cnt_non_capim,
    p95_pos_registry_active_cnt_non_capim,
    p90_pos_registry_distinct_sources_active_non_capim,
    p50_age_months_since_pos_registry_non_capim_active_first_created,
    p90_age_months_since_pos_registry_non_capim_active_first_created,
    p50_payfac_tx,
    p50_appointments,
    p50_patients_non_import,
    p50_age_months_clinic_created,
    p50_age_months_first_subscription,
    p50_age_months_pos_order_created,
    p50_age_months_first_payfac_processed,
    NULL::TEXT AS cohort_kind,
    NULL::DATE AS cohort_month,
    NULL::NUMBER AS clinic_id,
    NULL::DATE AS cohort_month_clinic_created,
    NULL::DATE AS cohort_month_first_subscription,
    NULL::DATE AS cohort_month_pos_order_created,
    NULL::DATE AS cohort_month_first_payfac_processed,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::BOOLEAN AS saas_alive_anchor_month,
    NULL::NUMBER AS saas_appointments_cnt_anchor_month,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_amount_sum_anchor_month,
    NULL::NUMBER AS pos_registry_active_cnt_non_capim,
    NULL::NUMBER AS pos_registry_distinct_sources_active_non_capim,
    NULL::TEXT AS pos_registry_sources_active_non_capim,
    NULL::TIMESTAMP_NTZ AS pos_registry_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_last_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_last_created_at,
    NULL::NUMBER AS tag_rows_total,
    NULL::NUMBER AS tag_rows_total_amount_gt0,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any
  FROM class_map_by_saas_bucket

  UNION ALL

  SELECT
    section,
    anchor_month,
    clinic_saas_bucket,
    axis,
    bucket,
    clinics,
    pct_of_payfac_active,
    pct_saas_alive,
    pct_has_finreg_pos,
    pct_has_pos_registry_non_capim_active,
    pct_has_pos_registry_non_capim_active_ge2,
    pct_has_pos_registry_non_capim_multi_source_active,
    pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    p50_finreg_pos_cnt,
    p50_pos_registry_active_cnt_non_capim,
    p90_pos_registry_active_cnt_non_capim,
    p95_pos_registry_active_cnt_non_capim,
    p90_pos_registry_distinct_sources_active_non_capim,
    p50_age_months_since_pos_registry_non_capim_active_first_created,
    p90_age_months_since_pos_registry_non_capim_active_first_created,
    p50_payfac_tx,
    p50_appointments,
    p50_patients_non_import,
    p50_age_months_clinic_created,
    p50_age_months_first_subscription,
    p50_age_months_pos_order_created,
    p50_age_months_first_payfac_processed,
    cohort_kind,
    cohort_month,
    clinic_id,
    cohort_month_clinic_created,
    cohort_month_first_subscription,
    cohort_month_pos_order_created,
    cohort_month_first_payfac_processed,
    payfac_tx_cnt_anchor_month,
    payfac_amount_sum_anchor_month,
    saas_alive_anchor_month,
    saas_appointments_cnt_anchor_month,
    saas_patients_created_non_import_cnt_anchor_month,
    finreg_pos_cnt_anchor_month,
    finreg_pos_amount_sum_anchor_month,
    pos_registry_active_cnt_non_capim,
    pos_registry_distinct_sources_active_non_capim,
    pos_registry_sources_active_non_capim,
    pos_registry_first_created_at,
    pos_registry_last_created_at,
    pos_registry_non_capim_active_first_created_at,
    pos_registry_non_capim_active_last_created_at,
    tag_rows_total,
    tag_rows_total_amount_gt0,
    tag_last_settlement_date_any,
    tag_last_due_date_any
  FROM pos_registry_source_mix
)

SELECT *
FROM out
ORDER BY
  section,
  axis,
  bucket,
  clinic_saas_bucket,
  cohort_kind,
  cohort_month,
  clinics DESC NULLS LAST,
  clinic_id
;

-- Metabase / Studies — Buckets TAG (ever) × SaaS + safras + assinatura + finreg POS (mês corrente) — v1
--
-- Objetivo:
-- - Mês corrente (mês parcial) com duas noções em paralelo:
--   - “realizado” (liquidação no mês) e
--   - “agenda” (vencimento no mês).
-- - Universo: clínicas com Capininha ativa no mês corrente.
-- - Produzir agregados estáveis para painel:
--   - `class_map` (eixo realizado vs agenda; inclui TAG ausente histórico)
--   - `class_map_by_saas_bucket` (quebra current/ex/never)
--   - `bucket_summary` e `cohort_month_summary` (contexto por bucket e por safra)
--   - `pos_registry_source_mix` (mix de fontes não-Capim ativas no cadastro)
--
-- Guardrails:
-- - Cadastro de maquininha no SaaS é sinal SNAPSHOT de capacidade instalada (não é âncora temporal).
-- - “Agenda no mês” não confirma liquidação.
--
-- Referências (repo):
-- - `docs/reference/TAG_RECEIVABLES_AGENDAS.md`
-- - `eda/tag_payfac_pos/README.md`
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
  /* Âncora: primeira transação processed (por transaction_date) */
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
  /* BI-safe: derivar bucket current/ex/never a partir de flags de assinatura. */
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
  /* Fonte canônica do first_pos_order_created_at (snapshot; BI-safe) */
  SELECT
    clinic_id,
    first_pos_order_created_at
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
  WHERE clinic_id IS NOT NULL
),
pos_registry_snapshot AS (
  /* Cadastro POS (SaaS) como sinal SNAPSHOT (não é âncora temporal). */
  SELECT
    pos.clinic_id,
    COUNT(*)::NUMBER AS pos_registry_total_cnt,
    COUNT_IF(pos.discarded_at IS NULL)::NUMBER AS pos_registry_active_cnt,
    COUNT(DISTINCT pos.source)::NUMBER AS pos_registry_distinct_sources_total,
    COUNT(DISTINCT IFF(pos.discarded_at IS NULL, pos.source, NULL))::NUMBER AS pos_registry_distinct_sources_active,
    COUNT_IF(pos.discarded_at IS NULL AND pos.source = 'capim')::NUMBER AS pos_registry_active_cnt_capim,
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
    /* Contexto: quando o "não‑Capim ativo" apareceu (não é âncora; é descritivo). */
    MIN(IFF(pos.discarded_at IS NULL AND pos.source <> 'capim', DATEADD('hour', -3, pos.created_at), NULL))
      AS pos_registry_non_capim_active_first_created_at,
    MAX(IFF(pos.discarded_at IS NULL AND pos.source <> 'capim', DATEADD('hour', -3, pos.created_at), NULL))
      AS pos_registry_non_capim_active_last_created_at
  FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
  WHERE pos.clinic_id IS NOT NULL
    AND pos.source IS NOT NULL
  GROUP BY 1
),

/* ------------------------------- SaaS operacional (mês) ------------------- */
time_slots_month AS (
  SELECT
    t.clinic_id,
    COUNT_IF(t.event_kind = 'appointment')::NUMBER AS saas_appointments_cnt_anchor_month,
    COUNT(DISTINCT IFF(t.event_kind='appointment', t.patient_id, NULL))::NUMBER AS saas_appointments_distinct_patients_anchor_month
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
    COUNT(*)::NUMBER AS saas_patients_created_cnt_anchor_month,
    COUNT_IF(p.creation_source = 'csv_upload')::NUMBER AS saas_patients_created_import_cnt_anchor_month,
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

/* ------------------------------- FINREG POS (mês) ------------------------- */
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

/* ------------------------------- Base join -------------------------------- */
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
    COALESCE(ts.saas_appointments_distinct_patients_anchor_month, 0) AS saas_appointments_distinct_patients_anchor_month,
    COALESCE(pa.saas_patients_created_cnt_anchor_month, 0) AS saas_patients_created_cnt_anchor_month,
    COALESCE(pa.saas_patients_created_import_cnt_anchor_month, 0) AS saas_patients_created_import_cnt_anchor_month,
    COALESCE(pa.saas_patients_created_non_import_cnt_anchor_month, 0) AS saas_patients_created_non_import_cnt_anchor_month,

    COALESCE(fr.finreg_pos_cnt_anchor_month, 0) AS finreg_pos_cnt_anchor_month,
    COALESCE(fr.finreg_pos_amount_sum_anchor_month, 0) AS finreg_pos_amount_sum_anchor_month,

    COALESCE(ps.pos_registry_total_cnt, 0) AS pos_registry_total_cnt,
    COALESCE(ps.pos_registry_active_cnt, 0) AS pos_registry_active_cnt,
    COALESCE(ps.pos_registry_distinct_sources_total, 0) AS pos_registry_distinct_sources_total,
    COALESCE(ps.pos_registry_distinct_sources_active, 0) AS pos_registry_distinct_sources_active,
    COALESCE(ps.pos_registry_active_cnt_capim, 0) AS pos_registry_active_cnt_capim,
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

    /* flags */
    IFF(b.saas_appointments_cnt_anchor_month > 0 OR b.saas_patients_created_non_import_cnt_anchor_month > 0, TRUE, FALSE) AS saas_alive_anchor_month,
    IFF(b.finreg_pos_cnt_anchor_month > 0, TRUE, FALSE) AS saas_has_finreg_pos_anchor_month,
    IFF(b.pos_registry_active_cnt_non_capim > 0, TRUE, FALSE) AS saas_has_pos_registry_non_capim_active,
    IFF(b.pos_registry_distinct_sources_active_non_capim >= 2, TRUE, FALSE) AS saas_has_pos_registry_non_capim_multi_source_active,

    /* contexto (não âncora): quão antigo é o primeiro cadastro não‑Capim ativo */
    DATEDIFF('month', b.pos_registry_non_capim_active_first_created_at::DATE, (SELECT asof_date FROM params))
      AS age_months_since_pos_registry_non_capim_active_first_created,
    IFF(b.pos_registry_non_capim_active_first_created_at IS NOT NULL
        AND DATEDIFF('month', b.pos_registry_non_capim_active_first_created_at::DATE, (SELECT asof_date FROM params)) BETWEEN 0 AND 2,
        TRUE, FALSE) AS pos_registry_non_capim_active_first_created_recent_0_2m,

    /* buckets TAG (comparar com fim do mês, mas cohort ages serão as-of CURRENT_DATE) */
    CASE
      WHEN b.tag_last_settlement_date_any IS NULL THEN 'sem data'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) < 0 THEN '<0m (futuro)'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 0 AND 1 THEN '0-1m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 2 AND 3 THEN '2-3m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 4 AND 6 THEN '4-6m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 7 AND 12 THEN '7-12m'
      ELSE '13m+'
    END AS bucket_last_settlement_any,

    CASE
      WHEN b.tag_last_due_date_any IS NULL THEN 'sem data'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) < 0 THEN '<0m (futuro)'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 0 AND 1 THEN '0-1m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 2 AND 3 THEN '2-3m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 4 AND 6 THEN '4-6m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 7 AND 12 THEN '7-12m'
      ELSE '13m+'
    END AS bucket_last_due_any,

    IFF(b.tag_has_ever_source_any AND COALESCE(b.tag_has_settled_in_anchor_month_any, 0) = 0, TRUE, FALSE) AS tag_only_outside_settlement,
    IFF(b.tag_has_ever_source_any AND COALESCE(b.tag_has_due_in_anchor_month_any, 0) = 0, TRUE, FALSE) AS tag_only_outside_due,

    /* cohorts (month) */
    DATE_TRUNC('month', b.clinic_creation_date)::DATE AS cohort_month_clinic_created,
    DATE_TRUNC('month', b.clinic_first_subscription_start_date)::DATE AS cohort_month_first_subscription,
    DATE_TRUNC('month', DATEADD('hour', -3, b.first_pos_order_created_at))::DATE AS cohort_month_pos_order_created,
    DATE_TRUNC('month', b.clinic_first_payfac_processed_date)::DATE AS cohort_month_first_payfac_processed,

    /* ages (meses) as-of CURRENT_DATE() */
    DATEDIFF('month', b.clinic_creation_date, (SELECT asof_date FROM params)) AS age_months_since_clinic_created,
    DATEDIFF('month', b.clinic_first_subscription_start_date, (SELECT asof_date FROM params)) AS age_months_since_first_subscription,
    DATEDIFF('month', DATEADD('hour', -3, b.first_pos_order_created_at)::DATE, (SELECT asof_date FROM params)) AS age_months_since_pos_order_created,
    DATEDIFF('month', b.clinic_first_payfac_processed_date, (SELECT asof_date FROM params)) AS age_months_since_first_payfac_processed
  FROM base b
),

totals AS (
  SELECT
    COUNT(*)::NUMBER AS payfac_active_clinics
  FROM payfac_active_anchor_month
),

class_labels AS (
  /* Classe por eixo (inclui TAG no mês) para usar em mix. */
  SELECT
    d.clinic_id,
    'settlement_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_settled_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (settled)'
      ELSE 'TAG só fora (settlement) | ' || d.bucket_last_settlement_any
    END AS class_bucket
  FROM derived d

  UNION ALL

  SELECT
    d.clinic_id,
    'due_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_due_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (due)'
      ELSE 'TAG só fora (due) | ' || d.bucket_last_due_any
    END AS class_bucket
  FROM derived d
),

pos_registry_source_mix AS (
  /* Long: axis × class × pos_source (non-capim active in registry snapshot) */
  WITH exploded AS (
    SELECT
      cl.axis,
      cl.class_bucket,
      cl.clinic_id,
      TRIM(f.value::TEXT) AS pos_source
    FROM class_labels cl
    JOIN derived d
      ON d.clinic_id = cl.clinic_id
    , LATERAL FLATTEN(input => SPLIT(COALESCE(d.pos_registry_sources_active_non_capim, ''), ', ')) f
    WHERE TRIM(f.value::TEXT) <> ''
  ),
  class_totals AS (
    SELECT
      axis,
      class_bucket,
      COUNT(DISTINCT clinic_id)::NUMBER AS class_clinics
    FROM class_labels
    GROUP BY 1,2
  )
  SELECT
    'pos_registry_source_mix'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    '__ALL__'::TEXT AS clinic_saas_bucket,
    e.axis,
    e.class_bucket AS bucket,
    COUNT(DISTINCT e.clinic_id)::NUMBER AS clinics,
    ROUND(100 * COUNT(DISTINCT e.clinic_id) / NULLIF((SELECT payfac_active_clinics FROM totals), 0), 2) AS pct_of_payfac_active,
    /* aqui usamos pct_saas_alive como "share dentro da classe", para evitar expandir schema */
    ROUND(100 * COUNT(DISTINCT e.clinic_id) / NULLIF(ct.class_clinics, 0), 2) AS pct_saas_alive,
    NULL::FLOAT AS pct_has_finreg_pos,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active_ge2,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_multi_source_active,
    NULL::FLOAT AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    NULL::FLOAT AS p50_finreg_pos_cnt,
    NULL::FLOAT AS p50_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p95_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_distinct_sources_active_non_capim,
    NULL::FLOAT AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p50_payfac_tx,
    NULL::FLOAT AS p50_appointments,
    NULL::FLOAT AS p50_patients_non_import,
    NULL::FLOAT AS p50_age_months_clinic_created,
    NULL::FLOAT AS p50_age_months_first_subscription,
    NULL::FLOAT AS p50_age_months_pos_order_created,
    NULL::FLOAT AS p50_age_months_first_payfac_processed,
    e.pos_source AS cohort_kind,
    NULL::DATE AS cohort_month,
    NULL::NUMBER AS clinic_id,
    NULL::DATE AS cohort_month_clinic_created,
    NULL::DATE AS cohort_month_first_subscription,
    NULL::DATE AS cohort_month_pos_order_created,
    NULL::DATE AS cohort_month_first_payfac_processed,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::BOOLEAN AS saas_alive_anchor_month,
    NULL::NUMBER AS saas_appointments_cnt_anchor_month,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_amount_sum_anchor_month,
    NULL::NUMBER AS pos_registry_active_cnt_non_capim,
    NULL::NUMBER AS pos_registry_distinct_sources_active_non_capim,
    NULL::TEXT AS pos_registry_sources_active_non_capim,
    NULL::TIMESTAMP_NTZ AS pos_registry_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_last_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_last_created_at,
    NULL::NUMBER AS tag_rows_total,
    NULL::NUMBER AS tag_rows_total_amount_gt0,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any
  FROM exploded e
  JOIN class_totals ct
    ON ct.axis = e.axis
   AND ct.class_bucket = e.class_bucket
  GROUP BY 1,2,3,4,5, ct.class_clinics, e.pos_source
),

/* ------------------------------ mapa de classes (com TAG ausente) --------- */
class_map AS (
  /* eixo settlement_date: (TAG ausente) vs (TAG no mês) vs (TAG só fora | bucket) */
  SELECT
    'class_map'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    '__ALL__'::TEXT AS clinic_saas_bucket,
    'settlement_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_settled_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (settled)'
      ELSE 'TAG só fora (settlement) | ' || d.bucket_last_settlement_any
    END AS bucket,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * COUNT(*) / NULLIF((SELECT payfac_active_clinics FROM totals), 0), 2) AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    ROUND(100 * AVG(IFF(d.saas_has_pos_registry_non_capim_active, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active,
    ROUND(100 * AVG(IFF(d.pos_registry_active_cnt_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active_ge2,
    ROUND(100 * AVG(IFF(d.pos_registry_distinct_sources_active_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_multi_source_active,
    ROUND(100 * AVG(IFF(d.pos_registry_non_capim_active_first_created_recent_0_2m, 1, 0)), 2)
      AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.50) AS p50_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.90) AS p90_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.95) AS p95_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_distinct_sources_active_non_capim, 0.90) AS p90_pos_registry_distinct_sources_active_non_capim,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.50)
      AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.90)
      AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  GROUP BY 1,2,3,4,5

  UNION ALL

  /* eixo due_date: (TAG ausente) vs (TAG no mês) vs (TAG só fora | bucket) */
  SELECT
    'class_map'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    '__ALL__'::TEXT AS clinic_saas_bucket,
    'due_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_due_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (due)'
      ELSE 'TAG só fora (due) | ' || d.bucket_last_due_any
    END AS bucket,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * COUNT(*) / NULLIF((SELECT payfac_active_clinics FROM totals), 0), 2) AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    ROUND(100 * AVG(IFF(d.saas_has_pos_registry_non_capim_active, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active,
    ROUND(100 * AVG(IFF(d.pos_registry_active_cnt_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active_ge2,
    ROUND(100 * AVG(IFF(d.pos_registry_distinct_sources_active_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_multi_source_active,
    ROUND(100 * AVG(IFF(d.pos_registry_non_capim_active_first_created_recent_0_2m, 1, 0)), 2)
      AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.50) AS p50_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.90) AS p90_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.95) AS p95_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_distinct_sources_active_non_capim, 0.90) AS p90_pos_registry_distinct_sources_active_non_capim,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.50)
      AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.90)
      AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  GROUP BY 1,2,3,4,5
),

class_map_by_saas_bucket AS (
  /* Mesmo mapa, mas quebrado por clinic_saas_bucket (snapshot). */
  SELECT
    'class_map_by_saas_bucket'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    COALESCE(d.clinic_saas_bucket, '__NULL__') AS clinic_saas_bucket,
    'settlement_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_settled_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (settled)'
      ELSE 'TAG só fora (settlement) | ' || d.bucket_last_settlement_any
    END AS bucket,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * COUNT(*) / NULLIF((SELECT payfac_active_clinics FROM totals), 0), 2) AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    ROUND(100 * AVG(IFF(d.saas_has_pos_registry_non_capim_active, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active,
    ROUND(100 * AVG(IFF(d.pos_registry_active_cnt_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active_ge2,
    ROUND(100 * AVG(IFF(d.pos_registry_distinct_sources_active_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_multi_source_active,
    ROUND(100 * AVG(IFF(d.pos_registry_non_capim_active_first_created_recent_0_2m, 1, 0)), 2)
      AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.50) AS p50_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.90) AS p90_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.95) AS p95_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_distinct_sources_active_non_capim, 0.90) AS p90_pos_registry_distinct_sources_active_non_capim,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.50)
      AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.90)
      AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  GROUP BY 1,2,3,4,5

  UNION ALL

  SELECT
    'class_map_by_saas_bucket'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    COALESCE(d.clinic_saas_bucket, '__NULL__') AS clinic_saas_bucket,
    'due_date'::TEXT AS axis,
    CASE
      WHEN NOT d.tag_has_ever_source_any THEN 'TAG ausente (ever=0)'
      WHEN COALESCE(d.tag_has_due_in_anchor_month_any, 0) = 1 THEN 'TAG no mês (due)'
      ELSE 'TAG só fora (due) | ' || d.bucket_last_due_any
    END AS bucket,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * COUNT(*) / NULLIF((SELECT payfac_active_clinics FROM totals), 0), 2) AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    ROUND(100 * AVG(IFF(d.saas_has_pos_registry_non_capim_active, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active,
    ROUND(100 * AVG(IFF(d.pos_registry_active_cnt_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_active_ge2,
    ROUND(100 * AVG(IFF(d.pos_registry_distinct_sources_active_non_capim >= 2, 1, 0)), 2) AS pct_has_pos_registry_non_capim_multi_source_active,
    ROUND(100 * AVG(IFF(d.pos_registry_non_capim_active_first_created_recent_0_2m, 1, 0)), 2)
      AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.50) AS p50_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.90) AS p90_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_active_cnt_non_capim, 0.95) AS p95_pos_registry_active_cnt_non_capim,
    APPROX_PERCENTILE(d.pos_registry_distinct_sources_active_non_capim, 0.90) AS p90_pos_registry_distinct_sources_active_non_capim,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.50)
      AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.age_months_since_pos_registry_non_capim_active_first_created, 0.90)
      AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  GROUP BY 1,2,3,4,5
),

/* ------------------------------ summaries (bucket) ------------------------ */
bucket_summary AS (
  SELECT
    'bucket_summary'::TEXT AS section,
    d.anchor_month,
    d.clinic_saas_bucket,
    'settlement_date'::TEXT AS axis,
    d.bucket_last_settlement_any AS bucket,
    COUNT(*)::NUMBER AS clinics,
    NULL::FLOAT AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active_ge2,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_multi_source_active,
    NULL::FLOAT AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    NULL::FLOAT AS p50_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p95_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_distinct_sources_active_non_capim,
    NULL::FLOAT AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  WHERE d.tag_has_ever_source_any
  GROUP BY 1,2,3,4,5

  UNION ALL

  SELECT
    'bucket_summary'::TEXT AS section,
    d.anchor_month,
    d.clinic_saas_bucket,
    'due_date'::TEXT AS axis,
    d.bucket_last_due_any AS bucket,
    COUNT(*)::NUMBER AS clinics,
    NULL::FLOAT AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(d.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(d.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active_ge2,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_multi_source_active,
    NULL::FLOAT AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    APPROX_PERCENTILE(d.finreg_pos_cnt_anchor_month, 0.50) AS p50_finreg_pos_cnt,
    NULL::FLOAT AS p50_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p95_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_distinct_sources_active_non_capim,
    NULL::FLOAT AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(d.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(d.saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(d.saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(d.age_months_since_clinic_created, 0.50) AS p50_age_months_clinic_created,
    APPROX_PERCENTILE(d.age_months_since_first_subscription, 0.50) AS p50_age_months_first_subscription,
    APPROX_PERCENTILE(d.age_months_since_pos_order_created, 0.50) AS p50_age_months_pos_order_created,
    APPROX_PERCENTILE(d.age_months_since_first_payfac_processed, 0.50) AS p50_age_months_first_payfac_processed
  FROM derived d
  WHERE d.tag_has_ever_source_any
  GROUP BY 1,2,3,4,5
),

/* ------------------------------ cohort month summaries (long) ------------- */
cohort_long AS (
  SELECT
    d.*,
    'clinic_created'::TEXT AS cohort_kind,
    d.cohort_month_clinic_created AS cohort_month
  FROM derived d
  UNION ALL
  SELECT
    d.*,
    'first_subscription'::TEXT AS cohort_kind,
    d.cohort_month_first_subscription AS cohort_month
  FROM derived d
  UNION ALL
  SELECT
    d.*,
    'pos_order_created'::TEXT AS cohort_kind,
    d.cohort_month_pos_order_created AS cohort_month
  FROM derived d
  UNION ALL
  SELECT
    d.*,
    'first_payfac_processed'::TEXT AS cohort_kind,
    d.cohort_month_first_payfac_processed AS cohort_month
  FROM derived d
),

cohort_month_summary AS (
  SELECT
    'cohort_month_summary'::TEXT AS section,
    c.anchor_month,
    c.cohort_kind,
    c.cohort_month,
    c.clinic_saas_bucket,
    'settlement_date'::TEXT AS axis,
    c.bucket_last_settlement_any AS bucket,
    COUNT(*)::NUMBER AS clinics,
    NULL::FLOAT AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(c.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(c.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active_ge2,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_multi_source_active,
    NULL::FLOAT AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    NULL::FLOAT AS p50_finreg_pos_cnt,
    NULL::FLOAT AS p50_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p95_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_distinct_sources_active_non_capim,
    NULL::FLOAT AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(c.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx
  FROM cohort_long c
  WHERE c.tag_has_ever_source_any
    AND c.cohort_month IS NOT NULL
  GROUP BY 1,2,3,4,5,6,7

  UNION ALL

  SELECT
    'cohort_month_summary'::TEXT AS section,
    c.anchor_month,
    c.cohort_kind,
    c.cohort_month,
    c.clinic_saas_bucket,
    'due_date'::TEXT AS axis,
    c.bucket_last_due_any AS bucket,
    COUNT(*)::NUMBER AS clinics,
    NULL::FLOAT AS pct_of_payfac_active,
    ROUND(100 * AVG(IFF(c.saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(c.saas_has_finreg_pos_anchor_month, 1, 0)), 2) AS pct_has_finreg_pos,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_active_ge2,
    NULL::FLOAT AS pct_has_pos_registry_non_capim_multi_source_active,
    NULL::FLOAT AS pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    NULL::FLOAT AS p50_finreg_pos_cnt,
    NULL::FLOAT AS p50_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p95_pos_registry_active_cnt_non_capim,
    NULL::FLOAT AS p90_pos_registry_distinct_sources_active_non_capim,
    NULL::FLOAT AS p50_age_months_since_pos_registry_non_capim_active_first_created,
    NULL::FLOAT AS p90_age_months_since_pos_registry_non_capim_active_first_created,
    APPROX_PERCENTILE(c.payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx
  FROM cohort_long c
  WHERE c.tag_has_ever_source_any
    AND c.cohort_month IS NOT NULL
  GROUP BY 1,2,3,4,5,6,7
),

/* ------------------------------ Output (schema comum) --------------------- */
out AS (
  SELECT
    section,
    anchor_month,
    clinic_saas_bucket,
    axis,
    bucket,
    clinics,
    pct_of_payfac_active,
    pct_saas_alive,
    pct_has_finreg_pos,
    pct_has_pos_registry_non_capim_active,
    pct_has_pos_registry_non_capim_active_ge2,
    pct_has_pos_registry_non_capim_multi_source_active,
    pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    p50_finreg_pos_cnt,
    p50_pos_registry_active_cnt_non_capim,
    p90_pos_registry_active_cnt_non_capim,
    p95_pos_registry_active_cnt_non_capim,
    p90_pos_registry_distinct_sources_active_non_capim,
    p50_age_months_since_pos_registry_non_capim_active_first_created,
    p90_age_months_since_pos_registry_non_capim_active_first_created,
    p50_payfac_tx,
    p50_appointments,
    p50_patients_non_import,
    p50_age_months_clinic_created,
    p50_age_months_first_subscription,
    p50_age_months_pos_order_created,
    p50_age_months_first_payfac_processed,
    NULL::TEXT AS cohort_kind,
    NULL::DATE AS cohort_month,
    NULL::NUMBER AS clinic_id,
    NULL::DATE AS cohort_month_clinic_created,
    NULL::DATE AS cohort_month_first_subscription,
    NULL::DATE AS cohort_month_pos_order_created,
    NULL::DATE AS cohort_month_first_payfac_processed,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::BOOLEAN AS saas_alive_anchor_month,
    NULL::NUMBER AS saas_appointments_cnt_anchor_month,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_amount_sum_anchor_month,
    NULL::NUMBER AS pos_registry_active_cnt_non_capim,
    NULL::NUMBER AS pos_registry_distinct_sources_active_non_capim,
    NULL::TEXT AS pos_registry_sources_active_non_capim,
    NULL::TIMESTAMP_NTZ AS pos_registry_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_last_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_last_created_at,
    NULL::NUMBER AS tag_rows_total,
    NULL::NUMBER AS tag_rows_total_amount_gt0,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any
  FROM bucket_summary

  UNION ALL

  SELECT
    section,
    anchor_month,
    clinic_saas_bucket,
    axis,
    bucket,
    clinics,
    pct_of_payfac_active,
    pct_saas_alive,
    pct_has_finreg_pos,
    pct_has_pos_registry_non_capim_active,
    pct_has_pos_registry_non_capim_active_ge2,
    pct_has_pos_registry_non_capim_multi_source_active,
    pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    p50_finreg_pos_cnt,
    p50_pos_registry_active_cnt_non_capim,
    p90_pos_registry_active_cnt_non_capim,
    p95_pos_registry_active_cnt_non_capim,
    p90_pos_registry_distinct_sources_active_non_capim,
    p50_age_months_since_pos_registry_non_capim_active_first_created,
    p90_age_months_since_pos_registry_non_capim_active_first_created,
    p50_payfac_tx,
    NULL::FLOAT AS p50_appointments,
    NULL::FLOAT AS p50_patients_non_import,
    NULL::FLOAT AS p50_age_months_clinic_created,
    NULL::FLOAT AS p50_age_months_first_subscription,
    NULL::FLOAT AS p50_age_months_pos_order_created,
    NULL::FLOAT AS p50_age_months_first_payfac_processed,
    cohort_kind,
    cohort_month,
    NULL::NUMBER AS clinic_id,
    NULL::DATE AS cohort_month_clinic_created,
    NULL::DATE AS cohort_month_first_subscription,
    NULL::DATE AS cohort_month_pos_order_created,
    NULL::DATE AS cohort_month_first_payfac_processed,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::BOOLEAN AS saas_alive_anchor_month,
    NULL::NUMBER AS saas_appointments_cnt_anchor_month,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_amount_sum_anchor_month,
    NULL::NUMBER AS pos_registry_active_cnt_non_capim,
    NULL::NUMBER AS pos_registry_distinct_sources_active_non_capim,
    NULL::TEXT AS pos_registry_sources_active_non_capim,
    NULL::TIMESTAMP_NTZ AS pos_registry_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_last_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_last_created_at,
    NULL::NUMBER AS tag_rows_total,
    NULL::NUMBER AS tag_rows_total_amount_gt0,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any
  FROM cohort_month_summary

  UNION ALL

  SELECT
    section,
    anchor_month,
    clinic_saas_bucket,
    axis,
    bucket,
    clinics,
    pct_of_payfac_active,
    pct_saas_alive,
    pct_has_finreg_pos,
    pct_has_pos_registry_non_capim_active,
    pct_has_pos_registry_non_capim_active_ge2,
    pct_has_pos_registry_non_capim_multi_source_active,
    pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    p50_finreg_pos_cnt,
    p50_pos_registry_active_cnt_non_capim,
    p90_pos_registry_active_cnt_non_capim,
    p95_pos_registry_active_cnt_non_capim,
    p90_pos_registry_distinct_sources_active_non_capim,
    p50_age_months_since_pos_registry_non_capim_active_first_created,
    p90_age_months_since_pos_registry_non_capim_active_first_created,
    p50_payfac_tx,
    p50_appointments,
    p50_patients_non_import,
    p50_age_months_clinic_created,
    p50_age_months_first_subscription,
    p50_age_months_pos_order_created,
    p50_age_months_first_payfac_processed,
    NULL::TEXT AS cohort_kind,
    NULL::DATE AS cohort_month,
    NULL::NUMBER AS clinic_id,
    NULL::DATE AS cohort_month_clinic_created,
    NULL::DATE AS cohort_month_first_subscription,
    NULL::DATE AS cohort_month_pos_order_created,
    NULL::DATE AS cohort_month_first_payfac_processed,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::BOOLEAN AS saas_alive_anchor_month,
    NULL::NUMBER AS saas_appointments_cnt_anchor_month,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_amount_sum_anchor_month,
    NULL::NUMBER AS pos_registry_active_cnt_non_capim,
    NULL::NUMBER AS pos_registry_distinct_sources_active_non_capim,
    NULL::TEXT AS pos_registry_sources_active_non_capim,
    NULL::TIMESTAMP_NTZ AS pos_registry_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_last_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_last_created_at,
    NULL::NUMBER AS tag_rows_total,
    NULL::NUMBER AS tag_rows_total_amount_gt0,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any
  FROM class_map

  UNION ALL

  SELECT
    section,
    anchor_month,
    clinic_saas_bucket,
    axis,
    bucket,
    clinics,
    pct_of_payfac_active,
    pct_saas_alive,
    pct_has_finreg_pos,
    pct_has_pos_registry_non_capim_active,
    pct_has_pos_registry_non_capim_active_ge2,
    pct_has_pos_registry_non_capim_multi_source_active,
    pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    p50_finreg_pos_cnt,
    p50_pos_registry_active_cnt_non_capim,
    p90_pos_registry_active_cnt_non_capim,
    p95_pos_registry_active_cnt_non_capim,
    p90_pos_registry_distinct_sources_active_non_capim,
    p50_age_months_since_pos_registry_non_capim_active_first_created,
    p90_age_months_since_pos_registry_non_capim_active_first_created,
    p50_payfac_tx,
    p50_appointments,
    p50_patients_non_import,
    p50_age_months_clinic_created,
    p50_age_months_first_subscription,
    p50_age_months_pos_order_created,
    p50_age_months_first_payfac_processed,
    NULL::TEXT AS cohort_kind,
    NULL::DATE AS cohort_month,
    NULL::NUMBER AS clinic_id,
    NULL::DATE AS cohort_month_clinic_created,
    NULL::DATE AS cohort_month_first_subscription,
    NULL::DATE AS cohort_month_pos_order_created,
    NULL::DATE AS cohort_month_first_payfac_processed,
    NULL::NUMBER AS payfac_tx_cnt_anchor_month,
    NULL::NUMBER AS payfac_amount_sum_anchor_month,
    NULL::BOOLEAN AS saas_alive_anchor_month,
    NULL::NUMBER AS saas_appointments_cnt_anchor_month,
    NULL::NUMBER AS saas_patients_created_non_import_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_cnt_anchor_month,
    NULL::NUMBER AS finreg_pos_amount_sum_anchor_month,
    NULL::NUMBER AS pos_registry_active_cnt_non_capim,
    NULL::NUMBER AS pos_registry_distinct_sources_active_non_capim,
    NULL::TEXT AS pos_registry_sources_active_non_capim,
    NULL::TIMESTAMP_NTZ AS pos_registry_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_last_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_first_created_at,
    NULL::TIMESTAMP_NTZ AS pos_registry_non_capim_active_last_created_at,
    NULL::NUMBER AS tag_rows_total,
    NULL::NUMBER AS tag_rows_total_amount_gt0,
    NULL::DATE AS tag_last_settlement_date_any,
    NULL::DATE AS tag_last_due_date_any
  FROM class_map_by_saas_bucket

  UNION ALL

  SELECT
    section,
    anchor_month,
    clinic_saas_bucket,
    axis,
    bucket,
    clinics,
    pct_of_payfac_active,
    pct_saas_alive,
    pct_has_finreg_pos,
    pct_has_pos_registry_non_capim_active,
    pct_has_pos_registry_non_capim_active_ge2,
    pct_has_pos_registry_non_capim_multi_source_active,
    pct_pos_registry_non_capim_active_first_created_recent_0_2m,
    p50_finreg_pos_cnt,
    p50_pos_registry_active_cnt_non_capim,
    p90_pos_registry_active_cnt_non_capim,
    p95_pos_registry_active_cnt_non_capim,
    p90_pos_registry_distinct_sources_active_non_capim,
    p50_age_months_since_pos_registry_non_capim_active_first_created,
    p90_age_months_since_pos_registry_non_capim_active_first_created,
    p50_payfac_tx,
    p50_appointments,
    p50_patients_non_import,
    p50_age_months_clinic_created,
    p50_age_months_first_subscription,
    p50_age_months_pos_order_created,
    p50_age_months_first_payfac_processed,
    cohort_kind,
    cohort_month,
    clinic_id,
    cohort_month_clinic_created,
    cohort_month_first_subscription,
    cohort_month_pos_order_created,
    cohort_month_first_payfac_processed,
    payfac_tx_cnt_anchor_month,
    payfac_amount_sum_anchor_month,
    saas_alive_anchor_month,
    saas_appointments_cnt_anchor_month,
    saas_patients_created_non_import_cnt_anchor_month,
    finreg_pos_cnt_anchor_month,
    finreg_pos_amount_sum_anchor_month,
    pos_registry_active_cnt_non_capim,
    pos_registry_distinct_sources_active_non_capim,
    pos_registry_sources_active_non_capim,
    pos_registry_first_created_at,
    pos_registry_last_created_at,
    pos_registry_non_capim_active_first_created_at,
    pos_registry_non_capim_active_last_created_at,
    tag_rows_total,
    tag_rows_total_amount_gt0,
    tag_last_settlement_date_any,
    tag_last_due_date_any
  FROM pos_registry_source_mix
)

SELECT *
FROM out
ORDER BY
  section,
  axis,
  bucket,
  clinic_saas_bucket,
  cohort_kind,
  cohort_month,
  clinics DESC NULLS LAST,
  clinic_id
;

