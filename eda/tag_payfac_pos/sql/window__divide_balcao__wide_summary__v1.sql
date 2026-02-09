-- Janela móvel (7d/15d/30d) — resumo wide (U1 ∪ U2) para "divide balcão"
--
-- Objetivo:
--   Entregar 1 linha por clínica com os principais sinais de:
--   - vínculo (has_capim_pos)
--   - atividade Capininha (Payfac)
--   - evidência TAG contemporânea (no período) + TAG "fora do mês" (ever/last_seen)
--   - evidência SaaS contemporânea (multi-source)
--   - "como divide" (top debtor / top source e shares)
--
-- Premissas:
-- - Base principal: janela móvel recente (7d/15d/30d).
-- - Mês é usado apenas para histórico; aqui usamos "ever/last_seen" como contexto temporal.
--
WITH params AS (
  SELECT
    window_end,
    window_days,
    DATEADD('day', -window_days, window_end)::DATE AS window_start,
    saas_min_tx_per_source
  FROM (
    SELECT * FROM VALUES
      (CURRENT_DATE()::DATE, 7::NUMBER, <<SAAS_MIN_TX_PER_SOURCE>>::NUMBER),
      (CURRENT_DATE()::DATE, 15::NUMBER, <<SAAS_MIN_TX_PER_SOURCE>>::NUMBER),
      (CURRENT_DATE()::DATE, 30::NUMBER, <<SAAS_MIN_TX_PER_SOURCE>>::NUMBER)
  ) v(window_end, window_days, saas_min_tx_per_source)
),

-- --------------------
-- U1 ∪ U2 (universo)
-- --------------------
clinics_snap AS (
  SELECT
    clinic_id,
    has_capim_pos
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
  WHERE clinic_id IS NOT NULL
),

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

payfac_all AS (
  SELECT
    clinic_id,
    MIN(payfac_transaction_date)::DATE AS payfac_first_tx_at,
    MAX(payfac_transaction_date)::DATE AS payfac_last_tx_at
  FROM payfac_dedup
  WHERE clinic_id IS NOT NULL
    AND status = 'processed'
    AND payfac_transaction_date IS NOT NULL
  GROUP BY 1
),

payfac_window AS (
  SELECT
    p.clinic_id,
    prm.window_days,
    COUNT(DISTINCT p.payfac_transaction_id)::NUMBER AS payfac_tx_cnt_window,
    SUM(p.transaction_amount)::NUMBER AS payfac_amount_sum_window
  FROM payfac_dedup p
  CROSS JOIN params prm
  WHERE p.clinic_id IS NOT NULL
    AND p.status = 'processed'
    AND p.payfac_transaction_date IS NOT NULL
    AND p.payfac_transaction_date::DATE BETWEEN prm.window_start AND prm.window_end
  GROUP BY 1, 2
),

universe_clinics AS (
  SELECT clinic_id FROM clinics_snap WHERE has_capim_pos = TRUE
  UNION
  SELECT clinic_id FROM payfac_all
),

-- --------------------
-- SaaS POS registry: cadastro de POS (independente de remote)
-- --------------------
pos_norm AS (
  SELECT
    pos.clinic_id,
    pos.source AS pos_source,
    DATEADD('hour', -3, pos.created_at) AS pos_created_at,
    DATEADD('hour', -3, pos.discarded_at) AS pos_discarded_at
  FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
  JOIN universe_clinics u
    ON u.clinic_id = pos.clinic_id
  WHERE pos.source IS NOT NULL
),

pos_registry_snapshot AS (
  SELECT
    clinic_id,
    COUNT(*)::NUMBER AS pos_registry_total_cnt,
    COUNT_IF(pos_discarded_at IS NULL)::NUMBER AS pos_registry_active_cnt,
    COUNT(DISTINCT pos_source)::NUMBER AS pos_registry_distinct_sources_total,
    COUNT(DISTINCT IFF(pos_discarded_at IS NULL, pos_source, NULL))::NUMBER AS pos_registry_distinct_sources_active,
    COUNT_IF(pos_discarded_at IS NULL AND pos_source = 'capim')::NUMBER AS pos_registry_active_cnt_capim,
    COUNT_IF(pos_discarded_at IS NULL AND pos_source <> 'capim')::NUMBER AS pos_registry_active_cnt_non_capim,
    COUNT(DISTINCT IFF(pos_discarded_at IS NULL AND pos_source <> 'capim', pos_source, NULL))::NUMBER AS pos_registry_distinct_sources_active_non_capim
  FROM pos_norm
  GROUP BY 1
),

