-- Validação de hipóteses de relacionamento (DASH_PRODUCTION)

-- H1: registries -> transactions -> financial_operations
SELECT
    COUNT(*) AS registries_rows,
    SUM(CASE WHEN r.transaction_id IS NULL THEN 1 ELSE 0 END) AS registries_without_transaction,
    SUM(CASE WHEN r.transaction_id IS NOT NULL AND t.id IS NOT NULL THEN 1 ELSE 0 END) AS registries_with_transaction,
    SUM(CASE WHEN t.financial_operation_id IS NOT NULL AND fo.id IS NOT NULL THEN 1 ELSE 0 END) AS transactions_with_financial_operation
FROM capim_data.DASH_PRODUCTION.registries r
LEFT JOIN capim_data.DASH_PRODUCTION.transactions t ON t.id = r.transaction_id
LEFT JOIN capim_data.DASH_PRODUCTION.financial_operations fo ON fo.id = t.financial_operation_id;

-- H2: budgets -> financial_registries -> financial_operations
SELECT
    COUNT(*) AS financial_registries_rows,
    SUM(CASE WHEN fr.budget_id IS NOT NULL AND b.id IS NOT NULL THEN 1 ELSE 0 END) AS fr_with_budget,
    SUM(CASE WHEN fo.financial_registry_id IS NOT NULL THEN 1 ELSE 0 END) AS fo_with_registry_id,
    SUM(CASE WHEN fo.financial_registry_id IS NOT NULL AND fr.id IS NOT NULL THEN 1 ELSE 0 END) AS fo_registry_matched
FROM capim_data.DASH_PRODUCTION.financial_registries fr
LEFT JOIN capim_data.DASH_PRODUCTION.budgets b ON b.id = fr.budget_id
LEFT JOIN capim_data.DASH_PRODUCTION.financial_operations fo ON fo.financial_registry_id = fr.id;

-- H3: remote_transactions -> financial_registries (via remote_transaction_id)
SELECT
    COUNT(*) AS remote_transactions_rows,
    SUM(CASE WHEN rt.id IS NOT NULL AND fr.id IS NOT NULL THEN 1 ELSE 0 END) AS remote_tx_matched_in_registries
FROM capim_data.DASH_PRODUCTION.remote_transactions rt
LEFT JOIN capim_data.DASH_PRODUCTION.financial_registries fr ON fr.remote_transaction_id = rt.id;

-- H4: remote_transactions -> points_of_sale -> card_brand_fees
SELECT
    COUNT(*) AS remote_transactions_rows,
    SUM(CASE WHEN rt.point_of_sale_id IS NOT NULL AND pos.id IS NOT NULL THEN 1 ELSE 0 END) AS rt_with_pos,
    SUM(CASE WHEN pos.id IS NOT NULL AND cbf.point_of_sale_id IS NOT NULL THEN 1 ELSE 0 END) AS pos_with_card_brand_fee
FROM capim_data.DASH_PRODUCTION.remote_transactions rt
LEFT JOIN capim_data.DASH_PRODUCTION.points_of_sale pos ON pos.id = rt.point_of_sale_id
LEFT JOIN capim_data.DASH_PRODUCTION.card_brand_fees cbf ON cbf.point_of_sale_id = pos.id;

-- H5: budgets -> budgeted_procedures -> commissions (via budget_id/procedure_id)
SELECT
    COUNT(*) AS commissions_rows,
    SUM(CASE WHEN c.budget_id IS NOT NULL AND b.id IS NOT NULL THEN 1 ELSE 0 END) AS commissions_with_budget,
    SUM(CASE WHEN c.procedure_id IS NOT NULL AND bp.procedure_id IS NOT NULL THEN 1 ELSE 0 END) AS commissions_with_budgeted_procedure
FROM capim_data.DASH_PRODUCTION.commissions c
LEFT JOIN capim_data.DASH_PRODUCTION.budgets b ON b.id = c.budget_id
LEFT JOIN capim_data.DASH_PRODUCTION.budgeted_procedures bp ON bp.procedure_id = c.procedure_id;

-- H6: budgets -> revenues (revenue_id)
SELECT
    COUNT(*) AS budgets_rows,
    SUM(CASE WHEN b.revenue_id IS NOT NULL AND r.id IS NOT NULL THEN 1 ELSE 0 END) AS budgets_with_revenue
FROM capim_data.DASH_PRODUCTION.budgets b
LEFT JOIN capim_data.DASH_PRODUCTION.revenues r ON r.id = b.revenue_id;

-- H7: transactions -> installments -> installmentable (distribution)
SELECT INSTALLMENTABLE_TYPE, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.installments
GROUP BY 1
ORDER BY cnt DESC;
