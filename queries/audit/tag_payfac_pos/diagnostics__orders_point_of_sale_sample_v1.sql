-- diagnostics__orders_point_of_sale_sample_v1.sql
-- Categoria: diagnostics
-- Descrição: Amostra — ORDERS com kind='point_of_sale' (ver se parece “pedido de POS”)

SELECT
  'sample'::TEXT AS section,
  id,
  clinic_id,
  created_at,
  updated_at,
  status,
  payment_method,
  kind,
  source,
  total_amount,
  external_id,
  metadata
FROM CAPIM_DATA.DASH_PRODUCTION.ORDERS
WHERE kind::TEXT = 'point_of_sale'
ORDER BY created_at DESC
LIMIT 200
;

