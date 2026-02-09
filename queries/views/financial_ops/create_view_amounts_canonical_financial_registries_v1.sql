-- View: FINANCIAL_REGISTRIES_AMOUNTS_CANONICAL_V1
-- Ajuste o schema alvo antes de executar.
SET TARGET_SCHEMA = 'CAPIM_DATA_DEV.POSSANI_SANDBOX';

CREATE OR REPLACE VIEW IDENTIFIER($TARGET_SCHEMA || '.FINANCIAL_REGISTRIES_AMOUNTS_CANONICAL_V1') AS
SELECT
    fr.id AS financial_registry_id,
    fr.budget_id,
    fr.remote_transaction_id,
    fr.procedure_id,
    fr.clinic_id,
    fr.user_id,
    fr.status,
    fr.category,
    fr.kind,
    fr.source,
    fr.created_at,
    fr.updated_at,
    fr.amount AS amount_raw,
    CASE WHEN fr.amount IS NOT NULL THEN fr.amount / 100 ELSE NULL END AS amount_reais,
    fr.amount = 0 AS is_amount_zero,
    fr.amount < 0 AS is_amount_negative,
    fr.outstanding_balance AS outstanding_balance_raw,
    CASE WHEN fr.outstanding_balance IS NOT NULL THEN fr.outstanding_balance / 100 ELSE NULL END AS outstanding_balance_reais,
    fr.outstanding_balance = 0 AS is_outstanding_balance_zero,
    fr.outstanding_balance < 0 AS is_outstanding_balance_negative,
    fr.fee AS fee_raw,
    CASE WHEN fr.fee IS NOT NULL THEN fr.fee / 100 ELSE NULL END AS fee_reais,
    fr.fee = 0 AS is_fee_zero,
    fr.fee < 0 AS is_fee_negative
FROM capim_data.DASH_PRODUCTION.financial_registries fr;
