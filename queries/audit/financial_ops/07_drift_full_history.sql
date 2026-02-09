-- 07) Drift temporal (todo historico)
SELECT DATE_TRUNC('month', CREATED_AT) AS month, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.financial_operations
GROUP BY 1 ORDER BY 1;

SELECT DATE_TRUNC('month', CREATED_AT) AS month, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.financial_registries
GROUP BY 1 ORDER BY 1;

SELECT DATE_TRUNC('month', CREATED_AT) AS month, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.budgets
GROUP BY 1 ORDER BY 1;
