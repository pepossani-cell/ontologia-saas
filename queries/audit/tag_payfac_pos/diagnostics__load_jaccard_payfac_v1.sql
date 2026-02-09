-- diagnostics__load_jaccard_payfac_v1.sql
-- Categoria: diagnostics
-- Descrição: Métrica Jaccard de sobreposição entre loads consecutivos (recorte Payfac)
-- Promovido de: scratchpad.sql (BEGIN_EDA_DLT_TAG_LOAD_OVERLAP_JACCARD_PAYFAC_V1)
-- Referência: docs/eda/tag_payfac_pos/notes/2026-01-29__DLT_TAG__consolidado.md (TEMA 3)

/* Objetivo:
   - Medir a "mudança de escopo" entre loads consecutivos usando o índice de Jaccard.
   - Jaccard(A, B) = |A ∩ B| / |A ∪ B|
   - Recorte: apenas clínicas Payfac (ever).

   Interpretação:
   - Jaccard alto (>90%): conjuntos estáveis entre loads
   - Jaccard baixo (<50%): mudança significativa de escopo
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

payfac_clinics_ever AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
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
  WHERE a.clinic_id IN (SELECT clinic_id FROM payfac_clinics_ever)
),

by_load AS (
  SELECT
    load_rank_asc,
    load_id,
    inserted_at,
    COUNT(DISTINCT clinic_id)::NUMBER AS clinics_cnt,
    COUNT(DISTINCT unique_id)::NUMBER AS unique_ids_cnt
  FROM panel
  GROUP BY 1,2,3
),

pair_stats AS (
  SELECT
    a.load_rank_asc AS load_rank_prev,
    b.load_rank_asc AS load_rank_curr,
    a.inserted_at AS inserted_at_prev,
    b.inserted_at AS inserted_at_curr,
    a.clinics_cnt AS clinics_prev,
    b.clinics_cnt AS clinics_curr,
    a.unique_ids_cnt AS unique_ids_prev,
    b.unique_ids_cnt AS unique_ids_curr,
    (SELECT COUNT(DISTINCT p1.clinic_id)
     FROM panel p1
     JOIN panel p2
       ON p2.load_rank_asc = b.load_rank_asc
      AND p1.load_rank_asc = a.load_rank_asc
      AND p1.clinic_id = p2.clinic_id
    )::NUMBER AS clinics_intersection,
    (SELECT COUNT(DISTINCT p1.unique_id)
     FROM panel p1
     JOIN panel p2
       ON p2.load_rank_asc = b.load_rank_asc
      AND p1.load_rank_asc = a.load_rank_asc
      AND p1.unique_id = p2.unique_id
    )::NUMBER AS unique_ids_intersection
  FROM by_load a
  JOIN by_load b
    ON b.load_rank_asc = a.load_rank_asc + 1
),

out AS (
  SELECT
    'pair_payfac'::TEXT AS section,
    load_rank_prev,
    load_rank_curr,
    inserted_at_prev,
    inserted_at_curr,
    clinics_prev,
    clinics_curr,
    clinics_intersection,
    ROUND(100 * clinics_intersection / NULLIF((clinics_prev + clinics_curr - clinics_intersection),0), 4) AS clinics_jaccard_pct,
    unique_ids_prev,
    unique_ids_curr,
    unique_ids_intersection,
    ROUND(100 * unique_ids_intersection / NULLIF((unique_ids_prev + unique_ids_curr - unique_ids_intersection),0), 4) AS unique_ids_jaccard_pct
  FROM pair_stats
)

SELECT *
FROM out
ORDER BY load_rank_prev
;
