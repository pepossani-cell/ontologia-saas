-- investigate_anticipation_null_v1.sql
-- Investigação: anticipation_type = NULL (7% das clínicas)
-- Hipótese: pode ser válido (não configurado) ou bug de pipeline

WITH base AS (
    SELECT
        clinic_id,
        anticipation_type,
        anticipation_offset,
        clinic_pos_status,
        pos_contract_accepted_at,
        pos_activation_transaction_at,
        first_pos_transaction_at,
        total_transacted_amount,
        days_from_delivery_to_activate,
        clinic_created_at
    FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
)
SELECT
    'DISTRIBUTION' AS section,
    anticipation_type,
    COUNT(*) AS n_clinics,
    COUNT_IF(pos_activation_transaction_at IS NOT NULL) AS n_activated,
    COUNT_IF(total_transacted_amount IS NOT NULL) AS n_transacted,
    AVG(days_from_delivery_to_activate) AS avg_days_to_activate,
    MIN(clinic_created_at) AS earliest_clinic,
    MAX(clinic_created_at) AS latest_clinic
FROM base
GROUP BY 1, 2

UNION ALL

SELECT
    'NULL_DEEP_DIVE' AS section,
    clinic_pos_status AS detail,
    COUNT(*) AS n_clinics,
    COUNT_IF(pos_activation_transaction_at IS NOT NULL) AS n_activated,
    COUNT_IF(total_transacted_amount IS NOT NULL) AS n_transacted,
    AVG(days_from_delivery_to_activate) AS avg_days_to_activate,
    MIN(clinic_created_at) AS earliest_clinic,
    MAX(clinic_created_at) AS latest_clinic
FROM base
WHERE anticipation_type IS NULL
GROUP BY 1, 2

ORDER BY section, n_clinics DESC
;
