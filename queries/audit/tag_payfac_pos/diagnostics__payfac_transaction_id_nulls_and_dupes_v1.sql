-- diagnostics__payfac_transaction_id_nulls_and_dupes_v1.sql
-- Categoria: diagnostics
-- Descrição: Sanity check da chave PAYFAC_TRANSACTION_ID (nulls e duplicatas exatas).
WITH base AS (
  SELECT
    payfac_transaction_id,
    clinic_id,
    payfac_transaction_date,
    status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
),
agg AS (
  SELECT
    COUNT(*)::NUMBER AS rows_cnt,
    COUNT_IF(payfac_transaction_id IS NULL)::NUMBER AS null_id_cnt,
    COUNT(DISTINCT payfac_transaction_id)::NUMBER AS distinct_id_cnt
  FROM base
),
dup_ids AS (
  SELECT
    payfac_transaction_id,
    COUNT(*)::NUMBER AS rows_per_id
  FROM base
  WHERE payfac_transaction_id IS NOT NULL
  GROUP BY 1
  HAVING COUNT(*) > 1
),
out AS (
  SELECT
    'summary'::TEXT AS section,
    rows_cnt,
    null_id_cnt,
    distinct_id_cnt,
    (rows_cnt - distinct_id_cnt)::NUMBER AS duplicate_rows_cnt,
    (null_id_cnt / NULLIF(rows_cnt, 0))::FLOAT AS null_id_share
  FROM agg

  UNION ALL

  SELECT
    'top_dup_ids'::TEXT AS section,
    NULL::NUMBER AS rows_cnt,
    NULL::NUMBER AS null_id_cnt,
    NULL::NUMBER AS distinct_id_cnt,
    rows_per_id AS duplicate_rows_cnt,
    NULL::FLOAT AS null_id_share
  FROM dup_ids
  QUALIFY ROW_NUMBER() OVER (ORDER BY rows_per_id DESC, payfac_transaction_id) <= 20
)
SELECT *
FROM out
ORDER BY section
;

