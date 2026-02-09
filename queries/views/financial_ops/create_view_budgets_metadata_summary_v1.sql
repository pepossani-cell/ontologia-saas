-- View: BUDGETS_METADATA_SUMMARY_V1
-- Ajuste o schema alvo antes de executar.
SET TARGET_SCHEMA = 'CAPIM_DATA_DEV.POSSANI_SANDBOX';

CREATE OR REPLACE VIEW IDENTIFIER($TARGET_SCHEMA || '.BUDGETS_METADATA_SUMMARY_V1') AS
WITH procedures AS (
    SELECT
        b.id AS budget_id,
        TRY_TO_NUMBER(REGEXP_REPLACE(f.value:amount::VARCHAR, '[^0-9\\-]', '')) AS amount_raw
    FROM capim_data.DASH_PRODUCTION.budgets b,
    LATERAL FLATTEN(input => b.metadata:procedures) f
),
checkouts AS (
    SELECT
        b.id AS budget_id,
        TRY_TO_NUMBER(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9\\-]', '')) AS total_amount_raw
    FROM capim_data.DASH_PRODUCTION.budgets b,
    LATERAL FLATTEN(input => b.metadata:checkouts) f
),
procedure_commissions AS (
    SELECT
        b.id AS budget_id,
        TRY_TO_NUMBER(REGEXP_REPLACE(f.value:amount::VARCHAR, '[^0-9\\-]', '')) AS amount_raw
    FROM capim_data.DASH_PRODUCTION.budgets b,
    LATERAL FLATTEN(input => b.metadata:procedure_commissions) f
),
procedures_agg AS (
    SELECT
        budget_id,
        COUNT(*) AS procedures_count,
        SUM(amount_raw) AS procedures_amount_sum_raw,
        SUM(amount_raw) / 100 AS procedures_amount_sum_reais
    FROM procedures
    GROUP BY 1
),
checkouts_agg AS (
    SELECT
        budget_id,
        COUNT(*) AS checkouts_count,
        SUM(total_amount_raw) AS checkouts_amount_sum_raw,
        SUM(total_amount_raw) / 100 AS checkouts_amount_sum_reais
    FROM checkouts
    GROUP BY 1
),
procedure_commissions_agg AS (
    SELECT
        budget_id,
        COUNT(*) AS procedure_commissions_count,
        SUM(amount_raw) AS procedure_commissions_amount_sum_raw,
        SUM(amount_raw) / 100 AS procedure_commissions_amount_sum_reais
    FROM procedure_commissions
    GROUP BY 1
)
SELECT
    b.id AS budget_id,
    b.metadata:last_step::INTEGER AS last_step,
    TRY_TO_NUMBER(REGEXP_REPLACE(b.metadata:commission_amount::VARCHAR, '[^0-9\\-]', '')) AS commission_amount_raw,
    TRY_TO_NUMBER(REGEXP_REPLACE(b.metadata:commission_amount::VARCHAR, '[^0-9\\-]', '')) / 100 AS commission_amount_reais,
    TRY_TO_NUMBER(REGEXP_REPLACE(b.metadata:commission_amount::VARCHAR, '[^0-9\\-]', '')) = 0 AS is_commission_amount_zero,
    p.procedures_count,
    p.procedures_amount_sum_raw,
    p.procedures_amount_sum_reais,
    p.procedures_count > 0 AS has_procedures,
    p.procedures_amount_sum_raw = 0 AS procedures_sum_is_zero,
    c.checkouts_count,
    c.checkouts_amount_sum_raw,
    c.checkouts_amount_sum_reais,
    c.checkouts_count > 0 AS has_checkouts,
    c.checkouts_amount_sum_raw = 0 AS checkouts_sum_is_zero,
    pc.procedure_commissions_count,
    pc.procedure_commissions_amount_sum_raw,
    pc.procedure_commissions_amount_sum_reais,
    pc.procedure_commissions_count > 0 AS has_procedure_commissions,
    pc.procedure_commissions_amount_sum_raw = 0 AS procedure_commissions_sum_is_zero
FROM capim_data.DASH_PRODUCTION.budgets b
LEFT JOIN procedures_agg p ON p.budget_id = b.id
LEFT JOIN checkouts_agg c ON c.budget_id = b.id
LEFT JOIN procedure_commissions_agg pc ON pc.budget_id = b.id;
