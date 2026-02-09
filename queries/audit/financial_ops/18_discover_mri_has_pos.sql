-- 18) Discovery: coluna de POS/maquininha na CLINIC_MOST_RELEVANT_INFO (MRI)

USE DATABASE CAPIM_DATA_DEV;

SELECT
    table_schema,
    table_name,
    column_name,
    data_type
FROM CAPIM_DATA_DEV.INFORMATION_SCHEMA.COLUMNS
WHERE table_name ILIKE 'CLINIC_MOST_RELEVANT_INFO'
  AND (
        column_name ILIKE '%POS%'
        OR column_name ILIKE '%POINT_OF_SALE%'
        OR column_name ILIKE '%MAQUIN%'
        OR column_name ILIKE '%CARD%'
        OR column_name ILIKE '%ACCREDIT%'
        OR column_name ILIKE '%TERMINAL%'
  )
ORDER BY column_name;

