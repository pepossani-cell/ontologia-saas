-- diagnostics__payfac_cohort_retention_pct_v1.sql
-- Categoria: diagnostics
-- Descrição:
--   Calcula percentual de retenção de clínicas PayFac por coorte (ativacao = 2a tx).
--   Retenção = % de clínicas que permanecem ativas (>=1 tx) em cada mês após ativação vs M0.
--
-- Métricas:
--   - n_payfac_active: número absoluto de clínicas ativas no mês
--   - pct_retention: % de clínicas ativas vs tamanho inicial da coorte (M0)
--
WITH
-- 1) PayFac: dedup + ativacao (2a tx)
payfac_dedup AS (
    SELECT
        payfac_transaction_id,
        clinic_id,
        CAST(payfac_transaction_date AS DATE) AS tx_date,
        transaction_amount
    FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
    WHERE status = 'processed'
      AND payfac_transaction_date IS NOT NULL
      AND clinic_id IS NOT NULL
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY payfac_transaction_id
        ORDER BY payfac_transaction_date
    ) = 1
),
payfac_ranked AS (
    SELECT
        clinic_id,
        tx_date,
        ROW_NUMBER() OVER (PARTITION BY clinic_id ORDER BY tx_date, payfac_transaction_id) AS tx_rank
    FROM payfac_dedup
),
activations AS (
    -- Ativacao = 2a tx
    SELECT 
        clinic_id, 
        tx_date AS activation_date, 
        DATE_TRUNC('month', tx_date)::DATE AS activation_cohort
    FROM payfac_ranked
    WHERE tx_rank = 2
),
-- Clinicas ativas por mes (>=1 tx)
payfac_clinic_month AS (
    SELECT
        clinic_id,
        DATE_TRUNC('month', tx_date)::DATE AS cal_month,
        SUM(transaction_amount)::FLOAT AS payfac_amount,
        COUNT(*)::NUMBER AS payfac_tx_cnt
    FROM payfac_dedup
    GROUP BY 1, 2
),
-- Join: coorte x offset
cohort_base AS (
    SELECT
        a.clinic_id,
        a.activation_cohort,
        pcm.cal_month,
        DATEDIFF('month', a.activation_cohort, pcm.cal_month) AS month_offset,
        pcm.payfac_amount,
        pcm.payfac_tx_cnt
    FROM activations a
    JOIN payfac_clinic_month pcm
      ON pcm.clinic_id = a.clinic_id
    WHERE DATEDIFF('month', a.activation_cohort, pcm.cal_month) BETWEEN 0 AND 8
),
-- Agregado por coorte x offset
cohort_agg AS (
    SELECT
        activation_cohort,
        month_offset,
        COUNT(DISTINCT clinic_id)::NUMBER AS n_payfac_active
    FROM cohort_base
    GROUP BY 1, 2
),
-- Tamanho inicial da coorte (M0)
cohort_size_m0 AS (
    SELECT
        activation_cohort,
        n_payfac_active AS cohort_size_m0
    FROM cohort_agg
    WHERE month_offset = 0
)
SELECT
    ca.activation_cohort,
    ca.month_offset,
    ca.n_payfac_active,
    cs.cohort_size_m0,
    (ca.n_payfac_active / NULLIF(cs.cohort_size_m0, 0) * 100)::FLOAT AS pct_retention
FROM cohort_agg ca
JOIN cohort_size_m0 cs
  ON cs.activation_cohort = ca.activation_cohort
ORDER BY 1, 2
;
