-- 12) Budgets: quantos têm >1 payment_method no metadata (2025+)
--
-- Definição:
-- - "associado no metadata": budget aparece no array `budgets.metadata.checkouts`
-- - "método": `payment_method` no item do checkout (ignora NULL)
-- - "multi-método": COUNT(DISTINCT payment_method) >= 2
--
-- Janela: budgets.created_at em 2025+

USE DATABASE CAPIM_DATA;
USE SCHEMA DASH_PRODUCTION;

WITH meta AS (
    SELECT
        b.id AS budget_id,
        b.created_at AS budget_created_at,
        f.value:payment_method::VARCHAR AS payment_method
    FROM budgets b,
    LATERAL FLATTEN(input => b.metadata:checkouts) f
    WHERE b.created_at >= '2025-01-01'::TIMESTAMP_NTZ
),
budget_level AS (
    SELECT
        budget_id,
        MIN(budget_created_at) AS budget_created_at,
        COUNT(DISTINCT payment_method) AS payment_methods_distinct_cnt,
        COUNT(*) AS checkout_items_in_metadata
    FROM meta
    WHERE payment_method IS NOT NULL
    GROUP BY 1
)
SELECT
    COUNT(*) AS budgets_with_payment_method_in_metadata_2025plus,
    SUM(IFF(payment_methods_distinct_cnt >= 2, 1, 0)) AS budgets_with_multi_payment_method_2025plus,
    ROUND(100 * budgets_with_multi_payment_method_2025plus / NULLIF(budgets_with_payment_method_in_metadata_2025plus, 0), 4) AS pct_multi_method_2025plus
FROM budget_level;

