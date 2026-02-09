/*
  PROCEDURES — consistência status ↔ done_at (auditoria)

  Objetivo:
  - Medir se `done_at` é coerente com `status='done'`
  - Quantificar sentinelas/ruídos:
    - `done_at` nulo
    - `done_at` sentinela (< 2000-01-01)
    - `done_at` válido (>= 2000-01-01)
  - Medir lags (created_at → done_at) quando aplicável

  Observação:
  - Query single-statement (compatível com pandas.read_sql).
*/

WITH base AS (
  SELECT
    status,
    created_at,
    updated_at,
    done_at,
    discarded_at
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURES
  WHERE created_at IS NOT NULL
),
flagged AS (
  SELECT
    status,
    discarded_at IS NOT NULL AS is_discarded,
    done_at IS NULL AS is_done_at_null,
    (done_at IS NOT NULL AND done_at < '2000-01-01'::TIMESTAMP_NTZ) AS is_done_at_sentinel,
    (done_at IS NOT NULL AND done_at >= '2000-01-01'::TIMESTAMP_NTZ) AS is_done_at_valid,
    (done_at IS NOT NULL AND created_at IS NOT NULL AND done_at < created_at) AS is_done_at_before_created_at,
    IFF(done_at IS NOT NULL AND done_at >= '2000-01-01'::TIMESTAMP_NTZ, DATEDIFF('minute', created_at, done_at), NULL) AS minutes_created_to_done
  FROM base
),
by_status AS (
  SELECT
    status,
    COUNT(*)::NUMBER AS n_rows,
    DIV0(COUNT_IF(is_discarded), COUNT(*)) AS share_discarded,
    DIV0(COUNT_IF(is_done_at_null), COUNT(*)) AS share_done_at_null,
    DIV0(COUNT_IF(is_done_at_sentinel), COUNT(*)) AS share_done_at_sentinel,
    DIV0(COUNT_IF(is_done_at_valid), COUNT(*)) AS share_done_at_valid,
    DIV0(COUNT_IF(is_done_at_before_created_at), COUNT(*)) AS share_done_at_before_created_at,
    APPROX_PERCENTILE(minutes_created_to_done, 0.50)::FLOAT AS p50_minutes_created_to_done,
    APPROX_PERCENTILE(minutes_created_to_done, 0.90)::FLOAT AS p90_minutes_created_to_done,
    APPROX_PERCENTILE(minutes_created_to_done, 0.99)::FLOAT AS p99_minutes_created_to_done
  FROM flagged
  GROUP BY 1
),
overall AS (
  SELECT
    '__ALL__'::TEXT AS status,
    COUNT(*)::NUMBER AS n_rows,
    DIV0(COUNT_IF(is_discarded), COUNT(*)) AS share_discarded,
    DIV0(COUNT_IF(is_done_at_null), COUNT(*)) AS share_done_at_null,
    DIV0(COUNT_IF(is_done_at_sentinel), COUNT(*)) AS share_done_at_sentinel,
    DIV0(COUNT_IF(is_done_at_valid), COUNT(*)) AS share_done_at_valid,
    DIV0(COUNT_IF(is_done_at_before_created_at), COUNT(*)) AS share_done_at_before_created_at,
    APPROX_PERCENTILE(minutes_created_to_done, 0.50)::FLOAT AS p50_minutes_created_to_done,
    APPROX_PERCENTILE(minutes_created_to_done, 0.90)::FLOAT AS p90_minutes_created_to_done,
    APPROX_PERCENTILE(minutes_created_to_done, 0.99)::FLOAT AS p99_minutes_created_to_done
  FROM flagged
)
SELECT * FROM overall
UNION ALL
SELECT * FROM by_status
ORDER BY
  CASE status
    WHEN '__ALL__' THEN 0
    WHEN 'done' THEN 1
    WHEN 'pending' THEN 2
    WHEN 'existed' THEN 3
    ELSE 9
  END;

