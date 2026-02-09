-- Metabase — Dataset (1 linha por clínica)
-- Tema: Capininha ativa (Payfac) × coverage TAG (histórico/snapshot)
--
-- Objetivo:
--   - suportar painéis com janelas rolling (7/15/30d)
--   - identificar clínicas com Capininha ativa mas sem dados TAG
--
-- Fontes (BI-safe):
--   - CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS  (Capininha-only; atividade)
--   - CAPIM_DATA.CAPIM_ANALYTICS.CLINICS              (snapshot; vínculo e âncoras)
--   - CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS (histórico; presença TAG)
--   - CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS            (snapshot; presença TAG)
--
-- Guardrails:
--   - Payfac: dedupe por payfac_transaction_id (manter created_at mais recente)
--   - Atividade: status='processed'
--   - Rolling windows: usam CURRENT_DATE() (troque por variável do Metabase se quiser)

WITH params AS (
  SELECT
    CURRENT_DATE()::DATE AS asof_date,
    7::NUMBER AS win_7d,
    15::NUMBER AS win_15d,
    30::NUMBER AS win_30d
),

/* Payfac (Capininha-only) — dedupe */
payfac_dedup AS (
  SELECT
    payfac_transaction_id,
    clinic_id,
    payfac_transaction_created_at,
    payfac_transaction_date,
    transaction_amount,
    status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY payfac_transaction_id
    ORDER BY payfac_transaction_created_at DESC
  ) = 1
),
payfac_processed AS (
  SELECT
    clinic_id,
    payfac_transaction_date,
    payfac_transaction_created_at,
    transaction_amount
  FROM payfac_dedup
  WHERE status = 'processed'
    AND clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
),
payfac_by_clinic AS (
  SELECT
    clinic_id,
    MIN(payfac_transaction_date) AS first_payfac_tx_date_processed,
    MAX(payfac_transaction_date) AS last_payfac_tx_date_processed,
    MIN(payfac_transaction_created_at) AS first_payfac_tx_created_at_processed,
    MAX(payfac_transaction_created_at) AS last_payfac_tx_created_at_processed,
    COUNT(*)::NUMBER AS payfac_tx_processed_all_time,
    SUM(transaction_amount)::NUMBER AS payfac_amount_sum_all_time
  FROM payfac_processed
  GROUP BY 1
),
payfac_activity_windows AS (
  SELECT
    pbc.*,
    IFF(
      last_payfac_tx_date_processed >= DATEADD('day', -((SELECT win_7d FROM params) - 1), (SELECT asof_date FROM params)),
      TRUE,
      FALSE
    ) AS is_payfac_active_7d,
    IFF(
      last_payfac_tx_date_processed >= DATEADD('day', -((SELECT win_15d FROM params) - 1), (SELECT asof_date FROM params)),
      TRUE,
      FALSE
    ) AS is_payfac_active_15d,
    IFF(
      last_payfac_tx_date_processed >= DATEADD('day', -((SELECT win_30d FROM params) - 1), (SELECT asof_date FROM params)),
      TRUE,
      FALSE
    ) AS is_payfac_active_30d
  FROM payfac_by_clinic pbc
),

/* CLINICS snapshot (vínculo + âncoras prontas) */
clinics AS (
  SELECT
    clinic_id,
    COALESCE(has_capim_pos, FALSE) AS has_capim_pos,
    first_pos_order_created_at,
    has_partnership_pos,
    partnership_pos_acquired_at
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
  WHERE clinic_id IS NOT NULL
),

/* TAG presence (coverage) */
tag_history_clinics AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS
  WHERE clinic_id IS NOT NULL
),
tag_snapshot_clinics AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS
  WHERE clinic_id IS NOT NULL
)

SELECT
  c.clinic_id,

  /* vínculo e âncoras CLINICS */
  c.has_capim_pos,
  c.first_pos_order_created_at,
  /* opcional (sem semântica documentada; manter apenas se útil) */
  c.has_partnership_pos,
  c.partnership_pos_acquired_at,

  /* Payfac âncoras */
  p.first_payfac_tx_date_processed,
  p.last_payfac_tx_date_processed,
  p.first_payfac_tx_created_at_processed,
  p.last_payfac_tx_created_at_processed,
  p.payfac_tx_processed_all_time,
  p.payfac_amount_sum_all_time,

  /* Payfac janelas rolling */
  COALESCE(p.is_payfac_active_7d, FALSE) AS is_payfac_active_7d,
  COALESCE(p.is_payfac_active_15d, FALSE) AS is_payfac_active_15d,
  COALESCE(p.is_payfac_active_30d, FALSE) AS is_payfac_active_30d,

  /* TAG coverage */
  IFF(th.clinic_id IS NOT NULL, TRUE, FALSE) AS has_tag_history,
  IFF(ts.clinic_id IS NOT NULL, TRUE, FALSE) AS has_tag_snapshot,

  /* Gaps (prontos para filtro) */
  IFF(COALESCE(p.is_payfac_active_30d, FALSE) = TRUE AND th.clinic_id IS NULL, TRUE, FALSE) AS gap_active30d_no_tag_history,
  IFF(COALESCE(p.is_payfac_active_30d, FALSE) = TRUE AND ts.clinic_id IS NULL, TRUE, FALSE) AS gap_active30d_no_tag_snapshot,
  IFF(COALESCE(p.is_payfac_active_15d, FALSE) = TRUE AND th.clinic_id IS NULL, TRUE, FALSE) AS gap_active15d_no_tag_history,
  IFF(COALESCE(p.is_payfac_active_7d, FALSE) = TRUE AND th.clinic_id IS NULL, TRUE, FALSE) AS gap_active7d_no_tag_history

FROM clinics c
LEFT JOIN payfac_activity_windows p
  ON p.clinic_id = c.clinic_id
LEFT JOIN tag_history_clinics th
  ON th.clinic_id = c.clinic_id
LEFT JOIN tag_snapshot_clinics ts
  ON ts.clinic_id = c.clinic_id

-- Universo recomendado:
--   - clínicas com vínculo (has_capim_pos) OU com alguma transação Payfac (para capturar inconsistências)
WHERE c.has_capim_pos = TRUE
   OR p.payfac_tx_processed_all_time IS NOT NULL
;

