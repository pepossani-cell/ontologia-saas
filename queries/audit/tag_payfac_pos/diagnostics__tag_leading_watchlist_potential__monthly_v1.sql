-- diagnostics__tag_leading_watchlist_potential__monthly_v1.sql
-- Categoria: diagnostics
-- Descrição: "Potencial desperdiçado" — quanto do pool leading (POS order / interesse no signup) não entra no monitoramento via TAG
--
-- Leading candidates (as-of month_end):
-- (B) Vínculo POS no SaaS (proxy): DASH_PRODUCTION.POINTS_OF_SALE.source='capim' (1º cadastro por clínica)
-- (C) Interesse em POS no signup: CLINIC_MOST_RELEVANT_INFO.interest_category ILIKE '%Maquininha%'
--     e ainda não assinou SaaS: CLINICS.first_subscription_start_date IS NULL OR > month_end
--
-- TAG "monitorado no mês":
-- - clínica observada se apareceu em >=1 linha de DLT_DATA.TAG.RECEIVABLES_AGENDA em algum load do mês (inserted_at do load no mês)
--
-- Payfac "já era na época":
-- - clinic_id com >=1 transação Payfac processed com tx_date <= month_end
--
-- Observação:
-- - O sinal "viraria Payfac depois" é look-ahead (usa histórico até hoje).
-- - Aqui o objetivo é medir cobertura do watchlist leading, não concluir causalidade.

WITH
agenda_load_ids AS (
  SELECT DISTINCT _dlt_load_id AS load_id
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA
  WHERE _dlt_load_id IS NOT NULL
),

tag_loads AS (
  SELECT
    l.load_id,
    l.inserted_at AS load_inserted_at,
    CAST(l.inserted_at AS DATE) AS load_date,
    CAST(DATE_TRUNC('month', l.inserted_at) AS DATE) AS load_month
  FROM DLT_DATA.TAG._DLT_LOADS l
  JOIN agenda_load_ids a
    ON a.load_id = l.load_id
),

months AS (
  SELECT
    load_month,
    LAST_DAY(load_month) AS month_end,
    COUNT(DISTINCT load_id)::NUMBER AS loads_cnt,
    MAX(load_date) AS max_load_date,
    MAX(load_inserted_at) AS max_load_inserted_at,
    IFF(MAX(load_date) < LAST_DAY(load_month), 1, 0)::NUMBER AS is_partial_month
  FROM tag_loads
  GROUP BY 1,2
),

tag_clinics_month AS (
  SELECT DISTINCT
    t.load_month,
    a.clinic_id
  FROM tag_loads t
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA a
    ON a._dlt_load_id = t.load_id
  WHERE a.clinic_id IS NOT NULL
),

-- (B) Vínculo POS Capim no SaaS (primeiro cadastro por clínica)
pos_capim_first AS (
  SELECT
    clinic_id,
    MIN(DATEADD('hour', -3, created_at)::DATE) AS pos_capim_first_date
  FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE
  WHERE source::TEXT = 'capim'
    AND clinic_id IS NOT NULL
    AND created_at IS NOT NULL
  GROUP BY 1
),

-- (C) Interesse declarado no signup (proxy estável) + "ainda não assinou SaaS" (as-of month_end)
interest_pos_signup AS (
  SELECT
    mri.clinic_id,
    IFF(mri.interest_category ILIKE '%Maquininha%', 1, 0)::NUMBER AS has_pos_interest_signup
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_MOST_RELEVANT_INFO mri
  WHERE mri.clinic_id IS NOT NULL
),

saas_first_subscription AS (
  SELECT
    clinic_id,
    first_subscription_start_date
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
  WHERE clinic_id IS NOT NULL
),

payfac_first_processed AS (
  SELECT
    clinic_id,
    MIN(CAST(payfac_transaction_date AS DATE)) AS payfac_first_processed_date
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
  GROUP BY 1
),

clinics_base AS (
  SELECT clinic_id, pos_capim_first_date AS pos_order_first_date
  FROM pos_capim_first
  UNION ALL
  SELECT clinic_id, NULL AS pos_order_first_date
  FROM interest_pos_signup
  WHERE has_pos_interest_signup = 1
),

