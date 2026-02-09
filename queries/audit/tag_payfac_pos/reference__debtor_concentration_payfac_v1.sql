-- reference__debtor_concentration_payfac_v1.sql
-- Categoria: reference
-- Descrição: Concentração de debtors no latest load (recorte Payfac)
-- Promovido de: scratchpad.sql (BEGIN_EDA_DLT_TAG_DEBTOR_CONCENTRATION_LATEST_PAYFAC_V1)
-- Referência: docs/eda/tag_payfac_pos/notes/2026-01-29__DLT_TAG__consolidado.md (TEMA 4)

/* Objetivo:
   - Responder: há dominância forte de poucos debtors (credenciadoras) no recorte Payfac?
   - Reportar top debtors por:
     - contagem de `unique_id` no latest (proxy URs ativas/retornadas)
     - contagem de linhas (proxy de posições)

   Resultado esperado:
   - Top 4 debtors concentram ~87% das unique_ids
   - Capim (40634135000123): ~27%
   - Stone (16501555000157): ~23%
   - Pagar.me (18727053000174): ~23%
   - PagSeguro (08561701000101): ~14%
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
  SELECT *
  FROM loads_agenda
  QUALIFY ROW_NUMBER() OVER (ORDER BY inserted_at DESC) <= (SELECT last_k_loads FROM params)
),
latest AS (
  SELECT load_id AS latest_load_id, inserted_at AS latest_inserted_at
  FROM load_window
  QUALIFY ROW_NUMBER() OVER (ORDER BY inserted_at DESC) = 1
),

payfac_clinics_ever AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
),

latest_rows AS (
  SELECT
    a.*
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA a
  WHERE a._dlt_load_id = (SELECT latest_load_id FROM latest)
    AND a.clinic_id IN (SELECT clinic_id FROM payfac_clinics_ever)
),

by_debtor AS (
  SELECT
    'by_debtor'::TEXT AS section,
    (SELECT latest_inserted_at FROM latest) AS asof_inserted_at,
    debtor::TEXT AS debtor,
    COUNT(*)::NUMBER AS rows_cnt,
    COUNT(DISTINCT unique_id)::NUMBER AS unique_ids_cnt
  FROM latest_rows
  WHERE debtor IS NOT NULL
  GROUP BY 1,2,3
),

top_debtor AS (
  SELECT
    'top_debtor'::TEXT AS section,
    asof_inserted_at,
    debtor,
    rows_cnt,
    unique_ids_cnt,
    ROUND(100 * rows_cnt / NULLIF(SUM(rows_cnt) OVER (),0), 4) AS pct_rows,
    ROUND(100 * unique_ids_cnt / NULLIF(SUM(unique_ids_cnt) OVER (),0), 4) AS pct_unique_ids,
    NULL::VARIANT AS details
  FROM by_debtor
  QUALIFY ROW_NUMBER() OVER (ORDER BY unique_ids_cnt DESC) <= 30
),

summary_concentration AS (
  SELECT
    'summary_concentration'::TEXT AS section,
    (SELECT latest_inserted_at FROM latest) AS asof_inserted_at,
    NULL::TEXT AS debtor,
    SUM(rows_cnt)::NUMBER AS rows_cnt,
    SUM(unique_ids_cnt)::NUMBER AS unique_ids_cnt,
    NULL::FLOAT AS pct_rows,
    NULL::FLOAT AS pct_unique_ids,
    OBJECT_CONSTRUCT('distinct_debtors_cnt', COUNT(DISTINCT debtor)) AS details
  FROM by_debtor
),

out AS (
  SELECT * FROM summary_concentration
  UNION ALL
  SELECT * FROM top_debtor
)

SELECT *
FROM out
ORDER BY
  section,
  unique_ids_cnt DESC NULLS LAST
;
