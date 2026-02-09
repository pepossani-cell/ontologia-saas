-- View: OUTSTANDING_BALANCE_QUALITY_V1
-- Ajuste o schema alvo antes de executar.
SET TARGET_SCHEMA = 'CAPIM_DATA_DEV.POSSANI_SANDBOX';

CREATE OR REPLACE VIEW IDENTIFIER($TARGET_SCHEMA || '.OUTSTANDING_BALANCE_QUALITY_V1') AS
SELECT
    'FINANCIAL_REGISTRIES' AS source_table,
    r.id AS entity_id,
    r.created_at,
    r.status,
    r.outstanding_balance AS outstanding_balance_raw,
    r.outstanding_balance / 100 AS outstanding_balance_reais,
    r.outstanding_balance IS NULL AS is_null,
    r.outstanding_balance < 0 AS is_negative,
    ABS(r.outstanding_balance / 100) > 10000000 AS is_outlier
FROM capim_data.DASH_PRODUCTION.financial_registries r

UNION ALL

SELECT
    'BUDGETS' AS source_table,
    b.id AS entity_id,
    b.created_at,
    b.status,
    b.outstanding_balance AS outstanding_balance_raw,
    b.outstanding_balance / 100 AS outstanding_balance_reais,
    b.outstanding_balance IS NULL AS is_null,
    b.outstanding_balance < 0 AS is_negative,
    ABS(b.outstanding_balance / 100) > 10000000 AS is_outlier
FROM capim_data.DASH_PRODUCTION.budgets b;
