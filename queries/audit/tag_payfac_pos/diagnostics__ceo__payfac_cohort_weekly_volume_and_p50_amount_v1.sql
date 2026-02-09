-- diagnostics__ceo__payfac_cohort_weekly_volume_and_p50_amount_v1.sql
-- Categoria: diagnostics
-- Descrição: Por coorte (mês da 1ª transação), compara volume semanal de transações e P50 do valor total semanal (por clínica)
--
-- Definições:
-- - Coorte: mês (DATE_TRUNC('month')) da 1ª transação ever (status='processed') da clínica.
-- - Eixo X: week_index = semanas desde DATE_TRUNC('week', first_tx_date) (W0 = semana da 1ª transação).
-- - Volume semanal (tx_cnt_total): total de transações processed na semana, somando todas as clínicas do coorte.
-- - Valor total semanal por clínica (amount_sum_clinic_week): soma de TRANSACTION_AMOUNT da clínica na semana.
-- - P50 do valor total semanal (amount_sum_p50_per_clinic): mediana de amount_sum_clinic_week dentro do coorte/semana.
--
-- Fonte Payfac (canônica): CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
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

events AS (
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

clinic_week AS (
  SELECT
    cohort_month_start,
    DATEDIFF('week', first_tx_week_start, activity_week_start)::NUMBER AS week_index,
    CLINIC_ID,
    COUNT(*)::NUMBER AS tx_cnt_clinic_week,
    SUM(TRANSACTION_AMOUNT)::NUMBER AS amount_sum_clinic_week
  FROM events
  WHERE activity_week_start >= first_tx_week_start
  GROUP BY 1,2,3
),

agg AS (
  SELECT
    'cohort_week'::TEXT AS section,
    cohort_month_start,
    week_index,
    COUNT(DISTINCT CLINIC_ID)::NUMBER AS clinics_active,
    SUM(tx_cnt_clinic_week)::NUMBER AS tx_cnt_total,
    SUM(amount_sum_clinic_week)::NUMBER AS amount_sum_total,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY tx_cnt_clinic_week) AS tx_cnt_p50_per_clinic,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY amount_sum_clinic_week) AS amount_sum_p50_per_clinic
  FROM clinic_week
  GROUP BY 1,2,3
)

SELECT *
FROM agg
ORDER BY cohort_month_start, week_index
;

