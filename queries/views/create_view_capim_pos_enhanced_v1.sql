-- create_view_capim_pos_enhanced_v1.sql
-- View materializada: CAPIM_POS com colunas derivadas e correções
-- 
-- Correções aplicadas:
-- 1. abandonment_stage: Categoriza anticipation_type NULL por status
-- 2. is_active_lenient: >=2 transações PayFac (processadas)
-- 3. is_active_strict: >=5 transações PayFac (processadas)
-- 4. Metadados de engajamento PayFac

CREATE OR REPLACE VIEW CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1 AS

WITH
pos_base AS (
    SELECT * 
    FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
),
payfac_txns_ranked AS (
    SELECT
        clinic_id,
        payfac_transaction_date,
        transaction_amount,
        ROW_NUMBER() OVER (PARTITION BY clinic_id ORDER BY payfac_transaction_created_at) AS txn_rank
    FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
    WHERE status = 'processed'
),
first_3_txns AS (
    SELECT
        clinic_id,
        MAX(CASE WHEN txn_rank = 1 THEN transaction_amount END) AS txn_1_amount,
        MAX(CASE WHEN txn_rank = 2 THEN transaction_amount END) AS txn_2_amount,
        MAX(CASE WHEN txn_rank = 3 THEN transaction_amount END) AS txn_3_amount
    FROM payfac_txns_ranked
    WHERE txn_rank <= 3
    GROUP BY 1
),
payfac_agg AS (
    SELECT
        clinic_id,
        COUNT(*) AS payfac_n_transactions,
        COUNT(DISTINCT DATE(payfac_transaction_date)) AS payfac_n_days_with_txn,
        SUM(transaction_amount) AS payfac_total_volume,
        MIN(payfac_transaction_date) AS payfac_first_txn_date,
        MAX(payfac_transaction_date) AS payfac_last_txn_date,
        DATEDIFF('day', MAX(payfac_transaction_date), CURRENT_DATE) AS payfac_days_since_last_txn
    FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
    WHERE status = 'processed'  -- apenas processadas (aprovadas)
    GROUP BY 1
)
SELECT
    p.*,
    
    -- Coluna derivada 1: Abandonment Stage (quando anticipation_type IS NULL)
    CASE
        WHEN p.anticipation_type IS NOT NULL THEN NULL
        WHEN p.clinic_pos_status = 'created' THEN 'abandoned_before_shipping'
        WHEN p.clinic_pos_status = 'sent' THEN 'abandoned_after_shipping'
        WHEN p.clinic_pos_status = 'delivered' THEN 'abandoned_after_delivery'
        WHEN p.clinic_pos_status = 'canceled' THEN 'canceled_before_configuration'
        ELSE 'abandoned_unknown_stage'
    END AS abandonment_stage,
    
    -- Metadados PayFac
    COALESCE(pf.payfac_n_transactions, 0) AS payfac_n_transactions,
    COALESCE(pf.payfac_n_days_with_txn, 0) AS payfac_n_days_with_txn,
    COALESCE(pf.payfac_total_volume, 0) AS payfac_total_volume,
    pf.payfac_first_txn_date,
    pf.payfac_last_txn_date,
    pf.payfac_days_since_last_txn,
    
    -- Coluna derivada 2: Ativação LENIENT (>=2 txn PayFac)
    IFF(COALESCE(pf.payfac_n_transactions, 0) >= 2, TRUE, FALSE) AS is_active_lenient,
    
    -- Coluna derivada 3: Ativação STRICT (>=5 txn PayFac)
    IFF(COALESCE(pf.payfac_n_transactions, 0) >= 5, TRUE, FALSE) AS is_active_strict,
    
    -- Flag de discordância com sistema
    CASE
        WHEN p.clinic_pos_status = 'active' AND COALESCE(pf.payfac_n_transactions, 0) = 0 THEN 'SYSTEM_ACTIVE_NO_TXN'
        WHEN p.clinic_pos_status != 'active' AND COALESCE(pf.payfac_n_transactions, 0) >= 2 THEN 'SYSTEM_INACTIVE_HAS_TXN'
        ELSE NULL
    END AS system_payfac_mismatch,
    
    -- Coluna derivada 4: Padrão de transação (baseado nas 3 primeiras)
    CASE
        -- Padrão de múltiplos testes (2-3 txn baixas seguidas)
        WHEN ft.txn_1_amount < 10 AND ft.txn_2_amount < 10 AND ft.txn_3_amount < 10 
        THEN 'TEST_PATTERN_3X_LOW'
        
        WHEN ft.txn_1_amount < 10 AND ft.txn_2_amount < 10 AND ft.txn_3_amount IS NULL 
        THEN 'TEST_PATTERN_2X_LOW'
        
        WHEN ft.txn_1_amount < 10 AND ft.txn_2_amount IS NULL 
        THEN 'TEST_PATTERN_1X_LOW'
        
        -- Padrão dominante: teste inicial seguido de transações reais
        WHEN ft.txn_1_amount < 10 AND ft.txn_2_amount >= 100 
        THEN 'TEST_THEN_REAL'
        
        -- Transações reais desde o início
        WHEN ft.txn_1_amount >= 100 
        THEN 'REAL_FROM_START'
        
        -- Casos intermediários
        WHEN ft.txn_1_amount >= 10 AND ft.txn_1_amount < 100 
        THEN 'LOW_START'
        
        -- Sem transações
        WHEN ft.txn_1_amount IS NULL 
        THEN 'NO_TRANSACTIONS'
        
        ELSE 'OTHER'
    END AS transaction_pattern,
    
    -- Metadados das primeiras 3 transações (para análise)
    ft.txn_1_amount AS first_txn_amount,
    ft.txn_2_amount AS second_txn_amount,
    ft.txn_3_amount AS third_txn_amount
    
FROM pos_base p
LEFT JOIN payfac_agg pf ON p.clinic_id = pf.clinic_id
LEFT JOIN first_3_txns ft ON p.clinic_id = ft.clinic_id
;

-- Comentários
COMMENT ON VIEW CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1 IS 
'CAPIM_POS com colunas derivadas: abandonment_stage, is_active_lenient, is_active_strict, metadados PayFac.
Criado: 2026-02-06
Owner: POSSANI_SANDBOX
Dependências: CAPIM_POS, PAYFAC_TRANSACTIONS
Docs: _domain/_docs/reference/CAPIM_POS_SEMANTIC.md';
