-- diagnostics__payfac_processed_cnt_current_week_v1.sql
-- Categoria: diagnostics
-- Descrição: Conta transações Payfac processed na semana corrente (DATE_TRUNC('week', CURRENT_DATE())).
WITH params AS (
  SELECT
    CURRENT_DATE()::DATE AS asof_date,
    DATE_TRUNC('week', CURRENT_DATE())::DATE AS current_week_start
)
SELECT
  'summary'::TEXT AS section,
  p.current_week_start,
  p.asof_date,
  COUNT(t.PAYFAC_TRANSACTION_ID)::NUMBER AS processed_rows_cnt,
  COUNT(DISTINCT t.PAYFAC_TRANSACTION_ID)::NUMBER AS processed_distinct_txn_cnt,
  COUNT(DISTINCT t.CLINIC_ID)::NUMBER AS processed_distinct_clinics_cnt,
  MIN(PAYFAC_TRANSACTION_DATE)::DATE AS min_tx_date,
  MAX(PAYFAC_TRANSACTION_DATE)::DATE AS max_tx_date
FROM params p
LEFT JOIN CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS t
  ON t.STATUS = 'processed'
 AND t.PAYFAC_TRANSACTION_DATE::DATE >= p.current_week_start
 AND t.PAYFAC_TRANSACTION_DATE::DATE <= p.asof_date
GROUP BY 1,2,3
;

