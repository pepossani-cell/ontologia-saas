-- investigate_accreditation_timing_v1.sql
-- Investigação: Diferença temporal entre credenciamentos BNPL vs POS
-- Hipótese: BNPL vem antes (clínicas se credenciaram antes do lançamento da Capininha)

WITH base AS (
    SELECT
        clinic_id,
        first_accreditation_approved_at AS bnpl_accred_at,
        first_pos_accreditation_approved_at AS pos_accred_at,
        pos_contract_accepted_at,
        first_pos_order_created_at,
        clinic_created_at
    FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
    WHERE first_accreditation_approved_at IS NOT NULL
      AND first_pos_accreditation_approved_at IS NOT NULL
),
timing_dist AS (
    SELECT
        'TIMING_DISTRIBUTION' AS section,
        DATEDIFF('day', bnpl_accred_at, pos_accred_at) AS days_bnpl_to_pos,
        COUNT(*) AS n_clinics,
        MIN(bnpl_accred_at) AS earliest_bnpl,
        MAX(bnpl_accred_at) AS latest_bnpl,
        MIN(pos_accred_at) AS earliest_pos,
        MAX(pos_accred_at) AS latest_pos
    FROM base
    GROUP BY 1, 2
    HAVING days_bnpl_to_pos IS NOT NULL
    ORDER BY 2
),
summary AS (
    SELECT
        'SUMMARY' AS section,
        NULL AS days_bnpl_to_pos,
        COUNT(*) AS n_clinics,
        MIN(bnpl_accred_at) AS earliest_bnpl,
        MAX(bnpl_accred_at) AS latest_bnpl,
        MIN(pos_accred_at) AS earliest_pos,
        MAX(pos_accred_at) AS latest_pos
    FROM base
),
comparisons AS (
    SELECT 'BNPL_BEFORE_POS' AS section,
           NULL AS days_bnpl_to_pos,
           COUNT_IF(bnpl_accred_at < pos_accred_at) AS n_clinics,
           NULL AS earliest_bnpl, NULL AS latest_bnpl, NULL AS earliest_pos, NULL AS latest_pos
    FROM base
    UNION ALL
    SELECT 'POS_BEFORE_BNPL', NULL, COUNT_IF(pos_accred_at < bnpl_accred_at), NULL, NULL, NULL, NULL FROM base
    UNION ALL
    SELECT 'SAME_DAY', NULL, COUNT_IF(DATE(bnpl_accred_at) = DATE(pos_accred_at)), NULL, NULL, NULL, NULL FROM base
)
SELECT * FROM timing_dist
UNION ALL
SELECT * FROM summary
UNION ALL
SELECT * FROM comparisons
ORDER BY 
    CASE section
        WHEN 'SUMMARY' THEN 0
        WHEN 'BNPL_BEFORE_POS' THEN 1
        WHEN 'POS_BEFORE_BNPL' THEN 2
        WHEN 'SAME_DAY' THEN 3
        ELSE 4
    END,
    days_bnpl_to_pos NULLS LAST
;
