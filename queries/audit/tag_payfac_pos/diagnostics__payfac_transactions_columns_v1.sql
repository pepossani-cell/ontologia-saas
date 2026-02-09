-- diagnostics__payfac_transactions_columns_v1.sql
-- Categoria: diagnostics
-- Descrição: Lista colunas da tabela PAYFAC_TRANSACTIONS (para achar campo de valor).
SELECT
  column_name,
  data_type
FROM CAPIM_DATA.INFORMATION_SCHEMA.COLUMNS
WHERE table_schema = 'CAPIM_ANALYTICS'
  AND table_name = 'PAYFAC_TRANSACTIONS'
ORDER BY ordinal_position
;

