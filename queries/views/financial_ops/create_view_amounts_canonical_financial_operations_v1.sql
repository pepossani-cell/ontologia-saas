-- View: FINANCIAL_OPERATIONS_AMOUNTS_CANONICAL_V1
-- Ajuste o schema alvo antes de executar.
SET TARGET_SCHEMA = 'CAPIM_DATA_DEV.POSSANI_SANDBOX';

CREATE OR REPLACE VIEW IDENTIFIER($TARGET_SCHEMA || '.FINANCIAL_OPERATIONS_AMOUNTS_CANONICAL_V1') AS
SELECT
    fo.id AS financial_operation_id,
    fo.financial_registry_id,
    fo.clinic_id,
    fo.patient_id,
    fo.status,
    fo.pay_mean,
    fo.payment_method,
    fo.created_at,
    fo.updated_at,
    fo.amount AS amount_raw,
    CASE WHEN fo.amount IS NOT NULL THEN fo.amount / 100 ELSE NULL END AS amount_reais,
    fo.amount = 0 AS is_amount_zero,
    fo.amount < 0 AS is_amount_negative,
    fo.fee AS fee_raw,
    CASE WHEN fo.fee IS NOT NULL THEN fo.fee / 100 ELSE NULL END AS fee_reais,
    fo.fee = 0 AS is_fee_zero,
    fo.fee < 0 AS is_fee_negative
FROM capim_data.DASH_PRODUCTION.financial_operations fo;
