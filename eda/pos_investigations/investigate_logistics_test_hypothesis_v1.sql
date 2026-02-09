-- investigate_logistics_test_hypothesis_v1.sql
-- Hipótese CORRIGIDA: Parceiros de logística testam hardware antes de enviar
-- Premissa: Transações de teste = volume BAIXO, quantidade BAIXA, antes/durante envio
-- 
-- Testes empíricos:
-- 1. Volume médio de "inativas com txn" vs "ativas"
-- 2. Quantidade média de transações
-- 3. Timing: transações ANTES de pos_activation_transaction_at?
-- 4. Valor das transações (baixo = teste logístico?)

WITH
enhanced AS (
    SELECT *
    FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1
),
mismatch_inactive_has_txn AS (
    SELECT
        clinic_id,
        clinic_pos_status,
        payfac_n_transactions,
        payfac_total_volume,
        payfac_first_txn_date,
        payfac_last_txn_date,
        payfac_days_since_last_txn,
        pos_activation_transaction_at,
        first_pos_transaction_at,
        -- Timing: transação antes de ativação?
        IFF(payfac_first_txn_date < pos_activation_transaction_at, TRUE, FALSE) AS txn_before_activation,
        DATEDIFF('day', payfac_first_txn_date, pos_activation_transaction_at) AS days_first_txn_to_activation,
        -- Classificação de volume
        CASE
            WHEN payfac_total_volume < 100 THEN 'VERY_LOW_<100'
            WHEN payfac_total_volume < 500 THEN 'LOW_100_TO_500'
            WHEN payfac_total_volume < 1000 THEN 'MED_500_TO_1K'
            WHEN payfac_total_volume < 5000 THEN 'HIGH_1K_TO_5K'
            ELSE 'VERY_HIGH_5K+'
        END AS volume_bucket,
        -- Classificação de quantidade
        CASE
            WHEN payfac_n_transactions = 1 THEN '1_TXN'
            WHEN payfac_n_transactions BETWEEN 2 AND 3 THEN '2_TO_3_TXN'
            WHEN payfac_n_transactions BETWEEN 4 AND 10 THEN '4_TO_10_TXN'
            ELSE '10+_TXN'
        END AS txn_count_bucket
    FROM enhanced
    WHERE system_payfac_mismatch = 'SYSTEM_INACTIVE_HAS_TXN'
),
actives_for_comparison AS (
    SELECT
        clinic_id,
        payfac_n_transactions,
        payfac_total_volume
    FROM enhanced
    WHERE clinic_pos_status = 'active'
      AND payfac_n_transactions > 0  -- apenas ativas que transacionam
)

-- Seção 1: Comparação de volume (inativas vs ativas)
SELECT
    'VOLUME_COMPARISON' AS section,
    'INACTIVE_HAS_TXN' AS group_type,
    COUNT(*) AS n_clinics,
    AVG(payfac_total_volume) AS avg_volume,
    MEDIAN(payfac_total_volume) AS median_volume,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY payfac_total_volume) AS p75_volume,
    PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY payfac_total_volume) AS p90_volume,
    MAX(payfac_total_volume) AS max_volume
FROM mismatch_inactive_has_txn

UNION ALL

SELECT
    'VOLUME_COMPARISON',
    'ACTIVE',
    COUNT(*),
    AVG(payfac_total_volume),
    MEDIAN(payfac_total_volume),
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY payfac_total_volume),
    PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY payfac_total_volume),
    MAX(payfac_total_volume)
FROM actives_for_comparison

UNION ALL

-- Seção 2: Comparação de quantidade de transações
SELECT
    'TXN_COUNT_COMPARISON' AS section,
    'INACTIVE_HAS_TXN' AS group_type,
    COUNT(*) AS n_clinics,
    AVG(payfac_n_transactions) AS avg_txn_count,
    MEDIAN(payfac_n_transactions) AS median_txn_count,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY payfac_n_transactions) AS p75_txn_count,
    PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY payfac_n_transactions) AS p90_txn_count,
    MAX(payfac_n_transactions) AS max_txn_count
