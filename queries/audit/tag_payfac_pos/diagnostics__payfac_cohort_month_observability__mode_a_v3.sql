-- diagnostics__payfac_cohort_month_observability__mode_a_v3.sql
-- Categoria: diagnostics
-- Descrição: v3 (modo A) — coorte por mês Payfac (processed) vs observabilidade na TAG no 1º load após o fim do mês
--
-- Âncora temporal (v3):
-- - Eixo X = mês da transação Payfac `status='processed'` (coorte do fenômeno).
-- - Para cada mês M, escolhemos Load0(M) = primeiro load (inserted_at) com data > fim de M,
--   dentro da view `DLT_TAG_RECEIVABLES_ENRICHED_V1` (loads confiáveis).
--
-- Subgrupos (dentro do mês M):
-- - payfac_month_any: >=1 transação processed no mês
-- - payfac_month_k3:  >=3 transações processed no mês
--
-- Métricas na TAG (no Load0 do mês):
-- - observável na TAG: clínica aparece no load (qualquer linha)
-- - observável na TAG dividindo balcão: liquidação não rejeitada>0 e credenciadora≠Capim
--
-- Guardrails:
-- - TAG é observação parcial; ausência não implica ausência do fenômeno.
-- - Como usamos loads “confiáveis” (view), meses antigos podem não ter Load0 (ficam fora).

WITH
params AS (
  SELECT
    '40634135000123'::TEXT AS capim_debtor,
    45::NUMBER AS max_load0_lag_days
),

loads AS (
  SELECT
    load_inserted_at,
    CAST(load_inserted_at AS DATE) AS load_date
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  GROUP BY 1
),

payfac_tx AS (
  SELECT
    clinic_id,
    CAST(payfac_transaction_date AS DATE) AS tx_date
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
),

payfac_by_month AS (
  SELECT
    DATE_TRUNC('month', tx_date)::DATE AS cohort_month,
    clinic_id,
    COUNT(*)::NUMBER AS n_transacoes
  FROM payfac_tx
  GROUP BY 1,2
),

cohorts AS (
  SELECT
    cohort_month,
    LAST_DAY(cohort_month)::DATE AS cohort_month_end
  FROM payfac_by_month
  GROUP BY 1,2
),

load0_by_month AS (
  SELECT
    c.cohort_month,
    c.cohort_month_end,
    MIN(l.load_inserted_at) AS load0_inserted_at
  FROM cohorts c
  JOIN loads l
    ON l.load_date > c.cohort_month_end
  GROUP BY 1,2
),

load0_filtered AS (
  SELECT
    cohort_month,
    cohort_month_end,
    load0_inserted_at,
    DATEDIFF('day', cohort_month_end, CAST(load0_inserted_at AS DATE))::NUMBER AS load0_lag_days
  FROM load0_by_month
  WHERE DATEDIFF('day', cohort_month_end, CAST(load0_inserted_at AS DATE)) <= (SELECT max_load0_lag_days FROM params)
),

universes AS (
  SELECT
    m.cohort_month,
    m.load0_inserted_at,
    'payfac_month_any'::TEXT AS payfac_universe,
    clinic_id
  FROM load0_filtered m
  JOIN payfac_by_month p
    ON p.cohort_month = m.cohort_month
  WHERE p.n_transacoes >= 1

  UNION ALL

  SELECT
    m.cohort_month,
    m.load0_inserted_at,
    'payfac_month_k3'::TEXT AS payfac_universe,
    clinic_id
  FROM load0_filtered m
  JOIN payfac_by_month p
    ON p.cohort_month = m.cohort_month
  WHERE p.n_transacoes >= 3
),

tag_any_presence AS (
  SELECT
    load_inserted_at,
    clinic_id
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE clinic_id IS NOT NULL
  GROUP BY 1,2
),

tag_strong_non_capim AS (
  SELECT
    load_inserted_at,
    clinic_id
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE clinic_id IS NOT NULL
    AND COALESCE(settlement_amount_sum_non_rejected, 0) > 0
    AND debtor::TEXT <> (SELECT capim_debtor FROM params)
  GROUP BY 1,2
),

by_cohort_month AS (
  SELECT
    'by_cohort_month'::TEXT AS section,
    u.cohort_month,
    m.cohort_month_end,
    u.load0_inserted_at,
    u.payfac_universe,
    COUNT(DISTINCT u.clinic_id)::NUMBER AS payfac_clinics_cnt,
    COUNT(DISTINCT IFF(a.clinic_id IS NOT NULL, u.clinic_id, NULL))::NUMBER AS observable_any_cnt,
    COUNT(DISTINCT IFF(s.clinic_id IS NOT NULL, u.clinic_id, NULL))::NUMBER AS observable_dividindo_cnt,
    ROUND(100 * observable_any_cnt / NULLIF(payfac_clinics_cnt, 0), 4) AS pct_observable_any,
    ROUND(100 * observable_dividindo_cnt / NULLIF(payfac_clinics_cnt, 0), 4) AS pct_observable_dividindo
  FROM universes u
  JOIN load0_filtered m
    ON m.cohort_month = u.cohort_month
   AND m.load0_inserted_at = u.load0_inserted_at
  LEFT JOIN tag_any_presence a
    ON a.load_inserted_at = u.load0_inserted_at
   AND a.clinic_id = u.clinic_id
  LEFT JOIN tag_strong_non_capim s
    ON s.load_inserted_at = u.load0_inserted_at
   AND s.clinic_id = u.clinic_id
  GROUP BY 1,2,3,4,5
),

out AS (
  SELECT *
  FROM by_cohort_month
)

SELECT *
FROM out
ORDER BY cohort_month, payfac_universe
;

