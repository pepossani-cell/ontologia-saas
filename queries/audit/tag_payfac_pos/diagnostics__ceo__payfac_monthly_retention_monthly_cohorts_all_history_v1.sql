-- diagnostics__ceo__payfac_monthly_retention_monthly_cohorts_all_history_v1.sql
-- Categoria: diagnostics
-- Descrição: Retenção MENSAL por coorte MENSAL (Payfac) — história completa
--
-- Definições:
-- - Unidade (cliente): clinic_id
-- - Evento (atividade): >= 1 transação Payfac com status='processed' no mês
-- - Âncora do coorte (mensal): mês (DATE_TRUNC('month', ...)) da 2ª transação processed do clinic_id (ever)
--   (CFO: 1ª tende a ser teste pré-entrega da maquininha)
-- - Alinhamento de "tempo desde ativação": month_index = meses desde DATE_TRUNC('month', second_tx_date)
-- - Retenção: active_clinics / cohort_size, onde cohort_size = active_clinics no month_index=0
-- - Meses incompletos: para o mês corrente (em andamento), usamos retenção "últimos 30d" (rolling)
--   no lugar de "mês até agora", para evitar viés de MTD em apresentações.
--
-- Fonte Payfac (canônica): CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
-- Observação: PAYFAC_TRANSACTION_ID tem poucas duplicatas exatas; por robustez, deduplicamos por ID (mantém created_at mais recente).
WITH
params AS (
  SELECT
    CURRENT_DATE()::DATE AS asof_date,
    DATE_TRUNC('month', CURRENT_DATE())::DATE AS current_month_start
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
    DATE_TRUNC('month', s.second_tx_date)::DATE AS second_tx_month_start,
    DATE_TRUNC('month', p.PAYFAC_TRANSACTION_DATE)::DATE AS activity_month_start
  FROM payfac_dedup p
  JOIN second_tx s
    ON s.CLINIC_ID = p.CLINIC_ID
),

monthly_active_raw AS (
  SELECT
    cohort_month_start,
    activity_month_start,
    DATEDIFF('month', second_tx_month_start, activity_month_start)::NUMBER AS month_index,
    COUNT(DISTINCT CLINIC_ID)::NUMBER AS active_clinics
  FROM events
  WHERE activity_month_start >= second_tx_month_start
  GROUP BY 1,2,3
),

-- Remove o "mês até agora" (MTD) para coortes anteriores ao mês corrente; ele será substituído por últimos 30d.
monthly_active AS (
  SELECT
    m.cohort_month_start,
    m.month_index,
    m.active_clinics
  FROM monthly_active_raw m
  CROSS JOIN params p
  WHERE NOT (
    m.activity_month_start = p.current_month_start
    AND m.cohort_month_start < p.current_month_start
  )
),

cohort_sizes AS (
  SELECT
    cohort_month_start,
    MAX(IFF(month_index = 0, active_clinics, NULL))::NUMBER AS cohort_size
  FROM monthly_active_raw
  GROUP BY 1
),

cohorts_current AS (
  SELECT
    s.cohort_month_start,
    DATEDIFF('month', s.cohort_month_start, p.current_month_start)::NUMBER AS month_index
  FROM (SELECT DISTINCT DATE_TRUNC('month', second_tx_date)::DATE AS cohort_month_start FROM second_tx) s
  CROSS JOIN params p
  WHERE s.cohort_month_start < p.current_month_start
    AND DATEDIFF('month', s.cohort_month_start, p.current_month_start) >= 1
),

last30d_counts AS (
  SELECT
    DATE_TRUNC('month', s.second_tx_date)::DATE AS cohort_month_start,
    COUNT(DISTINCT p.CLINIC_ID)::NUMBER AS active_clinics
  FROM payfac_dedup p
  JOIN second_tx s
    ON s.CLINIC_ID = p.CLINIC_ID
  CROSS JOIN params pa
  WHERE p.PAYFAC_TRANSACTION_DATE::DATE >= DATEADD('day', -30, pa.asof_date)
    AND p.PAYFAC_TRANSACTION_DATE::DATE <= pa.asof_date
  GROUP BY 1
),

last30d_rows AS (
  SELECT
    c.cohort_month_start,
    c.month_index,
    COALESCE(l.active_clinics, 0)::NUMBER AS active_clinics
  FROM cohorts_current c
  LEFT JOIN last30d_counts l
    ON l.cohort_month_start = c.cohort_month_start
),

monthly_active_plus AS (
  SELECT cohort_month_start, month_index, active_clinics FROM monthly_active
  UNION ALL
  SELECT cohort_month_start, month_index, active_clinics FROM last30d_rows
),

out AS (
  SELECT
    'retention'::TEXT AS section,
    m.cohort_month_start,
    m.month_index,
    m.active_clinics,
    c.cohort_size,
    ROUND(100 * m.active_clinics / NULLIF(c.cohort_size, 0), 6) AS retention_pct
  FROM monthly_active_plus m
  JOIN cohort_sizes c
    ON c.cohort_month_start = m.cohort_month_start
  WHERE c.cohort_size IS NOT NULL
)

SELECT *
FROM out
ORDER BY cohort_month_start, month_index
;

