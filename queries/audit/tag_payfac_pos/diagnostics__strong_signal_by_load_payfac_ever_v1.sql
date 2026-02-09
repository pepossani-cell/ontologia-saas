-- diagnostics__strong_signal_by_load_payfac_ever_v1.sql
-- Categoria: diagnostics
-- Descrição: Sanity check — % de clínicas Payfac (ever) com sinal forte não‑Capim em um load específico
--
-- Sinal forte não‑Capim (no load):
-- - liquidação não rejeitada > 0
-- - credenciadora/devedor ≠ Capim
--
-- Ajuste o parâmetro `target_load_date` para escolher o load (por data).

WITH
params AS (
  SELECT
    '40634135000123'::TEXT AS capim_debtor,
    '2026-01-09'::DATE AS target_load_date
),

payfac_clinics_ever AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
),

tag_load AS (
  SELECT
    load_inserted_at,
    clinic_id,
    debtor,
    settlement_amount_sum_non_rejected
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE CAST(load_inserted_at AS DATE) = (SELECT target_load_date FROM params)
),

per_clinic AS (
  SELECT
    MAX(load_inserted_at) AS asof_inserted_at,
    clinic_id,
    MAX(IFF(COALESCE(settlement_amount_sum_non_rejected, 0) > 0, 1, 0))::NUMBER AS has_any_settlement,
    MAX(
      IFF(
        COALESCE(settlement_amount_sum_non_rejected, 0) > 0
        AND debtor::TEXT <> (SELECT capim_debtor FROM params),
        1,
        0
      )
    )::NUMBER AS has_strong_non_capim
  FROM tag_load
  WHERE clinic_id IS NOT NULL
    AND clinic_id IN (SELECT clinic_id FROM payfac_clinics_ever)
  GROUP BY 2
),

out AS (
  SELECT
    'summary'::TEXT AS section,
    MAX(asof_inserted_at) AS asof_inserted_at,
    (SELECT COUNT(*) FROM payfac_clinics_ever)::NUMBER AS payfac_clinics_ever_cnt,
    COUNT(*)::NUMBER AS payfac_seen_in_load_cnt,
    ROUND(100 * payfac_seen_in_load_cnt / NULLIF(payfac_clinics_ever_cnt, 0), 4) AS pct_payfac_seen_in_load,
    COUNT_IF(has_strong_non_capim = 1)::NUMBER AS payfac_strong_non_capim_cnt,
    ROUND(100 * payfac_strong_non_capim_cnt / NULLIF(payfac_clinics_ever_cnt, 0), 4) AS pct_payfac_strong_non_capim
  FROM per_clinic
)

SELECT *
FROM out
;

