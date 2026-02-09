-- 13) Budgets (2025+): combinações de payment_method e diferenças multi vs mono
--
-- Fonte: CAPIM_DATA.DASH_PRODUCTION.BUDGETS (metadata:checkouts[*].payment_method)
-- Definições:
-- - "mono": COUNT(DISTINCT payment_method) = 1
-- - "multi": COUNT(DISTINCT payment_method) >= 2
--
-- Observação: usamos budgets.created_at como eixo temporal.

USE DATABASE CAPIM_DATA;
USE SCHEMA DASH_PRODUCTION;

SET START_DATE = '2025-01-01';

CREATE OR REPLACE TEMP TABLE tmp_budget_pm_2025plus AS
WITH meta AS (
    SELECT
        b.id AS budget_id,
        b.created_at AS budget_created_at,
        DATE_TRUNC('month', b.created_at) AS budget_month,
        b.clinic_id,
        b.status AS budget_status,
        b.creation_source,
        b.total_amount AS budget_total_amount_raw,
        (b.total_amount / 100.0) AS budget_total_amount_brl,
        f.index::INTEGER AS checkout_idx,
        f.value:type::VARCHAR AS checkout_type,
        f.value:payment_method::VARCHAR AS payment_method,
        TRY_TO_NUMBER(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9\\-]', '')) AS checkout_total_amount_raw
    FROM budgets b,
    LATERAL FLATTEN(input => b.metadata:checkouts) f
    WHERE b.created_at >= TO_TIMESTAMP_NTZ($START_DATE)
),
-- remove NULL para métricas "por método"
meta_nonnull AS (
    SELECT *
    FROM meta
    WHERE payment_method IS NOT NULL
),
budget_level AS (
    SELECT
        budget_id,
        MIN(budget_created_at) AS budget_created_at,
        MIN(budget_month) AS budget_month,
        MIN(clinic_id) AS clinic_id,
        MIN(budget_status) AS budget_status,
        MIN(creation_source) AS creation_source,
        MIN(budget_total_amount_raw) AS budget_total_amount_raw,
        MIN(budget_total_amount_brl) AS budget_total_amount_brl,
        COUNT(*) AS checkout_items_in_metadata,
        COUNT(DISTINCT checkout_type) AS checkout_types_distinct_cnt,
        COUNT(DISTINCT payment_method) AS payment_methods_distinct_cnt,
        LISTAGG(DISTINCT payment_method, ' + ') WITHIN GROUP (ORDER BY payment_method) AS payment_methods_combo
    FROM meta_nonnull
    GROUP BY 1
),
-- método "dominante" no budget (por soma do total_amount_raw do metadata)
pm_amounts AS (
    SELECT
        budget_id,
        payment_method,
        SUM(checkout_total_amount_raw) AS pm_amount_raw_sum
    FROM meta_nonnull
    WHERE checkout_total_amount_raw IS NOT NULL
      AND checkout_total_amount_raw >= 1
      AND checkout_total_amount_raw <= 1000000000
    GROUP BY 1, 2
),
primary_pm AS (
    SELECT
        budget_id,
        payment_method AS primary_payment_method
    FROM pm_amounts
    QUALIFY ROW_NUMBER() OVER (PARTITION BY budget_id ORDER BY pm_amount_raw_sum DESC, payment_method) = 1
)
SELECT
    bl.*,
    IFF(bl.payment_methods_distinct_cnt >= 2, TRUE, FALSE) AS is_multi_method,
    pp.primary_payment_method
FROM budget_level bl
LEFT JOIN primary_pm pp
  ON pp.budget_id = bl.budget_id
;

-- 1) Top combinações (multi-método)
WITH x AS (
    SELECT payment_methods_combo, COUNT(*) AS budgets
    FROM tmp_budget_pm_2025plus
    WHERE is_multi_method
    GROUP BY 1
),
tot AS (SELECT SUM(budgets) AS budgets_multi FROM x)
SELECT
    payment_methods_combo,
    budgets,
    ROUND(100 * budgets / NULLIF((SELECT budgets_multi FROM tot), 0), 4) AS pct_among_multi
FROM x
ORDER BY budgets DESC
LIMIT 30;

