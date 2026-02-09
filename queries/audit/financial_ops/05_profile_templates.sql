-- 05) Perfil por coluna (exclui __HEVO__) - templates
-- Substitua <TABLE> e <COL> conforme necessidade.

-- NUMBER
SELECT
    COUNT(*) AS row_count,
    SUM(CASE WHEN <COL> IS NULL THEN 1 ELSE 0 END) AS null_count,
    APPROX_COUNT_DISTINCT(<COL>) AS approx_distinct,
    MIN(<COL>) AS min_value,
    MAX(<COL>) AS max_value,
    AVG(<COL>) AS avg_value,
    SUM(CASE WHEN <COL> < 0 THEN 1 ELSE 0 END) AS cnt_negative
FROM <TABLE>;

-- TEXT
SELECT
    COUNT(*) AS row_count,
    SUM(CASE WHEN <COL> IS NULL THEN 1 ELSE 0 END) AS null_count,
    APPROX_COUNT_DISTINCT(<COL>) AS approx_distinct
FROM <TABLE>;

-- DATE / TIMESTAMP
SELECT
    COUNT(*) AS row_count,
    SUM(CASE WHEN <COL> IS NULL THEN 1 ELSE 0 END) AS null_count,
    APPROX_COUNT_DISTINCT(<COL>) AS approx_distinct,
    MIN(<COL>) AS min_value,
    MAX(<COL>) AS max_value
FROM <TABLE>;

-- BOOLEAN
SELECT
    COUNT(*) AS row_count,
    SUM(CASE WHEN <COL> IS NULL THEN 1 ELSE 0 END) AS null_count,
    SUM(CASE WHEN <COL> = TRUE THEN 1 ELSE 0 END) AS cnt_true,
    SUM(CASE WHEN <COL> = FALSE THEN 1 ELSE 0 END) AS cnt_false
FROM <TABLE>;

-- VARIANT (ex.: METADATA)
SELECT
    COUNT(*) AS row_count,
    SUM(CASE WHEN <COL> IS NULL THEN 1 ELSE 0 END) AS null_count
FROM <TABLE>;
