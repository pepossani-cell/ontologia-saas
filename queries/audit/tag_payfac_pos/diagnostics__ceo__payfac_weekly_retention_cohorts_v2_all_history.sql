-- diagnostics__ceo__payfac_weekly_retention_cohorts_v2_all_history.sql
-- Categoria: diagnostics
-- Descrição: Retenção semanal por coorte (Payfac) — ALL HISTORY (coortes ancorados na 1ª transação ever; status='processed')
--
-- v2: mesma definição da v1, mas usada para consumo "all history" (sem recortes no plot).
--
-- Definições (para leitura "CEO-ready"):
-- - Unidade (cliente): clinic_id
-- - Evento (atividade): >= 1 transação Payfac com status='processed' na semana
-- - Âncora do coorte: semana (DATE_TRUNC('week', ...)) da 1ª transação processed do clinic_id (ever)
-- - week_index: DATEDIFF('week', cohort_week_start, activity_week_start)
-- - Retenção: active_clinics / cohort_size, onde cohort_size = active_clinics no week_index=0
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
    DATE_TRUNC('week', f.first_tx_date)::DATE AS cohort_week_start,
    DATE_TRUNC('week', p.PAYFAC_TRANSACTION_DATE)::DATE AS activity_week_start
  FROM payfac_dedup p
  JOIN first_tx f
    ON f.CLINIC_ID = p.CLINIC_ID
),

weekly_active AS (
  SELECT
    cohort_week_start,
    DATEDIFF('week', cohort_week_start, activity_week_start)::NUMBER AS week_index,
    COUNT(DISTINCT CLINIC_ID)::NUMBER AS active_clinics
  FROM events
  WHERE activity_week_start >= cohort_week_start
  GROUP BY 1,2
),

cohort_sizes AS (
  SELECT
    cohort_week_start,
    MAX(IFF(week_index = 0, active_clinics, NULL))::NUMBER AS cohort_size
  FROM weekly_active
  GROUP BY 1
),

out AS (
  SELECT
    'retention'::TEXT AS section,
    w.cohort_week_start,
    w.week_index,
    DATEADD('week', w.week_index, w.cohort_week_start)::DATE AS week_start,
    w.active_clinics,
    c.cohort_size,
    ROUND(100 * w.active_clinics / NULLIF(c.cohort_size, 0), 6) AS retention_pct
  FROM weekly_active w
  JOIN cohort_sizes c
    ON c.cohort_week_start = w.cohort_week_start
  WHERE c.cohort_size IS NOT NULL
)

SELECT *
FROM out
ORDER BY cohort_week_start, week_index
;

