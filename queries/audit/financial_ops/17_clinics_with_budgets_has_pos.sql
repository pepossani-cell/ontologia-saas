-- 17) Clínicas que usam orçamento e possuem maquininha (POS) — MRI (fonte canônica snapshot)
--
-- "Usam orçamento": clínica tem pelo menos 1 registro em `CAPIM_DATA.DASH_PRODUCTION.BUDGETS`.
-- "Possui maquininha": usar a flag snapshot da MRI:
--   - CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_MOST_RELEVANT_INFO.HAS_CAPIM_POS
--
-- Retorna números para:
-- - all_time (budgets desde 2022)
-- - 2025+ (budgets created_at >= 2025-01-01)

USE DATABASE CAPIM_DATA;
USE SCHEMA DASH_PRODUCTION;

SET START_DATE_2025 = '2025-01-01';

WITH clinics_using_budget_all_time AS (
    SELECT DISTINCT clinic_id
    FROM budgets
    WHERE clinic_id IS NOT NULL
),
clinics_using_budget_2025plus AS (
    SELECT DISTINCT clinic_id
    FROM budgets
    WHERE clinic_id IS NOT NULL
      AND created_at >= TO_TIMESTAMP_NTZ($START_DATE_2025)
),
mri AS (
    SELECT
        clinic_id,
        COALESCE(has_capim_pos, FALSE) AS has_pos,
        clinic_pos_status
    FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_MOST_RELEVANT_INFO
    WHERE clinic_id IS NOT NULL
),
rollup AS (
    SELECT
        'all_time' AS cohort,
        c.clinic_id,
        IFF(m.has_pos, 1, 0) AS has_pos,
        m.clinic_pos_status
    FROM clinics_using_budget_all_time c
    LEFT JOIN mri m
        ON m.clinic_id = c.clinic_id

    UNION ALL

    SELECT
        '2025plus' AS cohort,
        c.clinic_id,
        IFF(m.has_pos, 1, 0) AS has_pos,
        m.clinic_pos_status
    FROM clinics_using_budget_2025plus c
    LEFT JOIN mri m
        ON m.clinic_id = c.clinic_id
)
SELECT
    cohort,
    COUNT(DISTINCT clinic_id) AS clinics_with_budgets,
    SUM(has_pos) AS clinics_with_has_capim_pos_true,
    ROUND(100 * clinics_with_has_capim_pos_true / NULLIF(clinics_with_budgets, 0), 2) AS pct_with_has_capim_pos_true
FROM rollup
GROUP BY 1
ORDER BY cohort;

