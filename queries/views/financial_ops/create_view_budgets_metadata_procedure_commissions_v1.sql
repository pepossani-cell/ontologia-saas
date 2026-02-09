-- View: BUDGETS_METADATA_PROCEDURE_COMMISSIONS_V1
-- Ajuste o schema alvo antes de executar.
SET TARGET_SCHEMA = 'CAPIM_DATA_DEV.POSSANI_SANDBOX';

CREATE OR REPLACE VIEW IDENTIFIER($TARGET_SCHEMA || '.BUDGETS_METADATA_PROCEDURE_COMMISSIONS_V1') AS
SELECT
    b.id AS budget_id,
    f.index AS commission_idx,
    TRY_TO_NUMBER(REGEXP_REPLACE(f.value:amount::VARCHAR, '[^0-9\\-]', '')) AS amount_raw,
    TRY_TO_NUMBER(REGEXP_REPLACE(f.value:amount::VARCHAR, '[^0-9\\-]', '')) / 100 AS amount_reais,
    TRY_TO_NUMBER(REGEXP_REPLACE(f.value:amount::VARCHAR, '[^0-9\\-]', '')) = 0 AS is_amount_zero,
    f.value:procedure_type_id::INTEGER AS procedure_type_id,
    f.value:dentist_id::INTEGER AS dentist_id
FROM capim_data.DASH_PRODUCTION.budgets b,
LATERAL FLATTEN(input => b.metadata:procedure_commissions) f;
