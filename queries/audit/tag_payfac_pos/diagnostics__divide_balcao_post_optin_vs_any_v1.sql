-- diagnostics__divide_balcao_post_optin_vs_any_v1.sql
-- Categoria: diagnostics
-- Descrição: Recalibração do “divide balcão” (TAG-first) comparando pós-opt-in vs sem recorte temporal
--
-- Objetivo:
-- - Medir quanto a métrica de “divide balcão” muda quando restringimos o tempo ao período pós‑opt‑in
--   (coorte M0..M+2) vs a leitura “sem recorte” (que inclui pré‑opt‑in).
-- - Mostrar também como muda o ranking de debtors “Outros”.
--
-- Definições:
-- - Opt-in (canônico): `DLT_DATA.TAG.OPTIN_REQUESTS`, first_optin_at = MIN(optin_response:createdAt) por clinic_id
-- - Unidade (proxy operacional de UR liquidada): obrigação (unique_id × obligation_key) com settlement não rejeitado
-- - Eixo temporal: month_distance = settlement_month − first_optin_month (em meses)
-- - Pós-opt-in: month_distance IN {0,1,2}
-- - "Sem recorte": qualquer month_distance (desde que haja settlement)
--
-- Divide balcão (TAG-first; por clínica):
-- - “Capim presente” = settlement_amount_sum_non_rejected > 0 para debtor Capim (40634135000123)
-- - “Não‑Capim presente” = settlement_amount_sum_non_rejected > 0 para debtor != Capim
-- - Flag = Capim presente AND Não‑Capim presente no mesmo recorte temporal
--
WITH
params AS (
  SELECT
    '40634135000123'::TEXT AS capim_debtor,
    0::NUMBER AS post_m0,
    2::NUMBER AS post_m2
),

optin AS (
  SELECT
    clinic_id,
    MIN(TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT)) AS first_optin_at
  FROM DLT_DATA.TAG.OPTIN_REQUESTS
  WHERE optin_response IS NOT NULL
    AND TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT) IS NOT NULL
    AND clinic_id IS NOT NULL
  GROUP BY 1
),

obligations_dedup AS (
  -- Dedup por obrigação entre loads (view contém múltiplos loads).
  SELECT
    clinic_id,
    debtor::TEXT AS debtor,
    debtor_name,
    unique_id,
    obligation_key,
    MIN(min_settlement_date_non_rejected)::DATE AS settlement_date,
    MAX(COALESCE(settlement_amount_sum_non_rejected, 0))::NUMBER AS settlement_amount_sum_non_rejected
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE clinic_id IS NOT NULL
    AND debtor IS NOT NULL
    AND unique_id IS NOT NULL
    AND obligation_key IS NOT NULL
    AND min_settlement_date_non_rejected IS NOT NULL
  GROUP BY 1,2,3,4,5
),

base AS (
  SELECT
    o.*,
    op.first_optin_at,
    DATE_TRUNC('month', op.first_optin_at)::DATE AS first_optin_month,
    DATE_TRUNC('month', o.settlement_date)::DATE AS settlement_month,
    DATEDIFF(
      'month',
      DATE_TRUNC('month', op.first_optin_at)::DATE,
      DATE_TRUNC('month', o.settlement_date)::DATE
    ) AS month_distance
  FROM obligations_dedup o
  JOIN optin op
    ON op.clinic_id = o.clinic_id
),

tag_settlements_scoped AS (
  SELECT
    clinic_id,
    debtor,
    debtor_name,
    settlement_amount_sum_non_rejected,
    month_distance,
    IFF(month_distance BETWEEN (SELECT post_m0 FROM params) AND (SELECT post_m2 FROM params), 1, 0) AS is_post_optin_m0_m2
  FROM base
),

per_clinic_any AS (
  SELECT
    clinic_id,
    MAX(IFF(debtor = (SELECT capim_debtor FROM params) AND settlement_amount_sum_non_rejected > 0, 1, 0))::NUMBER AS has_capim_any,
    MAX(IFF(debtor <> (SELECT capim_debtor FROM params) AND settlement_amount_sum_non_rejected > 0, 1, 0))::NUMBER AS has_non_capim_any,
    MAX(IFF(settlement_amount_sum_non_rejected > 0, 1, 0))::NUMBER AS has_any_any
  FROM tag_settlements_scoped
  GROUP BY 1
),

per_clinic_post AS (
  SELECT
    clinic_id,
    MAX(IFF(is_post_optin_m0_m2 = 1 AND debtor = (SELECT capim_debtor FROM params) AND settlement_amount_sum_non_rejected > 0, 1, 0))::NUMBER AS has_capim_post,
    MAX(IFF(is_post_optin_m0_m2 = 1 AND debtor <> (SELECT capim_debtor FROM params) AND settlement_amount_sum_non_rejected > 0, 1, 0))::NUMBER AS has_non_capim_post,
    MAX(IFF(is_post_optin_m0_m2 = 1 AND settlement_amount_sum_non_rejected > 0, 1, 0))::NUMBER AS has_any_post
  FROM tag_settlements_scoped
  GROUP BY 1
),

clinic_joined AS (
  SELECT
    a.clinic_id,
    a.has_any_any,
    a.has_capim_any,
    a.has_non_capim_any,
    IFF(a.has_capim_any = 1 AND a.has_non_capim_any = 1, 1, 0)::NUMBER AS divide_balcao_any,
    p.has_any_post,
    p.has_capim_post,
    p.has_non_capim_post,
    IFF(p.has_capim_post = 1 AND p.has_non_capim_post = 1, 1, 0)::NUMBER AS divide_balcao_post
  FROM per_clinic_any a
  LEFT JOIN per_clinic_post p
    ON p.clinic_id = a.clinic_id
),

