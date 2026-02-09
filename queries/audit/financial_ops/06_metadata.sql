-- 06) METADATA (BUDGETS) — paths e valores
SELECT
    f.path AS path,
    TYPEOF(f.value) AS value_type,
    COUNT(*) AS cnt,
    APPROX_COUNT_DISTINCT(f.value) AS approx_distinct
FROM capim_data.DASH_PRODUCTION.budgets,
LATERAL FLATTEN(input => METADATA, recursive => TRUE) f
GROUP BY 1, 2
ORDER BY cnt DESC;

SELECT COALESCE(TO_VARCHAR(METADATA:<PATH>), '<NULL>') AS value, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.budgets
GROUP BY 1
ORDER BY cnt DESC
LIMIT 10;

SELECT
    COUNT(*) AS row_count,
    SUM(CASE WHEN METADATA IS NULL THEN 1 ELSE 0 END) AS null_metadata,
    SUM(CASE WHEN METADATA IS NOT NULL AND ARRAY_SIZE(OBJECT_KEYS(METADATA)) = 0 THEN 1 ELSE 0 END) AS empty_metadata
FROM capim_data.DASH_PRODUCTION.budgets;

SELECT
    f.key AS key,
    TYPEOF(f.value) AS value_type,
    COUNT(*) AS cnt,
    APPROX_COUNT_DISTINCT(f.value) AS approx_distinct
FROM capim_data.DASH_PRODUCTION.budgets,
LATERAL FLATTEN(input => METADATA) f
GROUP BY 1, 2
ORDER BY cnt DESC;
