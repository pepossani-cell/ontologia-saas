-- 02) Dominios (valores possiveis)
SELECT STATUS, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.financial_operations
GROUP BY STATUS ORDER BY cnt DESC;

SELECT CATEGORY, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.financial_registries
GROUP BY CATEGORY ORDER BY cnt DESC;

SELECT STATUS, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.budgets
GROUP BY STATUS ORDER BY cnt DESC;
