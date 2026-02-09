-- View: BUDGETS_METADATA_PROCEDURES_V1
-- Ajuste o schema alvo antes de executar.
SET TARGET_SCHEMA = 'CAPIM_DATA_DEV.POSSANI_SANDBOX';

CREATE OR REPLACE VIEW IDENTIFIER($TARGET_SCHEMA || '.BUDGETS_METADATA_PROCEDURES_V1') AS
SELECT
    b.id AS budget_id,
    f.index AS procedure_idx,
    f.value:procedure_type_id::INTEGER AS procedure_type_id,
    f.value:id::VARCHAR AS procedure_id,
    f.value:name::VARCHAR AS procedure_name,
    f.value:tooth::VARCHAR AS tooth,
    f.value:tooth_surfaces AS tooth_surfaces,
    TRY_TO_NUMBER(REGEXP_REPLACE(f.value:amount::VARCHAR, '[^0-9\\-]', '')) AS amount_raw,
    TRY_TO_NUMBER(REGEXP_REPLACE(f.value:amount::VARCHAR, '[^0-9\\-]', '')) / 100 AS amount_reais,
    TRY_TO_NUMBER(REGEXP_REPLACE(f.value:amount::VARCHAR, '[^0-9\\-]', '')) = 0 AS is_amount_zero,
    f.value:dentist_id::INTEGER AS dentist_id,
    f.value:dentist_name::VARCHAR AS dentist_name,
    TRY_TO_NUMBER(REGEXP_REPLACE(f.value:commission.amount::VARCHAR, '[^0-9\\-]', '')) AS commission_amount_raw,
    TRY_TO_NUMBER(REGEXP_REPLACE(f.value:commission.amount::VARCHAR, '[^0-9\\-]', '')) / 100 AS commission_amount_reais,
    TRY_TO_NUMBER(REGEXP_REPLACE(f.value:commission.amount::VARCHAR, '[^0-9\\-]', '')) = 0 AS is_commission_amount_zero,
    f.value:commission.type::VARCHAR AS commission_type,
    f.value:commission.procedure_type_id::INTEGER AS commission_procedure_type_id,
    f.value:commission.dentist_id::INTEGER AS commission_dentist_id
FROM capim_data.DASH_PRODUCTION.budgets b,
LATERAL FLATTEN(input => b.metadata:procedures) f;
