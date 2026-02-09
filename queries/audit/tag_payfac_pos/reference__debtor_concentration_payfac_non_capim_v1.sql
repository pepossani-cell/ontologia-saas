-- reference__debtor_concentration_payfac_non_capim_v1.sql
-- Categoria: reference
-- Descrição: Concentração de debtors NÃO-Capim no latest load (recorte Payfac)
-- Referência: eda/tag_payfac_pos/notes/2026-01-29__DLT_TAG__consolidado.md (TEMA 4)
-- Motivação:
-- - No material executivo, queremos explicitar “concorrentes mais diretos observáveis”
--   via TAG no recorte Payfac. Para isso, removemos o debtor “Capim” do ranking.
--
-- Nota de interpretação:
-- - Isto mede “o que o load latest retornou” (registro observado), não o universo total.
-- - Ausência de um debtor aqui NÃO implica ausência do fenômeno (cobertura/horizonte/miopia).

WITH
params AS (
  SELECT
    12::NUMBER AS last_k_loads,
    '40634135000123'::TEXT AS capim_debtor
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
    AND a.debtor IS NOT NULL
    AND a.debtor::TEXT <> (SELECT capim_debtor FROM params)
),

by_debtor AS (
  SELECT
    'by_debtor_non_capim'::TEXT AS section,
    (SELECT latest_inserted_at FROM latest) AS asof_inserted_at,
    debtor::TEXT AS debtor,
    COUNT(*)::NUMBER AS rows_cnt,
    COUNT(DISTINCT unique_id)::NUMBER AS unique_ids_cnt
  FROM latest_rows
  GROUP BY 1,2,3
),

top_debtor AS (
  SELECT
    'top_debtor_non_capim'::TEXT AS section,
    asof_inserted_at,
    debtor,
    rows_cnt,
    unique_ids_cnt,
    ROUND(100 * rows_cnt / NULLIF(SUM(rows_cnt) OVER (),0), 4) AS pct_rows_within_non_capim,
    ROUND(100 * unique_ids_cnt / NULLIF(SUM(unique_ids_cnt) OVER (),0), 4) AS pct_unique_ids_within_non_capim,
    NULL::VARIANT AS details
  FROM by_debtor
  QUALIFY ROW_NUMBER() OVER (ORDER BY unique_ids_cnt DESC) <= 30
),

summary_concentration AS (
  SELECT
    'summary_concentration_non_capim'::TEXT AS section,
    (SELECT latest_inserted_at FROM latest) AS asof_inserted_at,
    NULL::TEXT AS debtor,
    SUM(rows_cnt)::NUMBER AS rows_cnt,
    SUM(unique_ids_cnt)::NUMBER AS unique_ids_cnt,
    NULL::FLOAT AS pct_rows_within_non_capim,
    NULL::FLOAT AS pct_unique_ids_within_non_capim,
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

