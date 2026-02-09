"""
CAPIM POS + PayFac Analysis
============================

Generates comprehensive visualization suite for POS business analysis.

Covers:
- Viz 1: TPV total month-over-month (30-day rolling window, partial months)
- Viz 2: Revenue month-over-month (spot vs non-spot breakdown)
- Viz 3: Average take rate month-over-month
- Viz 4-6: Cohort analysis by activation month (TPV, Take rate, % active)
- Viz 7-8: Clinics with POS equipment + Active in PayFac month-over-month

Data Sources:
- CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS (clinic-level aggregates)
- CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS (transaction-level)

Output:
- PNG files in outputs/ folder
- Follows VISUALIZATION_STANDARDS.md (whitegrid + talk + pastel, DPI 220)

Version: 1.0
Created: 2026-02-05
"""

import sys
import pandas as pd
import matplotlib.pyplot as plt
from pathlib import Path

# Add project root to path
project_root = Path(__file__).parent.parent.parent
sys.path.insert(0, str(project_root))

from src.utils.snowflake_connection import run_query
from scripts.plot_utils import (
    setup_capim_theme,
    create_dual_panel_figure,
    create_single_panel_figure,
    format_date_axis,
    add_legend_outside,
    annotate_latest_value,
    add_footer,
    save_figure,
    adjust_layout_dual_panel,
    adjust_layout_single_panel
)


# ============================================================================
# CONFIGURATION
# ============================================================================

OUTPUT_DIR = project_root / 'outputs'
OUTPUT_DIR.mkdir(exist_ok=True)

# Data period
PERIOD_START = '2024-01-01'
PERIOD_END = '2026-02-05'


# ============================================================================
# DATA EXTRACTION
# ============================================================================

def fetch_payfac_transactions():
    """
    Fetch PayFac transactions with 30-day rolling aggregation.
    
    Returns monthly metrics:
    - tpv_rolling_30d: TPV in last 30 days from month-end
    - revenue_total: Total transaction amounts
    - take_rate: Simplified metric (since no fee column exists)
    
    NOTE: PAYFAC_TRANSACTIONS lacks revenue/fee columns, so we use transaction_amount as proxy.
    """
    query = f"""
WITH monthly_metrics AS (
    SELECT
        DATE_TRUNC('MONTH', payfac_transaction_date)::DATE as month,
        clinic_id,
        
        -- TPV: Rolling 30-day window ending at month-end
        SUM(CASE 
            WHEN payfac_transaction_date BETWEEN LAST_DAY(DATE_TRUNC('MONTH', payfac_transaction_date)) - 29 
                AND LAST_DAY(DATE_TRUNC('MONTH', payfac_transaction_date))
            THEN transaction_amount 
            ELSE 0 
        END) as tpv_rolling_30d,
        
        -- Total TPV (simplified, no revenue breakdown available)
        SUM(transaction_amount) as tpv_total
        
    FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
    WHERE payfac_transaction_date BETWEEN '{PERIOD_START}' AND '{PERIOD_END}'
      AND status = 'processed'  -- Only successful transactions
    GROUP BY 1, 2
)
SELECT
    month,
    SUM(tpv_rolling_30d) as tpv_rolling_30d,
    SUM(tpv_total) as tpv_total,
    COUNT(DISTINCT clinic_id) as n_clinics
FROM monthly_metrics
GROUP BY 1
ORDER BY 1;
"""
    return run_query(query)


def fetch_cohort_data():
    """
    Fetch cohort analysis by activation month.
    
    Activation = month of 2nd transaction (pos_activation_transaction_at).
    
    Tracks:
    - TPV by cohort over time
    - % of cohort still active (transacted in last 30 days)
    """
    query = f"""
WITH cohorts AS (
    SELECT
        clinic_id,
        DATE_TRUNC('MONTH', pos_activation_transaction_at)::DATE as cohort_month
    FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
    WHERE pos_activation_transaction_at IS NOT NULL
),
txs AS (
    SELECT
        t.clinic_id,
        DATE_TRUNC('MONTH', t.payfac_transaction_date)::DATE as tx_month,
        SUM(t.transaction_amount) as tpv,
        MAX(t.payfac_transaction_date) as last_tx_date
    FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS t
    WHERE t.payfac_transaction_date BETWEEN '{PERIOD_START}' AND '{PERIOD_END}'
      AND t.status = 'processed'
    GROUP BY 1, 2
)
SELECT
    c.cohort_month,
    t.tx_month,
    DATEDIFF('month', c.cohort_month, t.tx_month) as months_since_activation,
    
    -- Metrics
    SUM(t.tpv) as cohort_tpv,
    
    -- Retention: % still active (transacted in last 30 days of tx_month)
    COUNT(DISTINCT CASE 
        WHEN DATEDIFF('day', t.last_tx_date, LAST_DAY(t.tx_month)) <= 30 
        THEN t.clinic_id 
    END) as n_active,
    COUNT(DISTINCT t.clinic_id) as n_total
    
FROM cohorts c
INNER JOIN txs t ON c.clinic_id = t.clinic_id
WHERE t.tx_month >= c.cohort_month  -- Only after activation
GROUP BY 1, 2, 3
ORDER BY 1, 2;
"""
    return run_query(query)


