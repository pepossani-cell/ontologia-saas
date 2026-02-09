-- grain__agenda_unique_id_v1.sql
-- Categoria: grain
-- Descrição: Validação do grão do RECEIVABLES_AGENDA e estabilidade do UNIQUE_ID
-- Promovido de: scratchpad.sql (BEGIN_EDA_DLT_TAG_AGENDA_GRAIN_AND_UNIQUE_ID_V1)
-- Referência: docs/eda/tag_payfac_pos/notes/2026-01-29__DLT_TAG__consolidado.md (TEMA 2)

/* Objetivo:
   - Testar se o grão de DLT_DATA.TAG.RECEIVABLES_AGENDA é compatível com UR:
     (lojista × arranjo × credenciadora × data prevista de liquidação).
   - Investigar se UNIQUE_ID se mantém estável entre execuções (_DLT_LOAD_ID).

   Estratégia:
   - "Load" = _DLT_LOAD_ID (string), com metadados em DLT_DATA.TAG._DLT_LOADS (INSERTED_AT).
   - Verificar unicidade:
     - UNIQUE_ID por load
     - chave-proxy UR por load: (clinic_id, payment_scheme, debtor, expected_settlement_date)
   - Verificar estabilidade:
     - mesmo UNIQUE_ID aparece em quantos loads?
     - quando aparece em múltiplos loads, mudam campos relevantes?
*/

WITH
loads AS (
  SELECT
    load_id,
    inserted_at
  FROM DLT_DATA.TAG._DLT_LOADS
  WHERE schema_name = 'tag'
),

agenda AS (
  SELECT
    a._dlt_load_id,
    a._dlt_id,
    a.clinic_id,
    a.payment_scheme,
    a.debtor,
    a.expected_settlement_date,
    a.unique_id,
    a.key,
    a.reference,
    a.total_amount,
    a.settled_amount,
    a.last_updated
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA a
  WHERE a.clinic_id IS NOT NULL
),

agenda_enriched AS (
  SELECT
    a.*,
    l.inserted_at AS load_inserted_at
  FROM agenda a
  LEFT JOIN loads l
    ON l.load_id = a._dlt_load_id
),

latest_load AS (
  SELECT MAX(_dlt_load_id) AS latest_load_id
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA
),

by_load_uniqueness AS (
  SELECT
    'by_load_uniqueness'::TEXT AS section,
    _dlt_load_id,
    MIN(load_inserted_at) AS load_inserted_at,
    COUNT(*)::NUMBER AS rows_cnt,
    COUNT(DISTINCT unique_id)::NUMBER AS distinct_unique_id,
    COUNT(DISTINCT _dlt_id)::NUMBER AS distinct_dlt_id,
    COUNT(DISTINCT (clinic_id::TEXT || '|' || payment_scheme || '|' || debtor || '|' || expected_settlement_date::TEXT))::NUMBER
      AS distinct_ur_proxy,
    ROUND(100 * (1 - (COUNT(DISTINCT unique_id) / NULLIF(COUNT(*),0))), 4) AS pct_rows_collide_unique_id,
    ROUND(100 * (1 - (COUNT(DISTINCT (clinic_id::TEXT || '|' || payment_scheme || '|' || debtor || '|' || expected_settlement_date::TEXT))
                      / NULLIF(COUNT(*),0))), 4) AS pct_rows_collide_ur_proxy,
    NULL::NUMBER AS unique_id_loads_cnt,
    NULL::TEXT AS example_unique_id,
    NULL::NUMBER AS example_clinic_id
  FROM agenda_enriched
  GROUP BY 1,2
),

unique_id_reuse_distribution AS (
  WITH u AS (
    SELECT
      unique_id,
      COUNT(DISTINCT _dlt_load_id)::NUMBER AS loads_cnt
    FROM agenda_enriched
    WHERE unique_id IS NOT NULL
    GROUP BY 1
  )
  SELECT
    'unique_id_reuse_distribution'::TEXT AS section,
    NULL::TEXT AS _dlt_load_id,
    NULL::TIMESTAMP_TZ AS load_inserted_at,
    COUNT(*)::NUMBER AS rows_cnt, /* n_unique_ids */
    NULL::NUMBER AS distinct_unique_id,
    NULL::NUMBER AS distinct_dlt_id,
    NULL::NUMBER AS distinct_ur_proxy,
    NULL::FLOAT AS pct_rows_collide_unique_id,
    NULL::FLOAT AS pct_rows_collide_ur_proxy,
    u.loads_cnt::NUMBER AS unique_id_loads_cnt,
    NULL::TEXT AS example_unique_id,
    NULL::NUMBER AS example_clinic_id
  FROM u
  GROUP BY u.loads_cnt
),

examples_unique_id_reused AS (
  SELECT
    'examples_unique_id_reused'::TEXT AS section,
    NULL::TEXT AS _dlt_load_id,
    NULL::TIMESTAMP_TZ AS load_inserted_at,
    NULL::NUMBER AS rows_cnt,
    NULL::NUMBER AS distinct_unique_id,
    NULL::NUMBER AS distinct_dlt_id,
    NULL::NUMBER AS distinct_ur_proxy,
    NULL::FLOAT AS pct_rows_collide_unique_id,
    NULL::FLOAT AS pct_rows_collide_ur_proxy,
    v.loads_cnt::NUMBER AS unique_id_loads_cnt,
    v.unique_id::TEXT AS example_unique_id,
    v.clinic_id::NUMBER AS example_clinic_id
  FROM (
    SELECT
      unique_id,
      MIN(clinic_id)::NUMBER AS clinic_id,
      COUNT(DISTINCT _dlt_load_id)::NUMBER AS loads_cnt
    FROM agenda_enriched
    WHERE unique_id IS NOT NULL
    GROUP BY 1
  ) v
  WHERE v.loads_cnt >= 2
  QUALIFY ROW_NUMBER() OVER (ORDER BY v.loads_cnt DESC, v.unique_id) <= 20
),

out AS (
  SELECT * FROM by_load_uniqueness
  UNION ALL
  SELECT * FROM unique_id_reuse_distribution
  UNION ALL
  SELECT * FROM examples_unique_id_reused
)
SELECT *
FROM out
ORDER BY
  section,
  load_inserted_at DESC NULLS LAST,
  _dlt_load_id DESC NULLS LAST,
  unique_id_loads_cnt DESC NULLS LAST,
  rows_cnt DESC NULLS LAST
;
