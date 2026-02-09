-- diagnostics__tag_signup_interest_potential__monthly_v1.sql
-- Categoria: diagnostics
-- Descrição: Potencial desperdiçado — pool de clínicas com interesse em POS no signup vs cobertura via TAG (mensal)
--
-- Pool (cumulativo até o fim do mês):
-- - clínicas com INTEREST_CATEGORY contendo "Maquininha"
-- - clinic_creation_date (signup) <= month_end
--
-- "Observado na TAG no mês":
-- - clínica aparece em >=1 linha de DLT_DATA.TAG.RECEIVABLES_AGENDA em algum load do mês (inserted_at do load no mês)
--
-- Observação:
-- - este diagnóstico mede "cobertura de monitoramento", não causalidade.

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
    DATE_TRUNC('month', load_month) AS month_start,
    LAST_DAY(load_month) AS month_end,
    COUNT(DISTINCT load_id)::NUMBER AS loads_cnt,
    MAX(load_date) AS max_load_date,
    MAX(load_inserted_at) AS max_load_inserted_at,
    IFF(MAX(load_date) < LAST_DAY(load_month), 1, 0)::NUMBER AS is_partial_month
  FROM tag_loads
  GROUP BY 1,2,3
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

clinics_interest AS (
  SELECT
    clinic_id,
    clinic_creation_date,
    interest_category
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
  WHERE clinic_id IS NOT NULL
    AND clinic_creation_date IS NOT NULL
    AND interest_category ILIKE '%Maquininha%'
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

    COUNT(DISTINCT c.clinic_id)::NUMBER AS signup_interest_pool_cnt,
    COUNT(DISTINCT IFF(c.clinic_creation_date BETWEEN m.month_start AND m.month_end, c.clinic_id, NULL))::NUMBER
      AS signup_interest_new_cnt,
    COUNT(DISTINCT IFF(t.clinic_id IS NOT NULL, c.clinic_id, NULL))::NUMBER AS signup_interest_seen_in_tag_cnt,
    ROUND(100 * signup_interest_seen_in_tag_cnt / NULLIF(signup_interest_pool_cnt, 0), 4) AS pct_signup_interest_seen_in_tag
  FROM months m
  LEFT JOIN clinics_interest c
    ON c.clinic_creation_date <= m.month_end
  LEFT JOIN tag_clinics_month t
    ON t.load_month = m.load_month
   AND t.clinic_id = c.clinic_id
  GROUP BY 1,2,3,4,5,6,7
)

SELECT *
FROM out
ORDER BY load_month
;