pos_registry_created_window AS (
  SELECT
    clinic_id,
    prm.window_days,
    COUNT(*)::NUMBER AS pos_created_cnt_window,
    COUNT(DISTINCT pos_source)::NUMBER AS pos_created_distinct_sources_window,
    COUNT_IF(pos_source = 'capim')::NUMBER AS pos_created_cnt_window_capim,
    COUNT_IF(pos_source <> 'capim')::NUMBER AS pos_created_cnt_window_non_capim,
    COUNT(DISTINCT IFF(pos_source <> 'capim', pos_source, NULL))::NUMBER AS pos_created_distinct_sources_window_non_capim
  FROM pos_norm
  CROSS JOIN params prm
  WHERE pos_created_at IS NOT NULL
    AND pos_created_at::DATE BETWEEN prm.window_start AND prm.window_end
  GROUP BY 1, 2
),

-- --------------------
-- SaaS operacional: TIME_SLOTS + PATIENTS (janela)
-- --------------------
time_slots_norm AS (
  SELECT
    t.clinic_id,
    t.patient_id,
    t.event_kind,
    t.status,
    t.discarded_at,
    DATEADD('hour', -3, t.start_date) AS time_slot_start_date_at
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  JOIN universe_clinics u
    ON u.clinic_id = t.clinic_id
),

saas_time_slots_window AS (
  SELECT
    ts.clinic_id,
    prm.window_days,
    COUNT(*)::NUMBER AS saas_time_slots_appointments_cnt_window,
    COUNT(DISTINCT ts.patient_id)::NUMBER AS saas_time_slots_distinct_patients_cnt_window
  FROM time_slots_norm ts
  CROSS JOIN params prm
  WHERE ts.event_kind = 'appointment'
    AND ts.discarded_at IS NULL
    AND ts.status IN ('confirmed', 'pending')
    AND ts.time_slot_start_date_at IS NOT NULL
    AND ts.time_slot_start_date_at::DATE BETWEEN prm.window_start AND prm.window_end
  GROUP BY 1, 2
),

patients_norm AS (
  SELECT
    p.clinic_id,
    DATEADD('hour', -3, p.created_at) AS patient_created_at,
    p.creation_source,
    p.discarded_at
  FROM CAPIM_DATA.DASH_PRODUCTION.PATIENTS p
  JOIN universe_clinics u
    ON u.clinic_id = p.clinic_id
),

saas_patients_window AS (
  SELECT
    pn.clinic_id,
    prm.window_days,
    COUNT(*)::NUMBER AS saas_patients_created_cnt_window,
    COUNT_IF(pn.creation_source = 'csv_upload')::NUMBER AS saas_patients_created_import_cnt_window
  FROM patients_norm pn
  CROSS JOIN params prm
  WHERE pn.discarded_at IS NULL
    AND pn.patient_created_at IS NOT NULL
    AND pn.patient_created_at::DATE BETWEEN prm.window_start AND prm.window_end
  GROUP BY 1, 2
),

-- --------------------
-- TAG: contemporâneo (janela) + ever/last_seen
-- --------------------
tag_dedup AS (
  SELECT
    t.*
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS t
  JOIN universe_clinics u
    ON u.clinic_id = t.clinic_id
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY
      t.clinic_id,
      t.due_date,
      t.settlement_date,
      t.payment_scheme,
      t.amount,
      t.status,
      t.asset_holder,
      t.debtor,
      t.is_capim_pos,
      t.bank_account,
      t.doc_recipient,
      t.optin_request_timestamp
    ORDER BY optin_request_timestamp DESC
  ) = 1
),

