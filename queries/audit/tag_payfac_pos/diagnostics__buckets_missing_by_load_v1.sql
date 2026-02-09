-- diagnostics__buckets_missing_by_load_v1.sql
-- Categoria: diagnostics
-- Descrição: Buckets "missing" e "some e volta" por load (clinic_id e unique_id)
-- Promovido de: scratchpad.sql (BEGIN_EDA_DLT_TAG_BUCKETS_MISSING_SOMEVOLTA_BY_LOAD_V1)
-- Referência: docs/eda/tag_payfac_pos/notes/2026-01-29__DLT_TAG__consolidado.md (TEMA 5)

/* Objetivo:
   - Ter clareza de como os buckets se comportam POR LOAD, para clinic_id e unique_id:
     - missing_in_latest: presente no load X, ausente no latest
     - some_e_volta: tem lacunas (gaps) dentro da janela

   Interpretação:
   - Loads antigos com alto missing = mudança de escopo do pipeline
   - Some e volta diminuindo = pipeline "amadurecendo"
*/

WITH
params AS (
  SELECT 12::NUMBER AS last_k_loads
),
agenda_load_ids AS (
  SELECT DISTINCT _dlt_load_id AS load_id
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA
  WHERE _dlt_load_id IS NOT NULL
),
loads_agenda AS (
  SELECT l.load_id, l.inserted_at
  FROM DLT_DATA.TAG._DLT_LOADS l
  JOIN agenda_load_ids a
    ON a.load_id = l.load_id
),
load_window AS (
  SELECT
    load_id,
    inserted_at,
    ROW_NUMBER() OVER (ORDER BY inserted_at ASC) AS load_rank_asc
  FROM (
    SELECT *
    FROM loads_agenda
    QUALIFY ROW_NUMBER() OVER (ORDER BY inserted_at DESC) <= (SELECT last_k_loads FROM params)
  )
),
latest AS (
  SELECT load_id AS latest_load_id, inserted_at AS latest_inserted_at
  FROM load_window
  QUALIFY ROW_NUMBER() OVER (ORDER BY inserted_at DESC) = 1
),

panel AS (
  SELECT
    w.load_rank_asc,
    w.load_id,
    w.inserted_at,
    a.clinic_id,
    a.unique_id
  FROM load_window w
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA a
    ON a._dlt_load_id = w.load_id
),

clinics_latest AS (
  SELECT DISTINCT clinic_id
  FROM panel
  WHERE load_id = (SELECT latest_load_id FROM latest)
    AND clinic_id IS NOT NULL
),
unique_latest AS (
  SELECT DISTINCT unique_id
  FROM panel
  WHERE load_id = (SELECT latest_load_id FROM latest)
    AND unique_id IS NOT NULL
),

per_clinic AS (
  SELECT
    clinic_id,
    MIN(load_rank_asc) AS first_rank,
    MAX(load_rank_asc) AS last_rank,
    COUNT(DISTINCT load_id)::NUMBER AS present_loads_cnt,
    (MAX(load_rank_asc) - MIN(load_rank_asc) + 1 - COUNT(DISTINCT load_id))::NUMBER AS gap_loads_cnt_between_first_last
  FROM panel
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),
per_unique AS (
  SELECT
    unique_id,
    MIN(load_rank_asc) AS first_rank,
    MAX(load_rank_asc) AS last_rank,
    COUNT(DISTINCT load_id)::NUMBER AS present_loads_cnt,
    (MAX(load_rank_asc) - MIN(load_rank_asc) + 1 - COUNT(DISTINCT load_id))::NUMBER AS gap_loads_cnt_between_first_last
  FROM panel
  WHERE unique_id IS NOT NULL
  GROUP BY 1
),

clinic_flags AS (
  SELECT
    clinic_id,
    IFF(clinic_id IN (SELECT clinic_id FROM clinics_latest), 0, 1)::NUMBER AS is_missing_in_latest,
    IFF(gap_loads_cnt_between_first_last > 0, 1, 0)::NUMBER AS is_some_e_volta
  FROM per_clinic
),
unique_flags AS (
  SELECT
    unique_id,
    IFF(unique_id IN (SELECT unique_id FROM unique_latest), 0, 1)::NUMBER AS is_missing_in_latest,
    IFF(gap_loads_cnt_between_first_last > 0, 1, 0)::NUMBER AS is_some_e_volta
  FROM per_unique
),

by_load AS (
  SELECT
    'by_load'::TEXT AS section,
    p.load_rank_asc,
    p.load_id,
    p.inserted_at,
    COUNT(DISTINCT p.clinic_id)::NUMBER AS clinics_cnt,
    COUNT(DISTINCT IFF(cf.is_missing_in_latest = 1, p.clinic_id, NULL))::NUMBER AS clinics_missing_in_latest_cnt,
    ROUND(100 * clinics_missing_in_latest_cnt / NULLIF(clinics_cnt,0), 4) AS clinics_missing_in_latest_pct,
    COUNT(DISTINCT IFF(cf.is_some_e_volta = 1, p.clinic_id, NULL))::NUMBER AS clinics_some_e_volta_cnt,
    ROUND(100 * clinics_some_e_volta_cnt / NULLIF(clinics_cnt,0), 4) AS clinics_some_e_volta_pct,
    COUNT(DISTINCT p.unique_id)::NUMBER AS unique_ids_cnt,
    COUNT(DISTINCT IFF(uf.is_missing_in_latest = 1, p.unique_id, NULL))::NUMBER AS unique_ids_missing_in_latest_cnt,
    ROUND(100 * unique_ids_missing_in_latest_cnt / NULLIF(unique_ids_cnt,0), 4) AS unique_ids_missing_in_latest_pct,
    COUNT(DISTINCT IFF(uf.is_some_e_volta = 1, p.unique_id, NULL))::NUMBER AS unique_ids_some_e_volta_cnt,
    ROUND(100 * unique_ids_some_e_volta_cnt / NULLIF(unique_ids_cnt,0), 4) AS unique_ids_some_e_volta_pct
  FROM panel p
  LEFT JOIN clinic_flags cf
    ON cf.clinic_id = p.clinic_id
  LEFT JOIN unique_flags uf
    ON uf.unique_id = p.unique_id
  GROUP BY 1,2,3,4
),

out AS (
  SELECT * FROM by_load
)

SELECT *
FROM out
ORDER BY load_rank_asc
;
