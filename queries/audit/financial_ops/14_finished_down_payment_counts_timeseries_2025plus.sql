-- 14) Budgets finished com down_payment no metadata (2025+)
--
-- Definição: budget.status='finished' e existe pelo menos 1 item em
-- `budgets.metadata.checkouts` com `type='down_payment'`.

USE DATABASE CAPIM_DATA;
USE SCHEMA DASH_PRODUCTION;

SET START_DATE = '2025-01-01';

CREATE OR REPLACE TEMP TABLE tmp_finished_down_payment_2025plus AS
WITH meta AS (
    SELECT
        b.id AS budget_id,
        b.created_at AS budget_created_at,
        DATE_TRUNC('month', b.created_at) AS budget_month,
        b.status AS budget_status,
        f.value:type::VARCHAR AS checkout_type
    FROM budgets b,
    LATERAL FLATTEN(input => b.metadata:checkouts) f
    WHERE b.created_at >= TO_TIMESTAMP_NTZ($START_DATE)
      AND b.status = 'finished'
),
budget_level AS (
    SELECT
        budget_id,
        MIN(budget_created_at) AS budget_created_at,
        MIN(budget_month) AS budget_month,
        MAX(IFF(checkout_type = 'down_payment', 1, 0)) AS has_down_payment
    FROM meta
    GROUP BY 1
)
SELECT * FROM budget_level
;

-- 1) Totais 2025+
SELECT
    COUNT(*) AS finished_budgets_2025plus,
    SUM(has_down_payment) AS finished_budgets_with_down_payment_2025plus,
    ROUND(100 * finished_budgets_with_down_payment_2025plus / NULLIF(finished_budgets_2025plus, 0), 4) AS pct_finished_with_down_payment_2025plus
FROM tmp_finished_down_payment_2025plus;

-- 2) Série mensal 2025+
SELECT
    budget_month,
    COUNT(*) AS finished_budgets,
    SUM(has_down_payment) AS finished_budgets_with_down_payment,
    ROUND(100 * finished_budgets_with_down_payment / NULLIF(finished_budgets, 0), 4) AS pct_finished_with_down_payment
FROM tmp_finished_down_payment_2025plus
GROUP BY 1
ORDER BY budget_month;

