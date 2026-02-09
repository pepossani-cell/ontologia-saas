-- 00) Inventario de schema (INFORMATION_SCHEMA)
SELECT column_name, data_type, is_nullable, ordinal_position
FROM capim_data.INFORMATION_SCHEMA.COLUMNS
WHERE table_schema = 'DASH_PRODUCTION'
  AND table_name = 'FINANCIAL_OPERATIONS'
ORDER BY ordinal_position;

SELECT column_name, data_type, is_nullable, ordinal_position
FROM capim_data.INFORMATION_SCHEMA.COLUMNS
WHERE table_schema = 'DASH_PRODUCTION'
  AND table_name = 'FINANCIAL_REGISTRIES'
ORDER BY ordinal_position;

SELECT column_name, data_type, is_nullable, ordinal_position
FROM capim_data.INFORMATION_SCHEMA.COLUMNS
WHERE table_schema = 'DASH_PRODUCTION'
  AND table_name = 'BUDGETS'
ORDER BY ordinal_position;
