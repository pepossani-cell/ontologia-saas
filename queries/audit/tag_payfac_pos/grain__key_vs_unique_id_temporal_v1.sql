-- grain__key_vs_unique_id_temporal_v1.sql
-- Categoria: grain
-- Descrição: Diagnóstico KEY vs UNIQUE_ID e comportamento temporal
-- Promovido de: scratchpad.sql (BEGIN_EDA_DLT_TAG_AGENDA_KEY_VS_UNIQUEID_TEMPORAL_V1)
-- Referência: docs/eda/tag_payfac_pos/notes/2026-01-29__DLT_TAG__consolidado.md (TEMA 2)

/* Objetivo:
   - Investigar a entidade `DLT_DATA.TAG.RECEIVABLES_AGENDA` e seu comportamento temporal.
   - Medir:
     - % key == unique_id (global e por execução)
     - estabilidade de KEY e UNIQUE_ID entre execuções (_DLT_LOAD_ID)
     - checar se algum identificador "migra" (ex.: unique_id com >1 key, ou vice-versa)

   Conclusão esperada:
   - unique_id → key: ~0% multi-mapping (estável)
   - key → unique_id: ~20% multi-mapping (key "drifta")
*/

WITH
params AS (
  SELECT
    12::NUMBER AS last_k_loads
),

loads AS (
  SELECT
    load_id,
    inserted_at,
    status,
    schema_name
  FROM DLT_DATA.TAG._DLT_LOADS
),

agenda_load_ids AS (
  SELECT DISTINCT _dlt_load_id AS load_id
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA
  WHERE _dlt_load_id IS NOT NULL
),

loads_agenda AS (
  SELECT
    l.load_id,
    l.inserted_at,
    l.status,
    l.schema_name
  FROM loads l
  JOIN agenda_load_ids a
    ON a.load_id = l.load_id
),

latest_loads AS (
  SELECT
    l.load_id,
    l.inserted_at,
    l.status
  FROM loads_agenda l
  QUALIFY ROW_NUMBER() OVER (ORDER BY l.inserted_at DESC) <= (SELECT last_k_loads FROM params)
),

agenda AS (
  SELECT
    a._dlt_load_id,
    a._dlt_id,
    a.key,
    a.unique_id,
    a.clinic_id,
    a.payment_scheme,
    a.debtor,
    a.expected_settlement_date,
    a.total_amount,
    a.settled_amount,
    a.last_updated
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA a
  WHERE a.clinic_id IS NOT NULL
),

agenda_latest AS (
  SELECT
    a.*,
    l.inserted_at AS load_inserted_at,
    l.status AS load_status
  FROM agenda a
  JOIN latest_loads l
    ON l.load_id = a._dlt_load_id
),

/* ---------------------------- 1) Por execução ---------------------------- */
by_load AS (
  SELECT
    'by_load'::TEXT AS section,
    a._dlt_load_id,
    MIN(a.load_inserted_at) AS load_inserted_at,
    COUNT(*)::NUMBER AS rows_cnt,
    COUNT(DISTINCT a._dlt_id)::NUMBER AS distinct_dlt_id,
    COUNT(DISTINCT a.key)::NUMBER AS distinct_key,
    COUNT(DISTINCT a.unique_id)::NUMBER AS distinct_unique_id,
    COUNT(DISTINCT (a.clinic_id::TEXT || '|' || a.payment_scheme || '|' || a.debtor || '|' || a.expected_settlement_date::TEXT))::NUMBER
      AS distinct_ur_proxy,
    ROUND(100 * COUNT_IF(a.key IS NOT NULL AND a.unique_id IS NOT NULL AND a.key = a.unique_id) / NULLIF(COUNT(*),0), 4) AS pct_key_eq_unique_id,
    ROUND(100 * COUNT_IF(a.total_amount > 0) / NULLIF(COUNT(*),0), 4) AS pct_total_amount_gt0,
    ROUND(100 * COUNT_IF(a.settled_amount > 0) / NULLIF(COUNT(*),0), 4) AS pct_settled_amount_gt0,
    NULL::TEXT AS id_kind,
    NULL::NUMBER AS ids_cnt,
    NULL::NUMBER AS ids_with_multi_mapping_cnt,
    NULL::FLOAT AS pct_ids_with_multi_mapping,
    NULL::TEXT AS example_id,
    NULL::NUMBER AS example_distinct_other_id_cnt
  FROM agenda_latest a
  GROUP BY 1,2
),

