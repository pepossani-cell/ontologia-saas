-- Janela móvel (7d/15d/30d) — mix de POS `source` via SaaS (clínica × source)
--
-- Objetivo:
--   Caracterizar "como divide balcão" via SaaS, olhando quais `POINTS_OF_SALE.source`
--   estão ativas na janela, usando `REMOTE_TRANSACTIONS` como trilha transacional.
--
-- Definição (proxy):
-- - Consideramos uma POS source "ativa" na janela se houver >= K transações aprovadas (anti-ruído).
-- - `saas_has_multi_source` = COUNT(DISTINCT active_source) >= 2
--
-- Output:
--   1 linha por (clinic_id, point_of_sale_source) na janela.
--   Inclui shares por contagem e por amount.
--
WITH params AS (
  SELECT
    window_end,
    window_days,
    DATEADD('day', -window_days, window_end)::DATE AS window_start,
    min_tx_per_source
  FROM (
    SELECT * FROM VALUES
      (CURRENT_DATE()::DATE, 7::NUMBER, <<SAAS_MIN_TX_PER_SOURCE>>::NUMBER),
      (CURRENT_DATE()::DATE, 15::NUMBER, <<SAAS_MIN_TX_PER_SOURCE>>::NUMBER),
      (CURRENT_DATE()::DATE, 30::NUMBER, <<SAAS_MIN_TX_PER_SOURCE>>::NUMBER)
  ) v(window_end, window_days, min_tx_per_source)
),

universe_clinics AS (
  -- U1 ∪ U2:
  -- - U1: has_capim_pos = TRUE (vínculo)
  -- - U2: Payfac processed (atividade) em qualquer tempo
  WITH payfac_dedup AS (
    SELECT
      payfac_transaction_id,
      clinic_id,
      payfac_transaction_created_at,
      payfac_transaction_date,
      status
    FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
    QUALIFY ROW_NUMBER() OVER (
      PARTITION BY payfac_transaction_id
      ORDER BY payfac_transaction_created_at DESC
    ) = 1
  ),
  payfac_any AS (
    SELECT DISTINCT clinic_id
    FROM payfac_dedup
    WHERE clinic_id IS NOT NULL
      AND status = 'processed'
  ),
  clinics_has AS (
    SELECT clinic_id
    FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
    WHERE has_capim_pos = TRUE
      AND clinic_id IS NOT NULL
  )
  SELECT clinic_id FROM clinics_has
  UNION
  SELECT clinic_id FROM payfac_any
),

rt_window AS (
  SELECT
    r.clinic_id,
    r.point_of_sale_id,
    r.amount,
    r.created_at::DATE AS created_date,
    p.window_days
  FROM CAPIM_DATA.DASH_PRODUCTION.REMOTE_TRANSACTIONS r
  CROSS JOIN params p
  JOIN universe_clinics u
    ON u.clinic_id = r.clinic_id
  WHERE r.status = 'approved'
    AND r.created_at IS NOT NULL
    AND r.created_at::DATE BETWEEN p.window_start AND p.window_end
),

rt_with_source AS (
  SELECT
    r.clinic_id,
    pos.source AS point_of_sale_source,
    r.amount,
    r.window_days
  FROM rt_window r
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
    ON pos.id = r.point_of_sale_id
  WHERE r.point_of_sale_id IS NOT NULL
    AND pos.source IS NOT NULL
),

by_source AS (
  SELECT
    clinic_id,
    point_of_sale_source,
    window_days,
    COUNT(*)::NUMBER AS tx_cnt,
    SUM(amount)::NUMBER AS amount_sum
  FROM rt_with_source
  GROUP BY 1, 2, 3
),

active_sources AS (
  SELECT
    s.*
  FROM by_source s
  CROSS JOIN params p
  WHERE s.tx_cnt >= p.min_tx_per_source
),

with_totals AS (
  SELECT
    a.*,
    SUM(a.tx_cnt) OVER (PARTITION BY a.clinic_id, a.window_days)::NUMBER AS clinic_tx_cnt,
    SUM(a.amount_sum) OVER (PARTITION BY a.clinic_id, a.window_days)::NUMBER AS clinic_amount_sum
  FROM active_sources a
)

SELECT
  clinic_id,
  window_days,
  point_of_sale_source,
  tx_cnt,
  amount_sum,
  clinic_tx_cnt,
  clinic_amount_sum,
  ROUND(100 * tx_cnt / NULLIF(clinic_tx_cnt, 0), 4) AS pct_of_clinic_tx_cnt,
  ROUND(100 * amount_sum / NULLIF(clinic_amount_sum, 0), 4) AS pct_of_clinic_amount_sum
FROM with_totals
ORDER BY clinic_id, window_days, tx_cnt DESC;

