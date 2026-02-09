-- investigate_activation_threshold_payfac_v1.sql
-- Engenharia Reversa: Definir threshold de ativação via transações PayFac
-- 
-- Objetivo: Determinar X para critérios:
--   - LENIENT: >= 1 transação PayFac
--   - STRICT: >= X transações PayFac
--
-- Abordagem: Analisar distribuição de transações e identificar gaps naturais

WITH
pos_base AS (
    SELECT
        clinic_id,
        clinic_pos_status,
        pos_activation_transaction_at,
        first_pos_transaction_at,
        last_pos_transaction_at,
        days_since_last_transaction,
        total_transacted_amount
    FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
),
payfac_txns AS (
    SELECT
        clinic_id,
        COUNT(*) AS n_transactions,
        COUNT(DISTINCT DATE(payfac_transaction_date)) AS n_days_with_txn,
        SUM(transaction_amount) AS total_volume,
        MIN(payfac_transaction_date) AS first_txn_date,
        MAX(payfac_transaction_date) AS last_txn_date,
        DATEDIFF('day', MIN(payfac_transaction_date), MAX(payfac_transaction_date)) AS days_span,
        -- Métricas de engajamento
        COUNT(*) / NULLIF(DATEDIFF('day', MIN(payfac_transaction_date), CURRENT_DATE), 0) AS txn_per_day_avg,
        COUNT(DISTINCT DATE(payfac_transaction_date)) / NULLIF(DATEDIFF('day', MIN(payfac_transaction_date), CURRENT_DATE), 0) AS active_days_pct
    FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
    WHERE status = 'processed'  -- apenas processadas (aprovadas)
    GROUP BY 1
),
joined AS (
    SELECT
        p.*,
        t.n_transactions,
        t.n_days_with_txn,
        t.total_volume,
        t.first_txn_date,
        t.last_txn_date,
        t.days_span,
        t.txn_per_day_avg,
        t.active_days_pct,
        -- Classificações
        CASE
            WHEN t.n_transactions IS NULL THEN 'NO_PAYFAC_TXN'
            WHEN t.n_transactions = 1 THEN '1_TXN'
            WHEN t.n_transactions BETWEEN 2 AND 5 THEN '2_TO_5_TXN'
            WHEN t.n_transactions BETWEEN 6 AND 10 THEN '6_TO_10_TXN'
            WHEN t.n_transactions BETWEEN 11 AND 20 THEN '11_TO_20_TXN'
            WHEN t.n_transactions BETWEEN 21 AND 50 THEN '21_TO_50_TXN'
            WHEN t.n_transactions > 50 THEN '50+_TXN'
        END AS txn_bucket,
        -- Comparação com flag do sistema
        IFF(p.clinic_pos_status = 'active', 1, 0) AS system_says_active,
        IFF(t.n_transactions >= 1, 1, 0) AS payfac_lenient_active,
        IFF(t.n_transactions >= 5, 1, 0) AS payfac_strict_5_active,
        IFF(t.n_transactions >= 10, 1, 0) AS payfac_strict_10_active
    FROM pos_base p
    LEFT JOIN payfac_txns t ON p.clinic_id = t.clinic_id
)

-- Seção 1: Distribuição de transações
SELECT
    'DISTRIBUTION' AS section,
    txn_bucket AS detail,
    COUNT(*) AS n_clinics,
    AVG(n_transactions) AS avg_txn,
    AVG(total_volume) AS avg_volume,
    AVG(days_span) AS avg_days_span,
    AVG(txn_per_day_avg) AS avg_txn_per_day,
    SUM(system_says_active) AS n_system_active,
    ROUND(SUM(system_says_active)::FLOAT / COUNT(*) * 100, 1) AS pct_system_active
FROM joined
GROUP BY 1, 2

UNION ALL

-- Seção 2: Comparação de critérios
SELECT
    'CRITERIA_COMPARISON' AS section,
    'SYSTEM_FLAG' AS detail,
    SUM(system_says_active) AS n_clinics,
    NULL, NULL, NULL, NULL, NULL, NULL
FROM joined

UNION ALL

SELECT
    'CRITERIA_COMPARISON',
    'PAYFAC_LENIENT_1+',
    SUM(payfac_lenient_active),
    NULL, NULL, NULL, NULL, NULL, NULL
FROM joined

UNION ALL

SELECT
    'CRITERIA_COMPARISON',
    'PAYFAC_STRICT_5+',
    SUM(payfac_strict_5_active),
    NULL, NULL, NULL, NULL, NULL, NULL
FROM joined

UNION ALL

SELECT
    'CRITERIA_COMPARISON',
    'PAYFAC_STRICT_10+',
    SUM(payfac_strict_10_active),
    NULL, NULL, NULL, NULL, NULL, NULL
FROM joined

UNION ALL

-- Seção 3: Acordo/Desacordo entre critérios
SELECT
    'AGREEMENT' AS section,
    'SYSTEM=1_PAYFAC=0' AS detail,
    COUNT_IF(system_says_active = 1 AND payfac_lenient_active = 0) AS n_clinics,
    NULL, NULL, NULL, NULL, NULL, NULL
FROM joined

UNION ALL

SELECT
    'AGREEMENT',
    'SYSTEM=0_PAYFAC=1',
    COUNT_IF(system_says_active = 0 AND payfac_lenient_active = 1),
    NULL, NULL, NULL, NULL, NULL, NULL
FROM joined

UNION ALL

SELECT
    'AGREEMENT',
    'BOTH_AGREE_ACTIVE',
    COUNT_IF(system_says_active = 1 AND payfac_lenient_active = 1),
    NULL, NULL, NULL, NULL, NULL, NULL
FROM joined

UNION ALL

SELECT
    'AGREEMENT',
    'BOTH_AGREE_INACTIVE',
    COUNT_IF(system_says_active = 0 AND payfac_lenient_active = 0),
    NULL, NULL, NULL, NULL, NULL, NULL
FROM joined

ORDER BY 
    CASE section
        WHEN 'DISTRIBUTION' THEN 1
        WHEN 'CRITERIA_COMPARISON' THEN 2
        WHEN 'AGREEMENT' THEN 3
    END,
    CASE detail
        WHEN 'NO_PAYFAC_TXN' THEN 1
        WHEN '1_TXN' THEN 2
        WHEN '2_TO_5_TXN' THEN 3
        WHEN '6_TO_10_TXN' THEN 4
        WHEN '11_TO_20_TXN' THEN 5
        WHEN '21_TO_50_TXN' THEN 6
        WHEN '50+_TXN' THEN 7
        ELSE 8
    END
;
