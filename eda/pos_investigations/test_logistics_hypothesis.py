import sys
sys.path.insert(0, 'c:/Users/pedro.possani_capim/ontologia-saas')

from src.utils.snowflake_connection import run_query
import pandas as pd

pd.set_option('display.max_columns', None)
pd.set_option('display.width', 300)

query = """
WITH
base AS (
    SELECT
        clinic_id,
        clinic_pos_status,
        payfac_n_transactions,
        payfac_total_volume,
        payfac_first_txn_date,
        pos_activation_transaction_at,
        system_payfac_mismatch
    FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1
    WHERE system_payfac_mismatch = 'SYSTEM_INACTIVE_HAS_TXN'
),
classified AS (
    SELECT
        *,
        IFF(payfac_first_txn_date < pos_activation_transaction_at, TRUE, FALSE) AS txn_before_activation,
        IFF(payfac_total_volume < 500, TRUE, FALSE) AS is_low_volume,
        IFF(payfac_n_transactions <= 3, TRUE, FALSE) AS is_few_txn,
        IFF(payfac_total_volume < 500 AND payfac_n_transactions <= 3 AND payfac_first_txn_date < pos_activation_transaction_at, 
            'LIKELY_TEST', 'OTHER') AS profile
    FROM base
)
SELECT
    'ALL' AS segment,
    COUNT(*) AS n_clinics,
    AVG(payfac_n_transactions) AS avg_n_txn,
    MEDIAN(payfac_n_transactions) AS median_n_txn,
    AVG(payfac_total_volume) AS avg_volume,
    MEDIAN(payfac_total_volume) AS median_volume,
    COUNT_IF(is_low_volume) AS n_low_volume,
    COUNT_IF(is_few_txn) AS n_few_txn,
    COUNT_IF(txn_before_activation) AS n_txn_before_activation,
    COUNT_IF(profile = 'LIKELY_TEST') AS n_likely_test,
    ROUND(COUNT_IF(profile = 'LIKELY_TEST')::FLOAT / COUNT(*) * 100, 1) AS pct_likely_test
FROM classified

UNION ALL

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
    COUNT_IF(profile = 'LIKELY_TEST'),
    ROUND(COUNT_IF(profile = 'LIKELY_TEST')::FLOAT / COUNT(*) * 100, 1)
FROM classified
GROUP BY 1

ORDER BY 
    CASE segment WHEN 'ALL' THEN 0 ELSE 1 END,
    n_clinics DESC
"""

print("=== LOGISTICS TEST HYPOTHESIS ===")
df = run_query(query)
print(df)

df.to_csv('eda/pos_investigations/results_logistics_test.csv', index=False)
print("\nSalvo: eda/pos_investigations/results_logistics_test.csv")