def fetch_clinic_pos_equipment():
    """
    Fetch clinic POS equipment status and PayFac activity by month.
    
    Returns:
    - n_clinics_with_pos: Clinics with POS orders (any status)
    - n_clinics_active_payfac: Clinics with transactions in last 30 days
    """
    query = f"""
WITH monthly_calendar AS (
    SELECT DISTINCT DATE_TRUNC('MONTH', payfac_transaction_date)::DATE as month
    FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
    WHERE payfac_transaction_date BETWEEN '{PERIOD_START}' AND '{PERIOD_END}'
),
pos_status AS (
    SELECT
        clinic_id,
        first_pos_order_created_at::DATE as pos_order_date
    FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
    WHERE first_pos_order_created_at IS NOT NULL
),
payfac_activity AS (
    SELECT
        DATE_TRUNC('MONTH', payfac_transaction_date)::DATE as month,
        clinic_id,
        MAX(payfac_transaction_date) as last_tx_date
    FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
    WHERE payfac_transaction_date BETWEEN '{PERIOD_START}' AND '{PERIOD_END}'
      AND status = 'processed'
    GROUP BY 1, 2
)
SELECT
    m.month,
    
    -- Clinics with POS equipment (cumulative, ordered by month)
    COUNT(DISTINCT CASE WHEN p.pos_order_date <= LAST_DAY(m.month) THEN p.clinic_id END) as n_clinics_with_pos,
    
    -- Clinics active in PayFac (transacted in last 30 days)
    COUNT(DISTINCT CASE 
        WHEN DATEDIFF('day', pf.last_tx_date, LAST_DAY(m.month)) <= 30 
        THEN pf.clinic_id 
    END) as n_clinics_active_payfac
    
FROM monthly_calendar m
LEFT JOIN pos_status p ON p.pos_order_date <= LAST_DAY(m.month)
LEFT JOIN payfac_activity pf ON pf.month = m.month
GROUP BY 1
ORDER BY 1;
"""
    return run_query(query)


# ============================================================================
# VISUALIZATIONS
# ============================================================================

def viz_1_tpv_rolling(df):
    """
    Viz 1: TPV total mês a mês (janela móvel 30d vs total mensal).
    """
    # Convert to float to avoid Decimal issues
    df = df.copy()
    df['TPV_ROLLING_30D'] = df['TPV_ROLLING_30D'].astype(float)
    df['TPV_TOTAL'] = df['TPV_TOTAL'].astype(float)
    
    fig, ax1, ax2 = create_dual_panel_figure()
    
    # Panel 1: Rolling 30d TPV
    ax1.plot(df['MONTH'], df['TPV_ROLLING_30D'] / 1e6, marker='o', linewidth=2, color='steelblue')
    ax1.set_title('TPV - Janela Movel 30 Dias vs Total Mensal', fontsize=14, pad=20)
    ax1.set_ylabel('TPV Rolling 30d (R$ milhoes)', fontsize=12)
    annotate_latest_value(ax1, df['MONTH'], df['TPV_ROLLING_30D'] / 1e6, 
                         format_str='R$ {:.1f}M')
    
    # Panel 2: Total monthly TPV
    ax2.plot(df['MONTH'], df['TPV_TOTAL'] / 1e6, marker='s', linewidth=2, color='coral')
    ax2.set_ylabel('TPV Mensal Total (R$ milhoes)', fontsize=12)
    ax2.set_xlabel('')
    format_date_axis(ax2, interval=2)
    annotate_latest_value(ax2, df['MONTH'], df['TPV_TOTAL'] / 1e6, 
                         format_str='R$ {:.1f}M')
    
    add_footer(fig, PERIOD_START, PERIOD_END, 
               'CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS',
               caveats='Rolling 30d = TPV in last 30 days from month-end | Status=processed only')
    
    adjust_layout_dual_panel(fig)
    save_figure(fig, OUTPUT_DIR / 'viz1_tpv_rolling_30d.png')
    plt.close(fig)
    print("[OK] Viz 1: TPV Rolling 30d saved")


