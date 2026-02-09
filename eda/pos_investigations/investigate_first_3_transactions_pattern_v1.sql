-- investigate_first_3_transactions_pattern_v1.sql
-- Investigação: Padrão das 3 primeiras transações
-- Objetivo: Verificar se testes logísticos fazem múltiplas transações
-- Hipótese: Testes podem ter 2-3 transações de valores baixos seguidas

WITH
payfac_txns AS (
    SELECT
        clinic_id,
        payfac_transaction_id,
        payfac_transaction_date,
        payfac_transaction_created_at,
        transaction_amount,
        status,
        payment_method,
        installments,
        ROW_NUMBER() OVER (PARTITION BY clinic_id ORDER BY payfac_transaction_created_at) AS txn_rank
    FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
    WHERE status = 'processed'
),
first_3_txns AS (
    SELECT
        clinic_id,
        MAX(CASE WHEN txn_rank = 1 THEN transaction_amount END) AS txn_1_amount,
        MAX(CASE WHEN txn_rank = 2 THEN transaction_amount END) AS txn_2_amount,
        MAX(CASE WHEN txn_rank = 3 THEN transaction_amount END) AS txn_3_amount,
        MAX(CASE WHEN txn_rank = 1 THEN payfac_transaction_date END) AS txn_1_date,
        MAX(CASE WHEN txn_rank = 2 THEN payfac_transaction_date END) AS txn_2_date,
        MAX(CASE WHEN txn_rank = 3 THEN payfac_transaction_date END) AS txn_3_date,
        MAX(CASE WHEN txn_rank = 1 THEN payment_method END) AS txn_1_method,
        MAX(CASE WHEN txn_rank = 2 THEN payment_method END) AS txn_2_method,
        MAX(CASE WHEN txn_rank = 3 THEN payment_method END) AS txn_3_method,
        COUNT(*) AS total_txn_count
    FROM payfac_txns
    WHERE txn_rank <= 3
    GROUP BY 1
),
pos_base AS (
    SELECT
        clinic_id,
        clinic_pos_status,
        pos_activation_transaction_at,
        first_pos_order_sent_at,
        first_pos_order_delivered_at
    FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
),
enriched AS (
    SELECT
        p.clinic_id,
        p.clinic_pos_status,
        t.txn_1_amount,
        t.txn_2_amount,
        t.txn_3_amount,
        t.txn_1_date,
        t.txn_2_date,
        t.txn_3_date,
        t.txn_1_method,
        t.txn_2_method,
        t.txn_3_method,
        t.total_txn_count,
        -- Classificação txn 1
        CASE
            WHEN t.txn_1_amount IS NULL THEN 'NO_TXN'
            WHEN t.txn_1_amount < 10 THEN 'VERY_LOW_<10'
            WHEN t.txn_1_amount < 100 THEN 'LOW_10_TO_100'
            WHEN t.txn_1_amount < 500 THEN 'MED_100_TO_500'
            ELSE 'HIGH_500+'
        END AS txn_1_bucket,
        -- Classificação txn 2
        CASE
            WHEN t.txn_2_amount IS NULL THEN 'NO_TXN_2'
            WHEN t.txn_2_amount < 10 THEN 'VERY_LOW_<10'
            WHEN t.txn_2_amount < 100 THEN 'LOW_10_TO_100'
            WHEN t.txn_2_amount < 500 THEN 'MED_100_TO_500'
            ELSE 'HIGH_500+'
        END AS txn_2_bucket,
        -- Classificação txn 3
        CASE
            WHEN t.txn_3_amount IS NULL THEN 'NO_TXN_3'
            WHEN t.txn_3_amount < 10 THEN 'VERY_LOW_<10'
            WHEN t.txn_3_amount < 100 THEN 'LOW_10_TO_100'
            WHEN t.txn_3_amount < 500 THEN 'MED_100_TO_500'
            ELSE 'HIGH_500+'
        END AS txn_3_bucket,
        -- Padrões de teste
        CASE
            WHEN t.txn_1_amount < 10 AND t.txn_2_amount < 10 AND t.txn_3_amount < 10 THEN 'TEST_PATTERN_3X_LOW'
            WHEN t.txn_1_amount < 10 AND t.txn_2_amount < 10 AND t.txn_3_amount IS NULL THEN 'TEST_PATTERN_2X_LOW'
            WHEN t.txn_1_amount < 10 AND t.txn_2_amount IS NULL THEN 'TEST_PATTERN_1X_LOW'
            WHEN t.txn_1_amount < 10 AND t.txn_2_amount >= 100 THEN 'TEST_THEN_REAL'
            WHEN t.txn_1_amount >= 100 THEN 'REAL_FROM_START'
            ELSE 'OTHER'
        END AS transaction_pattern,
        -- Timing entre transações
        DATEDIFF('minute', t.txn_1_date, t.txn_2_date) AS minutes_txn1_to_txn2,
        DATEDIFF('minute', t.txn_2_date, t.txn_3_date) AS minutes_txn2_to_txn3,
        DATEDIFF('day', p.first_pos_order_sent_at, t.txn_1_date) AS days_sent_to_txn1
    FROM pos_base p
    LEFT JOIN first_3_txns t ON p.clinic_id = t.clinic_id
    WHERE p.clinic_pos_status IN ('active', 'delivered', 'sent', 'created')
)