FROM mismatch_inactive_has_txn

UNION ALL

SELECT
    'TXN_COUNT_COMPARISON',
    'ACTIVE',
    COUNT(*),
    AVG(payfac_n_transactions),
    MEDIAN(payfac_n_transactions),
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY payfac_n_transactions),
    PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY payfac_n_transactions),
    MAX(payfac_n_transactions)
FROM actives_for_comparison

UNION ALL

-- Seção 3: Distribuição por volume (teste se maioria é baixo volume = teste logístico)
SELECT
    'VOLUME_DISTRIBUTION' AS section,
    volume_bucket AS group_type,
    COUNT(*) AS n_clinics,
    AVG(payfac_n_transactions) AS avg_txn_count,
    NULL, NULL, NULL, NULL
FROM mismatch_inactive_has_txn
GROUP BY 1, 2

UNION ALL

-- Seção 4: Distribuição por quantidade de transações
SELECT
    'TXN_COUNT_DISTRIBUTION' AS section,
    txn_count_bucket AS group_type,
    COUNT(*) AS n_clinics,
    AVG(payfac_total_volume) AS avg_volume,
    NULL, NULL, NULL, NULL
FROM mismatch_inactive_has_txn
GROUP BY 1, 2

UNION ALL

-- Seção 5: Timing (transações antes da ativação = teste logístico?)
SELECT
    'TIMING_ANALYSIS' AS section,
    CASE
        WHEN txn_before_activation THEN 'TXN_BEFORE_ACTIVATION'
        ELSE 'TXN_AFTER_OR_NO_ACTIVATION'
    END AS group_type,
    COUNT(*) AS n_clinics,
    AVG(days_first_txn_to_activation) AS avg_days_to_activation,
    NULL, NULL, NULL, NULL
FROM mismatch_inactive_has_txn
GROUP BY 1, 2

UNION ALL

-- Seção 6: Cross-tab: volume baixo + 1-3 txn + antes ativação = teste logístico?
SELECT
    'LOGISTICS_TEST_PROFILE' AS section,
    CASE
        WHEN payfac_total_volume < 500 
         AND payfac_n_transactions <= 3 
         AND txn_before_activation THEN 'LIKELY_LOGISTICS_TEST'
        WHEN payfac_total_volume < 500 
         AND payfac_n_transactions <= 3 THEN 'LOW_VOLUME_LOW_TXN'
        ELSE 'OTHER'
    END AS group_type,
    COUNT(*) AS n_clinics,
    AVG(payfac_total_volume) AS avg_volume,
    AVG(payfac_n_transactions) AS avg_txn_count,
    NULL, NULL, NULL
FROM mismatch_inactive_has_txn
GROUP BY 1, 2

UNION ALL

-- Seção 7: Validação clinic_pos_status (se pipeline ETL está correto)
SELECT
    'STATUS_VALIDATION' AS section,
    clinic_pos_status AS group_type,
    COUNT(*) AS n_clinics,
    AVG(payfac_days_since_last_txn) AS avg_days_since_last_txn,
    NULL, NULL, NULL, NULL
FROM mismatch_inactive_has_txn
GROUP BY 1, 2

ORDER BY 
    CASE section
        WHEN 'VOLUME_COMPARISON' THEN 1
        WHEN 'TXN_COUNT_COMPARISON' THEN 2
        WHEN 'VOLUME_DISTRIBUTION' THEN 3
        WHEN 'TXN_COUNT_DISTRIBUTION' THEN 4
        WHEN 'TIMING_ANALYSIS' THEN 5
        WHEN 'LOGISTICS_TEST_PROFILE' THEN 6
        WHEN 'STATUS_VALIDATION' THEN 7
    END,
    CASE group_type
        WHEN 'INACTIVE_HAS_TXN' THEN 1
        WHEN 'ACTIVE' THEN 2
        WHEN 'LIKELY_LOGISTICS_TEST' THEN 1
        ELSE 3
    END,
    n_clinics DESC
;
