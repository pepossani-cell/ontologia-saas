-- investigate_logistics_test_hypothesis_v2.sql
-- Versão simplificada: análise direta sem múltiplos UNIONs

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
        -- Classificações
        IFF(payfac_first_txn_date < pos_activation_transaction_at, TRUE, FALSE) AS txn_before_activation,
        IFF(payfac_total_volume < 500, TRUE, FALSE) AS is_low_volume,
        IFF(payfac_n_transactions <= 3, TRUE, FALSE) AS is_few_txn,
        -- Perfil de teste logístico
        IFF(payfac_total_volume < 500 AND payfac_n_transactions <= 3 AND payfac_first_txn_date < pos_activation_transaction_at, 
            'LIKELY_LOGISTICS_TEST', 
            'OTHER') AS profile
    FROM enhanced
    WHERE system_payfac_mismatch = 'SYSTEM_INACTIVE_HAS_TXN'
)
SELECT
    -- Agregações gerais
    'ALL' AS segment,
    COUNT(*) AS n_clinics,
    AVG(payfac_n_transactions) AS avg_n_txn,
    MEDIAN(payfac_n_transactions) AS median_n_txn,
    AVG(payfac_total_volume) AS avg_volume,
    MEDIAN(payfac_total_volume) AS median_volume,
    COUNT_IF(is_low_volume) AS n_low_volume,
    COUNT_IF(is_few_txn) AS n_few_txn,
    COUNT_IF(txn_before_activation) AS n_txn_before_activation,
    COUNT_IF(profile = 'LIKELY_LOGISTICS_TEST') AS n_likely_test,
    ROUND(COUNT_IF(profile = 'LIKELY_LOGISTICS_TEST')::FLOAT / COUNT(*) * 100, 1) AS pct_likely_test
FROM mismatch_inactive_has_txn

UNION ALL

-- Por status
SELECT
    clinic_pos_status AS segment,
    COUNT(*),
    AVG(payfac_n_transactions),
    MEDIAN(payfac_n_transactions),
    AVG(payfac_total_volume),
    MEDIAN(payfac_total_volume),
    COUNT_IF(is_low_volume),
    COUNT_IF(is_few_txn),
    COUNT_IF(txn_before_activation),
    COUNT_IF(profile = 'LIKELY_LOGISTICS_TEST'),
    ROUND(COUNT_IF(profile = 'LIKELY_LOGISTICS_TEST')::FLOAT / COUNT(*) * 100, 1)
FROM mismatch_inactive_has_txn
GROUP BY 1

ORDER BY 
    CASE segment WHEN 'ALL' THEN 0 ELSE 1 END,
    n_clinics DESC
;
