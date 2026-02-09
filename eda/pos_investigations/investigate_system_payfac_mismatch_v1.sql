-- investigate_system_payfac_mismatch_v1.sql
-- Investigação: Por que clinic_pos_status='active' diverge de transações PayFac?
-- Hipótese 1: Drift histórico (status atualizado antes do POS existir)
-- Hipótese 2: Definição diferente de "ativo" (contrato aceito vs transacionando)
-- Hipótese 3: Pipeline delay (status não sincronizado com PayFac)

WITH
enhanced AS (
    SELECT *
    FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1
),
mismatch_cases AS (
    SELECT
        clinic_id,
        clinic_pos_status,
        payfac_n_transactions,
        payfac_first_txn_date,
        payfac_last_txn_date,
        payfac_days_since_last_txn,
        pos_contract_accepted_at,
        pos_activation_transaction_at,
        first_pos_transaction_at,
        last_pos_transaction_at,
        days_since_last_transaction,
        clinic_created_at,
        system_payfac_mismatch,
        -- Hipótese de drift histórico
        DATEDIFF('day', clinic_created_at, CURRENT_DATE) AS days_since_clinic_created,
        DATEDIFF('day', pos_contract_accepted_at, CURRENT_DATE) AS days_since_contract,
        -- Classificação temporal
        CASE
            WHEN clinic_created_at < '2024-01-01' THEN 'PRE_2024'
            WHEN clinic_created_at < '2025-01-01' THEN 'YEAR_2024'
            ELSE 'YEAR_2025_2026'
        END AS clinic_vintage
    FROM enhanced
    WHERE system_payfac_mismatch IS NOT NULL
)

-- Seção 1: Distribuição de mismatches
SELECT
    'DISTRIBUTION' AS section,
    system_payfac_mismatch AS detail,
    COUNT(*) AS n_clinics,
    AVG(days_since_clinic_created) AS avg_days_since_created,
    AVG(days_since_contract) AS avg_days_since_contract,
    AVG(payfac_days_since_last_txn) AS avg_days_since_last_payfac_txn,
    MIN(clinic_created_at) AS earliest_clinic,
    MAX(clinic_created_at) AS latest_clinic
FROM mismatch_cases
GROUP BY 1, 2

UNION ALL

-- Seção 2: Breakdown por vintage (drift histórico?)
SELECT
    'VINTAGE_BREAKDOWN' AS section,
    clinic_vintage AS detail,
    COUNT(*) AS n_clinics,
    NULL, NULL, NULL, NULL, NULL
FROM mismatch_cases
GROUP BY 1, 2

UNION ALL

-- Seção 3: SYSTEM_ACTIVE_NO_TXN (8 casos) — análise detalhada
SELECT
    'ACTIVE_NO_TXN_DETAIL' AS section,
    CASE
        WHEN pos_contract_accepted_at IS NULL THEN 'NO_CONTRACT'
        WHEN pos_activation_transaction_at IS NULL THEN 'CONTRACT_NOT_ACTIVATED'
        WHEN payfac_first_txn_date IS NULL THEN 'ACTIVATED_NO_PAYFAC_TXN'
        ELSE 'OTHER'
    END AS detail,
    COUNT(*) AS n_clinics,
    NULL, NULL, NULL, NULL, NULL
FROM mismatch_cases
WHERE system_payfac_mismatch = 'SYSTEM_ACTIVE_NO_TXN'
GROUP BY 1, 2

UNION ALL

-- Seção 4: SYSTEM_INACTIVE_HAS_TXN (398 casos) — análise detalhada
SELECT
    'INACTIVE_HAS_TXN_DETAIL' AS section,
    clinic_pos_status AS detail,
    COUNT(*) AS n_clinics,
    AVG(payfac_n_transactions) AS avg_payfac_txn,
    NULL,
    AVG(payfac_days_since_last_txn) AS avg_days_since_last_payfac_txn,
    NULL, NULL
FROM mismatch_cases
WHERE system_payfac_mismatch = 'SYSTEM_INACTIVE_HAS_TXN'
GROUP BY 1, 2

UNION ALL

-- Seção 5: Comparação de datas (primeira txn vs activation)
SELECT
    'TIMING_COMPARISON' AS section,
    CASE
        WHEN payfac_first_txn_date < pos_activation_transaction_at THEN 'PAYFAC_BEFORE_ACTIVATION'
        WHEN payfac_first_txn_date > pos_activation_transaction_at THEN 'PAYFAC_AFTER_ACTIVATION'
        WHEN payfac_first_txn_date IS NULL OR pos_activation_transaction_at IS NULL THEN 'MISSING_DATES'
        ELSE 'SAME_DAY'
    END AS detail,
    COUNT(*) AS n_clinics,
    NULL, NULL, NULL, NULL, NULL
FROM mismatch_cases
WHERE system_payfac_mismatch = 'SYSTEM_INACTIVE_HAS_TXN'
GROUP BY 1, 2

ORDER BY 
    CASE section
        WHEN 'DISTRIBUTION' THEN 1
        WHEN 'VINTAGE_BREAKDOWN' THEN 2
        WHEN 'ACTIVE_NO_TXN_DETAIL' THEN 3
        WHEN 'INACTIVE_HAS_TXN_DETAIL' THEN 4
        WHEN 'TIMING_COMPARISON' THEN 5
    END,
    n_clinics DESC
;
