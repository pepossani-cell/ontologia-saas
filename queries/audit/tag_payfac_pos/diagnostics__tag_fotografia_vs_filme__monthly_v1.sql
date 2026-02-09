-- diagnostics__tag_fotografia_vs_filme__monthly_v1.sql
-- Categoria: diagnostics
-- Descrição: TAG "fotografia vs filme" — contagem de loads, clínicas observadas, churn mensal e “quão Payfac” é o que a TAG vê
--
-- Interpretação (alto nível):
-- - "Fotografia": cada load é um retrato do que a TAG expõe naquele momento.
-- - "Filme": para ver tendência mês a mês, precisamos agregar vários retratos (e aceitar lacunas/volatilidade).
--
-- Métricas (por mês do load):
-- - loads_cnt: quantos loads da TAG caíram no mês
-- - tag_clinics_cnt: quantas clínicas apareceram em ao menos um load do mês (presença em TAG)
-- - tag_clinics_dropped_vs_prev_cnt: clínicas que apareceram em algum load de M-1 e não aparecem em M
-- - pct_tag_clinics_payfac_ever_now: dentre as clínicas observadas na TAG no mês, qual % já transacionou Payfac (ever, até hoje)
-- - pct_tag_clinics_payfac_asof_month: dentre as clínicas observadas na TAG no mês, qual % já tinha transacionado Payfac até o fim do mês
-- - pct_tag_clinics_payfac_future: dentre as clínicas observadas na TAG no mês, qual % viria a ser Payfac depois (ever_now=1 e asof_month=0)
-- - pct_tag_clinics_payfac_never: dentre as clínicas observadas na TAG no mês, qual % nunca viraria Payfac (ever_now=0)
--
-- Fonte TAG (todos os loads): DLT_DATA.TAG.RECEIVABLES_AGENDA + DLT_DATA.TAG._DLT_LOADS
-- Fonte Payfac: CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS (status='processed')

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

tag_clinics_cnt AS (
  SELECT
    load_month,
    COUNT(DISTINCT clinic_id)::NUMBER AS tag_clinics_cnt
  FROM tag_clinics_month
  GROUP BY 1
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

payfac_clinics_ever_now AS (
  SELECT DISTINCT clinic_id
  FROM payfac_tx
),

tag_clinics_payfac_ever_now AS (
  SELECT
    t.load_month,
    COUNT(DISTINCT t.clinic_id)::NUMBER AS tag_clinics_payfac_ever_now_cnt
  FROM tag_clinics_month t
  WHERE t.clinic_id IN (SELECT clinic_id FROM payfac_clinics_ever_now)
  GROUP BY 1
),

tag_clinics_payfac_asof_month AS (
  SELECT
    t.load_month,
    COUNT(DISTINCT t.clinic_id)::NUMBER AS tag_clinics_payfac_asof_month_cnt
  FROM tag_clinics_month t
  JOIN months m
    ON m.load_month = t.load_month
  JOIN payfac_tx p
    ON p.clinic_id = t.clinic_id
   AND p.tx_date <= m.month_end
  GROUP BY 1
),

tag_clinics_dropped_vs_prev AS (
  SELECT
    m.load_month,
    COUNT(DISTINCT prev.clinic_id)::NUMBER AS tag_clinics_dropped_vs_prev_cnt
  FROM months m
  LEFT JOIN tag_clinics_month prev
    ON prev.load_month = DATEADD('month', -1, m.load_month)
  LEFT JOIN tag_clinics_month curr
    ON curr.load_month = m.load_month
   AND curr.clinic_id = prev.clinic_id
  WHERE prev.clinic_id IS NOT NULL
    AND curr.clinic_id IS NULL
  GROUP BY 1
),

out AS (
  SELECT
    'by_month'::TEXT AS section,
    m.load_month,
    m.month_end,
    m.loads_cnt,
    tc.tag_clinics_cnt,
    COALESCE(d.tag_clinics_dropped_vs_prev_cnt, 0)::NUMBER AS tag_clinics_dropped_vs_prev_cnt,
    COALESCE(pn.tag_clinics_payfac_ever_now_cnt, 0)::NUMBER AS tag_clinics_payfac_ever_now_cnt,
    COALESCE(pa.tag_clinics_payfac_asof_month_cnt, 0)::NUMBER AS tag_clinics_payfac_asof_month_cnt,
    GREATEST(tag_clinics_payfac_ever_now_cnt - tag_clinics_payfac_asof_month_cnt, 0)::NUMBER AS tag_clinics_payfac_future_cnt,
    GREATEST(tc.tag_clinics_cnt - tag_clinics_payfac_ever_now_cnt, 0)::NUMBER AS tag_clinics_payfac_never_cnt,
    ROUND(100 * tag_clinics_payfac_ever_now_cnt / NULLIF(tc.tag_clinics_cnt, 0), 4) AS pct_tag_clinics_payfac_ever_now,
    ROUND(100 * tag_clinics_payfac_asof_month_cnt / NULLIF(tc.tag_clinics_cnt, 0), 4) AS pct_tag_clinics_payfac_asof_month,
    ROUND(100 * tag_clinics_payfac_future_cnt / NULLIF(tc.tag_clinics_cnt, 0), 4) AS pct_tag_clinics_payfac_future,
    ROUND(100 * tag_clinics_payfac_never_cnt / NULLIF(tc.tag_clinics_cnt, 0), 4) AS pct_tag_clinics_payfac_never,
    m.max_load_date,
    m.max_load_inserted_at,
    m.is_partial_month
  FROM months m
  JOIN tag_clinics_cnt tc
    ON tc.load_month = m.load_month
  LEFT JOIN tag_clinics_dropped_vs_prev d
    ON d.load_month = m.load_month
  LEFT JOIN tag_clinics_payfac_ever_now pn
    ON pn.load_month = m.load_month
  LEFT JOIN tag_clinics_payfac_asof_month pa
    ON pa.load_month = m.load_month
)

SELECT *
FROM out
ORDER BY load_month
;

