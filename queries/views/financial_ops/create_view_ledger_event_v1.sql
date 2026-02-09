-- View: LEDGER_EVENT_V1
-- Ajuste o schema alvo antes de executar.
SET TARGET_SCHEMA = 'CAPIM_DATA_DEV.POSSANI_SANDBOX';

CREATE OR REPLACE VIEW IDENTIFIER($TARGET_SCHEMA || '.LEDGER_EVENT_V1') AS
WITH ops AS (
    SELECT
        fo.financial_registry_id,
        COUNT(*) AS ops_count,
        SUM(fo.amount) AS ops_amount_raw_sum,
        SUM(fo.amount) / 100 AS ops_amount_reais_sum,
        SUM(COALESCE(fo.fee, 0)) AS ops_fee_raw_sum,
        SUM(COALESCE(fo.fee, 0)) / 100 AS ops_fee_reais_sum,
        MAX(fo.payment_method) AS payment_method_any,
        MAX(fo.pay_mean) AS pay_mean_any
    FROM capim_data.DASH_PRODUCTION.financial_operations fo
    GROUP BY fo.financial_registry_id
),
rc AS (
    SELECT
        r.financial_registry_id,
        COUNT(*) AS receipts_count,
        SUM(r.amount) AS receipts_amount_raw_sum,
        SUM(r.amount) / 100 AS receipts_amount_reais_sum,
        MIN(COALESCE(r.payment_date, r.created_at)) AS first_cash_date,
        MAX(COALESCE(r.payment_date, r.created_at)) AS last_cash_date
    FROM capim_data.DASH_PRODUCTION.receipts r
    GROUP BY r.financial_registry_id
),
ps AS (
    SELECT
        fo.financial_registry_id,
        COUNT(*) AS payment_statements_count,
        SUM(ps.amount) AS payment_statements_amount_raw_sum,
        SUM(ps.amount) / 100 AS payment_statements_amount_reais_sum,
        MIN(ps.payment_date) AS first_payment_date,
        MAX(ps.payment_date) AS last_payment_date
    FROM capim_data.DASH_PRODUCTION.payment_statements ps
    JOIN capim_data.DASH_PRODUCTION.financial_operations fo
        ON fo.id = ps.financial_operation_id
    GROUP BY fo.financial_registry_id
)
SELECT
    fr.id AS ledger_event_id,
    fr.id AS financial_registry_id,
    fr.budget_id,
    fr.procedure_id,
    fr.clinic_id,
    fr.dentist_id,
    fr.user_id,
    fr.created_at AS event_date,
    fr.competency_date,
    fr.status AS registry_status,
    fr.kind AS registry_kind,
    fr.source AS registry_source,
    fr.installments_number,
    fr.amount AS registry_amount_raw,
    fr.amount / 100 AS registry_amount_reais,
    fr.outstanding_balance AS outstanding_balance_raw,
    fr.outstanding_balance / 100 AS outstanding_balance_reais,
    fr.fee AS registry_fee_raw,
    fr.fee / 100 AS registry_fee_reais,
    fr.payment_mean_id,
    fr.payment_statement_id,
    fr.remote_transaction_id,
    ops.ops_count,
    ops.ops_amount_raw_sum,
    ops.ops_amount_reais_sum,
    ops.ops_fee_raw_sum,
    ops.ops_fee_reais_sum,
    ops.payment_method_any,
    ops.pay_mean_any,
    ps.payment_statements_count,
    ps.payment_statements_amount_raw_sum,
    ps.payment_statements_amount_reais_sum,
    ps.first_payment_date AS cash_date,
    ps.last_payment_date,
    rc.receipts_count,
    rc.receipts_amount_raw_sum,
    rc.receipts_amount_reais_sum,
    rc.first_cash_date AS receipt_first_cash_date,
    rc.last_cash_date AS receipt_last_cash_date
FROM capim_data.DASH_PRODUCTION.financial_registries fr
LEFT JOIN ops ON ops.financial_registry_id = fr.id
LEFT JOIN ps ON ps.financial_registry_id = fr.id
LEFT JOIN rc ON rc.financial_registry_id = fr.id;
