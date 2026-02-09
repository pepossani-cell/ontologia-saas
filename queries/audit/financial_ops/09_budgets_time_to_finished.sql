-- 09) Budgets: tempo entre criação e "aprovação" (status = finished)
--
-- Observação importante:
-- Não existe um campo explícito "finished_at" na tabela `capim_data.DASH_PRODUCTION.budgets`.
-- Aqui usamos como proxy principal o primeiro checkout operacional (`budget_checkouts.created_at`),
-- e fazemos fallback para `budgets.updated_at` quando não houver checkout.
--
-- Dois recortes para facilitar leitura/comparação:
-- - START_DATE_RECENT: período "moderno" (cobre o range de `budget_checkouts`)
-- - START_DATE_ALL: histórico (budgets existem desde 2022)
SET START_DATE_RECENT = '2024-02-22';
SET START_DATE_ALL = '2022-08-05';

-- Necessário para permitir CREATE TEMP TABLE (a sessão pode vir sem schema default).
USE DATABASE CAPIM_DATA;
USE SCHEMA DASH_PRODUCTION;

-- Materializa para permitir múltiplos result sets no runner (CTE não persiste entre statements).
CREATE OR REPLACE TEMP TABLE tmp_budget_time_to_finished AS
WITH cohorts AS (
    SELECT 'since_2024_02_22' AS cohort, TO_TIMESTAMP_NTZ($START_DATE_RECENT) AS start_date
    UNION ALL
    SELECT 'all_time' AS cohort, TO_TIMESTAMP_NTZ($START_DATE_ALL) AS start_date
),
finished_budgets AS (
    SELECT
        c.cohort,
        b.id AS budget_id,
        b.created_at AS budget_created_at,
        b.updated_at AS budget_updated_at
    FROM capim_data.DASH_PRODUCTION.budgets b
    JOIN cohorts c
        ON b.created_at >= c.start_date
    WHERE b.status = 'finished'
      AND b.created_at IS NOT NULL
),
first_checkout AS (
    SELECT
        c.cohort,
        bc.budget_id,
        MIN(bc.created_at) AS first_budget_checkout_created_at
    FROM capim_data.DASH_PRODUCTION.budget_checkouts bc
    JOIN cohorts c
        ON bc.created_at >= c.start_date
    GROUP BY 1, 2
)
SELECT
    fb.cohort,
    fb.budget_id,
    fb.budget_created_at,
    fb.budget_updated_at,
    fc.first_budget_checkout_created_at,
    COALESCE(fc.first_budget_checkout_created_at, fb.budget_updated_at) AS finished_at_proxy,
    DATEDIFF('second', fb.budget_created_at, COALESCE(fc.first_budget_checkout_created_at, fb.budget_updated_at)) AS seconds_to_finished_proxy,
    fc.first_budget_checkout_created_at IS NOT NULL AS has_checkout_proxy
FROM finished_budgets fb
LEFT JOIN first_checkout fc
    ON fc.cohort = fb.cohort
   AND fc.budget_id = fb.budget_id
WHERE COALESCE(fc.first_budget_checkout_created_at, fb.budget_updated_at) IS NOT NULL
  AND COALESCE(fc.first_budget_checkout_created_at, fb.budget_updated_at) >= fb.budget_created_at
;

-- 1) Cobertura de proxy via checkout (entre budgets finished)
SELECT
    'coverage_finished_budgets' AS metric_group,
    cohort,
    COUNT(*) AS finished_budgets,
    SUM(IFF(has_checkout_proxy, 1, 0)) AS finished_with_checkout,
    SUM(IFF(NOT has_checkout_proxy, 1, 0)) AS finished_without_checkout,
    ROUND(100 * finished_with_checkout / NULLIF(finished_budgets, 0), 2) AS pct_with_checkout
FROM tmp_budget_time_to_finished
GROUP BY cohort
ORDER BY cohort;

-- 2) Métricas principais (proxy = checkout senão updated_at)
SELECT
    'time_to_finished_proxy' AS metric_group,
    cohort,
    COUNT(*) AS finished_budgets,
    SUM(IFF(seconds_to_finished_proxy <= 3600, 1, 0)) AS finished_within_1h,
    SUM(IFF(seconds_to_finished_proxy >= 86400, 1, 0)) AS finished_after_1d,
    ROUND(100 * finished_within_1h / NULLIF(finished_budgets, 0), 2) AS pct_within_1h,
    ROUND(100 * finished_after_1d / NULLIF(finished_budgets, 0), 2) AS pct_after_1d,
    APPROX_PERCENTILE(seconds_to_finished_proxy, 0.50) AS p50_seconds,
    APPROX_PERCENTILE(seconds_to_finished_proxy, 0.75) AS p75_seconds,
    APPROX_PERCENTILE(seconds_to_finished_proxy, 0.90) AS p90_seconds
FROM tmp_budget_time_to_finished
GROUP BY cohort
ORDER BY cohort;

-- 3) Mesmas métricas, mas somente quando existe checkout (proxy mais "limpo")
SELECT
    'time_to_first_checkout_only' AS metric_group,
    cohort,
    COUNT(*) AS finished_budgets_with_checkout,
    SUM(IFF(seconds_to_finished_proxy <= 3600, 1, 0)) AS finished_within_1h,
    SUM(IFF(seconds_to_finished_proxy >= 86400, 1, 0)) AS finished_after_1d,
    ROUND(100 * finished_within_1h / NULLIF(finished_budgets_with_checkout, 0), 2) AS pct_within_1h,
    ROUND(100 * finished_after_1d / NULLIF(finished_budgets_with_checkout, 0), 2) AS pct_after_1d,
    APPROX_PERCENTILE(seconds_to_finished_proxy, 0.50) AS p50_seconds,
    APPROX_PERCENTILE(seconds_to_finished_proxy, 0.75) AS p75_seconds,
    APPROX_PERCENTILE(seconds_to_finished_proxy, 0.90) AS p90_seconds
FROM tmp_budget_time_to_finished
WHERE has_checkout_proxy
GROUP BY cohort
ORDER BY cohort;

-- 4) Distribuição por buckets (proxy)
SELECT
    'bucket_distribution_proxy' AS metric_group,
    cohort,
    CASE
        WHEN seconds_to_finished_proxy <= 3600 THEN '<= 1h'
        WHEN seconds_to_finished_proxy <= 86400 THEN '1h - 1d'
        WHEN seconds_to_finished_proxy <= 7 * 86400 THEN '1d - 7d'
        ELSE '> 7d'
    END AS bucket,
    COUNT(*) AS finished_budgets
FROM tmp_budget_time_to_finished
GROUP BY 1, 2, 3
ORDER BY
    cohort,
    CASE bucket
        WHEN '<= 1h' THEN 1
        WHEN '1h - 1d' THEN 2
        WHEN '1d - 7d' THEN 3
        ELSE 4
    END;

-- 5) Série temporal mensal (proxy)
SELECT
    'monthly_proxy' AS metric_group,
    cohort,
    DATE_TRUNC('month', budget_created_at) AS month,
    COUNT(*) AS finished_budgets,
    SUM(IFF(seconds_to_finished_proxy <= 3600, 1, 0)) AS finished_within_1h,
    SUM(IFF(seconds_to_finished_proxy >= 86400, 1, 0)) AS finished_after_1d
FROM tmp_budget_time_to_finished
GROUP BY 1, 2, 3
ORDER BY cohort, month;