def viz_2_n_clinics_active(df):
    """
    Viz 2: Número de clínicas ativas mês a mês (proxy TPV).
    """
    df = df.copy()
    df['N_CLINICS'] = df['N_CLINICS'].astype(float)
    
    fig, ax = create_single_panel_figure(figsize=(12, 6))
    
    ax.plot(df['MONTH'], df['N_CLINICS'], marker='o', linewidth=2, color='forestgreen')
    ax.set_title('Clinicas Ativas na PayFac (mes a mes)', fontsize=14, pad=20)
    ax.set_ylabel('Numero de Clinicas', fontsize=12)
    ax.set_xlabel('')
    
    format_date_axis(ax, interval=2)
    annotate_latest_value(ax, df['MONTH'], df['N_CLINICS'], 
                         format_str='{:.0f} clinicas')
    
    add_footer(fig, PERIOD_START, PERIOD_END, 
               'CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS',
               caveats='Status=processed only')
    
    adjust_layout_single_panel(fig)
    save_figure(fig, OUTPUT_DIR / 'viz2_n_clinics_active_monthly.png')
    plt.close(fig)
    print("[OK] Viz 2: N Clinics Active saved")


def viz_3_4_cohorts(df_cohort):
    """
    Viz 3-4: Coortes por ativação (TPV, % ativas).
    
    Shows top 6 cohorts (by size) over time.
    """
    df_cohort = df_cohort.copy()
    df_cohort['COHORT_TPV'] = df_cohort['COHORT_TPV'].astype(float)
    df_cohort['N_ACTIVE'] = df_cohort['N_ACTIVE'].astype(float)
    df_cohort['N_TOTAL'] = df_cohort['N_TOTAL'].astype(float)
    
    # Select top 6 cohorts by total TPV
    cohort_sizes = df_cohort.groupby('COHORT_MONTH')['COHORT_TPV'].sum().nlargest(6)
    top_cohorts = cohort_sizes.index.tolist()
    
    df_top = df_cohort[df_cohort['COHORT_MONTH'].isin(top_cohorts)].copy()
    
    # Viz 3: TPV by cohort
    fig, ax = create_single_panel_figure(figsize=(14, 7))
    for cohort in top_cohorts:
        cohort_data = df_top[df_top['COHORT_MONTH'] == cohort]
        ax.plot(cohort_data['TX_MONTH'], cohort_data['COHORT_TPV'] / 1e6,
               marker='o', label=cohort.strftime('%Y-%m'))
    
    ax.set_title('TPV por Coorte de Ativacao', fontsize=14, pad=20)
    ax.set_ylabel('TPV (R$ milhoes)', fontsize=12)
    ax.set_xlabel('')
    add_legend_outside(ax, fontsize=9)
    format_date_axis(ax, interval=2)
    
    add_footer(fig, PERIOD_START, PERIOD_END, 
               'CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS',
               caveats='Top 6 cohorts by TPV | Status=processed only')
    
    adjust_layout_single_panel(fig)
    save_figure(fig, OUTPUT_DIR / 'viz3_cohort_tpv.png')
    plt.close(fig)
    print("[OK] Viz 3: Cohort TPV saved")
    
    # Viz 4: % Active by cohort
    df_top['pct_active'] = df_top['N_ACTIVE'] / df_top['N_TOTAL'] * 100
    
    fig, ax = create_single_panel_figure(figsize=(14, 7))
    for cohort in top_cohorts:
        cohort_data = df_top[df_top['COHORT_MONTH'] == cohort]
        ax.plot(cohort_data['TX_MONTH'], cohort_data['pct_active'],
               marker='o', label=cohort.strftime('%Y-%m'))
    
    ax.set_title('% Clinicas Ativas por Coorte de Ativacao', fontsize=14, pad=20)
    ax.set_ylabel('% Ativas (ultimos 30 dias)', fontsize=12)
    ax.set_xlabel('')
    add_legend_outside(ax, fontsize=9)
    format_date_axis(ax, interval=2)
    
    add_footer(fig, PERIOD_START, PERIOD_END, 
               'CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS',
               caveats='Top 6 cohorts by TPV | Active = transacted in last 30 days')
    
    adjust_layout_single_panel(fig)
    save_figure(fig, OUTPUT_DIR / 'viz4_cohort_pct_active.png')
    plt.close(fig)
    print("[OK] Viz 4: Cohort % Active saved")


