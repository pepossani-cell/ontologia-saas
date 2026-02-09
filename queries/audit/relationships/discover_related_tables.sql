-- Descobrir tabelas relacionadas em DASH_PRODUCTION

-- 1) Listar tabelas com nomes relacionados
SELECT table_name
FROM capim_data.INFORMATION_SCHEMA.TABLES
WHERE table_schema = 'DASH_PRODUCTION'
  AND (
    table_name ILIKE '%BUDGET%' OR
    table_name ILIKE '%FINANCIAL%' OR
    table_name ILIKE '%REGISTR%' OR
    table_name ILIKE '%TRANSACTION%' OR
    table_name ILIKE '%INSTALLMENT%' OR
    table_name ILIKE '%PAYMENT%' OR
    table_name ILIKE '%COMMISSION%' OR
    table_name ILIKE '%REVENUE%' OR
    table_name ILIKE '%POINT_OF_SALE%' OR
    table_name ILIKE '%CARD_BRAND%' OR
    table_name ILIKE '%FEE%'
  )
ORDER BY table_name;

-- 2) Colunas candidatas a relacionamento nas tabelas selecionadas
WITH related_tables AS (
    SELECT table_name
    FROM capim_data.INFORMATION_SCHEMA.TABLES
    WHERE table_schema = 'DASH_PRODUCTION'
      AND (
        table_name ILIKE '%BUDGET%' OR
        table_name ILIKE '%FINANCIAL%' OR
        table_name ILIKE '%REGISTR%' OR
        table_name ILIKE '%TRANSACTION%' OR
        table_name ILIKE '%INSTALLMENT%' OR
        table_name ILIKE '%PAYMENT%' OR
        table_name ILIKE '%COMMISSION%' OR
        table_name ILIKE '%REVENUE%' OR
        table_name ILIKE '%POINT_OF_SALE%' OR
        table_name ILIKE '%CARD_BRAND%' OR
        table_name ILIKE '%FEE%'
      )
)
SELECT table_name, column_name, data_type
FROM capim_data.INFORMATION_SCHEMA.COLUMNS
WHERE table_schema = 'DASH_PRODUCTION'
  AND table_name IN (SELECT table_name FROM related_tables)
  AND (
    column_name ILIKE '%_ID' OR
    column_name ILIKE '%ID_%' OR
    column_name ILIKE '%_ID_%' OR
    column_name ILIKE '%ID'
  )
ORDER BY table_name, column_name;
