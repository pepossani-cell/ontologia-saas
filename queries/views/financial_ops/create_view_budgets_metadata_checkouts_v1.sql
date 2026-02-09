-- View: BUDGETS_METADATA_CHECKOUTS_V1
-- Ajuste o schema alvo antes de executar.
SET TARGET_SCHEMA = 'CAPIM_DATA_DEV.POSSANI_SANDBOX';

CREATE OR REPLACE VIEW IDENTIFIER($TARGET_SCHEMA || '.BUDGETS_METADATA_CHECKOUTS_V1') AS
SELECT
    b.id AS budget_id,
    f.index AS checkout_idx,
    f.value:type::VARCHAR AS checkout_type,
    TRY_TO_NUMBER(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9\\-]', '')) AS total_amount_raw,
    TRY_TO_NUMBER(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9\\-]', '')) / 100 AS total_amount_reais,
    TRY_TO_NUMBER(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9\\-]', '')) = 0 AS is_total_amount_zero,
    f.value:financial_operations_quantity::INTEGER AS financial_operations_quantity,
    f.value:payment_method::VARCHAR AS payment_method,
    f.value:base_due_date::VARCHAR AS base_due_date
FROM capim_data.DASH_PRODUCTION.budgets b,
LATERAL FLATTEN(input => b.metadata:checkouts) f;
