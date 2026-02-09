-- 08) Mapeamento canonico de amounts (escala) - template
SELECT
    COUNT(*) AS row_count,
    SUM(CASE WHEN <COL> IS NULL THEN 1 ELSE 0 END) AS null_count,
    SUM(CASE WHEN <COL> IS NOT NULL AND <COL> != TRUNC(<COL>) THEN 1 ELSE 0 END) AS cnt_fractional,
    SUM(CASE WHEN <COL> IS NOT NULL AND MOD(<COL>, 100) = 0 THEN 1 ELSE 0 END) AS cnt_divisible_100,
    SUM(CASE WHEN <COL> IS NOT NULL AND MOD(<COL>, 10) = 0 THEN 1 ELSE 0 END) AS cnt_divisible_10,
    SUM(CASE WHEN <COL> IS NOT NULL AND MOD(<COL>, 1) = 0 THEN 1 ELSE 0 END) AS cnt_integer,
    MIN(<COL>) AS min_value,
    MAX(<COL>) AS max_value,
    AVG(<COL>) AS avg_value,
    APPROX_PERCENTILE(<COL>, 0.5) AS p50,
    APPROX_PERCENTILE(<COL>, 0.9) AS p90,
    APPROX_PERCENTILE(<COL>, 0.99) AS p99,
    MIN(<COL>/100) AS min_value_div_100,
    MAX(<COL>/100) AS max_value_div_100,
    AVG(<COL>/100) AS avg_value_div_100,
    APPROX_PERCENTILE(<COL>/100, 0.5) AS p50_div_100,
    APPROX_PERCENTILE(<COL>/100, 0.9) AS p90_div_100,
    APPROX_PERCENTILE(<COL>/100, 0.99) AS p99_div_100
FROM <TABLE>;
