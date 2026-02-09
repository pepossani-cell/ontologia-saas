-- investigate_activation_transaction_flag_v1.sql
-- Investigação: O que define is_activation_transaction?
-- Hipótese refinada: Testes logísticos podem ter sido marcados como "ativação"
-- 
-- Objetivo: Entender critério de is_activation_transaction e validar se
-- transações de "teste" podem ter disparado a flag

WITH
payfac_txns AS (
    SELECT
        clinic_id,
        payfac_transaction_id,
        payfac_transaction_created_at,
        payfac_transaction_date,
        transaction_amount,
        status,
        payment_method,
        installments
    FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
    WHERE status = 'processed'
),
pos_base AS (
    SELECT
        clinic_id,
        clinic_pos_status,
        pos_activation_transaction_at,
        first_pos_transaction_at,
        pos_contract_accepted_at,
        first_pos_order_delivered_at,
        first_pos_order_sent_at
    FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
),
-- Identificar a "primeira transação" de cada clínica (candidata a ativação)
first_txn_per_clinic AS (
    SELECT
        clinic_id,
        MIN(payfac_transaction_date) AS first_txn_date,
        COUNT(*) AS total_txn_count
    FROM payfac_txns
    GROUP BY 1
),
-- Pegar detalhes da primeira transação
first_txn_details AS (
    SELECT
        t.clinic_id,
        t.payfac_transaction_id,
        t.payfac_transaction_created_at,
        t.payfac_transaction_date,
        t.transaction_amount,
        t.payment_method,
        t.installments
    FROM payfac_txns t
    INNER JOIN first_txn_per_clinic f
        ON t.clinic_id = f.clinic_id
        AND t.payfac_transaction_date = f.first_txn_date
    QUALIFY ROW_NUMBER() OVER (PARTITION BY t.clinic_id ORDER BY t.payfac_transaction_created_at) = 1
),
joined AS (
    SELECT
        p.clinic_id,
        p.clinic_pos_status,
        p.pos_activation_transaction_at,
        p.first_pos_transaction_at,
        p.first_pos_order_delivered_at,
        p.first_pos_order_sent_at,
        f.payfac_transaction_date AS first_txn_date,
        f.transaction_amount AS first_txn_amount,
        f.payment_method AS first_txn_payment_method,
        f.installments AS first_txn_installments,
        ft.total_txn_count,
        -- Timing checks
        DATEDIFF('day', p.first_pos_order_sent_at, f.payfac_transaction_date) AS days_sent_to_first_txn,
        DATEDIFF('day', p.first_pos_order_delivered_at, f.payfac_transaction_date) AS days_delivered_to_first_txn,
        -- Comparação: primeira txn = ativação?
        IFF(DATE(p.pos_activation_transaction_at) = DATE(f.payfac_transaction_date), TRUE, FALSE) AS first_txn_is_activation
    FROM pos_base p
    LEFT JOIN first_txn_details f ON p.clinic_id = f.clinic_id
    LEFT JOIN first_txn_per_clinic ft ON p.clinic_id = ft.clinic_id
    WHERE p.clinic_pos_status IN ('active', 'delivered', 'sent')  -- Focar em casos relevantes
)

-- Seção 1: A primeira transação É a transação de ativação?
SELECT
    'FIRST_TXN_IS_ACTIVATION' AS section,
    CASE
        WHEN first_txn_is_activation THEN 'YES_FIRST_IS_ACTIVATION'
        ELSE 'NO_FIRST_NOT_ACTIVATION'
    END AS detail,
    COUNT(*) AS n_clinics,
    AVG(first_txn_amount) AS avg_first_txn_amount,
    MEDIAN(first_txn_amount) AS median_first_txn_amount,
    AVG(total_txn_count) AS avg_total_txn_count,
    NULL AS extra_1,
    NULL AS extra_2
FROM joined
WHERE first_txn_date IS NOT NULL  -- Apenas clínicas com transações
GROUP BY 1, 2

UNION ALL

-- Seção 2: Status "active" — características da primeira transação
SELECT
    'ACTIVE_FIRST_TXN_PROFILE' AS section,
    CASE
        WHEN first_txn_amount < 100 THEN 'AMOUNT_<100'
        WHEN first_txn_amount < 500 THEN 'AMOUNT_100_TO_500'
        WHEN first_txn_amount < 1000 THEN 'AMOUNT_500_TO_1K'
        ELSE 'AMOUNT_1K+'
    END AS detail,
    COUNT(*) AS n_clinics,
    AVG(first_txn_amount) AS avg_amount,
    NULL,
    AVG(total_txn_count) AS avg_total_txn,
    NULL, NULL
FROM joined
WHERE clinic_pos_status = 'active'
  AND first_txn_date IS NOT NULL
GROUP BY 1, 2

UNION ALL

-- Seção 3: Status "sent" com transações — primeira txn antes ou depois de envio?
SELECT
    'SENT_TIMING_ANALYSIS' AS section,
    CASE
        WHEN days_sent_to_first_txn < 0 THEN 'TXN_BEFORE_SENT'
        WHEN days_sent_to_first_txn BETWEEN 0 AND 7 THEN 'TXN_0_TO_7_DAYS_AFTER_SENT'
        WHEN days_sent_to_first_txn > 7 THEN 'TXN_7+_DAYS_AFTER_SENT'
        ELSE 'MISSING_SENT_DATE'
    END AS detail,
    COUNT(*) AS n_clinics,
    AVG(first_txn_amount) AS avg_first_txn_amount,
    NULL,
    AVG(days_sent_to_first_txn) AS avg_days,
    NULL, NULL
FROM joined
WHERE clinic_pos_status = 'sent'
  AND first_txn_date IS NOT NULL
GROUP BY 1, 2

UNION ALL

-- Seção 4: Comparação active vs sent — volume da primeira transação
SELECT
    'FIRST_TXN_COMPARISON' AS section,
    clinic_pos_status AS detail,
    COUNT(*) AS n_clinics,
    AVG(first_txn_amount) AS avg_first_txn_amount,
    MEDIAN(first_txn_amount) AS median_first_txn_amount,
    AVG(total_txn_count) AS avg_total_txn_count,
    COUNT_IF(first_txn_amount < 500) AS n_low_amount_first_txn,
    ROUND(COUNT_IF(first_txn_amount < 500)::FLOAT / COUNT(*) * 100, 1) AS pct_low_amount
FROM joined
WHERE clinic_pos_status IN ('active', 'sent')
  AND first_txn_date IS NOT NULL
GROUP BY 1, 2

ORDER BY 
    CASE section
        WHEN 'FIRST_TXN_IS_ACTIVATION' THEN 1
        WHEN 'ACTIVE_FIRST_TXN_PROFILE' THEN 2
        WHEN 'SENT_TIMING_ANALYSIS' THEN 3
        WHEN 'FIRST_TXN_COMPARISON' THEN 4
    END,
    n_clinics DESC
;
