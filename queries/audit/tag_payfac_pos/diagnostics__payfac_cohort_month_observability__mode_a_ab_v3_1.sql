-- diagnostics__payfac_cohort_month_observability__mode_a_ab_v3_1.sql
-- Categoria: diagnostics
-- Descrição: v3.1 (modo A) — coorte Payfac por mês vs observabilidade TAG no Load0, com “dividindo” por A (liquidação no mês) e B (vencimento no mês)
--
-- Âncora temporal:
-- - Eixo X = mês da transação Payfac `status='processed'` (coorte do fenômeno).
-- - Load0(M) = primeiro load (inserted_at) com data > fim de M, dentro da view `DLT_TAG_RECEIVABLES_ENRICHED_V1`.
-- - Para evitar meses “muito antigos” (sem loads confiáveis próximos), filtramos coortes com lag do Load0 <= max_load0_lag_days.
--
-- Subgrupos (no mês M):
-- - payfac_month_any: >=1 transação processed no mês
-- - payfac_month_k3:  >=3 transações processed no mês
--
-- Métricas na TAG (no Load0 do mês):
-- - observável na TAG: clínica aparece no Load0 (qualquer linha)
-- - dividindo A (liquidação no mês): existe liquidação não rejeitada > 0 (settlement_date em M) com credenciadora≠Capim
-- - dividindo B (vencimento no mês): existe obrigação com due_date em M e liquidação não rejeitada > 0, com credenciadora≠Capim
--
-- Guardrails:
-- - TAG é observação parcial; ausência não implica ausência do fenômeno.
-- - “Dividindo” aqui é evidência confirmada (liquidação), mas restrita ao mês M por eixo temporal.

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
    LAST_DAY(cohort_month)::DATE AS cohort_month_end,
    DATE_TRUNC('month', cohort_month)::DATE AS month_start,
    LAST_DAY(cohort_month)::DATE AS month_end
  FROM payfac_by_month
  GROUP BY 1,2,3,4
),

load0_by_month AS (
  SELECT
    c.cohort_month,
    c.cohort_month_end,
    c.month_start,
    c.month_end,
    MIN(l.load_inserted_at) AS load0_inserted_at
  FROM cohorts c
  JOIN loads l
    ON l.load_date > c.cohort_month_end
  GROUP BY 1,2,3,4
),

load0_filtered AS (
  SELECT
    cohort_month,
    cohort_month_end,
    month_start,
    month_end,
    load0_inserted_at,
    DATEDIFF('day', cohort_month_end, CAST(load0_inserted_at AS DATE))::NUMBER AS load0_lag_days
  FROM load0_by_month
  WHERE DATEDIFF('day', cohort_month_end, CAST(load0_inserted_at AS DATE)) <= (SELECT max_load0_lag_days FROM params)
),

universes AS (
  SELECT
    m.cohort_month,
    m.month_start,
    m.month_end,
    m.load0_inserted_at,
    'payfac_month_any'::TEXT AS payfac_universe,
    p.clinic_id
  FROM load0_filtered m
  JOIN payfac_by_month p
    ON p.cohort_month = m.cohort_month
  WHERE p.n_transacoes >= 1

  UNION ALL

  SELECT
    m.cohort_month,
    m.month_start,
    m.month_end,
    m.load0_inserted_at,
    'payfac_month_k3'::TEXT AS payfac_universe,
    p.clinic_id
  FROM load0_filtered m
  JOIN payfac_by_month p
    ON p.cohort_month = m.cohort_month
  WHERE p.n_transacoes >= 3
),

-- Presença TAG (qualquer linha) no Load0
tag_any_presence AS (
  SELECT
    load_inserted_at,
    clinic_id
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE clinic_id IS NOT NULL
  GROUP BY 1,2
),