-- Seção 1: Distribuição de padrões de transação
SELECT
    'TRANSACTION_PATTERNS' AS section,
    transaction_pattern AS detail,
    COUNT(*) AS n_clinics,
    AVG(txn_1_amount) AS avg_txn1,
    AVG(txn_2_amount) AS avg_txn2,
    AVG(txn_3_amount) AS avg_txn3,
    AVG(total_txn_count) AS avg_total_txn,
    NULL AS extra_1
FROM enriched
WHERE txn_1_amount IS NOT NULL
GROUP BY 1, 2

UNION ALL

-- Seção 2: Cross-tab txn 1 x txn 2 (valores baixos)
SELECT
    'TXN1_VS_TXN2_CROSSTAB' AS section,
    txn_1_bucket || ' -> ' || txn_2_bucket AS detail,
    COUNT(*) AS n_clinics,
    AVG(txn_1_amount) AS avg_txn1,
    AVG(txn_2_amount) AS avg_txn2,
    NULL AS avg_txn3,
    AVG(minutes_txn1_to_txn2) AS avg_minutes_between,
    NULL
FROM enriched
WHERE txn_1_amount IS NOT NULL
  AND txn_1_bucket IN ('VERY_LOW_<10', 'LOW_10_TO_100')
GROUP BY 1, 2
HAVING COUNT(*) >= 5  -- Apenas padrões com 5+ clínicas

UNION ALL

-- Seção 3: Timing — testes múltiplos são rápidos?
SELECT
    'TIMING_BETWEEN_TXN1_TXN2' AS section,
    CASE
        WHEN minutes_txn1_to_txn2 IS NULL THEN 'NO_TXN2'
        WHEN minutes_txn1_to_txn2 < 5 THEN 'LESS_5_MIN'
        WHEN minutes_txn1_to_txn2 < 60 THEN '5_TO_60_MIN'
        WHEN minutes_txn1_to_txn2 < 1440 THEN '1_TO_24_HOURS'
        ELSE '24+_HOURS'
    END AS detail,
    COUNT(*) AS n_clinics,
    AVG(txn_1_amount) AS avg_txn1,
    AVG(txn_2_amount) AS avg_txn2,
    NULL,
    AVG(minutes_txn1_to_txn2) AS avg_minutes,
    COUNT_IF(txn_1_amount < 10 AND txn_2_amount < 10) AS n_both_low
FROM enriched
WHERE txn_1_amount < 100  -- Focar em primeira txn baixa
GROUP BY 1, 2

UNION ALL

-- Seção 4: Status "active" — quantas começaram com teste e continuaram?
SELECT
    'ACTIVE_PATTERN_BREAKDOWN' AS section,
    transaction_pattern AS detail,
    COUNT(*) AS n_clinics,
    AVG(txn_1_amount),
    AVG(txn_2_amount),
    AVG(txn_3_amount),
    AVG(total_txn_count),
    ROUND(AVG(total_txn_count), 1)
FROM enriched
WHERE clinic_pos_status = 'active'
  AND txn_1_amount IS NOT NULL
GROUP BY 1, 2

UNION ALL

-- Seção 5: Clínicas com 2-3 txn baixas seguidas (suspeita de múltiplos testes)
SELECT
    'MULTIPLE_LOW_TXN_PROFILE' AS section,
    CASE
        WHEN total_txn_count = 2 THEN '2_TXN_TOTAL'
        WHEN total_txn_count = 3 THEN '3_TXN_TOTAL'
        WHEN total_txn_count BETWEEN 4 AND 10 THEN '4_TO_10_TXN_TOTAL'
        ELSE '10+_TXN_TOTAL'
    END AS detail,
    COUNT(*) AS n_clinics,
    AVG(txn_1_amount),
    AVG(txn_2_amount),
    AVG(txn_3_amount),
    NULL,
    NULL
FROM enriched
WHERE transaction_pattern IN ('TEST_PATTERN_3X_LOW', 'TEST_PATTERN_2X_LOW')
GROUP BY 1, 2

ORDER BY 
    CASE section
        WHEN 'TRANSACTION_PATTERNS' THEN 1
        WHEN 'TXN1_VS_TXN2_CROSSTAB' THEN 2
        WHEN 'TIMING_BETWEEN_TXN1_TXN2' THEN 3
        WHEN 'ACTIVE_PATTERN_BREAKDOWN' THEN 4
        WHEN 'MULTIPLE_LOW_TXN_PROFILE' THEN 5
    END,
    n_clinics DESC
;
