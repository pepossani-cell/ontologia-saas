-- Janela móvel (7d/15d/30d) — mix de `debtor` via TAG (clínica × debtor)
--
-- Objetivo:
--   Caracterizar "como divide balcão" via TAG, olhando o mix de `debtor`
--   em recebíveis `status='settled'` dentro de uma janela móvel recente.
--
-- Observações:
-- - TAG-first: quando observável, `debtor` é proxy de credenciadora/adquirente.
-- - Para confirmação de "divide balcão", preferir `status='settled'`.
-- - `is_capim_pos` é por linha/arranjo (pode coexistir TRUE/FALSE na mesma clínica).
--
-- Output:
--   1 linha por (clinic_id, debtor) na janela.
--   Inclui splits por is_capim_pos e shares no total da clínica.
--
WITH params AS (
  SELECT
    window_end,
    window_days,
    DATEADD('day', -window_days, window_end)::DATE AS window_start
  FROM (
    SELECT * FROM VALUES
      (CURRENT_DATE()::DATE, 7::NUMBER),
      (CURRENT_DATE()::DATE, 15::NUMBER),
      (CURRENT_DATE()::DATE, 30::NUMBER)
  ) v(window_end, window_days)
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

tag_dedup AS (
  -- Dedup conservador (duplicatas exatas existem)
  SELECT
    t.*
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS t
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY
      clinic_id,
      due_date,
      settlement_date,
      payment_scheme,
      amount,
      status,
      asset_holder,
      debtor,
      is_capim_pos,
      bank_account,
      doc_recipient,
      optin_request_timestamp
    ORDER BY optin_request_timestamp DESC
  ) = 1
),

tag_window AS (
  SELECT
    t.clinic_id,
    t.debtor,
    IFF(t.is_capim_pos, 1, 0)::NUMBER AS is_capim_pos_num,
    t.amount,
    p.window_days
  FROM tag_dedup t
  CROSS JOIN params p
  JOIN universe_clinics u
    ON u.clinic_id = t.clinic_id
  WHERE t.status = 'settled'
    AND t.settlement_date IS NOT NULL
    AND t.settlement_date::DATE BETWEEN p.window_start AND p.window_end
),

debtor_dict AS (
  SELECT
    cnpj::TEXT AS debtor,
    debtor_name::TEXT AS debtor_name
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS
),

mix_raw AS (
  SELECT
    clinic_id,
    debtor,
    window_days,
    SUM(amount)::NUMBER AS amount_total,
    SUM(IFF(is_capim_pos_num = 1, amount, 0))::NUMBER AS amount_capim_pos,
    SUM(IFF(is_capim_pos_num = 0, amount, 0))::NUMBER AS amount_non_capim_pos
  FROM tag_window
  GROUP BY 1, 2, 3
),

mix_with_totals AS (
  SELECT
    m.*,
    SUM(m.amount_total) OVER (PARTITION BY m.clinic_id, m.window_days)::NUMBER AS clinic_amount_total,
    SUM(m.amount_non_capim_pos) OVER (PARTITION BY m.clinic_id, m.window_days)::NUMBER AS clinic_amount_non_capim_pos
  FROM mix_raw m
)

SELECT
  m.clinic_id,
  m.window_days,
  m.debtor,
  COALESCE(d.debtor_name, '<unknown>') AS debtor_name,
  m.amount_total,
  m.amount_capim_pos,
  m.amount_non_capim_pos,
  m.clinic_amount_total,
  ROUND(100 * m.amount_total / NULLIF(m.clinic_amount_total, 0), 4) AS pct_of_clinic_amount_total,
  ROUND(100 * m.amount_non_capim_pos / NULLIF(m.clinic_amount_total, 0), 4) AS pct_of_clinic_amount_non_capim_over_total,
  ROUND(100 * m.amount_non_capim_pos / NULLIF(m.clinic_amount_non_capim_pos, 0), 4) AS pct_of_clinic_non_capim_amount_within_non_capim
FROM mix_with_totals m
LEFT JOIN debtor_dict d
  ON d.debtor = m.debtor
ORDER BY
  m.clinic_id,
  m.window_days,
  m.amount_total DESC;

