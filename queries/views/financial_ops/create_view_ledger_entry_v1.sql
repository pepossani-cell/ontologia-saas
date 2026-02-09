-- View: LEDGER_ENTRY_V1
-- Ajuste o schema alvo antes de executar.
SET TARGET_SCHEMA = 'CAPIM_DATA_DEV.POSSANI_SANDBOX';

CREATE OR REPLACE VIEW IDENTIFIER($TARGET_SCHEMA || '.LEDGER_ENTRY_V1') AS
WITH base_ops AS (
    SELECT
        fo.id AS financial_operation_id,
        fo.financial_registry_id,
        fr.budget_id,
        fr.procedure_id,
        fr.clinic_id,
        fo.created_at AS posting_date,
        fo.status AS operation_status,
        fo.payment_method,
        fo.amount AS amount_raw,
        fo.amount / 100 AS amount_reais,
        COALESCE(fo.fee, 0) AS fee_raw,
        COALESCE(fo.fee, 0) / 100 AS fee_reais
    FROM capim_data.DASH_PRODUCTION.financial_operations fo
    JOIN capim_data.DASH_PRODUCTION.financial_registries fr
        ON fr.id = fo.financial_registry_id
),
base_receipts AS (
    SELECT
        r.id AS receipt_id,
        r.financial_registry_id,
        fr.budget_id,
        fr.procedure_id,
        fr.clinic_id,
        COALESCE(r.payment_date, r.created_at) AS posting_date,
        r.amount AS amount_raw,
        r.amount / 100 AS amount_reais
    FROM capim_data.DASH_PRODUCTION.receipts r
    JOIN capim_data.DASH_PRODUCTION.financial_registries fr
        ON fr.id = r.financial_registry_id
),
base_payment_statements AS (
    SELECT
        ps.id AS payment_statement_id,
        fo.financial_registry_id,
        fr.budget_id,
        fr.procedure_id,
        fr.clinic_id,
        ps.payment_date AS posting_date,
        ps.amount AS amount_raw,
        ps.amount / 100 AS amount_reais
    FROM capim_data.DASH_PRODUCTION.payment_statements ps
    JOIN capim_data.DASH_PRODUCTION.financial_operations fo
        ON fo.id = ps.financial_operation_id
    JOIN capim_data.DASH_PRODUCTION.financial_registries fr
        ON fr.id = fo.financial_registry_id
)
SELECT
    'OPERATION' AS entry_source,
    o.financial_registry_id,
    o.budget_id,
    o.procedure_id,
    o.clinic_id,
    o.financial_operation_id,
    NULL AS receipt_id,
    o.posting_date,
    'ACCOUNTS_RECEIVABLE' AS account,
    CASE WHEN o.amount_raw >= 0 THEN 'DEBIT' ELSE 'CREDIT' END AS dc,
    ABS(o.amount_raw) AS amount_raw,
    ABS(o.amount_reais) AS amount_reais
FROM base_ops o

UNION ALL

SELECT
    'OPERATION' AS entry_source,
    o.financial_registry_id,
    o.budget_id,
    o.procedure_id,
    o.clinic_id,
    o.financial_operation_id,
    NULL AS receipt_id,
    o.posting_date,
    'REVENUE' AS account,
    CASE WHEN o.amount_raw >= 0 THEN 'CREDIT' ELSE 'DEBIT' END AS dc,
    ABS(o.amount_raw) AS amount_raw,
    ABS(o.amount_reais) AS amount_reais
FROM base_ops o

UNION ALL

SELECT
    'FEE' AS entry_source,
    o.financial_registry_id,
    o.budget_id,
    o.procedure_id,
    o.clinic_id,
    o.financial_operation_id,
    NULL AS receipt_id,
    o.posting_date,
    'FEE_EXPENSE' AS account,
    'DEBIT' AS dc,
    ABS(o.fee_raw) AS amount_raw,
    ABS(o.fee_reais) AS amount_reais
FROM base_ops o
WHERE o.fee_raw IS NOT NULL AND o.fee_raw <> 0

UNION ALL

SELECT
    'FEE' AS entry_source,
    o.financial_registry_id,
    o.budget_id,
    o.procedure_id,
    o.clinic_id,
    o.financial_operation_id,
    NULL AS receipt_id,
    o.posting_date,
    'ACCOUNTS_RECEIVABLE' AS account,
    'CREDIT' AS dc,
    ABS(o.fee_raw) AS amount_raw,
    ABS(o.fee_reais) AS amount_reais
FROM base_ops o
WHERE o.fee_raw IS NOT NULL AND o.fee_raw <> 0

UNION ALL

SELECT
    'PAYMENT_STATEMENT' AS entry_source,
    p.financial_registry_id,
    p.budget_id,
    p.procedure_id,
    p.clinic_id,
    NULL AS financial_operation_id,
    NULL AS receipt_id,
    p.posting_date,
    'CASH' AS account,
    'DEBIT' AS dc,
    ABS(p.amount_raw) AS amount_raw,
    ABS(p.amount_reais) AS amount_reais
FROM base_payment_statements p

UNION ALL

SELECT
    'PAYMENT_STATEMENT' AS entry_source,
    p.financial_registry_id,
    p.budget_id,
    p.procedure_id,
    p.clinic_id,
    NULL AS financial_operation_id,
    NULL AS receipt_id,
    p.posting_date,
    'ACCOUNTS_RECEIVABLE' AS account,
    'CREDIT' AS dc,
    ABS(p.amount_raw) AS amount_raw,
    ABS(p.amount_reais) AS amount_reais
FROM base_payment_statements p

UNION ALL

SELECT
    'RECEIPT_FALLBACK' AS entry_source,
    r.financial_registry_id,
    r.budget_id,
    r.procedure_id,
    r.clinic_id,
    NULL AS financial_operation_id,
    r.receipt_id,
    r.posting_date,
    'CASH' AS account,
    'DEBIT' AS dc,
    ABS(r.amount_raw) AS amount_raw,
    ABS(r.amount_reais) AS amount_reais
FROM base_receipts r

UNION ALL

SELECT
    'RECEIPT_FALLBACK' AS entry_source,
    r.financial_registry_id,
    r.budget_id,
    r.procedure_id,
    r.clinic_id,
    NULL AS financial_operation_id,
    r.receipt_id,
    r.posting_date,
    'ACCOUNTS_RECEIVABLE' AS account,
    'CREDIT' AS dc,
    ABS(r.amount_raw) AS amount_raw,
    ABS(r.amount_reais) AS amount_reais
FROM base_receipts r;
