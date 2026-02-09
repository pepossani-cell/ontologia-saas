-- diagnostics__tag_raw_loads_minmax_v1.sql
-- Categoria: diagnostics
-- Descrição: Janela de tempo dos loads no DLT raw (TAG)

SELECT
  MIN(CAST(inserted_at AS DATE)) AS min_load_date,
  MAX(CAST(inserted_at AS DATE)) AS max_load_date,
  COUNT(DISTINCT load_id)::NUMBER AS loads_cnt
FROM DLT_DATA.TAG._DLT_LOADS
;