summary AS (
  SELECT
    'summary'::TEXT AS section,
    COUNT(*)::NUMBER AS clinics_cnt,
    COUNT_IF(has_any_any = 1)::NUMBER AS clinics_with_any_settlement_any_cnt,
    COUNT_IF(has_capim_any = 1)::NUMBER AS clinics_with_capim_any_cnt,
    COUNT_IF(has_non_capim_any = 1)::NUMBER AS clinics_with_non_capim_any_cnt,
    COUNT_IF(divide_balcao_any = 1)::NUMBER AS clinics_divide_balcao_any_cnt,
    (COUNT_IF(divide_balcao_any = 1) / NULLIF(COUNT_IF(has_capim_any = 1), 0))::FLOAT AS pct_divide_balcao_any_given_capim,

    COUNT_IF(has_any_post = 1)::NUMBER AS clinics_with_any_settlement_post_cnt,
    COUNT_IF(has_capim_post = 1)::NUMBER AS clinics_with_capim_post_cnt,
    COUNT_IF(has_non_capim_post = 1)::NUMBER AS clinics_with_non_capim_post_cnt,
    COUNT_IF(divide_balcao_post = 1)::NUMBER AS clinics_divide_balcao_post_cnt,
    (COUNT_IF(divide_balcao_post = 1) / NULLIF(COUNT_IF(has_capim_post = 1), 0))::FLOAT AS pct_divide_balcao_post_given_capim,

    (pct_divide_balcao_post_given_capim - pct_divide_balcao_any_given_capim)::FLOAT AS delta_pp_post_minus_any,

    NULL::TEXT AS debtor,
    NULL::TEXT AS debtor_name,
    NULL::NUMBER AS debtor_clinics_cnt,
    NULL::NUMBER AS debtor_settlement_amount_sum
  FROM clinic_joined
),

top_debtors_any AS (
  SELECT
    'top_debtors_any'::TEXT AS section,
    NULL::NUMBER AS clinics_cnt,
    NULL::NUMBER AS clinics_with_any_settlement_any_cnt,
    NULL::NUMBER AS clinics_with_capim_any_cnt,
    NULL::NUMBER AS clinics_with_non_capim_any_cnt,
    NULL::NUMBER AS clinics_divide_balcao_any_cnt,
    NULL::FLOAT AS pct_divide_balcao_any_given_capim,
    NULL::NUMBER AS clinics_with_any_settlement_post_cnt,
    NULL::NUMBER AS clinics_with_capim_post_cnt,
    NULL::NUMBER AS clinics_with_non_capim_post_cnt,
    NULL::NUMBER AS clinics_divide_balcao_post_cnt,
    NULL::FLOAT AS pct_divide_balcao_post_given_capim,
    NULL::FLOAT AS delta_pp_post_minus_any,

    debtor,
    MAX(debtor_name) AS debtor_name,
    COUNT(DISTINCT clinic_id)::NUMBER AS debtor_clinics_cnt,
    SUM(settlement_amount_sum_non_rejected)::NUMBER AS debtor_settlement_amount_sum
  FROM tag_settlements_scoped
  WHERE settlement_amount_sum_non_rejected > 0
    AND debtor <> (SELECT capim_debtor FROM params)
  GROUP BY 1, debtor
  QUALIFY ROW_NUMBER() OVER (ORDER BY debtor_settlement_amount_sum DESC) <= 15
),

top_debtors_post AS (
  SELECT
    'top_debtors_post_m0_m2'::TEXT AS section,
    NULL::NUMBER AS clinics_cnt,
    NULL::NUMBER AS clinics_with_any_settlement_any_cnt,
    NULL::NUMBER AS clinics_with_capim_any_cnt,
    NULL::NUMBER AS clinics_with_non_capim_any_cnt,
    NULL::NUMBER AS clinics_divide_balcao_any_cnt,
    NULL::FLOAT AS pct_divide_balcao_any_given_capim,
    NULL::NUMBER AS clinics_with_any_settlement_post_cnt,
    NULL::NUMBER AS clinics_with_capim_post_cnt,
    NULL::NUMBER AS clinics_with_non_capim_post_cnt,
    NULL::NUMBER AS clinics_divide_balcao_post_cnt,
    NULL::FLOAT AS pct_divide_balcao_post_given_capim,
    NULL::FLOAT AS delta_pp_post_minus_any,

    debtor,
    MAX(debtor_name) AS debtor_name,
    COUNT(DISTINCT clinic_id)::NUMBER AS debtor_clinics_cnt,
    SUM(settlement_amount_sum_non_rejected)::NUMBER AS debtor_settlement_amount_sum
  FROM tag_settlements_scoped
  WHERE is_post_optin_m0_m2 = 1
    AND settlement_amount_sum_non_rejected > 0
    AND debtor <> (SELECT capim_debtor FROM params)
  GROUP BY 1, debtor
  QUALIFY ROW_NUMBER() OVER (ORDER BY debtor_settlement_amount_sum DESC) <= 15
),

out AS (
  SELECT * FROM summary
  UNION ALL
  SELECT * FROM top_debtors_any
  UNION ALL
  SELECT * FROM top_debtors_post
)
SELECT *
FROM out
ORDER BY
  section,
  debtor_settlement_amount_sum DESC
;

