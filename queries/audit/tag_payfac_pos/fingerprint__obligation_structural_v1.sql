-- fingerprint__obligation_structural_v1.sql
-- Categoria: fingerprint
-- Descrição: Fingerprint estrutural de obrigações e padrão de substituição
-- Promovido de: scratchpad.sql (BEGIN_EDA_DLT_TAG_OBLIGATION_FINGERPRINT_V4_V1)
-- Referência: docs/eda/tag_payfac_pos/notes/2026-01-29__DLT_TAG__consolidado.md (TEMA 3)

/* Objetivo:
   - Fingerprint estrutural (sem valores monetários dinâmicos) para identificar
     a "mesma obrigação" através de URs ao longo do tempo.
   - Fingerprint:
     clinic_id | payment_scheme | debtor | obligation_type | due_date

   Investigação:
   1. Quantos fingerprints aparecem em múltiplos unique_id na janela?
   2. Desses, quantos seguem o padrão de substituição (um unique_id sai, outro entra)?
   3. Para os casos de substituição, há mudança no expected_settlement_date da obrigação?

   Resultado esperado:
   - Multi-unique_id: ~20%
   - Padrão de substituição: ~1.5%
   - Mudança de expected_date na substituição: <1%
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
  SELECT load_id AS latest_load_id, inserted_at AS latest_inserted_at,
         (SELECT MAX(load_rank_asc) FROM load_window) AS latest_rank
  FROM load_window
  QUALIFY ROW_NUMBER() OVER (ORDER BY inserted_at DESC) = 1
),

agenda AS (
  SELECT
    a._dlt_load_id,
    w.inserted_at,
    w.load_rank_asc,
    a._dlt_id AS agenda_dlt_id,
    a.unique_id,
    a.clinic_id,
    a.payment_scheme,
    a.debtor
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA a
  JOIN load_window w
    ON w.load_id = a._dlt_load_id
  WHERE a._dlt_id IS NOT NULL
    AND a.unique_id IS NOT NULL
    AND a.clinic_id IS NOT NULL
),

obligations AS (
  SELECT
    o._dlt_parent_id AS agenda_dlt_id,
    o.due_date,
    o.obligation_type,
    o.expected_settlement_date AS obligation_expected_settlement_date
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS o
  WHERE o._dlt_parent_id IS NOT NULL
),

joined AS (
  SELECT
    a._dlt_load_id,
    a.inserted_at,
    a.load_rank_asc,
    a.unique_id,
    a.clinic_id,
    a.payment_scheme,
    a.debtor,
    o.due_date,
    o.obligation_type,
    o.obligation_expected_settlement_date,
    (a.clinic_id::TEXT || '|' || a.payment_scheme || '|' || a.debtor || '|' || 
     o.obligation_type || '|' || o.due_date::TEXT)::TEXT AS obligation_fp
  FROM agenda a
  JOIN obligations o
    ON o.agenda_dlt_id = a.agenda_dlt_id
),

/* Para cada fingerprint, identificar unique_ids, seus intervalos de presença e status */
per_fp_unique AS (
  SELECT
    obligation_fp,
    unique_id,
    MIN(load_rank_asc) AS first_load_rank,
    MAX(load_rank_asc) AS last_load_rank,
    MAX(IFF(load_rank_asc = (SELECT latest_rank FROM latest), 1, 0))::NUMBER AS is_in_latest
  FROM joined
  GROUP BY 1, 2
),

per_fp AS (
  SELECT
    obligation_fp,
    COUNT(DISTINCT unique_id)::NUMBER AS distinct_unique_ids_cnt,
    MAX(is_in_latest)::NUMBER AS any_in_latest,
    /* Padrão de substituição: tem algum unique_id in_latest E algum unique_id NOT in_latest */
    MAX(is_in_latest)::NUMBER AS has_uid_in_latest,
    MIN(is_in_latest)::NUMBER AS has_uid_not_in_latest_min,
    IFF(MAX(is_in_latest) = 1 AND MIN(is_in_latest) = 0, 1, 0)::NUMBER AS is_replacement_pattern
  FROM per_fp_unique
  GROUP BY 1
),

/* Para padrão de substituição, calcular se expected_settlement_date mudou */
replacement_details AS (
  SELECT
    pf.obligation_fp,
    pf.distinct_unique_ids_cnt,
    COUNT(DISTINCT j.obligation_expected_settlement_date)::NUMBER AS distinct_expected_dates_cnt
  FROM per_fp pf
  JOIN joined j
    ON j.obligation_fp = pf.obligation_fp
  WHERE pf.is_replacement_pattern = 1
  GROUP BY 1, 2
),

summary AS (
  SELECT
    'summary'::TEXT AS section,
    (SELECT latest_inserted_at FROM latest) AS asof_inserted_at,
    COUNT(*)::NUMBER AS fingerprints_cnt,
    ROUND(100 * COUNT_IF(distinct_unique_ids_cnt >= 2) / NULLIF(COUNT(*),0), 4) AS pct_fp_multi_unique,
    ROUND(100 * COUNT_IF(is_replacement_pattern = 1) / NULLIF(COUNT(*),0), 4) AS pct_fp_replacement_pattern,
    ROUND(100 * COUNT_IF(any_in_latest = 1) / NULLIF(COUNT(*),0), 4) AS pct_fp_touched_latest,
    NULL::VARIANT AS details
  FROM per_fp
),

summary_replacement AS (
  SELECT
    'summary_replacement'::TEXT AS section,
    (SELECT latest_inserted_at FROM latest) AS asof_inserted_at,
    COUNT(*)::NUMBER AS fingerprints_cnt,
    NULL::FLOAT AS pct_fp_multi_unique,
    NULL::FLOAT AS pct_fp_replacement_pattern,
    NULL::FLOAT AS pct_fp_touched_latest,
    OBJECT_CONSTRUCT(
      'replacement_fingerprints', COUNT(*),
      'pct_with_multiple_expected_dates', ROUND(100 * COUNT_IF(distinct_expected_dates_cnt >= 2) / NULLIF(COUNT(*),0), 4),
      'avg_distinct_expected_dates', ROUND(AVG(distinct_expected_dates_cnt), 2),
      'max_distinct_expected_dates', MAX(distinct_expected_dates_cnt)
    ) AS details
  FROM replacement_details
),

top_replacement AS (
  SELECT
    'top_replacement'::TEXT AS section,
    (SELECT latest_inserted_at FROM latest) AS asof_inserted_at,
    NULL::NUMBER AS fingerprints_cnt,
    NULL::FLOAT AS pct_fp_multi_unique,
    NULL::FLOAT AS pct_fp_replacement_pattern,
    NULL::FLOAT AS pct_fp_touched_latest,
    OBJECT_CONSTRUCT(
      'obligation_fp', rd.obligation_fp,
      'distinct_unique_ids_cnt', rd.distinct_unique_ids_cnt,
      'distinct_expected_dates_cnt', rd.distinct_expected_dates_cnt
    ) AS details
  FROM replacement_details rd
  QUALIFY ROW_NUMBER() OVER (ORDER BY distinct_unique_ids_cnt DESC, distinct_expected_dates_cnt DESC, obligation_fp) <= 30
),

out AS (
  SELECT * FROM summary
  UNION ALL
  SELECT * FROM summary_replacement
  UNION ALL
  SELECT * FROM top_replacement
)

SELECT *
FROM out
ORDER BY section, fingerprints_cnt DESC NULLS LAST
;
