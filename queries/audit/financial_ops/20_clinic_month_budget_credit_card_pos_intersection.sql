-- 20) Clinic-month: budgets vs credit_card (metadata) vs POS (MRI) + interseção
--
-- População (por mês):
-- - clínicas com pelo menos 1 budget no mês (budgets.created_at)
--
-- Indicadores (por mês):
-- - clínicas no total (com ≥1 budget)
-- - clínicas com ≥1 budget associado a payment_method='credit_card' (metadata.checkouts)
-- - clínicas com POS (MRI snapshot: HAS_CAPIM_POS)
-- - interseção (credit_card ∩ POS)
--
-- Observação importante:
-- - `CLINIC_MOST_RELEVANT_INFO` é SNAPSHOT; então "clínicas com POS" aqui significa "tem Capim POS hoje"
--   para as clínicas que tiveram budgets no mês (não é histórico as-of).

USE DATABASE CAPIM_DATA;
USE SCHEMA DASH_PRODUCTION;

SET START_DATE = '2023-01-01';

WITH mri AS (
    SELECT
        clinic_id,
        COALESCE(has_capim_pos, FALSE) AS has_capim_pos
    FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_MOST_RELEVANT_INFO
    WHERE clinic_id IS NOT NULL
),
budgets_base AS (
    SELECT
        b.id AS budget_id,
        b.clinic_id,
        DATE_TRUNC('month', b.created_at) AS month
    FROM budgets b
    WHERE b.clinic_id IS NOT NULL
      AND b.created_at >= TO_TIMESTAMP_NTZ($START_DATE)
),
clinic_month AS (
    SELECT DISTINCT
        month,
        clinic_id
    FROM budgets_base
),
budget_has_credit_card AS (
    SELECT DISTINCT
        m.budget_id
    FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.BUDGETS_METADATA_CHECKOUTS_V1 m
    WHERE m.payment_method = 'credit_card'
),
clinic_month_credit_card AS (
    SELECT DISTINCT
        bb.month,
        bb.clinic_id
    FROM budgets_base bb
    JOIN budget_has_credit_card cc
        ON cc.budget_id = bb.budget_id
),
clinic_month_pos AS (
    SELECT
        cm.month,
        cm.clinic_id
    FROM clinic_month cm
    JOIN mri
        ON mri.clinic_id = cm.clinic_id
    WHERE mri.has_capim_pos = TRUE
),
clinic_month_credit_card_and_pos AS (
    SELECT
        ccc.month,
        ccc.clinic_id
    FROM clinic_month_credit_card ccc
    JOIN mri
        ON mri.clinic_id = ccc.clinic_id
    WHERE mri.has_capim_pos = TRUE
)
SELECT
    cm.month,
    COUNT(DISTINCT cm.clinic_id) AS clinics_total,
    COUNT(DISTINCT ccc.clinic_id) AS clinics_with_credit_card_budget,
    COUNT(DISTINCT pos.clinic_id) AS clinics_with_pos,
    COUNT(DISTINCT both.clinic_id) AS clinics_credit_card_and_pos,
    -- shares (úteis para leitura rápida)
    ROUND(100 * clinics_with_credit_card_budget / NULLIF(clinics_total, 0), 4) AS pct_clinics_with_credit_card_budget,
    ROUND(100 * clinics_with_pos / NULLIF(clinics_total, 0), 4) AS pct_clinics_with_pos,
    ROUND(100 * clinics_credit_card_and_pos / NULLIF(clinics_total, 0), 4) AS pct_clinics_credit_card_and_pos
FROM clinic_month cm
LEFT JOIN clinic_month_credit_card ccc
    ON ccc.month = cm.month
   AND ccc.clinic_id = cm.clinic_id
LEFT JOIN clinic_month_pos pos
    ON pos.month = cm.month
   AND pos.clinic_id = cm.clinic_id
LEFT JOIN clinic_month_credit_card_and_pos both
    ON both.month = cm.month
   AND both.clinic_id = cm.clinic_id
GROUP BY 1
ORDER BY cm.month;

