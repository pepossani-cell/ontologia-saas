-- diagnostics__payfac_payment_method_values_v1.sql
-- Categoria: diagnostics
-- Descrição: Valores distintos de PAYMENT_METHOD em PAYFAC_TRANSACTIONS (processed)
SELECT
  LOWER(COALESCE(payment_method, '')) AS payment_method_norm,
  COUNT(*)::NUMBER AS cnt
FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
WHERE status = 'processed'
GROUP BY 1
ORDER BY cnt DESC
;

