-- 15) Comparação: budgets multi-método vs budgets com entrada (down_payment) — 2025+
--
-- Multi-método:
-- - COUNT(DISTINCT payment_method) >= 2 no `metadata.checkouts`
--
-- Entrada:
-- - existe pelo menos 1 `checkout_type='down_payment'` no `metadata.checkouts`
--
-- Fonte do metadata: CAPIM_DATA_DEV.POSSANI_SANDBOX.BUDGETS_METADATA_CHECKOUTS_V1
-- (extração de capim_data.DASH_PRODUCTION.budgets.metadata:checkouts)

USE DATABASE CAPIM_DATA;
USE SCHEMA DASH_PRODUCTION;

SET START_DATE = '2025-01-01';

CREATE OR REPLACE TEMP TABLE tmp_budget_multi_vs_down_2025plus AS
WITH b AS (
    SELECT
        id AS budget_id,
        created_at AS budget_created_at,
        DATE_TRUNC('month', created_at) AS budget_month,
        clinic_id,
        status AS budget_status,
        creation_source,
        total_amount AS budget_total_amount_raw,
        (total_amount / 100.0) AS budget_total_amount_brl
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
    b.budget_created_at,
    b.budget_month,
    b.clinic_id,
    b.budget_status,
    b.creation_source,
    b.budget_total_amount_raw,
    b.budget_total_amount_brl,
    COUNT_IF(m.checkout_type IS NOT NULL) AS metadata_checkout_rows,
    COUNT(DISTINCT IFF(m.payment_method IS NOT NULL, m.payment_method, NULL)) AS payment_methods_distinct_cnt,
    MAX(IFF(m.checkout_type = 'down_payment', 1, 0)) AS has_down_payment_any,
    MAX(IFF(m.payment_method IS NOT NULL, 1, 0)) AS has_payment_method_any
FROM b
LEFT JOIN m
    ON m.budget_id = b.budget_id
GROUP BY 1,2,3,4,5,6,7,8
;

-- 1) Contagens (apenas budgets com metadata.checkouts presente)
WITH base AS (
    SELECT
        *,
        IFF(payment_methods_distinct_cnt >= 2, 1, 0) AS is_multi_method,
        IFF(has_down_payment_any = 1, 1, 0) AS has_down_payment
    FROM tmp_budget_multi_vs_down_2025plus
    WHERE metadata_checkout_rows > 0
),
agg AS (
    SELECT
        COUNT(*) AS budgets_with_metadata,
        SUM(is_multi_method) AS budgets_multi_method,
        SUM(has_down_payment) AS budgets_with_down_payment,
        SUM(IFF(is_multi_method = 1 AND has_down_payment = 1, 1, 0)) AS budgets_both,
        SUM(IFF(is_multi_method = 1 AND has_down_payment = 0, 1, 0)) AS budgets_multi_only,
        SUM(IFF(is_multi_method = 0 AND has_down_payment = 1, 1, 0)) AS budgets_down_only,
        SUM(IFF(is_multi_method = 0 AND has_down_payment = 0, 1, 0)) AS budgets_neither
    FROM base
)
SELECT
    budgets_with_metadata,
    budgets_multi_method,
    budgets_with_down_payment,
    budgets_both,
    budgets_multi_only,
    budgets_down_only,
    budgets_neither,
    ROUND(100 * budgets_both / NULLIF(budgets_multi_method, 0), 2) AS pct_multi_that_is_down_payment,
    ROUND(100 * budgets_both / NULLIF(budgets_with_down_payment, 0), 2) AS pct_down_payment_that_is_multi
FROM agg;

