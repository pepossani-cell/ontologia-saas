-- diagnostics__tag_dlt_loads_columns_v1.sql
-- Categoria: diagnostics
-- Descrição: Listar colunas do DLT_DATA.TAG._DLT_LOADS (para achar timestamp do load)

SELECT
  table_catalog,
  table_schema,
  table_name,
  column_name,
  data_type
FROM DLT_DATA.INFORMATION_SCHEMA.COLUMNS
WHERE table_schema = 'TAG'
  AND table_name = '_DLT_LOADS'
ORDER BY ordinal_position
;

