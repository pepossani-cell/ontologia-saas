-- diagnostics__divide_balcao_post_optin_vs_any__payfac_segments_v1.sql
-- Categoria: diagnostics
-- Descrição:
--   Estratifica o sanity check de “divide balcão” (TAG-first) por segmentos Payfac
--   (novas / recorrentes / reativadas / desativadas), definidos no mês do 1º opt-in (M0).
--
-- Objetivo:
-- - Medir quanto a métrica de “divide balcão” muda quando restringimos o tempo ao período pós‑opt‑in
--   (M0..M+2) vs “sem recorte” (inclui pré‑opt‑in), agora segmentando o universo por estado Payfac em M0.
--
-- Definições (TAG):
-- - Opt-in (canônico): `DLT_DATA.TAG.OPTIN_REQUESTS`, first_optin_at = MIN(optin_response:createdAt) por clinic_id
-- - Unidade (proxy operacional de UR liquidada): obrigação (unique_id × obligation_key) com settlement não rejeitado
-- - Eixo temporal: month_distance = settlement_month − first_optin_month (em meses)
-- - Pós-opt-in: month_distance IN {0,1,2}
-- - "Sem recorte": qualquer month_distance (desde que haja settlement)
--
-- Divide balcão (TAG-first; por clínica, em cada recorte):
-- - “Capim presente” = settlement_amount_sum_non_rejected > 0 para debtor Capim (40634135000123)
-- - “Não‑Capim presente” = settlement_amount_sum_non_rejected > 0 para debtor != Capim
-- - Flag = Capim presente AND Não‑Capim presente no mesmo recorte temporal
--
-- Definições (Payfac; segmento no mês M0 = first_optin_month):
-- - new:         transacionou em M0 e é a 1ª vez na Payfac (1ª processed da vida em M0)
-- - continuing:  transacionou em M0 e também transacionou em M0-1
-- - reactivated: transacionou em M0, NÃO transacionou em M0-1, mas já tinha transacionado antes de M0
-- - deactivated: NÃO transacionou em M0, mas transacionou em M0-1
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
optin_month AS (
  SELECT
    clinic_id,
    first_optin_at,
    DATE_TRUNC('month', first_optin_at)::DATE AS first_optin_month,
    DATEADD('month', -1, DATE_TRUNC('month', first_optin_at)::DATE)::DATE AS first_optin_month_m1,
    LAST_DAY(DATE_TRUNC('month', first_optin_at)::DATE)::DATE AS first_optin_month_end
  FROM optin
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
    om.first_optin_at,
    om.first_optin_month,
    DATE_TRUNC('month', o.settlement_date)::DATE AS settlement_month,
    DATEDIFF('month', om.first_optin_month, DATE_TRUNC('month', o.settlement_date)::DATE) AS month_distance
  FROM obligations_dedup o
  JOIN optin_month om
    ON om.clinic_id = o.clinic_id
),
tag_settlements_scoped AS (
  SELECT
    clinic_id,
    debtor,
    debtor_name,
    unique_id,
    obligation_key,
    settlement_amount_sum_non_rejected,
    month_distance,
    IFF(
      month_distance BETWEEN (SELECT post_m0 FROM params) AND (SELECT post_m2 FROM params),
      1,
      0
    ) AS is_post_optin_m0_m2
  FROM base
),
per_clinic_any AS (
  SELECT
    clinic_id,
    MAX(IFF(debtor = (SELECT capim_debtor FROM params) AND settlement_amount_sum_non_rejected > 0, 1, 0))::NUMBER AS has_capim_any,
    MAX(IFF(debtor <> (SELECT capim_debtor FROM params) AND settlement_amount_sum_non_rejected > 0, 1, 0))::NUMBER AS has_non_capim_any
  FROM tag_settlements_scoped
  GROUP BY 1
),
per_clinic_post AS (
  SELECT
    clinic_id,
    MAX(IFF(is_post_optin_m0_m2 = 1 AND debtor = (SELECT capim_debtor FROM params) AND settlement_amount_sum_non_rejected > 0, 1, 0))::NUMBER AS has_capim_post,
    MAX(IFF(is_post_optin_m0_m2 = 1 AND debtor <> (SELECT capim_debtor FROM params) AND settlement_amount_sum_non_rejected > 0, 1, 0))::NUMBER AS has_non_capim_post
  FROM tag_settlements_scoped
  GROUP BY 1
),
urs_any AS (
  -- URs (obrigações) consideradas no recorte "sem recorte":
  -- restringimos às clínicas com Capim presente (mesmo denominador da métrica)
  SELECT
    t.clinic_id,
    COUNT(DISTINCT CONCAT(t.clinic_id, '|', t.unique_id, '|', t.obligation_key))::NUMBER AS urs_any_cnt
  FROM tag_settlements_scoped t
  JOIN per_clinic_any a
    ON a.clinic_id = t.clinic_id
  WHERE a.has_capim_any = 1
    AND COALESCE(t.settlement_amount_sum_non_rejected, 0) > 0
  GROUP BY 1
),
urs_post AS (
  -- URs (obrigações) consideradas no recorte pós-opt-in (M0..M+2):
  -- restringimos às clínicas com Capim presente no pós (mesmo denominador da métrica)
  SELECT
    t.clinic_id,
    COUNT(DISTINCT CONCAT(t.clinic_id, '|', t.unique_id, '|', t.obligation_key))::NUMBER AS urs_post_cnt
  FROM tag_settlements_scoped t
  JOIN per_clinic_post p
    ON p.clinic_id = t.clinic_id
  WHERE p.has_capim_post = 1
    AND t.is_post_optin_m0_m2 = 1
    AND COALESCE(t.settlement_amount_sum_non_rejected, 0) > 0
  GROUP BY 1
),
clinic_tag_flags AS (
  SELECT
    a.clinic_id,
    a.has_capim_any,
    a.has_non_capim_any,
    IFF(a.has_capim_any = 1 AND a.has_non_capim_any = 1, 1, 0)::NUMBER AS divide_balcao_any,
    p.has_capim_post,
    p.has_non_capim_post,
    IFF(p.has_capim_post = 1 AND p.has_non_capim_post = 1, 1, 0)::NUMBER AS divide_balcao_post,
    COALESCE(ua.urs_any_cnt, 0)::NUMBER AS urs_any_cnt,
    COALESCE(up.urs_post_cnt, 0)::NUMBER AS urs_post_cnt
  FROM per_clinic_any a
  LEFT JOIN per_clinic_post p
    ON p.clinic_id = a.clinic_id
  LEFT JOIN urs_any ua
    ON ua.clinic_id = a.clinic_id
  LEFT JOIN urs_post up
    ON up.clinic_id = a.clinic_id
),
payfac_tx AS (
  SELECT
    clinic_id,
    CAST(payfac_transaction_date AS DATE) AS tx_date
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
),
payfac_first_ever AS (
  SELECT
    clinic_id,
    MIN(tx_date) AS first_ever_tx_date
  FROM payfac_tx
  GROUP BY 1
),
payfac_by_month AS (
  SELECT
    DATE_TRUNC('month', tx_date)::DATE AS cohort_month,
    clinic_id,
    COUNT(*)::NUMBER AS n_transacoes
  FROM payfac_tx
  GROUP BY 1,2
),
payfac_segment_m0 AS (
  SELECT
    om.clinic_id,
    om.first_optin_month AS cohort_month,
    COALESCE(curr.n_transacoes, 0)::NUMBER AS n_current,
    COALESCE(prev.n_transacoes, 0)::NUMBER AS n_prev,
    fe.first_ever_tx_date,
    CASE
      WHEN COALESCE(curr.n_transacoes, 0) > 0
       AND fe.first_ever_tx_date >= om.first_optin_month
       AND fe.first_ever_tx_date <= om.first_optin_month_end
        THEN 'new'
      WHEN COALESCE(curr.n_transacoes, 0) > 0 AND COALESCE(prev.n_transacoes, 0) > 0
        THEN 'continuing'
      WHEN COALESCE(curr.n_transacoes, 0) > 0 AND COALESCE(prev.n_transacoes, 0) = 0 AND fe.first_ever_tx_date < om.first_optin_month
        THEN 'reactivated'
      WHEN COALESCE(curr.n_transacoes, 0) = 0 AND COALESCE(prev.n_transacoes, 0) > 0
        THEN 'deactivated'
      ELSE NULL
    END AS payfac_segment_m0
  FROM optin_month om
  LEFT JOIN payfac_first_ever fe
    ON fe.clinic_id = om.clinic_id
  LEFT JOIN payfac_by_month curr
    ON curr.cohort_month = om.first_optin_month
   AND curr.clinic_id = om.clinic_id
  LEFT JOIN payfac_by_month prev
    ON prev.cohort_month = om.first_optin_month_m1
   AND prev.clinic_id = om.clinic_id
),
joined AS (
  SELECT
    t.*,
    COALESCE(s.payfac_segment_m0, 'unclassified')::TEXT AS payfac_segment_m0
  FROM clinic_tag_flags t
  LEFT JOIN payfac_segment_m0 s
    ON s.clinic_id = t.clinic_id
),
summary_by_segment AS (
  SELECT
    'summary_by_segment'::TEXT AS section,
    payfac_segment_m0 AS segment,
    COUNT(*)::NUMBER AS clinics_cnt,
    COUNT_IF(has_capim_any = 1)::NUMBER AS clinics_with_capim_any_cnt,
    COUNT_IF(divide_balcao_any = 1)::NUMBER AS clinics_divide_balcao_any_cnt,
    (COUNT_IF(divide_balcao_any = 1) / NULLIF(COUNT_IF(has_capim_any = 1), 0))::FLOAT AS pct_divide_balcao_any_given_capim,
    COUNT_IF(has_capim_post = 1)::NUMBER AS clinics_with_capim_post_cnt,
    COUNT_IF(divide_balcao_post = 1)::NUMBER AS clinics_divide_balcao_post_cnt,
    (COUNT_IF(divide_balcao_post = 1) / NULLIF(COUNT_IF(has_capim_post = 1), 0))::FLOAT AS pct_divide_balcao_post_given_capim,
    (pct_divide_balcao_post_given_capim - pct_divide_balcao_any_given_capim)::FLOAT AS delta_pp_post_minus_any,
    SUM(IFF(has_capim_any = 1, urs_any_cnt, 0))::NUMBER AS urs_any_cnt,
    SUM(IFF(has_capim_post = 1, urs_post_cnt, 0))::NUMBER AS urs_post_cnt
  FROM joined
  GROUP BY 1,2
),
summary_overall AS (
  SELECT
    'summary_overall'::TEXT AS section,
    'overall'::TEXT AS segment,
    COUNT(*)::NUMBER AS clinics_cnt,
    COUNT_IF(has_capim_any = 1)::NUMBER AS clinics_with_capim_any_cnt,
    COUNT_IF(divide_balcao_any = 1)::NUMBER AS clinics_divide_balcao_any_cnt,
    (COUNT_IF(divide_balcao_any = 1) / NULLIF(COUNT_IF(has_capim_any = 1), 0))::FLOAT AS pct_divide_balcao_any_given_capim,
    COUNT_IF(has_capim_post = 1)::NUMBER AS clinics_with_capim_post_cnt,
    COUNT_IF(divide_balcao_post = 1)::NUMBER AS clinics_divide_balcao_post_cnt,
    (COUNT_IF(divide_balcao_post = 1) / NULLIF(COUNT_IF(has_capim_post = 1), 0))::FLOAT AS pct_divide_balcao_post_given_capim,
    (pct_divide_balcao_post_given_capim - pct_divide_balcao_any_given_capim)::FLOAT AS delta_pp_post_minus_any,
    SUM(IFF(has_capim_any = 1, urs_any_cnt, 0))::NUMBER AS urs_any_cnt,
    SUM(IFF(has_capim_post = 1, urs_post_cnt, 0))::NUMBER AS urs_post_cnt
  FROM joined
)
SELECT * FROM summary_overall
UNION ALL
SELECT * FROM summary_by_segment
ORDER BY
  section,
  CASE segment
    WHEN 'overall' THEN 0
    WHEN 'new' THEN 1
    WHEN 'continuing' THEN 2
    WHEN 'reactivated' THEN 3
    WHEN 'deactivated' THEN 4
    WHEN 'unclassified' THEN 9
    ELSE 99
  END
;

