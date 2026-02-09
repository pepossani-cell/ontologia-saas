-- View: AMOUNTS_CANONICAL_UNION_V1
-- Ajuste o schema alvo antes de executar.
SET TARGET_SCHEMA = 'CAPIM_DATA_DEV.POSSANI_SANDBOX';

CREATE OR REPLACE VIEW IDENTIFIER($TARGET_SCHEMA || '.AMOUNTS_CANONICAL_UNION_V1') AS
SELECT
    'financial_operations' AS source_table,
    fo.financial_operation_id AS source_id,
    fo.created_at,
    fo.updated_at,
    'amount' AS amount_type,
    fo.amount_raw,
    fo.amount_reais,
    fo.is_amount_zero AS is_zero,
    fo.is_amount_negative AS is_negative
FROM IDENTIFIER($TARGET_SCHEMA || '.FINANCIAL_OPERATIONS_AMOUNTS_CANONICAL_V1') fo
UNION ALL
SELECT
    'financial_operations' AS source_table,
    fo.financial_operation_id AS source_id,
    fo.created_at,
    fo.updated_at,
    'fee' AS amount_type,
    fo.fee_raw AS amount_raw,
    fo.fee_reais AS amount_reais,
    fo.is_fee_zero AS is_zero,
    fo.is_fee_negative AS is_negative
FROM IDENTIFIER($TARGET_SCHEMA || '.FINANCIAL_OPERATIONS_AMOUNTS_CANONICAL_V1') fo
UNION ALL
SELECT
    'financial_registries' AS source_table,
    fr.financial_registry_id AS source_id,
    fr.created_at,
    fr.updated_at,
    'amount' AS amount_type,
    fr.amount_raw,
    fr.amount_reais,
    fr.is_amount_zero AS is_zero,
    fr.is_amount_negative AS is_negative
FROM IDENTIFIER($TARGET_SCHEMA || '.FINANCIAL_REGISTRIES_AMOUNTS_CANONICAL_V1') fr
UNION ALL
SELECT
    'financial_registries' AS source_table,
    fr.financial_registry_id AS source_id,
    fr.created_at,
    fr.updated_at,
    'fee' AS amount_type,
    fr.fee_raw AS amount_raw,
    fr.fee_reais AS amount_reais,
    fr.is_fee_zero AS is_zero,
    fr.is_fee_negative AS is_negative
FROM IDENTIFIER($TARGET_SCHEMA || '.FINANCIAL_REGISTRIES_AMOUNTS_CANONICAL_V1') fr
UNION ALL
SELECT
    'financial_registries' AS source_table,
    fr.financial_registry_id AS source_id,
    fr.created_at,
    fr.updated_at,
    'outstanding_balance' AS amount_type,
    fr.outstanding_balance_raw AS amount_raw,
    fr.outstanding_balance_reais AS amount_reais,
    fr.is_outstanding_balance_zero AS is_zero,
    fr.is_outstanding_balance_negative AS is_negative
FROM IDENTIFIER($TARGET_SCHEMA || '.FINANCIAL_REGISTRIES_AMOUNTS_CANONICAL_V1') fr
UNION ALL
SELECT
    'budgets' AS source_table,
    b.budget_id AS source_id,
    b.created_at,
    b.updated_at,
    'total_amount' AS amount_type,
    b.total_amount_raw AS amount_raw,
    b.total_amount_reais AS amount_reais,
    b.is_total_amount_zero AS is_zero,
    b.is_total_amount_negative AS is_negative
FROM IDENTIFIER($TARGET_SCHEMA || '.BUDGETS_AMOUNTS_CANONICAL_V1') b
UNION ALL
SELECT
    'budgets' AS source_table,
    b.budget_id AS source_id,
    b.created_at,
    b.updated_at,
    'discount_amount' AS amount_type,
    b.discount_amount_raw AS amount_raw,
    b.discount_amount_reais AS amount_reais,
    b.is_discount_amount_zero AS is_zero,
    b.is_discount_amount_negative AS is_negative
FROM IDENTIFIER($TARGET_SCHEMA || '.BUDGETS_AMOUNTS_CANONICAL_V1') b
UNION ALL
SELECT
    'budgets' AS source_table,
    b.budget_id AS source_id,
    b.created_at,
    b.updated_at,
    'outstanding_balance' AS amount_type,
    b.outstanding_balance_raw AS amount_raw,
    b.outstanding_balance_reais AS amount_reais,
    b.is_outstanding_balance_zero AS is_zero,
    b.is_outstanding_balance_negative AS is_negative
FROM IDENTIFIER($TARGET_SCHEMA || '.BUDGETS_AMOUNTS_CANONICAL_V1') b
UNION ALL
SELECT
    'procedures' AS source_table,
    p.procedure_id AS source_id,
    p.created_at,
    p.updated_at,
    'amount' AS amount_type,
    p.amount_raw,
    p.amount_reais,
    p.is_amount_zero AS is_zero,
    p.is_amount_negative AS is_negative
FROM IDENTIFIER($TARGET_SCHEMA || '.PROCEDURES_AMOUNTS_CANONICAL_V1') p
UNION ALL
SELECT
    'procedures' AS source_table,
    p.procedure_id AS source_id,
    p.created_at,
    p.updated_at,
    'outstanding_balance' AS amount_type,
    p.outstanding_balance_raw AS amount_raw,
    p.outstanding_balance_reais AS amount_reais,
    p.is_outstanding_balance_zero AS is_zero,
    p.is_outstanding_balance_negative AS is_negative
FROM IDENTIFIER($TARGET_SCHEMA || '.PROCEDURES_AMOUNTS_CANONICAL_V1') p;
