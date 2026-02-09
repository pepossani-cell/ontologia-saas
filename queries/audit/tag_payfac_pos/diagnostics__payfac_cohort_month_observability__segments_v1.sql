-- diagnostics__payfac_cohort_month_observability__segments_v1.sql
-- Categoria: diagnostics
-- Descrição: Coorte Payfac por mês (modo A) com segmentação por estado de atividade:
--            new / continuing / reactivated / deactivated, e métricas TAG no Load0 do mês.
--
-- Segmentos (por clínica, no mês M):
-- - new:         transacionou em M e é a 1ª vez na Payfac (1ª processed da vida em M)
-- - continuing:  transacionou em M e também transacionou em M-1
-- - reactivated: transacionou em M, NÃO transacionou em M-1, mas já tinha transacionado antes de M
-- - deactivated: NÃO transacionou em M, mas transacionou em M-1
--
-- Âncora temporal:
-- - Eixo X = mês M.
-- - Load0(M) = 1º load após o fim de M (loads confiáveis) na view `DLT_TAG_RECEIVABLES_ENRICHED_V1`.
--
-- Métricas na TAG (no Load0 do mês M):
-- - observável na TAG: clínica aparece no Load0 (qualquer linha)
-- - dividindo A (liquidação no mês): existe liquidação não rejeitada > 0 em M com credenciadora≠Capim
-- - dividindo B (vencimento no mês): existe obrigação com due_date em M + liquidação não rejeitada > 0, credenciadora≠Capim
--
-- Guardrails:
-- - TAG é observação parcial; ausência não implica ausência do fenômeno.
WITH
params AS (
  SELECT
    '40634135000123'::TEXT AS capim_debtor,
    45::NUMBER AS max_load0_lag_days,
    '2025-09-01'::DATE AS min_month
),

loads AS (
  SELECT
    load_inserted_at,
    CAST(load_inserted_at AS DATE) AS load_date
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  GROUP BY 1
),

latest_load AS (
  SELECT
    MAX(load_inserted_at) AS latest_load_inserted_at,
    MAX(load_date) AS latest_load_date
  FROM loads
),

effective_max_month AS (
  -- Inclui o mês mais recente mesmo que esteja "parcial",
  -- ancorando o recorte no último load disponível (até latest_load_date).
  SELECT
    DATE_TRUNC('month', latest_load_date)::DATE AS max_month,
    latest_load_inserted_at,
    latest_load_date
  FROM latest_load
),

payfac_tx AS (
  SELECT
    clinic_id,
    CAST(payfac_transaction_date AS DATE) AS tx_date,
    transaction_amount
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
),

first_ever AS (
  SELECT
    clinic_id,
    MIN(tx_date) AS first_ever_tx_date
  FROM payfac_tx
  GROUP BY 1
),

payfac_by_month AS (
  SELECT
    DATE_TRUNC('month', tx_date)::DATE AS cohort_month,
    clinic_id,
    COUNT(*)::NUMBER AS n_transacoes,
    SUM(COALESCE(transaction_amount, 0))::NUMBER AS amount_transacionado
  FROM payfac_tx
  GROUP BY 1,2
),

months AS (
  SELECT
    m.cohort_month,
    DATE_TRUNC('month', m.cohort_month)::DATE AS month_start,
    -- Mês "parcial": no mês mais recente, usamos month_end_effective = (latest_load_date - 1)
    -- para garantir que exista um "1º retrato após" (que será o próprio latest load).
    IFF(
      m.cohort_month = (SELECT max_month FROM effective_max_month),
      DATEADD('day', -1, (SELECT latest_load_date FROM effective_max_month))::DATE,
      LAST_DAY(m.cohort_month)::DATE
    ) AS month_end_effective,
    DATEADD('month', -1, m.cohort_month)::DATE AS prev_month,
    IFF(m.cohort_month = (SELECT max_month FROM effective_max_month), TRUE, FALSE) AS is_partial_month
  FROM (
    SELECT DISTINCT cohort_month
    FROM payfac_by_month
    WHERE cohort_month BETWEEN (SELECT min_month FROM params) AND (SELECT max_month FROM effective_max_month)
  ) m
),

