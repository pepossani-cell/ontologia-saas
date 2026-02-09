-- healthcheck__dlt_pipeline_v1.sql
-- Categoria: healthcheck
-- Descrição: Catálogo e healthcheck do pipeline DLT TAG
-- Promovido de: scratchpad.sql (BEGIN_EDA_DLT_TAG_CATALOG_AND_HEALTHCHECK_V1)
-- Referência: docs/eda/tag_payfac_pos/notes/2026-01-29__DLT_TAG__consolidado.md (TEMA 5)

/* Objetivo:
   - Listar todas as tabelas disponíveis em DLT_DATA.TAG e suas colunas (via INFORMATION_SCHEMA).
   - Identificar quais tabelas possuem `_DLT_LOAD_ID` (timestamp/execução do pipeline).
   - Reproduzir e expandir o healthcheck do engenheiro:
     - clínicas que falharam na última execução (failed_agend_requests)
     - se essas clínicas já tiveram agenda processada no passado (receivables_agenda)

   Notas:
   - Este bloco é "meta/observabilidade" do pipeline TAG e é pré-requisito para interpretar
     corretamente "TAG ausente / só fora / distant" sem confundir com falha de carga.
*/

WITH
tables AS (
  SELECT
    'tables'::TEXT AS section,
    t.table_catalog,
    t.table_schema,
    t.table_name,
    t.table_type,
    t.created,
    t.last_altered,
    NULL::TEXT AS column_name,
    NULL::TEXT AS data_type,
    NULL::TEXT AS is_nullable,
    NULL::NUMBER AS ordinal_position,
    NULL::NUMBER AS has_dlt_load_id,
    NULL::VARIANT AS latest_failed_load_id,
    NULL::NUMBER AS failed_clinics_latest_run,
    NULL::NUMBER AS failed_clinics_latest_run_with_any_agenda_history
  FROM DLT_DATA.INFORMATION_SCHEMA.TABLES t
  WHERE t.table_schema = 'TAG'
),

columns AS (
  SELECT
    'columns'::TEXT AS section,
    c.table_catalog,
    c.table_schema,
    c.table_name,
    NULL::TEXT AS table_type,
    NULL::TIMESTAMP_LTZ AS created,
    NULL::TIMESTAMP_LTZ AS last_altered,
    c.column_name,
    c.data_type,
    c.is_nullable,
    c.ordinal_position,
    NULL::NUMBER AS has_dlt_load_id,
    NULL::VARIANT AS latest_failed_load_id,
    NULL::NUMBER AS failed_clinics_latest_run,
    NULL::NUMBER AS failed_clinics_latest_run_with_any_agenda_history
  FROM DLT_DATA.INFORMATION_SCHEMA.COLUMNS c
  WHERE c.table_schema = 'TAG'
),

has_dlt_load_id AS (
  SELECT
    'has_dlt_load_id'::TEXT AS section,
    c.table_catalog,
    c.table_schema,
    c.table_name,
    NULL::TEXT AS table_type,
    NULL::TIMESTAMP_LTZ AS created,
    NULL::TIMESTAMP_LTZ AS last_altered,
    NULL::TEXT AS column_name,
    NULL::TEXT AS data_type,
    NULL::TEXT AS is_nullable,
    NULL::NUMBER AS ordinal_position,
    MAX(IFF(UPPER(c.column_name) = '_DLT_LOAD_ID', 1, 0))::NUMBER AS has_dlt_load_id,
    NULL::VARIANT AS latest_failed_load_id,
    NULL::NUMBER AS failed_clinics_latest_run,
    NULL::NUMBER AS failed_clinics_latest_run_with_any_agenda_history
  FROM DLT_DATA.INFORMATION_SCHEMA.COLUMNS c
  WHERE c.table_schema = 'TAG'
  GROUP BY 1,2,3,4
),

latest_failed AS (
  SELECT
    MAX(_dlt_load_id) AS latest_failed_load_id
  FROM DLT_DATA.TAG.FAILED_AGEND_REQUESTS
),

clinicas_falhas AS (
  SELECT DISTINCT
    clinic_id
  FROM DLT_DATA.TAG.FAILED_AGEND_REQUESTS
  WHERE _dlt_load_id = (SELECT latest_failed_load_id FROM latest_failed)
),

clinicas_com_agenda_historica AS (
  SELECT DISTINCT
    clinic_id
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA
  WHERE clinic_id IS NOT NULL
),

failed_latest_summary AS (
  SELECT
    'failed_latest_summary'::TEXT AS section,
    'DLT_DATA'::TEXT AS table_catalog,
    'TAG'::TEXT AS table_schema,
    NULL::TEXT AS table_name,
    NULL::TEXT AS table_type,
    NULL::TIMESTAMP_LTZ AS created,
    NULL::TIMESTAMP_LTZ AS last_altered,
    NULL::TEXT AS column_name,
    NULL::TEXT AS data_type,
    NULL::TEXT AS is_nullable,
    NULL::NUMBER AS ordinal_position,
    NULL::NUMBER AS has_dlt_load_id,
    (SELECT latest_failed_load_id FROM latest_failed) AS latest_failed_load_id,
    (SELECT COUNT(*) FROM clinicas_falhas)::NUMBER AS failed_clinics_latest_run,
    (SELECT COUNT(*) FROM clinicas_falhas f
       JOIN clinicas_com_agenda_historica a
         ON a.clinic_id = f.clinic_id
    )::NUMBER AS failed_clinics_latest_run_with_any_agenda_history
),

out AS (
  SELECT * FROM failed_latest_summary
  UNION ALL
  SELECT * FROM has_dlt_load_id
  UNION ALL
  SELECT * FROM tables
  UNION ALL
  SELECT * FROM columns
)
SELECT *
FROM out
ORDER BY
  section,
  table_catalog,
  table_schema,
  table_name,
  ordinal_position
;