tag_ever AS (
  SELECT
    clinic_id,
    1::NUMBER AS tag_has_ever,
    MAX(IFF(is_capim_pos = TRUE, 1, 0))::NUMBER AS tag_has_capimpos_ever,
    MAX(settlement_date)::DATE AS tag_last_seen_settlement_date,
    MAX(due_date)::DATE AS tag_last_seen_due_date
  FROM tag_dedup
  GROUP BY 1
),

tag_window_settled AS (
  SELECT
    clinic_id,
    debtor,
    is_capim_pos,
    amount,
    prm.window_days
  FROM tag_dedup
  CROSS JOIN params prm
  WHERE status = 'settled'
    AND settlement_date IS NOT NULL
    AND settlement_date::DATE BETWEEN prm.window_start AND prm.window_end
),

tag_window_summary AS (
  SELECT
    clinic_id,
    window_days,
    SUM(amount)::NUMBER AS tag_settled_amount_total,
    SUM(IFF(is_capim_pos = TRUE, amount, 0))::NUMBER AS tag_settled_amount_capim,
    SUM(IFF(is_capim_pos = FALSE, amount, 0))::NUMBER AS tag_settled_amount_other,
    COUNT(DISTINCT IFF(is_capim_pos = FALSE, debtor, NULL))::NUMBER AS tag_settled_n_other_debtors
  FROM tag_window_settled
  GROUP BY 1, 2
),

tag_top_other_debtor AS (
  SELECT
    clinic_id,
    window_days,
    debtor AS tag_top_other_debtor_1,
    SUM(amount)::NUMBER AS tag_top_other_debtor_1_amount
  FROM tag_window_settled
  WHERE is_capim_pos = FALSE
  GROUP BY 1, 2, 3
  QUALIFY ROW_NUMBER() OVER (PARTITION BY clinic_id, window_days ORDER BY SUM(amount) DESC) = 1
),

debtor_dict AS (
  SELECT
    cnpj::TEXT AS debtor,
    debtor_name::TEXT AS debtor_name
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS
),

-- --------------------
-- SaaS: contemporâneo (janela)
-- --------------------
rt_window AS (
  SELECT
    r.clinic_id,
    r.point_of_sale_id,
    r.amount,
    prm.window_days,
    prm.saas_min_tx_per_source
  FROM CAPIM_DATA.DASH_PRODUCTION.REMOTE_TRANSACTIONS r
  CROSS JOIN params prm
  JOIN universe_clinics u
    ON u.clinic_id = r.clinic_id
  WHERE r.status = 'approved'
    AND r.created_at IS NOT NULL
    AND r.created_at::DATE BETWEEN prm.window_start AND prm.window_end
),

rt_with_source AS (
  SELECT
    r.clinic_id,
    pos.source AS point_of_sale_source,
    r.amount,
    r.window_days,
    r.saas_min_tx_per_source
  FROM rt_window r
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
    ON pos.id = r.point_of_sale_id
  WHERE r.point_of_sale_id IS NOT NULL
    AND pos.source IS NOT NULL
),

saas_by_source AS (
  SELECT
    clinic_id,
    point_of_sale_source,
    window_days,
    MAX(saas_min_tx_per_source)::NUMBER AS saas_min_tx_per_source,
    COUNT(*)::NUMBER AS tx_cnt,
    SUM(amount)::NUMBER AS amount_sum
  FROM rt_with_source
  GROUP BY 1, 2, 3
),

saas_active_sources AS (
  SELECT
    s.*
  FROM saas_by_source s
  WHERE s.tx_cnt >= s.saas_min_tx_per_source
),

saas_summary AS (
  SELECT
    clinic_id,
    window_days,
    SUM(tx_cnt)::NUMBER AS saas_tx_cnt_window,
    SUM(amount_sum)::NUMBER AS saas_amount_sum_window,
    COUNT(DISTINCT point_of_sale_source)::NUMBER AS saas_distinct_pos_sources_window
  FROM saas_active_sources
  GROUP BY 1, 2
),

