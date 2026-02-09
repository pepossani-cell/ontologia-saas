-- View: BUDGETS_AMOUNTS_CANONICAL_V1
-- Ajuste o schema alvo antes de executar.
SET TARGET_SCHEMA = 'CAPIM_DATA_DEV.POSSANI_SANDBOX';

CREATE OR REPLACE VIEW IDENTIFIER($TARGET_SCHEMA || '.BUDGETS_AMOUNTS_CANONICAL_V1') AS
SELECT
    b.id AS budget_id,
    b.clinic_id,
    b.patient_id,
    b.status,
    b.created_at,
    b.updated_at,
    b.total_amount AS total_amount_raw,
    CASE WHEN b.total_amount IS NOT NULL THEN b.total_amount / 100 ELSE NULL END AS total_amount_reais,
    b.total_amount = 0 AS is_total_amount_zero,
    b.total_amount < 0 AS is_total_amount_negative,
    b.discount_amount AS discount_amount_raw,
    CASE WHEN b.discount_amount IS NOT NULL THEN b.discount_amount / 100 ELSE NULL END AS discount_amount_reais,
    b.discount_amount = 0 AS is_discount_amount_zero,
    b.discount_amount < 0 AS is_discount_amount_negative,
    b.outstanding_balance AS outstanding_balance_raw,
    CASE WHEN b.outstanding_balance IS NOT NULL THEN b.outstanding_balance / 100 ELSE NULL END AS outstanding_balance_reais,
    b.outstanding_balance = 0 AS is_outstanding_balance_zero,
    b.outstanding_balance < 0 AS is_outstanding_balance_negative
FROM capim_data.DASH_PRODUCTION.budgets b;
