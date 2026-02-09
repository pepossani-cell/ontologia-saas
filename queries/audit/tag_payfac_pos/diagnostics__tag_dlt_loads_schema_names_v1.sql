-- diagnostics__tag_dlt_loads_schema_names_v1.sql
-- Categoria: diagnostics
-- Descrição: Valores de schema_name presentes em DLT_DATA.TAG._DLT_LOADS

SELECT
  LOWER(schema_name) AS schema_name,
  COUNT(*)::NUMBER AS rows_cnt,
  COUNT(DISTINCT load_id)::NUMBER AS loads_cnt,
  MIN(CAST(inserted_at AS DATE)) AS min_load_date,
  MAX(CAST(inserted_at AS DATE)) AS max_load_date
FROM DLT_DATA.TAG._DLT_LOADS
GROUP BY 1
ORDER BY loads_cnt DESC
;

