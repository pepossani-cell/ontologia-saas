-- diagnostics__capim_analytics_clinics_columns_v1.sql
-- Categoria: diagnostics
-- Descrição: Listar colunas da tabela CAPIM_ANALYTICS.CLINICS (para escolher campos canônicos)

SELECT
  'columns'::TEXT AS section,
  column_name,
  data_type,
  is_nullable,
  ordinal_position
FROM CAPIM_DATA.INFORMATION_SCHEMA.COLUMNS
WHERE table_schema = 'CAPIM_ANALYTICS'
  AND table_name = 'CLINICS'
ORDER BY ordinal_position
;