/* -------- 2) Estabilidade: UNIQUE_ID -> quantos KEYs? (últimos K loads) ---- */
unique_to_key AS (
  SELECT
    unique_id,
    COUNT(DISTINCT key)::NUMBER AS distinct_keys_cnt
  FROM agenda_latest
  WHERE unique_id IS NOT NULL
  GROUP BY 1
),
unique_to_key_summary AS (
  SELECT
    'id_stability'::TEXT AS section,
    NULL::TEXT AS _dlt_load_id,
    NULL::TIMESTAMP_TZ AS load_inserted_at,
    NULL::NUMBER AS rows_cnt,
    NULL::NUMBER AS distinct_dlt_id,
    NULL::NUMBER AS distinct_key,
    NULL::NUMBER AS distinct_unique_id,
    NULL::NUMBER AS distinct_ur_proxy,
    NULL::FLOAT AS pct_key_eq_unique_id,
    NULL::FLOAT AS pct_total_amount_gt0,
    NULL::FLOAT AS pct_settled_amount_gt0,
    'unique_id→key'::TEXT AS id_kind,
    COUNT(*)::NUMBER AS ids_cnt,
    COUNT_IF(distinct_keys_cnt >= 2)::NUMBER AS ids_with_multi_mapping_cnt,
    ROUND(100 * COUNT_IF(distinct_keys_cnt >= 2) / NULLIF(COUNT(*),0), 6) AS pct_ids_with_multi_mapping,
    NULL::TEXT AS example_id,
    NULL::NUMBER AS example_distinct_other_id_cnt
  FROM unique_to_key
),
examples_unique_to_multi_key AS (
  SELECT
    'id_stability_examples'::TEXT AS section,
    NULL::TEXT AS _dlt_load_id,
    NULL::TIMESTAMP_TZ AS load_inserted_at,
    NULL::NUMBER AS rows_cnt,
    NULL::NUMBER AS distinct_dlt_id,
    NULL::NUMBER AS distinct_key,
    NULL::NUMBER AS distinct_unique_id,
    NULL::NUMBER AS distinct_ur_proxy,
    NULL::FLOAT AS pct_key_eq_unique_id,
    NULL::FLOAT AS pct_total_amount_gt0,
    NULL::FLOAT AS pct_settled_amount_gt0,
    'unique_id→key'::TEXT AS id_kind,
    NULL::NUMBER AS ids_cnt,
    NULL::NUMBER AS ids_with_multi_mapping_cnt,
    NULL::FLOAT AS pct_ids_with_multi_mapping,
    unique_id::TEXT AS example_id,
    distinct_keys_cnt::NUMBER AS example_distinct_other_id_cnt
  FROM unique_to_key
  WHERE distinct_keys_cnt >= 2
  QUALIFY ROW_NUMBER() OVER (ORDER BY distinct_keys_cnt DESC, unique_id) <= 20
),

/* -------- 3) Estabilidade: KEY -> quantos UNIQUE_IDs? (últimos K loads) ---- */
key_to_unique AS (
  SELECT
    key,
    COUNT(DISTINCT unique_id)::NUMBER AS distinct_unique_cnt
  FROM agenda_latest
  WHERE key IS NOT NULL
  GROUP BY 1
),
key_to_unique_summary AS (
  SELECT
    'id_stability'::TEXT AS section,
    NULL::TEXT AS _dlt_load_id,
    NULL::TIMESTAMP_TZ AS load_inserted_at,
    NULL::NUMBER AS rows_cnt,
    NULL::NUMBER AS distinct_dlt_id,
    NULL::NUMBER AS distinct_key,
    NULL::NUMBER AS distinct_unique_id,
    NULL::NUMBER AS distinct_ur_proxy,
    NULL::FLOAT AS pct_key_eq_unique_id,
    NULL::FLOAT AS pct_total_amount_gt0,
    NULL::FLOAT AS pct_settled_amount_gt0,
    'key→unique_id'::TEXT AS id_kind,
    COUNT(*)::NUMBER AS ids_cnt,
    COUNT_IF(distinct_unique_cnt >= 2)::NUMBER AS ids_with_multi_mapping_cnt,
    ROUND(100 * COUNT_IF(distinct_unique_cnt >= 2) / NULLIF(COUNT(*),0), 6) AS pct_ids_with_multi_mapping,
    NULL::TEXT AS example_id,
    NULL::NUMBER AS example_distinct_other_id_cnt
  FROM key_to_unique
),
examples_key_to_multi_unique AS (
  SELECT
    'id_stability_examples'::TEXT AS section,
    NULL::TEXT AS _dlt_load_id,
    NULL::TIMESTAMP_TZ AS load_inserted_at,
    NULL::NUMBER AS rows_cnt,
    NULL::NUMBER AS distinct_dlt_id,
    NULL::NUMBER AS distinct_key,
    NULL::NUMBER AS distinct_unique_id,
    NULL::NUMBER AS distinct_ur_proxy,
    NULL::FLOAT AS pct_key_eq_unique_id,
    NULL::FLOAT AS pct_total_amount_gt0,
    NULL::FLOAT AS pct_settled_amount_gt0,
    'key→unique_id'::TEXT AS id_kind,
    NULL::NUMBER AS ids_cnt,
    NULL::NUMBER AS ids_with_multi_mapping_cnt,
    NULL::FLOAT AS pct_ids_with_multi_mapping,
    key::TEXT AS example_id,
    distinct_unique_cnt::NUMBER AS example_distinct_other_id_cnt
  FROM key_to_unique
  WHERE distinct_unique_cnt >= 2
  QUALIFY ROW_NUMBER() OVER (ORDER BY distinct_unique_cnt DESC, key) <= 20
),

out AS (
  SELECT * FROM by_load
  UNION ALL
  SELECT * FROM unique_to_key_summary
  UNION ALL
  SELECT * FROM key_to_unique_summary
  UNION ALL
  SELECT * FROM examples_unique_to_multi_key
  UNION ALL
  SELECT * FROM examples_key_to_multi_unique
)
SELECT *
FROM out
ORDER BY
  section,
  load_inserted_at DESC NULLS LAST,
  _dlt_load_id DESC NULLS LAST,
  id_kind,
  example_distinct_other_id_cnt DESC NULLS LAST,
  rows_cnt DESC NULLS LAST
;
