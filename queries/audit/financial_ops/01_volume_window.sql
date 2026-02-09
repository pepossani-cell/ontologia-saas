-- 01) Volume e janela temporal
SELECT COUNT(*) AS row_count,
       MIN(CREATED_AT) AS min_created_at,
       MAX(CREATED_AT) AS max_created_at,
       MIN(UPDATED_AT) AS min_updated_at,
       MAX(UPDATED_AT) AS max_updated_at
FROM capim_data.DASH_PRODUCTION.financial_operations;

SELECT COUNT(*) AS row_count,
       MIN(CREATED_AT) AS min_created_at,
       MAX(CREATED_AT) AS max_created_at,
       MIN(UPDATED_AT) AS min_updated_at,
       MAX(UPDATED_AT) AS max_updated_at
FROM capim_data.DASH_PRODUCTION.financial_registries;

SELECT COUNT(*) AS row_count,
       MIN(CREATED_AT) AS min_created_at,
       MAX(CREATED_AT) AS max_created_at,
       MIN(UPDATED_AT) AS min_updated_at,
       MAX(UPDATED_AT) AS max_updated_at,
       MIN(VALID_UNTIL) AS min_valid_until,
       MAX(VALID_UNTIL) AS max_valid_until
FROM capim_data.DASH_PRODUCTION.budgets;
