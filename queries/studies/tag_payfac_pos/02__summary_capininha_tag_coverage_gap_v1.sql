-- Metabase — Summary (1 resultset)
-- Tema: Capininha ativa (Payfac) × coverage TAG (histórico/snapshot)
--
-- Objetivo:
--   - fornecer números para cards/kpis do painel (7/15/30d)
--   - quantificar gaps de coverage TAG dentro do universo ativo
--
-- Observação:
--   - este summary usa “last processed payfac_transaction_date” por clínica como proxy de atividade rolling

WITH params AS (
  SELECT
    CURRENT_DATE()::DATE AS asof_date
),

payfac_dedup AS (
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
payfac_by_clinic AS (
  SELECT
    clinic_id,
    MAX(IFF(status = 'processed', payfac_transaction_date, NULL)) AS last_payfac_tx_date_processed
  FROM payfac_dedup
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
  GROUP BY 1
),
tag_hist AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS
  WHERE clinic_id IS NOT NULL
),
tag_snap AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS
  WHERE clinic_id IS NOT NULL
),
clinics AS (
  SELECT clinic_id, COALESCE(has_capim_pos, FALSE) AS has_capim_pos
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
  WHERE clinic_id IS NOT NULL
)

SELECT
  /* universos */
  COUNT(*)::NUMBER AS payfac_clinics_all_time,
  COUNT_IF(last_payfac_tx_date_processed >= DATEADD('day', -6,  (SELECT asof_date FROM params)))::NUMBER AS payfac_active_7d,
  COUNT_IF(last_payfac_tx_date_processed >= DATEADD('day', -14, (SELECT asof_date FROM params)))::NUMBER AS payfac_active_15d,
  COUNT_IF(last_payfac_tx_date_processed >= DATEADD('day', -29, (SELECT asof_date FROM params)))::NUMBER AS payfac_active_30d,

  /* gaps (ativos 30d) */
  COUNT_IF(last_payfac_tx_date_processed >= DATEADD('day', -29, (SELECT asof_date FROM params)) AND h.clinic_id IS NULL)::NUMBER AS gap_active30d_no_tag_history,
  COUNT_IF(last_payfac_tx_date_processed >= DATEADD('day', -29, (SELECT asof_date FROM params)) AND s.clinic_id IS NULL)::NUMBER AS gap_active30d_no_tag_snapshot,

  /* snapshot vs atividade (sanity) */
  COUNT_IF(c.has_capim_pos = TRUE AND p.clinic_id IS NULL)::NUMBER AS has_capim_pos_true_but_no_payfac_ever,
  COUNT_IF(c.has_capim_pos = FALSE AND p.clinic_id IS NOT NULL)::NUMBER AS payfac_but_has_capim_pos_false

FROM payfac_by_clinic p
LEFT JOIN tag_hist h
  ON h.clinic_id = p.clinic_id
LEFT JOIN tag_snap s
  ON s.clinic_id = p.clinic_id
LEFT JOIN clinics c
  ON c.clinic_id = p.clinic_id
;

