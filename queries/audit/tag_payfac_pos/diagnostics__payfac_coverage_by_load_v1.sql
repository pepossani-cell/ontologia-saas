-- diagnostics__payfac_coverage_by_load_v1.sql
-- Categoria: diagnostics
-- Descrição: Cobertura Payfac por load (total vs Payfac)
-- Promovido de: scratchpad.sql (BEGIN_EDA_DLT_TAG_PAYFAC_COVERAGE_BY_LOAD_V1)
-- Referência: docs/eda/tag_payfac_pos/notes/2026-01-29__DLT_TAG__consolidado.md (TEMA 5)

/* Objetivo:
   - Consolidar por load:
     - clínicas totais presentes no load
     - clínicas Payfac presentes no load (Payfac ever)
     - % Payfac sobre total
   - Importante para entender qual load antigo tem maior cobertura.

   Interpretação:
   - Loads recentes (nov+): ~100% Payfac (pipeline focado)
   - Loads antigos (out): 13-20% Payfac (escopo mais amplo)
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

payfac_clinics_ever AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
),

by_load AS (
  SELECT
    'by_load'::TEXT AS section,
    w.load_id,
    w.inserted_at,
    COUNT(DISTINCT a.clinic_id)::NUMBER AS clinics_total_cnt,
    COUNT(DISTINCT IFF(a.clinic_id IN (SELECT clinic_id FROM payfac_clinics_ever), a.clinic_id, NULL))::NUMBER AS clinics_payfac_cnt,
    ROUND(100 * clinics_payfac_cnt / NULLIF(clinics_total_cnt,0), 4) AS pct_payfac_of_total
  FROM load_window w
  LEFT JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA a
    ON a._dlt_load_id = w.load_id
  GROUP BY 1,2,3
),

out AS (
  SELECT * FROM by_load
)

SELECT *
FROM out
ORDER BY clinics_total_cnt DESC, inserted_at DESC
;
