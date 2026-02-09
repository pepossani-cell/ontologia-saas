-- View: COMMISSIONS_METADATA_PROCEDURE_COMMISSIONS_V1
-- Ajuste o schema alvo antes de executar.
SET TARGET_SCHEMA = 'CAPIM_DATA_DEV.POSSANI_SANDBOX';

CREATE OR REPLACE VIEW IDENTIFIER($TARGET_SCHEMA || '.COMMISSIONS_METADATA_PROCEDURE_COMMISSIONS_V1') AS
SELECT
    c.id AS commission_id,
    c.budget_id,
    c.procedure_id,
    c.user_id,
    c.clinic_id,
    c.amount AS commission_amount_raw,
    c.amount / 100 AS commission_amount_reais,
    c.amount = 0 AS is_commission_amount_zero,
    c.amount < 0 AS is_commission_amount_negative,
    f.index AS procedure_commission_idx,
    f.value:id::NUMBER AS procedure_commission_id,
    f.value:procedure_type_id::NUMBER AS procedure_type_id,
    f.value:user_id::NUMBER AS procedure_user_id,
    f.value:clinic_id::NUMBER AS procedure_clinic_id,
    f.value:amount::NUMBER AS procedure_amount_raw,
    f.value:amount::NUMBER / 100 AS procedure_amount_reais,
    f.value:percentage::FLOAT AS procedure_percentage,
    f.value:created_at::TIMESTAMP_NTZ AS procedure_created_at,
    f.value:updated_at::TIMESTAMP_NTZ AS procedure_updated_at,
    c.created_at,
    c.updated_at
FROM capim_data.DASH_PRODUCTION.commissions c,
LATERAL FLATTEN(input => c.metadata:procedure_commissions) f;