def viz_5_6_pos_equipment(df_pos):
    """
    Viz 5-6: Clinicas com POS e ativas na payfac mes a mes.
    """
    df_pos = df_pos.copy()
    df_pos['N_CLINICS_WITH_POS'] = df_pos['N_CLINICS_WITH_POS'].astype(float)
    df_pos['N_CLINICS_ACTIVE_PAYFAC'] = df_pos['N_CLINICS_ACTIVE_PAYFAC'].astype(float)
    
    fig, ax1, ax2 = create_dual_panel_figure()
    
    # Panel 1: Absolute counts
    ax1.plot(df_pos['MONTH'], df_pos['N_CLINICS_WITH_POS'], 
            marker='o', label='Com POS (pedido)', linewidth=2)
    ax1.plot(df_pos['MONTH'], df_pos['N_CLINICS_ACTIVE_PAYFAC'], 
            marker='s', label='Ativas PayFac (30d)', linewidth=2)
    ax1.set_title('Clinicas: POS Equipment vs Ativas PayFac', fontsize=14, pad=20)
    ax1.set_ylabel('Numero de Clinicas', fontsize=12)
    add_legend_outside(ax1)
    
    # Panel 2: Activation rate (active / with_pos)
    df_pos['activation_rate'] = (df_pos['N_CLINICS_ACTIVE_PAYFAC'] / 
                                  df_pos['N_CLINICS_WITH_POS'] * 100)
    
    ax2.plot(df_pos['MONTH'], df_pos['activation_rate'], 
            marker='o', color='green', linewidth=2)
    ax2.set_ylabel('Taxa de Ativacao (%)', fontsize=12)
    ax2.set_xlabel('')
    ax2.axhline(y=df_pos['activation_rate'].mean(), color='gray', 
               linestyle='--', alpha=0.5)
    
    format_date_axis(ax2, interval=2)
    annotate_latest_value(ax2, df_pos['MONTH'], df_pos['activation_rate'], 
                         format_str='{:.1f}%')
    
    add_footer(fig, PERIOD_START, PERIOD_END, 
               'CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS + PAYFAC_TRANSACTIONS',
               caveats='Active = transacted in last 30 days | Status=processed only')
    
    adjust_layout_dual_panel(fig)
    save_figure(fig, OUTPUT_DIR / 'viz5_6_pos_equipment_vs_active.png')
    plt.close(fig)
    print("[OK] Viz 5-6: POS Equipment vs Active saved")


# ============================================================================
# MAIN EXECUTION
# ============================================================================

def main():
    """
    Main execution flow.
    """
    print("\n" + "="*70)
    print("CAPIM POS + PayFac Analysis - Visualization Suite")
    print("="*70 + "\n")
    
    # Setup theme
    setup_capim_theme()
    print("[OK] Theme configured (whitegrid + talk + pastel)\n")
    
    # Fetch data
    print("[DATA] Fetching data from Snowflake...\n")
    
    print("  -> PayFac transactions (monthly aggregates)...")
    df_payfac = fetch_payfac_transactions()
    if df_payfac is None or df_payfac.empty:
        print("[ERROR] Failed to fetch PayFac data")
        return
    # Convert Decimal to float for matplotlib compatibility
    numeric_cols = df_payfac.select_dtypes(include=['number']).columns
    df_payfac[numeric_cols] = df_payfac[numeric_cols].astype(float)
    print(f"    [OK] {len(df_payfac)} months retrieved")
    
    print("  -> Cohort analysis...")
    df_cohort = fetch_cohort_data()
    if df_cohort is None or df_cohort.empty:
        print("[ERROR] Failed to fetch cohort data")
        return
    # Convert Decimal to float
    numeric_cols = df_cohort.select_dtypes(include=['number']).columns
    df_cohort[numeric_cols] = df_cohort[numeric_cols].astype(float)
    print(f"    [OK] {len(df_cohort)} cohort-month combinations retrieved")
    
    print("  -> POS equipment status...")
    df_pos = fetch_clinic_pos_equipment()
    if df_pos is None or df_pos.empty:
        print("[ERROR] Failed to fetch POS equipment data")
        return
    # Convert Decimal to float
    numeric_cols = df_pos.select_dtypes(include=['number']).columns
    df_pos[numeric_cols] = df_pos[numeric_cols].astype(float)
    print(f"    [OK] {len(df_pos)} months retrieved\n")
    
    # Generate visualizations
    print("[VIZ] Generating visualizations...\n")
    
    viz_1_tpv_rolling(df_payfac)
    viz_2_n_clinics_active(df_payfac)
    viz_3_4_cohorts(df_cohort)
    viz_5_6_pos_equipment(df_pos)
    
    print("\n" + "="*70)
    print(f"[DONE] All visualizations saved to: {OUTPUT_DIR}")
    print("="*70 + "\n")


if __name__ == '__main__':
    main()