-- 2) Contagens (finished apenas, budgets com metadata.checkouts presente)
WITH base AS (
    SELECT
        *,
        IFF(payment_methods_distinct_cnt >= 2, 1, 0) AS is_multi_method,
        IFF(has_down_payment_any = 1, 1, 0) AS has_down_payment
    FROM tmp_budget_multi_vs_down_2025plus
    WHERE metadata_checkout_rows > 0
      AND budget_status = 'finished'
),
agg AS (
    SELECT
        COUNT(*) AS finished_budgets_with_metadata,
        SUM(is_multi_method) AS finished_budgets_multi_method,
        SUM(has_down_payment) AS finished_budgets_with_down_payment,
        SUM(IFF(is_multi_method = 1 AND has_down_payment = 1, 1, 0)) AS finished_budgets_both,
        SUM(IFF(is_multi_method = 1 AND has_down_payment = 0, 1, 0)) AS finished_budgets_multi_only,
        SUM(IFF(is_multi_method = 0 AND has_down_payment = 1, 1, 0)) AS finished_budgets_down_only,
        SUM(IFF(is_multi_method = 0 AND has_down_payment = 0, 1, 0)) AS finished_budgets_neither
    FROM base
)
SELECT
    finished_budgets_with_metadata,
    finished_budgets_multi_method,
    finished_budgets_with_down_payment,
    finished_budgets_both,
    finished_budgets_multi_only,
    finished_budgets_down_only,
    finished_budgets_neither,
    ROUND(100 * finished_budgets_both / NULLIF(finished_budgets_multi_method, 0), 2) AS pct_multi_that_is_down_payment,
    ROUND(100 * finished_budgets_both / NULLIF(finished_budgets_with_down_payment, 0), 2) AS pct_down_payment_that_is_multi
FROM agg;

-- 3) Perfil (multi-only vs down-only vs both vs neither) — budgets com metadata
WITH base AS (
    SELECT
        *,
        IFF(payment_methods_distinct_cnt >= 2, 1, 0) AS is_multi_method,
        IFF(has_down_payment_any = 1, 1, 0) AS has_down_payment
    FROM tmp_budget_multi_vs_down_2025plus
    WHERE metadata_checkout_rows > 0
),
labeled AS (
    SELECT
        CASE
            WHEN is_multi_method = 1 AND has_down_payment = 1 THEN 'both'
            WHEN is_multi_method = 1 AND has_down_payment = 0 THEN 'multi_only'
            WHEN is_multi_method = 0 AND has_down_payment = 1 THEN 'down_only'
            ELSE 'neither'
        END AS group_name,
        *
    FROM base
)
SELECT
    group_name,
    COUNT(*) AS budgets,
    COUNT(DISTINCT clinic_id) AS clinics,
    ROUND(100 * SUM(IFF(budget_status = 'finished', 1, 0)) / NULLIF(COUNT(*), 0), 2) AS pct_finished,
    APPROX_PERCENTILE(budget_total_amount_brl, 0.50) AS p50_budget_total_brl,
    APPROX_PERCENTILE(budget_total_amount_brl, 0.75) AS p75_budget_total_brl,
    APPROX_PERCENTILE(payment_methods_distinct_cnt, 0.50) AS p50_payment_methods_distinct_cnt
FROM labeled
GROUP BY 1
ORDER BY
    CASE group_name
        WHEN 'neither' THEN 1
        WHEN 'down_only' THEN 2
        WHEN 'multi_only' THEN 3
        ELSE 4
    END;

-- 4) Perfil (apenas finished) — budgets com metadata
WITH base AS (
    SELECT
        *,
        IFF(payment_methods_distinct_cnt >= 2, 1, 0) AS is_multi_method,
        IFF(has_down_payment_any = 1, 1, 0) AS has_down_payment
    FROM tmp_budget_multi_vs_down_2025plus
    WHERE metadata_checkout_rows > 0
      AND budget_status = 'finished'
),
labeled AS (
    SELECT
        CASE
            WHEN is_multi_method = 1 AND has_down_payment = 1 THEN 'both'
            WHEN is_multi_method = 1 AND has_down_payment = 0 THEN 'multi_only'
            WHEN is_multi_method = 0 AND has_down_payment = 1 THEN 'down_only'
            ELSE 'neither'
        END AS group_name,
        *
    FROM base
)
SELECT
    group_name,
    COUNT(*) AS budgets_finished,
    COUNT(DISTINCT clinic_id) AS clinics,
    APPROX_PERCENTILE(budget_total_amount_brl, 0.50) AS p50_budget_total_brl,
    APPROX_PERCENTILE(budget_total_amount_brl, 0.75) AS p75_budget_total_brl
FROM labeled
GROUP BY 1
ORDER BY
    CASE group_name
        WHEN 'neither' THEN 1
        WHEN 'down_only' THEN 2
        WHEN 'multi_only' THEN 3
        ELSE 4
    END;

