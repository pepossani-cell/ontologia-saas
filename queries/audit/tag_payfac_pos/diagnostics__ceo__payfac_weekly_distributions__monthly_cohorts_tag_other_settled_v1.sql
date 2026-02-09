-- diagnostics__ceo__payfac_weekly_distributions__monthly_cohorts_tag_other_settled_v1.sql
-- Categoria: diagnostics
-- Descrição: Distribuições semanais (Payfac-only) por coorte MENSAL após ativação (âncora = 2ª transação),
--            com painéis auxiliares baseados em "TAG outros (settled)".
--
-- Objetivo:
-- - Para cada coorte (mês da 2ª transação processed) e semana desde ativação (W0..),
--   calcular distribuições (p25/p50/p75) por clínica:
--   (1) volume de transações processed (tx_cnt)
--   (2) valor total (transaction_amount) no período (amount_sum)
-- - Substituir a semana corrente (parcial) por "últimos 7 dias" (rolling) para leitura executiva.
-- - Painel 3 (subset): restringir a clínicas com Payfac no período e evidência de settlement NÃO‑Capim na TAG no mesmo recorte.
-- - Painel 4 (desengajadas): dentre as clínicas sem Payfac no período, qual % tem settlement NÃO‑Capim na TAG no mesmo recorte.
--
-- Definições:
-- - Coorte mensal: DATE_TRUNC('month', second_tx_date)
-- - Ativação: 2ª transação processed (dedup por PAYFAC_TRANSACTION_ID)
-- - Semana: DATE_TRUNC('week', tx_date)
-- - week_index: semanas desde DATE_TRUNC('week', second_tx_date)
-- - Ativa na célula: clínica com >=1 transação processed no recorte (semana ou 7d)
-- - "TAG outros (settled)" no período: existe settlement não rejeitado > 0 com debtor != Capim no mesmo recorte (semana/rolling 7d).
WITH
params AS (
  SELECT
    CURRENT_DATE()::DATE AS asof_date,
    DATE_TRUNC('week', CURRENT_DATE())::DATE AS current_week_start,
    '2025-06-01'::DATE AS min_cohort_month,
    '40634135000123'::TEXT AS capim_debtor
),
payfac_dedup AS (
  SELECT
    t.PAYFAC_TRANSACTION_ID,
    t.CLINIC_ID,
    t.PAYFAC_TRANSACTION_CREATED_AT,
    t.PAYFAC_TRANSACTION_DATE::DATE AS tx_date,
    COALESCE(t.TRANSACTION_AMOUNT, 0)::NUMBER AS amount
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS t
  WHERE t.CLINIC_ID IS NOT NULL
    AND t.PAYFAC_TRANSACTION_DATE IS NOT NULL
    AND t.STATUS = 'processed'
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY t.PAYFAC_TRANSACTION_ID
    ORDER BY t.PAYFAC_TRANSACTION_CREATED_AT DESC
  ) = 1
),
tx_ranked AS (
  SELECT
    p.CLINIC_ID,
    p.tx_date,
    p.PAYFAC_TRANSACTION_CREATED_AT,
    p.PAYFAC_TRANSACTION_ID,
    ROW_NUMBER() OVER (
      PARTITION BY p.CLINIC_ID
      ORDER BY p.tx_date ASC, p.PAYFAC_TRANSACTION_CREATED_AT ASC, p.PAYFAC_TRANSACTION_ID ASC
    ) AS rn
  FROM payfac_dedup p
),
second_tx AS (
  SELECT
    CLINIC_ID,
    tx_date AS second_tx_date,
    DATE_TRUNC('month', tx_date)::DATE AS cohort_month_start,
    DATE_TRUNC('week', tx_date)::DATE AS second_tx_week_start
  FROM tx_ranked
  QUALIFY rn = 2
),
cohort_sizes AS (
  -- Tamanho canônico do coorte: nº de clínicas cuja ativação (2ª tx) caiu no mês.
  SELECT
    cohort_month_start,
    COUNT(DISTINCT CLINIC_ID)::NUMBER AS cohort_clinics_cnt
  FROM second_tx
  WHERE cohort_month_start >= (SELECT min_cohort_month FROM params)
  GROUP BY 1
),
payfac_clinics AS (
  -- Lista de clínicas Payfac (ativadas) para restringir scan TAG.
  SELECT DISTINCT
    s.CLINIC_ID,
    s.cohort_month_start,
    s.second_tx_week_start
  FROM second_tx s
  WHERE s.cohort_month_start >= (SELECT min_cohort_month FROM params)
),
tag_obligations AS (
  -- Mapeia obrigação → debtor por clínica; reduz scan à lista de clínicas Payfac.
  SELECT DISTINCT
    v.clinic_id,
    v.obligation_dlt_id,
    v.debtor::TEXT AS debtor
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 v
  JOIN payfac_clinics pc
    ON pc.clinic_id = v.clinic_id
  WHERE v.clinic_id IS NOT NULL
    AND v.obligation_dlt_id IS NOT NULL
    AND v.debtor IS NOT NULL
),
tag_settlements AS (
  -- Settlements não rejeitados (>0), agregados por clínica × semana × debtor.
  SELECT
    o.clinic_id,
    DATE_TRUNC('week', s.settlement_date::DATE)::DATE AS settlement_week_start,
    o.debtor,
    SUM(COALESCE(s.amount, 0))::NUMBER AS amount_settled
  FROM tag_obligations o
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
    ON s._dlt_parent_id = o.obligation_dlt_id
  CROSS JOIN params p
  WHERE COALESCE(s.is_rejected, FALSE) = FALSE
    AND COALESCE(s.amount, 0) > 0
    AND s.settlement_date IS NOT NULL
    AND s.settlement_date::DATE <= p.asof_date
  GROUP BY 1,2,3
),
tag_week_flags AS (
  SELECT
    clinic_id,
    settlement_week_start,
    MAX(IFF(debtor = (SELECT capim_debtor FROM params) AND amount_settled > 0, 1, 0))::NUMBER AS has_capim,
    MAX(IFF(debtor <> (SELECT capim_debtor FROM params) AND amount_settled > 0, 1, 0))::NUMBER AS has_non_capim
  FROM tag_settlements
  GROUP BY 1,2
),
tag_other_by_week AS (
  -- Evidência "outros (TAG, settled)" por clínica × week_index (semana cheia).
  SELECT
    pc.cohort_month_start,
    pc.CLINIC_ID,
    DATEDIFF('week', pc.second_tx_week_start, f.settlement_week_start)::NUMBER AS week_index,
    IFF(f.has_non_capim = 1, 1, 0)::NUMBER AS tag_other_settled_week,
    0::NUMBER AS is_last_7d
  FROM payfac_clinics pc
  JOIN tag_week_flags f
    ON f.clinic_id = pc.CLINIC_ID
  WHERE f.settlement_week_start >= pc.second_tx_week_start
),
week_index_current AS (
  -- week_index da semana corrente (para mapear rolling 7d no mesmo eixo Wk).
  SELECT
    s.cohort_month_start,
    s.second_tx_week_start,
    s.CLINIC_ID,
    DATEDIFF('week', s.second_tx_week_start, p.current_week_start)::NUMBER AS week_index
  FROM second_tx s
  CROSS JOIN params p
  WHERE s.cohort_month_start >= p.min_cohort_month
    AND DATEDIFF('week', s.second_tx_week_start, p.current_week_start) >= 1
),
tag_last7d_flags AS (
  -- rolling 7d: flags em últimos 7 dias por clínica.
  SELECT
    w.cohort_month_start,
    w.CLINIC_ID,
    w.week_index,
    MAX(IFF(o.debtor = (SELECT capim_debtor FROM params), 1, 0))::NUMBER AS has_capim,
    MAX(IFF(o.debtor <> (SELECT capim_debtor FROM params), 1, 0))::NUMBER AS has_non_capim
  FROM week_index_current w
  JOIN tag_obligations o
    ON o.clinic_id = w.CLINIC_ID
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
    ON s._dlt_parent_id = o.obligation_dlt_id
  CROSS JOIN params p
  WHERE COALESCE(s.is_rejected, FALSE) = FALSE
    AND COALESCE(s.amount, 0) > 0
    AND s.settlement_date IS NOT NULL
    AND s.settlement_date::DATE >= DATEADD('day', -7, p.asof_date)
    AND s.settlement_date::DATE <= p.asof_date
  GROUP BY 1,2,3
),
tag_other_last7d AS (
  SELECT
    cohort_month_start,
    CLINIC_ID,
    week_index,
    IFF(has_non_capim = 1, 1, 0)::NUMBER AS tag_other_settled_week,
    1::NUMBER AS is_last_7d
  FROM tag_last7d_flags
),
tag_other_all AS (
  SELECT cohort_month_start, CLINIC_ID, week_index, tag_other_settled_week, is_last_7d
  FROM tag_other_by_week
  UNION ALL
  SELECT cohort_month_start, CLINIC_ID, week_index, tag_other_settled_week, is_last_7d
  FROM tag_other_last7d
),
events AS (
  SELECT
    s.cohort_month_start,
    s.second_tx_week_start,
    p.CLINIC_ID,
    DATE_TRUNC('week', p.tx_date)::DATE AS activity_week_start,
    DATEDIFF('week', s.second_tx_week_start, DATE_TRUNC('week', p.tx_date)::DATE)::NUMBER AS week_index,
    p.amount
  FROM payfac_dedup p
  JOIN second_tx s
    ON s.CLINIC_ID = p.CLINIC_ID
  WHERE DATE_TRUNC('week', p.tx_date)::DATE >= s.second_tx_week_start
    AND s.cohort_month_start >= (SELECT min_cohort_month FROM params)
),
clinic_week_raw AS (
  SELECT
    cohort_month_start,
    week_index,
    activity_week_start,
    CLINIC_ID,
    COUNT(*)::NUMBER AS tx_cnt,
    SUM(amount)::NUMBER AS amount_sum
  FROM events
  GROUP BY 1,2,3,4
),
-- Remove a semana corrente parcial (week_index>=1) e repõe com rolling 7d.
clinic_week AS (
  SELECT
    cohort_month_start,
    week_index,
    CLINIC_ID,
    tx_cnt,
    amount_sum,
    0::NUMBER AS is_last_7d
  FROM clinic_week_raw
  CROSS JOIN params p
  WHERE NOT (activity_week_start = p.current_week_start AND week_index >= 1)
),
clinic_last7d AS (
  SELECT
    w.cohort_month_start,
    w.week_index,
    w.CLINIC_ID,
    COUNT(*)::NUMBER AS tx_cnt,
    SUM(p.amount)::NUMBER AS amount_sum,
    1::NUMBER AS is_last_7d
  FROM week_index_current w
  JOIN payfac_dedup p
    ON p.CLINIC_ID = w.CLINIC_ID
  CROSS JOIN params pa
  WHERE p.tx_date >= DATEADD('day', -7, pa.asof_date)
    AND p.tx_date <= pa.asof_date
  GROUP BY 1,2,3,6
),
clinic_period AS (
  SELECT * FROM clinic_week
  UNION ALL
  SELECT * FROM clinic_last7d
),
agg AS (
  SELECT
    'cohort_week'::TEXT AS section,
    cohort_month_start,
    week_index,
    MAX(is_last_7d) AS is_last_7d,
    COUNT(DISTINCT CLINIC_ID)::NUMBER AS clinics_active,
    SUM(tx_cnt)::NUMBER AS tx_cnt_total,
    SUM(amount_sum)::NUMBER AS amount_sum_total,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY tx_cnt) AS tx_cnt_p25_per_clinic,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY tx_cnt) AS tx_cnt_p50_per_clinic,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY tx_cnt) AS tx_cnt_p75_per_clinic,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY amount_sum) AS amount_sum_p25_per_clinic,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY amount_sum) AS amount_sum_p50_per_clinic,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY amount_sum) AS amount_sum_p75_per_clinic,
    NULL::NUMBER AS clinics_disengaged_cnt,
    NULL::NUMBER AS clinics_disengaged_other_settled_cnt
  FROM clinic_period
  GROUP BY 1,2,3
),
clinic_period_other AS (
  -- Subconjunto: clínicas com Payfac no período e settlement NÃO‑Capim na TAG no MESMO recorte (semana/7d).
  SELECT
    cp.*
  FROM clinic_period cp
  JOIN tag_other_all toth
    ON toth.cohort_month_start = cp.cohort_month_start
   AND toth.CLINIC_ID = cp.CLINIC_ID
   AND toth.week_index = cp.week_index
   AND toth.is_last_7d = cp.is_last_7d
  WHERE toth.tag_other_settled_week = 1
),
agg_other AS (
  SELECT
    'cohort_week_tag_other_settled'::TEXT AS section,
    cohort_month_start,
    week_index,
    MAX(is_last_7d) AS is_last_7d,
    COUNT(DISTINCT CLINIC_ID)::NUMBER AS clinics_active,
    SUM(tx_cnt)::NUMBER AS tx_cnt_total,
    SUM(amount_sum)::NUMBER AS amount_sum_total,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY tx_cnt) AS tx_cnt_p25_per_clinic,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY tx_cnt) AS tx_cnt_p50_per_clinic,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY tx_cnt) AS tx_cnt_p75_per_clinic,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY amount_sum) AS amount_sum_p25_per_clinic,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY amount_sum) AS amount_sum_p50_per_clinic,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY amount_sum) AS amount_sum_p75_per_clinic,
    NULL::NUMBER AS clinics_disengaged_cnt,
    NULL::NUMBER AS clinics_disengaged_other_settled_cnt
  FROM clinic_period_other
  GROUP BY 1,2,3
),
active_clinics AS (
  -- Clínicas "retidas" no recorte (semana ou rolling 7d): usadas para definir o inverso (desengajadas).
  SELECT DISTINCT
    cohort_month_start,
    week_index,
    is_last_7d,
    CLINIC_ID
  FROM clinic_period
),
disengaged_other AS (
  -- Dentre as desengajadas (não ativas no Payfac no recorte), quantas têm settlement NÃO‑Capim na TAG.
  SELECT
    toth.cohort_month_start,
    toth.week_index,
    toth.is_last_7d,
    COUNT(DISTINCT toth.CLINIC_ID)::NUMBER AS clinics_disengaged_other_settled_cnt
  FROM tag_other_all toth
  LEFT JOIN active_clinics ac
    ON ac.cohort_month_start = toth.cohort_month_start
   AND ac.week_index = toth.week_index
   AND ac.is_last_7d = toth.is_last_7d
   AND ac.CLINIC_ID = toth.CLINIC_ID
  WHERE toth.tag_other_settled_week = 1
    AND ac.CLINIC_ID IS NULL
  GROUP BY 1,2,3
),
agg_disengaged AS (
  -- Painel 4: desengajadas (inverso das retidas) e % delas com "TAG outros (settled)".
  -- Obs: aqui não faz sentido reportar distribuições de volume/valor (não há transação Payfac no recorte).
  SELECT
    'cohort_week_disengaged'::TEXT AS section,
    a.cohort_month_start,
    a.week_index,
    a.is_last_7d,
    a.clinics_active,
    NULL::NUMBER AS tx_cnt_total,
    NULL::NUMBER AS amount_sum_total,
    NULL::NUMBER AS tx_cnt_p25_per_clinic,
    NULL::NUMBER AS tx_cnt_p50_per_clinic,
    NULL::NUMBER AS tx_cnt_p75_per_clinic,
    NULL::NUMBER AS amount_sum_p25_per_clinic,
    NULL::NUMBER AS amount_sum_p50_per_clinic,
    NULL::NUMBER AS amount_sum_p75_per_clinic,
    GREATEST(cs.cohort_clinics_cnt - a.clinics_active, 0)::NUMBER AS clinics_disengaged_cnt,
    COALESCE(d.clinics_disengaged_other_settled_cnt, 0)::NUMBER AS clinics_disengaged_other_settled_cnt
  FROM agg a
  JOIN cohort_sizes cs
    ON cs.cohort_month_start = a.cohort_month_start
  LEFT JOIN disengaged_other d
    ON d.cohort_month_start = a.cohort_month_start
   AND d.week_index = a.week_index
   AND d.is_last_7d = a.is_last_7d
),
out AS (
  SELECT
    a.*,
    cs.cohort_clinics_cnt
  FROM agg a
  JOIN cohort_sizes cs
    ON cs.cohort_month_start = a.cohort_month_start
  UNION ALL
  SELECT
    a.*,
    cs.cohort_clinics_cnt
  FROM agg_other a
  JOIN cohort_sizes cs
    ON cs.cohort_month_start = a.cohort_month_start
  UNION ALL
  SELECT
    a.*,
    cs.cohort_clinics_cnt
  FROM agg_disengaged a
  JOIN cohort_sizes cs
    ON cs.cohort_month_start = a.cohort_month_start
)
SELECT *
FROM out
ORDER BY
  section,
  cohort_month_start,
  week_index
;