saas_top_source AS (
  SELECT
    clinic_id,
    window_days,
    point_of_sale_source AS saas_top_source_1,
    tx_cnt AS saas_top_source_1_tx_cnt,
    amount_sum AS saas_top_source_1_amount_sum
  FROM saas_active_sources
  QUALIFY ROW_NUMBER() OVER (PARTITION BY clinic_id, window_days ORDER BY tx_cnt DESC) = 1
)

SELECT
  u.clinic_id,
  p.window_end,
  p.window_days,

  -- vínculo/atividade (Payfac)
  COALESCE(cs.has_capim_pos, FALSE) AS has_capim_pos_snapshot,
  pa.payfac_first_tx_at,
  pa.payfac_last_tx_at,
  IFF(pw.payfac_tx_cnt_window > 0, TRUE, FALSE) AS payfac_active_window,
  COALESCE(pw.payfac_tx_cnt_window, 0) AS payfac_tx_cnt_window,
  COALESCE(pw.payfac_amount_sum_window, 0) AS payfac_amount_sum_window,

  -- TAG: contemporâneo + contexto
  IFF(tws.tag_settled_amount_total IS NOT NULL, TRUE, FALSE) AS tag_has_settled_in_window,
  COALESCE(te.tag_has_ever, 0) AS tag_has_ever,
  COALESCE(te.tag_has_capimpos_ever, 0) AS tag_has_capimpos_ever,
  te.tag_last_seen_settlement_date,
  te.tag_last_seen_due_date,

  -- Classe de observabilidade via TAG (janela móvel)
  CASE
    WHEN IFF(tws.tag_settled_amount_total IS NOT NULL, TRUE, FALSE) THEN 'tag_contemporary_settled'
    WHEN COALESCE(te.tag_has_ever, 0) = 1 THEN 'tag_only_outside_window'
    ELSE 'tag_absent'
  END AS tag_visibility_class_window,

  COALESCE(tws.tag_settled_amount_total, 0) AS tag_settled_amount_total,
  COALESCE(tws.tag_settled_amount_capim, 0) AS tag_settled_amount_capim,
  COALESCE(tws.tag_settled_amount_other, 0) AS tag_settled_amount_other,
  IFF(COALESCE(tws.tag_settled_amount_other, 0) > 0, TRUE, FALSE) AS tag_has_other_debtor_settled_in_window,
  ROUND(100 * tws.tag_settled_amount_other / NULLIF(tws.tag_settled_amount_total, 0), 4) AS tag_settled_pct_other,
  COALESCE(tws.tag_settled_n_other_debtors, 0) AS tag_settled_n_other_debtors,

  tod.tag_top_other_debtor_1,
  COALESCE(dd.debtor_name, '<unknown>') AS tag_top_other_debtor_1_name,
  ROUND(100 * tod.tag_top_other_debtor_1_amount / NULLIF(tws.tag_settled_amount_other, 0), 4) AS tag_top_other_debtor_1_pct_within_other,

  -- SaaS POS registry (cadastro): capacidade instalada (não prova transação)
  COALESCE(prs.pos_registry_total_cnt, 0) AS pos_registry_total_cnt,
  COALESCE(prs.pos_registry_active_cnt, 0) AS pos_registry_active_cnt,
  COALESCE(prs.pos_registry_distinct_sources_total, 0) AS pos_registry_distinct_sources_total,
  COALESCE(prs.pos_registry_distinct_sources_active, 0) AS pos_registry_distinct_sources_active,
  IFF(COALESCE(prs.pos_registry_distinct_sources_active, 0) >= 2, TRUE, FALSE) AS pos_registry_has_multi_source_active,
  COALESCE(prc.pos_created_cnt_window, 0) AS pos_created_cnt_window,
  COALESCE(prc.pos_created_distinct_sources_window, 0) AS pos_created_distinct_sources_window,
  COALESCE(prs.pos_registry_active_cnt_capim, 0) AS pos_registry_active_cnt_capim,
  COALESCE(prs.pos_registry_active_cnt_non_capim, 0) AS pos_registry_active_cnt_non_capim,
  COALESCE(prs.pos_registry_distinct_sources_active_non_capim, 0) AS pos_registry_distinct_sources_active_non_capim,
  IFF(COALESCE(prs.pos_registry_active_cnt_non_capim, 0) > 0, TRUE, FALSE) AS pos_registry_has_non_capim_active,
  COALESCE(prc.pos_created_cnt_window_capim, 0) AS pos_created_cnt_window_capim,
  COALESCE(prc.pos_created_cnt_window_non_capim, 0) AS pos_created_cnt_window_non_capim,
  COALESCE(prc.pos_created_distinct_sources_window_non_capim, 0) AS pos_created_distinct_sources_window_non_capim,

  -- SaaS operacional (agenda/pacientes): proxy "clínica viva"
  COALESCE(sts.saas_time_slots_appointments_cnt_window, 0) AS saas_time_slots_appointments_cnt_window,
  COALESCE(sts.saas_time_slots_distinct_patients_cnt_window, 0) AS saas_time_slots_distinct_patients_cnt_window,
  COALESCE(spw.saas_patients_created_cnt_window, 0) AS saas_patients_created_cnt_window,
  COALESCE(spw.saas_patients_created_import_cnt_window, 0) AS saas_patients_created_import_cnt_window,
  IFF(
    COALESCE(sts.saas_time_slots_appointments_cnt_window, 0) > 0
    OR (COALESCE(spw.saas_patients_created_cnt_window, 0) - COALESCE(spw.saas_patients_created_import_cnt_window, 0)) > 0,
    TRUE,
    FALSE
  ) AS saas_alive_window,

  -- SaaS: contemporâneo (proxy)
  COALESCE(ss.saas_tx_cnt_window, 0) AS saas_tx_cnt_window,
  COALESCE(ss.saas_amount_sum_window, 0) AS saas_amount_sum_window,
  COALESCE(ss.saas_distinct_pos_sources_window, 0) AS saas_distinct_pos_sources_window,
  IFF(COALESCE(ss.saas_distinct_pos_sources_window, 0) >= 2, TRUE, FALSE) AS saas_has_multi_source_window,
  st.saas_top_source_1,
  ROUND(100 * st.saas_top_source_1_tx_cnt / NULLIF(ss.saas_tx_cnt_window, 0), 4) AS saas_top_source_1_pct_tx

