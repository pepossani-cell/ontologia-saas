-- investigate_churn_threshold_survival_v1.sql
-- Análise de Sobrevivência: dias sem transação → probabilidade de reativação
-- Objetivo: Definir threshold probabilístico para churn (não determinístico)

WITH
base AS (
    SELECT
        clinic_id,
        clinic_pos_status,
        first_pos_transaction_at,
        pos_activation_transaction_at,
        last_pos_transaction_at,
        days_since_last_transaction,
        total_transacted_amount,
        clinic_created_at
    FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
    WHERE pos_activation_transaction_at IS NOT NULL  -- apenas clínicas que ativaram
      AND last_pos_transaction_at IS NOT NULL
),
-- Snapshot de hoje: quanto tempo inativo?
current_state AS (
    SELECT
        clinic_id,
        days_since_last_transaction,
        FLOOR(days_since_last_transaction / 10) * 10 AS days_bucket_10,
        FLOOR(days_since_last_transaction / 30) * 30 AS days_bucket_30,
        IFF(clinic_pos_status = 'active', TRUE, FALSE) AS is_currently_active
    FROM base
),
-- Distribuição de inatividade
buckets AS (
    SELECT
        days_bucket_30 AS days_inactive,
        COUNT(*) AS n_clinics,
        COUNT_IF(is_currently_active) AS n_still_active,
        (COUNT_IF(is_currently_active)::FLOAT / COUNT(*)) AS pct_still_active,
        (1 - pct_still_active) AS pct_likely_churned
    FROM current_state
    WHERE days_bucket_30 IS NOT NULL
    GROUP BY 1
    ORDER BY 1
)
SELECT
    days_inactive,
    n_clinics,
    n_still_active,
    ROUND(pct_still_active * 100, 1) AS pct_still_active,
    ROUND(pct_likely_churned * 100, 1) AS pct_likely_churned,
    -- Interpretação
    CASE
        WHEN pct_still_active >= 0.7 THEN 'LOW_CHURN_RISK'
        WHEN pct_still_active >= 0.4 THEN 'MEDIUM_CHURN_RISK'
        WHEN pct_still_active >= 0.2 THEN 'HIGH_CHURN_RISK'
        ELSE 'VERY_HIGH_CHURN_RISK'
    END AS risk_level
FROM buckets

UNION ALL

SELECT
    NULL AS days_inactive,
    COUNT(*) AS n_clinics,
    COUNT_IF(is_currently_active) AS n_still_active,
    ROUND((COUNT_IF(is_currently_active)::FLOAT / COUNT(*)) * 100, 1) AS pct_still_active,
    ROUND((1 - COUNT_IF(is_currently_active)::FLOAT / COUNT(*)) * 100, 1) AS pct_likely_churned,
    'OVERALL' AS risk_level
FROM current_state

ORDER BY days_inactive NULLS FIRST
;
