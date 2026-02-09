-- 16) Interseção: budgets com multi-método ∩ entrada (down_payment) — mensal (2025+)
--
-- Definições (metadata):
-- - multi-método: COUNT(DISTINCT payment_method) >= 2
-- - entrada: existe checkout_type='down_payment'
-- População: budgets.created_at >= 2025-01-01 e com metadata.checkouts presente

USE DATABASE CAPIM_DATA;
USE SCHEMA DASH_PRODUCTION;

SET START_DATE = '2025-01-01';

CREATE OR REPLACE TEMP TABLE tmp_budget_flags_2025plus AS
WITH b AS (
    SELECT
        id AS budget_id,
        created_at AS budget_created_at,
        DATE_TRUNC('month', created_at) AS budget_month,
        status AS budget_status
    FROM budgets
    WHERE created_at >= TO_TIMESTAMP_NTZ($START_DATE)
),
m AS (
    SELECT
        budget_id,
        checkout_type,
        payment_method
    FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.BUDGETS_METADATA_CHECKOUTS_V1
)
SELECT
    b.budget_id,
    b.budget_month,
    b.budget_status,
    COUNT_IF(m.checkout_type IS NOT NULL) AS metadata_checkout_rows,
    COUNT(DISTINCT IFF(m.payment_method IS NOT NULL, m.payment_method, NULL)) AS payment_methods_distinct_cnt,
    MAX(IFF(m.checkout_type = 'down_payment', 1, 0)) AS has_down_payment_any
FROM b
LEFT JOIN m
    ON m.budget_id = b.budget_id
GROUP BY 1, 2, 3
;

-- Mensal: volume e share (entre budgets com metadata no mês)
WITH base AS (
    SELECT
        budget_month,
        budget_status,
        IFF(metadata_checkout_rows > 0, 1, 0) AS has_metadata,
        IFF(payment_methods_distinct_cnt >= 2, 1, 0) AS is_multi_method,
        IFF(has_down_payment_any = 1, 1, 0) AS has_down_payment
    FROM tmp_budget_flags_2025plus
    WHERE metadata_checkout_rows > 0
),
month_agg AS (
    SELECT
        budget_month,
        COUNT(*) AS budgets_with_metadata,
        SUM(IFF(is_multi_method = 1 AND has_down_payment = 1, 1, 0)) AS budgets_intersection,
        SUM(IFF(budget_status = 'finished', 1, 0)) AS budgets_finished_with_metadata,
        SUM(IFF(budget_status = 'finished' AND is_multi_method = 1 AND has_down_payment = 1, 1, 0)) AS budgets_finished_intersection
    FROM base
    GROUP BY 1
)
SELECT
    budget_month,
    budgets_intersection,
    ROUND(100 * budgets_intersection / NULLIF(budgets_with_metadata, 0), 4) AS pct_intersection_among_with_metadata,
    budgets_finished_intersection,
    ROUND(100 * budgets_finished_intersection / NULLIF(budgets_finished_with_metadata, 0), 4) AS pct_intersection_among_finished_with_metadata
FROM month_agg
ORDER BY budget_month;

