-- 19) Série temporal: clínicas com budgets vs HAS_CAPIM_POS (MRI snapshot)
--
-- Observação importante:
-- `CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_MOST_RELEVANT_INFO` é SNAPSHOT.
-- Logo, HAS_CAPIM_POS aqui significa "tem Capim POS hoje", aplicado às clínicas
-- que tiveram budgets em cada mês (não é histórico as-of).
--
-- Definição:
-- - "clínicas com budgets no mês": DISTINCT clinic_id em budgets no mês (por created_at)
-- - "com POS": MRI.HAS_CAPIM_POS = TRUE (snapshot)

USE DATABASE CAPIM_DATA;
USE SCHEMA DASH_PRODUCTION;

SET START_DATE = '2022-08-01';

WITH mri AS (
    SELECT
        clinic_id,
        COALESCE(has_capim_pos, FALSE) AS has_capim_pos
    FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_MOST_RELEVANT_INFO
    WHERE clinic_id IS NOT NULL
),
clinics_by_month AS (
    SELECT
        DATE_TRUNC('month', created_at) AS month,
        clinic_id
    FROM budgets
    WHERE clinic_id IS NOT NULL
      AND created_at >= TO_TIMESTAMP_NTZ($START_DATE)
    GROUP BY 1, 2
)
SELECT
    c.month,
    COUNT(*) AS clinics_with_budgets,
    SUM(IFF(m.has_capim_pos, 1, 0)) AS clinics_with_has_capim_pos_true,
    ROUND(100 * clinics_with_has_capim_pos_true / NULLIF(clinics_with_budgets, 0), 4) AS pct_with_has_capim_pos_true
FROM clinics_by_month c
LEFT JOIN mri m
    ON m.clinic_id = c.clinic_id
GROUP BY 1
ORDER BY month;