-- 2) Distribuição do número de métodos (2, 3, 4+)
SELECT
    CASE
        WHEN payment_methods_distinct_cnt = 2 THEN '2'
        WHEN payment_methods_distinct_cnt = 3 THEN '3'
        WHEN payment_methods_distinct_cnt >= 4 THEN '4+'
        ELSE '1'
    END AS method_count_bucket,
    COUNT(*) AS budgets
FROM tmp_budget_pm_2025plus
GROUP BY 1
ORDER BY
    CASE method_count_bucket
        WHEN '1' THEN 1
        WHEN '2' THEN 2
        WHEN '3' THEN 3
        ELSE 4
    END;

-- 3) Perfil: multi vs mono (valores/checkout_items/status)
SELECT
    IFF(is_multi_method, 'multi', 'mono') AS group_name,
    COUNT(*) AS budgets,
    COUNT(DISTINCT clinic_id) AS clinics,
    ROUND(100 * SUM(IFF(budget_status = 'finished', 1, 0)) / NULLIF(COUNT(*), 0), 2) AS pct_finished,
    APPROX_PERCENTILE(budget_total_amount_brl, 0.50) AS p50_budget_total_brl,
    APPROX_PERCENTILE(budget_total_amount_brl, 0.75) AS p75_budget_total_brl,
    APPROX_PERCENTILE(checkout_items_in_metadata, 0.50) AS p50_checkout_items_in_metadata,
    APPROX_PERCENTILE(checkout_items_in_metadata, 0.90) AS p90_checkout_items_in_metadata,
    APPROX_PERCENTILE(checkout_types_distinct_cnt, 0.50) AS p50_checkout_types_distinct_cnt,
    APPROX_PERCENTILE(payment_methods_distinct_cnt, 0.50) AS p50_payment_methods_distinct_cnt
FROM tmp_budget_pm_2025plus
GROUP BY 1
ORDER BY group_name;

-- 4) Multi vs mono por creation_source (top 10 por volume total)
WITH src AS (
    SELECT
        COALESCE(creation_source, '<NULL>') AS creation_source,
        IFF(is_multi_method, 'multi', 'mono') AS group_name,
        COUNT(*) AS budgets
    FROM tmp_budget_pm_2025plus
    GROUP BY 1, 2
),
top_src AS (
    SELECT creation_source
    FROM src
    GROUP BY 1
    ORDER BY SUM(budgets) DESC
    LIMIT 10
)
SELECT
    s.creation_source,
    SUM(IFF(s.group_name = 'mono', s.budgets, 0)) AS budgets_mono,
    SUM(IFF(s.group_name = 'multi', s.budgets, 0)) AS budgets_multi,
    ROUND(100 * budgets_multi / NULLIF(budgets_mono + budgets_multi, 0), 2) AS pct_multi_within_source
FROM src s
WHERE s.creation_source IN (SELECT creation_source FROM top_src)
GROUP BY 1
ORDER BY budgets_multi DESC;

-- 5) Métodos mais presentes em budgets multi (presença, não combo)
WITH meta_nonnull AS (
    SELECT
        b.id AS budget_id,
        f.value:payment_method::VARCHAR AS payment_method
    FROM budgets b,
    LATERAL FLATTEN(input => b.metadata:checkouts) f
    WHERE b.created_at >= TO_TIMESTAMP_NTZ($START_DATE)
      AND f.value:payment_method::VARCHAR IS NOT NULL
),
multi_budgets AS (
    SELECT budget_id
    FROM tmp_budget_pm_2025plus
    WHERE is_multi_method
),
pm_presence AS (
    SELECT
        m.payment_method,
        COUNT(DISTINCT m.budget_id) AS budgets_with_method
    FROM meta_nonnull m
    JOIN multi_budgets mb
      ON mb.budget_id = m.budget_id
    GROUP BY 1
),
tot AS (SELECT SUM(budgets_with_method) AS sum_presence FROM pm_presence)
SELECT
    payment_method,
    budgets_with_method,
    ROUND(100 * budgets_with_method / NULLIF((SELECT sum_presence FROM tot), 0), 2) AS pct_of_presence_events
FROM pm_presence
ORDER BY budgets_with_method DESC;