leading_clinics_month AS (
  SELECT
    m.load_month,
    m.month_end,
    b.clinic_id,
    IFF(b.pos_order_first_date IS NOT NULL AND b.pos_order_first_date <= m.month_end, 1, 0)::NUMBER AS is_pos_order_lead,
    IFF(
      b.pos_order_first_date IS NULL
      AND ip.has_pos_interest_signup = 1
      AND (s.first_subscription_start_date IS NULL OR s.first_subscription_start_date > m.month_end),
      1,
      0
    )::NUMBER AS is_interest_not_saas_lead
  FROM months m
  JOIN clinics_base b
    ON 1 = 1
  LEFT JOIN interest_pos_signup ip
    ON ip.clinic_id = b.clinic_id
  LEFT JOIN saas_first_subscription s
    ON s.clinic_id = b.clinic_id
  WHERE
    (b.pos_order_first_date IS NOT NULL AND b.pos_order_first_date <= m.month_end)
    OR (
      b.pos_order_first_date IS NULL
      AND ip.has_pos_interest_signup = 1
      AND (s.first_subscription_start_date IS NULL OR s.first_subscription_start_date > m.month_end)
    )
),

leading_pool_by_month AS (
  SELECT
    m.load_month,
    m.month_end,
    COUNT(DISTINCT IFF(l.is_pos_order_lead = 1, l.clinic_id, NULL))::NUMBER AS leading_pos_order_cnt,
    COUNT(DISTINCT IFF(l.is_interest_not_saas_lead = 1, l.clinic_id, NULL))::NUMBER AS leading_interest_not_saas_cnt,
    COUNT(DISTINCT l.clinic_id)::NUMBER AS leading_union_cnt,
    COUNT(
      DISTINCT
      IFF(pf.payfac_first_processed_date IS NOT NULL AND pf.payfac_first_processed_date <= m.month_end, l.clinic_id, NULL)
    )::NUMBER AS leading_payfac_asof_cnt,
    COUNT(
      DISTINCT
      IFF(pf.payfac_first_processed_date IS NOT NULL AND pf.payfac_first_processed_date > m.month_end, l.clinic_id, NULL)
    )::NUMBER AS leading_payfac_future_cnt,
    COUNT(DISTINCT IFF(pf.payfac_first_processed_date IS NULL, l.clinic_id, NULL))::NUMBER AS leading_payfac_never_cnt
  FROM months m
  LEFT JOIN leading_clinics_month l
    ON l.load_month = m.load_month
  LEFT JOIN payfac_first_processed pf
    ON pf.clinic_id = l.clinic_id
  GROUP BY 1,2
),

leading_coverage_in_tag AS (
  SELECT
    m.load_month,
    COUNT(DISTINCT IFF(t.clinic_id IS NOT NULL, l.clinic_id, NULL))::NUMBER AS leading_seen_in_tag_cnt,
    COUNT(
      DISTINCT
      IFF(
        t.clinic_id IS NOT NULL
        AND (pf.payfac_first_processed_date IS NULL OR pf.payfac_first_processed_date > m.month_end),
        l.clinic_id,
        NULL
      )
    )::NUMBER AS leading_not_payfac_seen_in_tag_cnt
  FROM months m
  LEFT JOIN leading_clinics_month l
    ON l.load_month = m.load_month
  LEFT JOIN tag_clinics_month t
    ON t.load_month = m.load_month
   AND t.clinic_id = l.clinic_id
  LEFT JOIN payfac_first_processed pf
    ON pf.clinic_id = l.clinic_id
  GROUP BY 1
),

out AS (
  SELECT
    'by_month'::TEXT AS section,
    m.load_month,
    m.month_end,
    m.loads_cnt,
    m.max_load_date,
    m.max_load_inserted_at,
    m.is_partial_month,
    lp.leading_pos_order_cnt,
    lp.leading_interest_not_saas_cnt,
    lp.leading_union_cnt,
    lp.leading_payfac_asof_cnt,
    lp.leading_payfac_future_cnt,
    lp.leading_payfac_never_cnt,
    COALESCE(c.leading_seen_in_tag_cnt, 0)::NUMBER AS leading_seen_in_tag_cnt,
    COALESCE(c.leading_not_payfac_seen_in_tag_cnt, 0)::NUMBER AS leading_not_payfac_seen_in_tag_cnt,
    ROUND(100 * leading_seen_in_tag_cnt / NULLIF(lp.leading_union_cnt, 0), 4) AS pct_leading_seen_in_tag,
    ROUND(100 * leading_not_payfac_seen_in_tag_cnt / NULLIF((lp.leading_payfac_future_cnt + lp.leading_payfac_never_cnt), 0), 4)
      AS pct_leading_not_payfac_seen_in_tag
  FROM months m
  LEFT JOIN leading_pool_by_month lp
    ON lp.load_month = m.load_month
  LEFT JOIN leading_coverage_in_tag c
    ON c.load_month = m.load_month
)

SELECT *
FROM out
ORDER BY load_month
;