cohorts AS (
  SELECT
    cohort_month,
    month_end_effective AS cohort_month_end,
    month_start,
    month_end_effective AS month_end,
    is_partial_month
  FROM months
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

-- Gera pares (clinic_id, month) incluindo candidatos a "deactivated" (mês+1)
all_pairs AS (
  SELECT
    cohort_month,
    clinic_id
  FROM payfac_by_month
  WHERE cohort_month BETWEEN (SELECT min_month FROM params) AND (SELECT max_month FROM effective_max_month)

  UNION

  SELECT
    DATEADD('month', 1, cohort_month)::DATE AS cohort_month,
    clinic_id
  FROM payfac_by_month
  WHERE cohort_month < (SELECT max_month FROM effective_max_month)
    AND cohort_month >= (SELECT min_month FROM params)
),

clinic_month_status AS (
  SELECT
    lf.cohort_month,
    lf.month_start,
    lf.month_end,
    lf.load0_inserted_at,
    c.is_partial_month,
    p.clinic_id,
    COALESCE(curr.n_transacoes, 0)::NUMBER AS n_current,
    COALESCE(prev.n_transacoes, 0)::NUMBER AS n_prev,
    COALESCE(curr.amount_transacionado, 0)::NUMBER AS amount_current,
    COALESCE(prev.amount_transacionado, 0)::NUMBER AS amount_prev,
    fe.first_ever_tx_date,
    IFF(fe.first_ever_tx_date < lf.month_start, TRUE, FALSE) AS had_ever_before_month,
    CASE
      WHEN COALESCE(curr.n_transacoes, 0) > 0 AND fe.first_ever_tx_date >= lf.month_start AND fe.first_ever_tx_date <= lf.month_end
        THEN 'new'
      WHEN COALESCE(curr.n_transacoes, 0) > 0 AND COALESCE(prev.n_transacoes, 0) > 0
        THEN 'continuing'
      WHEN COALESCE(curr.n_transacoes, 0) > 0 AND COALESCE(prev.n_transacoes, 0) = 0 AND fe.first_ever_tx_date < lf.month_start
        THEN 'reactivated'
      WHEN COALESCE(curr.n_transacoes, 0) = 0 AND COALESCE(prev.n_transacoes, 0) > 0
        THEN 'deactivated'
      ELSE NULL
    END AS segment
  FROM load0_filtered lf
  JOIN cohorts c
    ON c.cohort_month = lf.cohort_month
  JOIN all_pairs p
    ON p.cohort_month = lf.cohort_month
  LEFT JOIN payfac_by_month curr
    ON curr.cohort_month = lf.cohort_month
   AND curr.clinic_id = p.clinic_id
  LEFT JOIN payfac_by_month prev
    ON prev.cohort_month = DATEADD('month', -1, lf.cohort_month)::DATE
   AND prev.clinic_id = p.clinic_id
  JOIN first_ever fe
    ON fe.clinic_id = p.clinic_id
  WHERE segment IS NOT NULL
),

tag_any_presence AS (
  SELECT
    load_inserted_at,
    clinic_id
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE clinic_id IS NOT NULL
  GROUP BY 1,2
),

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

dividindo_a_settlement_month AS (
  SELECT DISTINCT
    s.cohort_month,
    s.load0_inserted_at,
    s.segment,
    s.clinic_id
  FROM clinic_month_status s
  JOIN tag_obligations_load0 o
    ON o.load_inserted_at = s.load0_inserted_at
   AND o.clinic_id = s.clinic_id
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS sett
    ON sett._dlt_parent_id = o.obligation_dlt_id
  WHERE o.debtor <> (SELECT capim_debtor FROM params)
    AND COALESCE(sett.is_rejected, FALSE) = FALSE
    AND COALESCE(sett.amount, 0) > 0
    AND sett.settlement_date IS NOT NULL
    AND CAST(sett.settlement_date AS DATE) BETWEEN s.month_start AND s.month_end
),

dividindo_b_due_month AS (
  SELECT DISTINCT
    s.cohort_month,
    s.load0_inserted_at,
    s.segment,
    s.clinic_id
  FROM clinic_month_status s
  JOIN tag_obligations_load0 o
    ON o.load_inserted_at = s.load0_inserted_at
   AND o.clinic_id = s.clinic_id
  WHERE o.debtor <> (SELECT capim_debtor FROM params)
    AND COALESCE(o.settlement_amount_sum_non_rejected, 0) > 0
    AND o.due_date IS NOT NULL
    AND CAST(o.due_date AS DATE) BETWEEN s.month_start AND s.month_end
),

out AS (
  SELECT
    'by_cohort_month_segment'::TEXT AS section,
    s.cohort_month,
    s.month_end AS cohort_month_end,
    s.load0_inserted_at,
    s.segment,
    MAX(IFF(s.is_partial_month, TRUE, FALSE)) AS is_partial_month,
    COUNT(DISTINCT s.clinic_id)::NUMBER AS clinics_cnt,

    -- p50 de volume Payfac (por clínica) no mês relevante do segmento:
    -- - new/continuing/reactivated: mês corrente (M)
    -- - deactivated: mês anterior (M-1), pois não há transações em M por definição
    APPROX_PERCENTILE(
      IFF(s.segment = 'deactivated', s.n_prev, s.n_current),
      0.50
    )::NUMBER AS p50_payfac_tx_cnt,
    APPROX_PERCENTILE(
      IFF(s.segment = 'deactivated', s.amount_prev, s.amount_current),
      0.50
    )::NUMBER AS p50_payfac_tx_amount,

    COUNT(DISTINCT IFF(p.clinic_id IS NOT NULL, s.clinic_id, NULL))::NUMBER AS observable_any_cnt,
    ROUND(100 * observable_any_cnt / NULLIF(clinics_cnt, 0), 4) AS pct_observable_any,

    COUNT(DISTINCT IFF(a.clinic_id IS NOT NULL, s.clinic_id, NULL))::NUMBER AS dividindo_settlement_month_cnt,
    ROUND(100 * dividindo_settlement_month_cnt / NULLIF(clinics_cnt, 0), 4) AS pct_dividindo_settlement_month,

    COUNT(DISTINCT IFF(b.clinic_id IS NOT NULL, s.clinic_id, NULL))::NUMBER AS dividindo_due_month_cnt,
    ROUND(100 * dividindo_due_month_cnt / NULLIF(clinics_cnt, 0), 4) AS pct_dividindo_due_month
  FROM clinic_month_status s
  LEFT JOIN tag_any_presence p
    ON p.load_inserted_at = s.load0_inserted_at
   AND p.clinic_id = s.clinic_id
  LEFT JOIN dividindo_a_settlement_month a
    ON a.cohort_month = s.cohort_month
   AND a.load0_inserted_at = s.load0_inserted_at
   AND a.segment = s.segment
   AND a.clinic_id = s.clinic_id
  LEFT JOIN dividindo_b_due_month b
    ON b.cohort_month = s.cohort_month
   AND b.load0_inserted_at = s.load0_inserted_at
   AND b.segment = s.segment
   AND b.clinic_id = s.clinic_id
  GROUP BY 1,2,3,4,5
)

SELECT *
FROM out
ORDER BY cohort_month, segment
;

