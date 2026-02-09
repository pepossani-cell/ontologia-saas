-- View: PROCEDURES_AMOUNTS_CANONICAL_V1
-- Ajuste o schema alvo antes de executar.
SET TARGET_SCHEMA = 'CAPIM_DATA_DEV.POSSANI_SANDBOX';

CREATE OR REPLACE VIEW IDENTIFIER($TARGET_SCHEMA || '.PROCEDURES_AMOUNTS_CANONICAL_V1') AS
SELECT
    p.id AS procedure_id,
    p.procedure_type_id,
    p.clinic_id,
    p.patient_id,
    p.status,
    p.created_at,
    p.updated_at,
    p.done_at,
    p.amount AS amount_raw,
    CASE WHEN p.amount IS NOT NULL THEN p.amount / 100 ELSE NULL END AS amount_reais,
    p.amount = 0 AS is_amount_zero,
    p.amount < 0 AS is_amount_negative,
    p.outstanding_balance AS outstanding_balance_raw,
    CASE WHEN p.outstanding_balance IS NOT NULL THEN p.outstanding_balance / 100 ELSE NULL END AS outstanding_balance_reais,
    p.outstanding_balance = 0 AS is_outstanding_balance_zero,
    p.outstanding_balance < 0 AS is_outstanding_balance_negative
FROM capim_data.DASH_PRODUCTION.procedures p;
