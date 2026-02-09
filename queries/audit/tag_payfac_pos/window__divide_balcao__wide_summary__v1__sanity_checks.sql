-- Sanity checks — Janela móvel (7d/15d/30d) — divide balcão (v1)
--
-- Objetivo:
--   Validar rapidamente, por janela, os principais sinais/flags que alimentam o monitoramento:
--   - universo (U1 ∪ U2)
--   - atividade Payfac
--   - visibilidade TAG (contemporânea vs só fora da janela vs ausente)
--   - evidência TAG de “outro debtor” no período (divide balcão TAG-first)
--   - evidência SaaS (remote multi-source com threshold K)
--   - proxy de SaaS vivo (TIME_SLOTS/PATIENTS)
--   - capacidade instalada (POS registry: non-capim ativo)
--
-- Parâmetro:
--   - Substituir <<SAAS_MIN_TX_PER_SOURCE>> por K (ex.: 1 para “sem threshold”, 3 padrão).
--
-- Observações:
--   - A query é Snowflake-first e não depende de POSSANI_SANDBOX.
--   - A TAG aqui usa SOURCE_STAGING (histórico), que pode não estar acessível no Metabase dependendo do role.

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
-- Universo U1 ∪ U2
-- --------------------
clinics_snap AS (
  SELECT
    clinic_id,
    COALESCE(has_capim_pos, FALSE) AS has_capim_pos_snapshot
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
  WHERE clinic_id IS NOT NULL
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

payfac_any AS (
  SELECT DISTINCT clinic_id
  FROM payfac_dedup
  WHERE clinic_id IS NOT NULL
    AND status = 'processed'
),

universe_clinics AS (
  SELECT clinic_id FROM clinics_snap WHERE has_capim_pos_snapshot = TRUE
  UNION
  SELECT clinic_id FROM payfac_any
),

-- --------------------
-- Payfac: atividade na janela
-- --------------------
payfac_window AS (
  SELECT
    p.clinic_id,
    prm.window_days,
    COUNT(DISTINCT p.payfac_transaction_id)::NUMBER AS payfac_tx_cnt_window
  FROM payfac_dedup p
  CROSS JOIN params prm
  JOIN universe_clinics u
    ON u.clinic_id = p.clinic_id
  WHERE p.status = 'processed'
    AND p.payfac_transaction_date IS NOT NULL
    AND p.payfac_transaction_date::DATE BETWEEN prm.window_start AND prm.window_end
  GROUP BY 1, 2
),

-- --------------------
-- TAG: ever + settled na janela (+ “outro debtor”)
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
    MAX(IFF(is_capim_pos = TRUE, 1, 0))::NUMBER AS tag_has_capimpos_ever
  FROM tag_dedup
  GROUP BY 1
),

tag_window_settled AS (
  SELECT
    clinic_id,
    prm.window_days,
    debtor,
    is_capim_pos,
    amount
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

-- --------------------
-- SaaS remote: multi-source com threshold K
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
    r.window_days,
    r.saas_min_tx_per_source,
    pos.source AS point_of_sale_source,
    r.amount
  FROM rt_window r
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
    ON pos.id = r.point_of_sale_id
  WHERE r.point_of_sale_id IS NOT NULL
    AND pos.source IS NOT NULL
),