-- Obrigações no Load0 (para amarrar settlement rows e due_date)
tag_obligations_load0 AS (
  SELECT
    load_inserted_at,
    clinic_id,
    debtor::TEXT AS debtor,
    obligation_dlt_id,
    due_date,
    settlement_amount_sum_non_rejected
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE clinic_id IS NOT NULL
    AND obligation_dlt_id IS NOT NULL
),

-- A) Dividindo por liquidação no mês: settlement row no mês (não rejeitada, amount>0), debtor≠Capim
dividindo_a_settlement_month AS (
  SELECT DISTINCT
    u.cohort_month,
    u.load0_inserted_at,
    u.payfac_universe,
    u.clinic_id
  FROM universes u
  JOIN tag_obligations_load0 o
    ON o.load_inserted_at = u.load0_inserted_at
   AND o.clinic_id = u.clinic_id
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
    ON s._dlt_parent_id = o.obligation_dlt_id
  WHERE o.debtor <> (SELECT capim_debtor FROM params)
    AND COALESCE(s.is_rejected, FALSE) = FALSE
    AND COALESCE(s.amount, 0) > 0
    AND s.settlement_date IS NOT NULL
    AND CAST(s.settlement_date AS DATE) BETWEEN u.month_start AND u.month_end
),

-- B) Dividindo por vencimento no mês: due_date no mês + houve liquidação não rejeitada >0 (via agg), debtor≠Capim
dividindo_b_due_month AS (
  SELECT DISTINCT
    u.cohort_month,
    u.load0_inserted_at,
    u.payfac_universe,
    u.clinic_id
  FROM universes u
  JOIN tag_obligations_load0 o
    ON o.load_inserted_at = u.load0_inserted_at
   AND o.clinic_id = u.clinic_id
  WHERE o.debtor <> (SELECT capim_debtor FROM params)
    AND COALESCE(o.settlement_amount_sum_non_rejected, 0) > 0
    AND o.due_date IS NOT NULL
    AND CAST(o.due_date AS DATE) BETWEEN u.month_start AND u.month_end
),

by_cohort_month AS (
  SELECT
    'by_cohort_month'::TEXT AS section,
    u.cohort_month,
    u.month_end AS cohort_month_end,
    u.load0_inserted_at,
    u.payfac_universe,
    COUNT(DISTINCT u.clinic_id)::NUMBER AS payfac_clinics_cnt,

    COUNT(DISTINCT IFF(p.clinic_id IS NOT NULL, u.clinic_id, NULL))::NUMBER AS observable_any_cnt,
    ROUND(100 * observable_any_cnt / NULLIF(payfac_clinics_cnt, 0), 4) AS pct_observable_any,

    COUNT(DISTINCT IFF(a.clinic_id IS NOT NULL, u.clinic_id, NULL))::NUMBER AS dividindo_settlement_month_cnt,
    ROUND(100 * dividindo_settlement_month_cnt / NULLIF(payfac_clinics_cnt, 0), 4) AS pct_dividindo_settlement_month,

    COUNT(DISTINCT IFF(b.clinic_id IS NOT NULL, u.clinic_id, NULL))::NUMBER AS dividindo_due_month_cnt,
    ROUND(100 * dividindo_due_month_cnt / NULLIF(payfac_clinics_cnt, 0), 4) AS pct_dividindo_due_month
  FROM universes u
  LEFT JOIN tag_any_presence p
    ON p.load_inserted_at = u.load0_inserted_at
   AND p.clinic_id = u.clinic_id
  LEFT JOIN dividindo_a_settlement_month a
    ON a.cohort_month = u.cohort_month
   AND a.load0_inserted_at = u.load0_inserted_at
   AND a.payfac_universe = u.payfac_universe
   AND a.clinic_id = u.clinic_id
  LEFT JOIN dividindo_b_due_month b
    ON b.cohort_month = u.cohort_month
   AND b.load0_inserted_at = u.load0_inserted_at
   AND b.payfac_universe = u.payfac_universe
   AND b.clinic_id = u.clinic_id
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

