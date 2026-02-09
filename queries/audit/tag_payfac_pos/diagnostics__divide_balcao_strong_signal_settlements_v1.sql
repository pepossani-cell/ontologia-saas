-- diagnostics__divide_balcao_strong_signal_settlements_v1.sql
-- Categoria: diagnostics
-- Descrição: Sinal forte de “divide balcão” via TAG usando liquidações não rejeitadas (latest load; recorte Payfac)
--
-- Definição operacional (para esta query):
-- - “Sinal forte TAG de divisão de balcão” = clínica Payfac‑ativa (ever, status='processed')
--   com pelo menos uma obrigação no latest load cujo somatório de liquidações NÃO rejeitadas
--   é > 0 para um debtor NÃO‑Capim.
--
-- Guardrails:
-- - TAG é registro observacional parcial: ausência de sinal não implica ausência do fenômeno.
-- - Esta query mede presença de liquidação registrada no recorte observado (latest load).

WITH
params AS (
  SELECT
    '40634135000123'::TEXT AS capim_debtor
),

payfac_clinics_ever AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
),

latest_base AS (
  SELECT
    load_inserted_at,
    clinic_id,
    debtor,
    settlement_amount_sum_non_rejected
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE is_latest_load = TRUE
    AND clinic_id IN (SELECT clinic_id FROM payfac_clinics_ever)
),

per_clinic AS (
  SELECT
    MAX(load_inserted_at) AS asof_inserted_at,
    clinic_id,
    MAX(IFF(COALESCE(settlement_amount_sum_non_rejected, 0) > 0, 1, 0))::NUMBER AS has_any_non_rejected_settlement,
    MAX(
      IFF(
        COALESCE(settlement_amount_sum_non_rejected, 0) > 0
        AND debtor::TEXT <> (SELECT capim_debtor FROM params),
        1,
        0
      )
    )::NUMBER AS has_non_capim_non_rejected_settlement
  FROM latest_base
  GROUP BY 2
),

summary AS (
  SELECT
    'summary'::TEXT AS section,
    MAX(asof_inserted_at) AS asof_inserted_at,
    COUNT(*)::NUMBER AS clinics_payfac_cnt,
    COUNT_IF(has_any_non_rejected_settlement = 1)::NUMBER AS clinics_with_any_settlement_cnt,
    ROUND(100 * clinics_with_any_settlement_cnt / NULLIF(clinics_payfac_cnt, 0), 4) AS pct_clinics_with_any_settlement,
    COUNT_IF(has_non_capim_non_rejected_settlement = 1)::NUMBER AS clinics_with_non_capim_settlement_cnt,
    ROUND(100 * clinics_with_non_capim_settlement_cnt / NULLIF(clinics_payfac_cnt, 0), 4) AS pct_clinics_with_non_capim_settlement,
    NULL::TEXT AS debtor,
    NULL::NUMBER AS debtor_clinics_cnt,
    NULL::NUMBER AS debtor_settlement_amount_sum_non_rejected
  FROM per_clinic
),

by_debtor AS (
  SELECT
    'top_debtor_non_capim_by_clinics'::TEXT AS section,
    MAX(load_inserted_at) AS asof_inserted_at,
    NULL::NUMBER AS clinics_payfac_cnt,
    NULL::NUMBER AS clinics_with_any_settlement_cnt,
    NULL::FLOAT AS pct_clinics_with_any_settlement,
    NULL::NUMBER AS clinics_with_non_capim_settlement_cnt,
    NULL::FLOAT AS pct_clinics_with_non_capim_settlement,
    debtor::TEXT AS debtor,
    COUNT(DISTINCT clinic_id)::NUMBER AS debtor_clinics_cnt,
    SUM(COALESCE(settlement_amount_sum_non_rejected, 0))::NUMBER AS debtor_settlement_amount_sum_non_rejected
  FROM latest_base
  WHERE COALESCE(settlement_amount_sum_non_rejected, 0) > 0
    AND debtor::TEXT <> (SELECT capim_debtor FROM params)
  GROUP BY 1, debtor
  QUALIFY ROW_NUMBER() OVER (ORDER BY debtor_clinics_cnt DESC, debtor_settlement_amount_sum_non_rejected DESC) <= 20
),

out AS (
  SELECT * FROM summary
  UNION ALL
  SELECT * FROM by_debtor
)

SELECT *
FROM out
ORDER BY
  section,
  debtor_clinics_cnt DESC NULLS LAST
;

