-- diagnostics__ceo__payfac_weekly_retention_monthly_cohorts_all_history_v4.sql
-- Categoria: diagnostics
-- Descrição: Retenção semanal por coorte MENSAL (Payfac) — história completa
--
-- Definições:
-- - Unidade (cliente): clinic_id
-- - Evento (atividade): >= 1 transação Payfac com status='processed' na semana
-- - Âncora do coorte (mensal): mês (DATE_TRUNC('month', ...)) da 2ª transação processed do clinic_id (ever)
--   (CFO: 1ª tende a ser teste pré-entrega da maquininha)
-- - Alinhamento de "tempo desde ativação": week_index = semanas desde DATE_TRUNC('week', second_tx_date)
-- - Retenção: active_clinics / cohort_size, onde cohort_size = active_clinics no week_index=0
-- - Semana corrente (incompleta): substituímos o "W até agora" por "últimos 7 dias" (rolling),
--   para evitar viés de semana parcial em apresentações executivas.
--
-- Fonte Payfac (canônica): CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
-- Observação: PAYFAC_TRANSACTION_ID tem poucas duplicatas exatas; por robustez, deduplicamos por ID (mantém created_at mais recente).
WITH
params AS (
  SELECT
    CURRENT_DATE()::DATE AS asof_date,
    DATE_TRUNC('week', CURRENT_DATE())::DATE AS current_week_start
),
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

tx_ranked AS (
  SELECT
    p.CLINIC_ID,
    p.PAYFAC_TRANSACTION_DATE::DATE AS tx_date,
    p.PAYFAC_TRANSACTION_CREATED_AT,
    p.PAYFAC_TRANSACTION_ID,
    ROW_NUMBER() OVER (
      PARTITION BY p.CLINIC_ID
      ORDER BY p.PAYFAC_TRANSACTION_DATE ASC, p.PAYFAC_TRANSACTION_CREATED_AT ASC, p.PAYFAC_TRANSACTION_ID ASC
    ) AS rn
  FROM payfac_dedup p
),

second_tx AS (
  SELECT
    CLINIC_ID,
    tx_date AS second_tx_date
  FROM tx_ranked
  QUALIFY rn = 2
),

events AS (
  SELECT
    p.CLINIC_ID,
    DATE_TRUNC('month', s.second_tx_date)::DATE AS cohort_month_start,
    DATE_TRUNC('week', s.second_tx_date)::DATE AS second_tx_week_start,
    DATE_TRUNC('week', p.PAYFAC_TRANSACTION_DATE)::DATE AS activity_week_start
  FROM payfac_dedup p
  JOIN second_tx s
    ON s.CLINIC_ID = p.CLINIC_ID
),

weekly_active_raw AS (
  SELECT
    cohort_month_start,
    DATEDIFF('week', second_tx_week_start, activity_week_start)::NUMBER AS week_index,
    COUNT(DISTINCT CLINIC_ID)::NUMBER AS active_clinics
  FROM events
  CROSS JOIN params p
  WHERE activity_week_start >= second_tx_week_start
    -- Remove semana corrente parcial para week_index>=1 (W0 fica por definição).
    AND NOT (
      activity_week_start = p.current_week_start
      AND DATEDIFF('week', second_tx_week_start, activity_week_start) >= 1
    )
  GROUP BY 1,2
),

weekly_active AS (
  SELECT
    w.cohort_month_start,
    w.week_index,
    w.active_clinics,
    0::NUMBER AS is_last_7d
  FROM weekly_active_raw w
),

-- "Últimos 7 dias" (rolling) — alinhado na coluna correspondente à semana corrente (week_index relativo à semana da 2ª tx).
last7d_by_clinic AS (
  SELECT
    e.cohort_month_start,
    e.second_tx_week_start,
    e.CLINIC_ID,
    MAX(
      IFF(
        pd.PAYFAC_TRANSACTION_DATE::DATE >= DATEADD('day', -7, p.asof_date)
        AND pd.PAYFAC_TRANSACTION_DATE::DATE <= p.asof_date,
        1,
        0
      )
    )::NUMBER AS has_tx_last7d
  FROM (
    SELECT DISTINCT
      CLINIC_ID,
      cohort_month_start,
      second_tx_week_start
    FROM events
  ) e
  JOIN payfac_dedup pd
    ON pd.CLINIC_ID = e.CLINIC_ID
  CROSS JOIN params p
  GROUP BY 1,2,3
),
last7d_rows AS (
  SELECT
    l.cohort_month_start,
    DATEDIFF('week', l.second_tx_week_start, p.current_week_start)::NUMBER AS week_index,
    COUNT(DISTINCT IFF(l.has_tx_last7d = 1, l.CLINIC_ID, NULL))::NUMBER AS active_clinics,
    1::NUMBER AS is_last_7d
  FROM last7d_by_clinic l
  CROSS JOIN params p
  WHERE DATEDIFF('week', l.second_tx_week_start, p.current_week_start) >= 1
  GROUP BY 1,2,4
),

weekly_active_plus AS (
  SELECT cohort_month_start, week_index, active_clinics, is_last_7d FROM weekly_active
  UNION ALL
  SELECT cohort_month_start, week_index, active_clinics, is_last_7d FROM last7d_rows
),

cohort_sizes AS (
  SELECT
    cohort_month_start,
    MAX(IFF(week_index = 0, active_clinics, NULL))::NUMBER AS cohort_size
  FROM weekly_active_raw
  GROUP BY 1
),

out AS (
  SELECT
    'retention'::TEXT AS section,
    w.cohort_month_start,
    w.week_index,
    w.active_clinics,
    c.cohort_size,
    ROUND(100 * w.active_clinics / NULLIF(c.cohort_size, 0), 6) AS retention_pct,
    w.is_last_7d
  FROM weekly_active_plus w
  JOIN cohort_sizes c
    ON c.cohort_month_start = w.cohort_month_start
  WHERE c.cohort_size IS NOT NULL
)

SELECT *
FROM out
ORDER BY cohort_month_start, week_index
;

