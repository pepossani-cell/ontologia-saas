-- diagnostics__ceo__payfac_cohort_month__volume_and_p50_total_amount_first4w_v1.sql
-- Categoria: diagnostics
-- Descrição: Por coorte mensal (âncora = 1ª transação ever), comparar:
--   (1) volume de transações (total nas primeiras 4 semanas)
--   (2) P50 do valor total por clínica (soma nas primeiras 4 semanas)
--
-- Definições:
-- - Unidade: clinic_id
-- - Transação válida: status='processed'
-- - Coorte mensal: DATE_TRUNC('month', first_tx_date)
-- - Janela de comparação: semanas W0..W3 (4 semanas) desde DATE_TRUNC('week', first_tx_date)
-- - "Valor total" = SUM(transaction_amount) por clínica na janela (escala original Payfac)
--
-- Fonte: CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
-- Observação: PAYFAC_TRANSACTION_ID tem poucas duplicatas exatas; por robustez, deduplicamos por ID (mantém created_at mais recente).
--
WITH
payfac_dedup AS (
  SELECT
    t.PAYFAC_TRANSACTION_ID,
    t.CLINIC_ID,
    t.PAYFAC_TRANSACTION_CREATED_AT,
    t.PAYFAC_TRANSACTION_DATE,
    t.TRANSACTION_AMOUNT,
    t.STATUS
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS t
  WHERE t.CLINIC_ID IS NOT NULL
    AND t.PAYFAC_TRANSACTION_DATE IS NOT NULL
    AND t.STATUS = 'processed'
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY t.PAYFAC_TRANSACTION_ID
    ORDER BY t.PAYFAC_TRANSACTION_CREATED_AT DESC
  ) = 1
),

first_tx AS (
  SELECT
    CLINIC_ID,
    MIN(PAYFAC_TRANSACTION_DATE)::DATE AS first_tx_date
  FROM payfac_dedup
  GROUP BY 1
),

tx_enriched AS (
  SELECT
    p.CLINIC_ID,
    DATE_TRUNC('month', f.first_tx_date)::DATE AS cohort_month_start,
    DATE_TRUNC('week', f.first_tx_date)::DATE AS first_tx_week_start,
    DATE_TRUNC('week', p.PAYFAC_TRANSACTION_DATE)::DATE AS activity_week_start,
    p.TRANSACTION_AMOUNT
  FROM payfac_dedup p
  JOIN first_tx f
    ON f.CLINIC_ID = p.CLINIC_ID
),

tx_first4w AS (
  SELECT
    *
  FROM tx_enriched
  WHERE activity_week_start >= first_tx_week_start
    AND DATEDIFF('week', first_tx_week_start, activity_week_start) BETWEEN 0 AND 3
),

clinic_agg AS (
  SELECT
    cohort_month_start,
    CLINIC_ID,
    COUNT(*)::NUMBER AS tx_cnt_first4w,
    SUM(TRANSACTION_AMOUNT)::NUMBER AS total_amount_first4w
  FROM tx_first4w
  GROUP BY 1,2
),

cohort_agg AS (
  SELECT
    cohort_month_start,
    COUNT(DISTINCT clinic_id)::NUMBER AS clinics_cnt,
    SUM(tx_cnt_first4w)::NUMBER AS tx_cnt_first4w_total,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY total_amount_first4w)::NUMBER AS p50_total_amount_first4w_per_clinic
  FROM clinic_agg
  GROUP BY 1
),

out AS (
  SELECT
    'by_cohort_month'::TEXT AS section,
    cohort_month_start,
    clinics_cnt,
    tx_cnt_first4w_total,
    p50_total_amount_first4w_per_clinic
  FROM cohort_agg
)

SELECT *
FROM out
ORDER BY cohort_month_start
;

