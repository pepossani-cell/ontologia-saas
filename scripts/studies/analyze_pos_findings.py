"""
Quick analysis of POS findings from visualization script.
"""
import sys
from pathlib import Path

project_root = Path(__file__).parent.parent.parent
sys.path.insert(0, str(project_root))

from src.utils.snowflake_connection import run_query

# Key metrics
queries = {
    "total_tx": """
        SELECT 
            COUNT(*) as n_tx,
            COUNT(DISTINCT clinic_id) as n_clinics,
            SUM(transaction_amount) as tpv_total
        FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
        WHERE status = 'processed'
    """,
    
    "monthly_growth": """
        SELECT
            DATE_TRUNC('MONTH', payfac_transaction_date)::DATE as month,
            COUNT(DISTINCT clinic_id) as n_clinics,
            SUM(transaction_amount) as tpv
        FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
        WHERE status = 'processed'
        GROUP BY 1
        ORDER BY 1
    """,
    
    "activation_funnel": """
        SELECT
            COUNT(*) as total_ordered,
            COUNT_IF(clinic_pos_status IN ('sent','delivered','active')) as sent,
            COUNT_IF(clinic_pos_status IN ('delivered','active')) as delivered,
            COUNT_IF(pos_activation_transaction_at IS NOT NULL) as activated,
            COUNT_IF(last_pos_transaction_at >= CURRENT_DATE - 30) as active_30d
        FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
    """,
    
    "top_cohorts": """
        WITH cohorts AS (
            SELECT
                DATE_TRUNC('MONTH', pos_activation_transaction_at)::DATE as cohort,
                COUNT(DISTINCT clinic_id) as n_clinics
            FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
            WHERE pos_activation_transaction_at IS NOT NULL
            GROUP BY 1
        )
        SELECT * FROM cohorts ORDER BY n_clinics DESC LIMIT 5
    """
}

print("="*70)
print("CAPIM POS + PayFac - Key Findings")
print("="*70 + "\n")

# 1. Overall metrics
print("[1] OVERALL METRICS")
df = run_query(queries["total_tx"])
print(f"  - Total transactions (processed): {float(df['N_TX'].iloc[0]):,.0f}")
print(f"  - Unique clinics: {float(df['N_CLINICS'].iloc[0]):,.0f}")
print(f"  - Total TPV: R$ {float(df['TPV_TOTAL'].iloc[0])/1e6:,.1f}M\n")

# 2. Growth trajectory
print("[2] GROWTH TRAJECTORY")
df = run_query(queries["monthly_growth"])
df['N_CLINICS'] = df['N_CLINICS'].astype(float)
df['TPV'] = df['TPV'].astype(float)
first_month = df.iloc[0]
last_month = df.iloc[-1]
growth_clinics = (last_month['N_CLINICS'] / first_month['N_CLINICS'] - 1) * 100
growth_tpv = (last_month['TPV'] / first_month['TPV'] - 1) * 100

print(f"  - First month: {first_month['MONTH'].strftime('%Y-%m')} | {first_month['N_CLINICS']:.0f} clinics | R$ {first_month['TPV']/1e6:.1f}M")
print(f"  - Last month:  {last_month['MONTH'].strftime('%Y-%m')} | {last_month['N_CLINICS']:.0f} clinics | R$ {last_month['TPV']/1e6:.1f}M")
print(f"  - Growth: {growth_clinics:+.1f}% clinics | {growth_tpv:+.1f}% TPV\n")

# 3. Activation funnel
print("[3] ACTIVATION FUNNEL")
df = run_query(queries["activation_funnel"])
total = float(df['TOTAL_ORDERED'].iloc[0])
sent = float(df['SENT'].iloc[0])
delivered = float(df['DELIVERED'].iloc[0])
activated = float(df['ACTIVATED'].iloc[0])
active_30d = float(df['ACTIVE_30D'].iloc[0])

print(f"  - Ordered POS: {total:.0f} (100%)")
print(f"  - Sent: {sent:.0f} ({sent/total*100:.1f}%)")
print(f"  - Delivered: {delivered:.0f} ({delivered/total*100:.1f}%)")
print(f"  - Activated (2nd tx): {activated:.0f} ({activated/total*100:.1f}%)")
print(f"  - Active (last 30d): {active_30d:.0f} ({active_30d/total*100:.1f}%)\n")

print(f"  => Leakage: Delivered -> Activated = {(delivered-activated)/delivered*100:.1f}%")
print(f"  => Churn: Activated -> Active = {(activated-active_30d)/activated*100:.1f}%\n")

# 4. Top cohorts
print("[4] TOP ACTIVATION COHORTS")
df = run_query(queries["top_cohorts"])
df['N_CLINICS'] = df['N_CLINICS'].astype(float)
for idx, row in df.iterrows():
    print(f"  - {row['COHORT'].strftime('%Y-%m')}: {row['N_CLINICS']:.0f} clinics")

print("\n" + "="*70)
print("Generated visualizations in: outputs/viz*.png")
print("="*70)