saas_by_source AS (
  SELECT
    clinic_id,
    window_days,
    MAX(saas_min_tx_per_source)::NUMBER AS saas_min_tx_per_source,
    point_of_sale_source,
    COUNT(*)::NUMBER AS tx_cnt,
    SUM(amount)::NUMBER AS amount_sum
  FROM rt_with_source
  GROUP BY 1, 2, 4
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

-- --------------------
-- SaaS operacional: proxy “clínica viva” (janela)
-- --------------------
saas_time_slots_window AS (
  SELECT
    t.clinic_id,
    prm.window_days,
    COUNT(*)::NUMBER AS saas_time_slots_appointments_cnt_window
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  CROSS JOIN params prm
  JOIN universe_clinics u
    ON u.clinic_id = t.clinic_id
  WHERE t.event_kind = 'appointment'
    AND t.discarded_at IS NULL
    AND t.status IN ('confirmed', 'pending')
    AND t.start_date IS NOT NULL
    AND DATEADD('hour', -3, t.start_date)::DATE BETWEEN prm.window_start AND prm.window_end
  GROUP BY 1, 2
),

saas_patients_window AS (
  SELECT
    p.clinic_id,
    prm.window_days,
    COUNT(*)::NUMBER AS saas_patients_created_cnt_window,
    COUNT_IF(p.creation_source = 'csv_upload')::NUMBER AS saas_patients_created_import_cnt_window
  FROM CAPIM_DATA.DASH_PRODUCTION.PATIENTS p
  CROSS JOIN params prm
  JOIN universe_clinics u
    ON u.clinic_id = p.clinic_id
  WHERE p.discarded_at IS NULL
    AND p.created_at IS NOT NULL
    AND DATEADD('hour', -3, p.created_at)::DATE BETWEEN prm.window_start AND prm.window_end
  GROUP BY 1, 2
),

-- --------------------
-- POS registry: capacidade instalada (snapshot)
-- --------------------
pos_registry_snapshot AS (
  SELECT
    pos.clinic_id,
    COUNT_IF(DATEADD('hour', -3, pos.discarded_at) IS NULL AND pos.source <> 'capim')::NUMBER AS pos_registry_active_cnt_non_capim,
    COUNT(DISTINCT IFF(DATEADD('hour', -3, pos.discarded_at) IS NULL, pos.source, NULL))::NUMBER AS pos_registry_distinct_sources_active
  FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
  JOIN universe_clinics u
    ON u.clinic_id = pos.clinic_id
  WHERE pos.source IS NOT NULL
  GROUP BY 1
),

-- --------------------
-- Wide (flags mínimos) — 1 linha por clínica×janela
-- --------------------
wide_flags AS (
  SELECT
    u.clinic_id,
    prm.window_end,
    prm.window_days,

    COALESCE(cs.has_capim_pos_snapshot, FALSE) AS has_capim_pos_snapshot,

    IFF(COALESCE(pw.payfac_tx_cnt_window, 0) > 0, TRUE, FALSE) AS payfac_active_window,
    COALESCE(pw.payfac_tx_cnt_window, 0) AS payfac_tx_cnt_window,

    COALESCE(te.tag_has_ever, 0) AS tag_has_ever,
    IFF(COALESCE(tws.tag_settled_amount_total, 0) > 0, TRUE, FALSE) AS tag_has_settled_in_window,
    IFF(COALESCE(tws.tag_settled_amount_other, 0) > 0, TRUE, FALSE) AS tag_has_other_debtor_settled_in_window,
    COALESCE(tws.tag_settled_n_other_debtors, 0) AS tag_settled_n_other_debtors,

    CASE
      WHEN COALESCE(tws.tag_settled_amount_total, 0) > 0 THEN 'tag_contemporary_settled'
      WHEN COALESCE(te.tag_has_ever, 0) = 1 THEN 'tag_only_outside_window'
      ELSE 'tag_absent'
    END AS tag_visibility_class_window,

    COALESCE(ss.saas_tx_cnt_window, 0) AS saas_tx_cnt_window,
    COALESCE(ss.saas_distinct_pos_sources_window, 0) AS saas_distinct_pos_sources_window,
    IFF(COALESCE(ss.saas_distinct_pos_sources_window, 0) >= 2, TRUE, FALSE) AS saas_has_multi_source_window,

    COALESCE(tsw.saas_time_slots_appointments_cnt_window, 0) AS saas_time_slots_appointments_cnt_window,
    COALESCE(paw.saas_patients_created_cnt_window, 0) AS saas_patients_created_cnt_window,
    COALESCE(paw.saas_patients_created_import_cnt_window, 0) AS saas_patients_created_import_cnt_window,
    IFF(
      COALESCE(tsw.saas_time_slots_appointments_cnt_window, 0) > 0
      OR (COALESCE(paw.saas_patients_created_cnt_window, 0) - COALESCE(paw.saas_patients_created_import_cnt_window, 0)) > 0,
      TRUE,
      FALSE
    ) AS saas_alive_window,

    COALESCE(pr.pos_registry_active_cnt_non_capim, 0) AS pos_registry_active_cnt_non_capim,
    IFF(COALESCE(pr.pos_registry_active_cnt_non_capim, 0) > 0, TRUE, FALSE) AS pos_registry_has_non_capim_active,
    IFF(COALESCE(pr.pos_registry_distinct_sources_active, 0) >= 2, TRUE, FALSE) AS pos_registry_has_multi_source_active

  FROM universe_clinics u
  CROSS JOIN params prm
  LEFT JOIN clinics_snap cs
    ON cs.clinic_id = u.clinic_id
  LEFT JOIN payfac_window pw
    ON pw.clinic_id = u.clinic_id
   AND pw.window_days = prm.window_days
  LEFT JOIN tag_ever te
    ON te.clinic_id = u.clinic_id
  LEFT JOIN tag_window_summary tws
    ON tws.clinic_id = u.clinic_id
   AND tws.window_days = prm.window_days
  LEFT JOIN saas_summary ss
    ON ss.clinic_id = u.clinic_id
   AND ss.window_days = prm.window_days
  LEFT JOIN saas_time_slots_window tsw
    ON tsw.clinic_id = u.clinic_id
   AND tsw.window_days = prm.window_days
  LEFT JOIN saas_patients_window paw
    ON paw.clinic_id = u.clinic_id
   AND paw.window_days = prm.window_days
  LEFT JOIN pos_registry_snapshot pr
    ON pr.clinic_id = u.clinic_id
)

SELECT
  window_end,
  window_days,
  COUNT(*)::NUMBER AS clinics,

  COUNT_IF(has_capim_pos_snapshot)::NUMBER AS clinics_has_capim_pos_snapshot,
  COUNT_IF(payfac_active_window)::NUMBER AS clinics_payfac_active_window,

  -- TAG visibilidade
  COUNT_IF(tag_visibility_class_window = 'tag_contemporary_settled')::NUMBER AS clinics_tag_contemporary_settled,
  COUNT_IF(tag_visibility_class_window = 'tag_only_outside_window')::NUMBER AS clinics_tag_only_outside_window,
  COUNT_IF(tag_visibility_class_window = 'tag_absent')::NUMBER AS clinics_tag_absent,

  -- TAG divide balcão (no período)
  COUNT_IF(tag_has_settled_in_window)::NUMBER AS clinics_tag_has_settled_in_window,
  COUNT_IF(tag_has_other_debtor_settled_in_window)::NUMBER AS clinics_tag_has_other_debtor_settled_in_window,
  APPROX_PERCENTILE(IFF(tag_has_settled_in_window, tag_settled_n_other_debtors, NULL), 0.50) AS p50_tag_settled_n_other_debtors,

  -- SaaS remote
  COUNT_IF(saas_tx_cnt_window > 0)::NUMBER AS clinics_saas_has_remote_tx_window,
  COUNT_IF(saas_has_multi_source_window)::NUMBER AS clinics_saas_has_multi_source_window,

  -- SaaS vivo (operacional)
  COUNT_IF(saas_alive_window)::NUMBER AS clinics_saas_alive_window,

  -- POS registry
  COUNT_IF(pos_registry_has_non_capim_active)::NUMBER AS clinics_pos_registry_has_non_capim_active,
  COUNT_IF(pos_registry_has_multi_source_active)::NUMBER AS clinics_pos_registry_has_multi_source_active,

  -- Sanidades “anomalia”
  COUNT_IF(NOT has_capim_pos_snapshot AND payfac_active_window)::NUMBER AS clinics_anomaly_payfac_active_but_no_pos_snapshot

FROM wide_flags
GROUP BY 1, 2
ORDER BY window_days;