FROM universe_clinics u
CROSS JOIN params p
LEFT JOIN clinics_snap cs
  ON cs.clinic_id = u.clinic_id
LEFT JOIN payfac_all pa
  ON pa.clinic_id = u.clinic_id
LEFT JOIN payfac_window pw
  ON pw.clinic_id = u.clinic_id
 AND pw.window_days = p.window_days
LEFT JOIN tag_ever te
  ON te.clinic_id = u.clinic_id
LEFT JOIN tag_window_summary tws
  ON tws.clinic_id = u.clinic_id
 AND tws.window_days = p.window_days
LEFT JOIN tag_top_other_debtor tod
  ON tod.clinic_id = u.clinic_id
 AND tod.window_days = p.window_days
LEFT JOIN debtor_dict dd
  ON dd.debtor = tod.tag_top_other_debtor_1
LEFT JOIN pos_registry_snapshot prs
  ON prs.clinic_id = u.clinic_id
LEFT JOIN pos_registry_created_window prc
  ON prc.clinic_id = u.clinic_id
 AND prc.window_days = p.window_days
LEFT JOIN saas_time_slots_window sts
  ON sts.clinic_id = u.clinic_id
 AND sts.window_days = p.window_days
LEFT JOIN saas_patients_window spw
  ON spw.clinic_id = u.clinic_id
 AND spw.window_days = p.window_days
LEFT JOIN saas_summary ss
  ON ss.clinic_id = u.clinic_id
 AND ss.window_days = p.window_days
LEFT JOIN saas_top_source st
  ON st.clinic_id = u.clinic_id
 AND st.window_days = p.window_days

ORDER BY
  payfac_active_window DESC,
  has_capim_pos_snapshot DESC,
  tag_settled_pct_other DESC NULLS LAST,
  saas_distinct_pos_sources_window DESC,
  p.window_days,
  u.clinic_id;

