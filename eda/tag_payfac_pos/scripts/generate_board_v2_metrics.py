"""
Board V2 - Métricas Principais com Ativação Ajustada

Gera visualizações 1-8 do board original, mas com ajustes aplicados:
- Filtro: Exclui test-only
- Ativação: 2ª txn >R$100 ou 3ª txn
- Retenção: >=2 txn OU volume >R$100

Usa datasets base gerados por generate_board_v2_activation_adjusted.py
"""

import sys
from pathlib import Path
import warnings

warnings.filterwarnings("ignore")

import matplotlib
matplotlib.use("Agg")

SCRIPT_DIR = Path(__file__).resolve().parent
EDA_DIR = SCRIPT_DIR.parent
PROJECT_ROOT = EDA_DIR.parents[1]

sys.path.insert(0, str(PROJECT_ROOT))

import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
import matplotlib.ticker as mtick
import seaborn as sns

from scripts.plot_utils import (
    setup_capim_theme,
    create_single_panel_figure,
    format_axis_labels,
    format_date_axis,
    add_footer,
    save_figure,
)

from src.utils.snowflake_connection import run_query

OUTPUT_DIR = EDA_DIR / "plots" / "board_2026q1_activation_adjusted"

setup_capim_theme()

print("=" * 80)
print("BOARD V2 - METRICAS PRINCIPAIS")
print("=" * 80)

# ---------------------------------------------------------------------------
# Carregar datasets base
# ---------------------------------------------------------------------------

print("\n1. Carregando datasets ajustados...")

df_txn = pd.read_csv(OUTPUT_DIR / "transactions_filtered.csv")
df_txn['month'] = pd.to_datetime(df_txn['month'])
print(f"   OK {len(df_txn):,} transacoes filtradas")

df_activation = pd.read_csv(OUTPUT_DIR / "activation_months_adjusted.csv")
df_activation['activation_month'] = pd.to_datetime(df_activation['activation_month'])
print(f"   OK {len(df_activation):,} ativacoes")

df_activity = pd.read_csv(OUTPUT_DIR / "monthly_activity_adjusted.csv")
df_activity['month'] = pd.to_datetime(df_activity['month'])
print(f"   OK {len(df_activity):,} registros de atividade mensal")

# ---------------------------------------------------------------------------
# Viz 1: TPV Mensal
# ---------------------------------------------------------------------------

print("\n2. Gerando Viz 1: TPV mensal...")

tpv_monthly = df_txn.groupby('month').agg({
    'transaction_amount_brl': 'sum'
}).reset_index()
tpv_monthly.columns = ['month', 'tpv']

# Marcar mês parcial
current_month = pd.Timestamp.now().to_period('M').to_timestamp()
tpv_monthly['is_partial'] = tpv_monthly['month'] == current_month

fig, ax = create_single_panel_figure(figsize=(12, 7))

colors = ['#e74c3c' if p else '#3498db' for p in tpv_monthly['is_partial']]
ax.bar(tpv_monthly['month'], tpv_monthly['tpv'], color=colors, alpha=0.8, width=20)

ax.set_xlabel('Mês', fontsize=11, fontweight='bold')
ax.set_ylabel('TPV (R$)', fontsize=11, fontweight='bold')
ax.set_title('TPV Total Mês a Mês (Ajustado)\nExcluindo Clínicas Test-Only', 
             fontsize=13, fontweight='bold', pad=15)

ax.yaxis.set_major_formatter(mtick.FuncFormatter(lambda x, p: f'R$ {x/1_000_000:.1f}M'))
format_date_axis(ax)

# Anotar último mês
last_val = tpv_monthly.iloc[-1]['tpv']
last_month = tpv_monthly.iloc[-1]['month']
ax.text(last_month, last_val, f'R$ {last_val/1_000_000:.2f}M\n(parcial)',
        ha='center', va='bottom', fontsize=9, fontweight='bold', color='#e74c3c')

ax.grid(axis='y', alpha=0.3, linestyle='--')

add_footer(fig, '2025-06', '2026-02', 'payment_allocations.csv (ajustado)',
           caveats='Filtro: Exclui clinicas com <=3 txn e volume <R$30')

tpv_monthly.to_csv(OUTPUT_DIR / "viz1_tpv_monthly_adjusted.csv", index=False)
save_figure(fig, OUTPUT_DIR / "viz1_tpv_monthly_adjusted.png")
plt.close()

print("   OK Viz 1 salva")

# ---------------------------------------------------------------------------
# Viz 8: Clínicas Ativas Mensais (Ajustado)
# ---------------------------------------------------------------------------

print("\n3. Gerando Viz 8: Clínicas ativas mensais...")

# Contar clínicas ativas ajustadas por mês
active_monthly = df_activity[df_activity['is_active_adjusted']].groupby('month').agg({
    'capim_id': 'nunique'
}).reset_index()
active_monthly.columns = ['month', 'active_clinics_adjusted']

# Comparar com critério antigo (>=1 txn)
active_monthly_old = df_activity.groupby('month').agg({
    'capim_id': 'nunique'
}).reset_index()
active_monthly_old.columns = ['month', 'active_clinics_old']

comparison = active_monthly.merge(active_monthly_old, on='month', how='outer')
comparison['is_partial'] = comparison['month'] == current_month

fig, ax = create_single_panel_figure(figsize=(12, 7))

x = range(len(comparison))
width = 0.35

bars1 = ax.bar([i - width/2 for i in x], comparison['active_clinics_old'], 
               width, label='Critério Antigo (>=1 txn)', color='#95a5a6', alpha=0.7)
bars2 = ax.bar([i + width/2 for i in x], comparison['active_clinics_adjusted'], 
               width, label='Critério Ajustado (>=2 txn OU >R$100)', color='#27ae60', alpha=0.8)

ax.set_xticks(x)
ax.set_xticklabels([m.strftime('%Y-%m') for m in comparison['month']], rotation=45, ha='right')
ax.set_xlabel('Mês', fontsize=11, fontweight='bold')
ax.set_ylabel('Número de Clínicas Ativas', fontsize=11, fontweight='bold')
ax.set_title('Clínicas Ativas Mês a Mês\nComparação: Antes vs Depois do Ajuste', 
             fontsize=13, fontweight='bold', pad=15)

# Anotar delta no último mês
last_old = comparison.iloc[-1]['active_clinics_old']
last_new = comparison.iloc[-1]['active_clinics_adjusted']
delta = last_old - last_new
delta_pct = 100 * delta / last_old

ax.text(len(comparison)-1, max(last_old, last_new) + 50, 
        f'Δ = {delta:.0f} ({delta_pct:.1f}%)',
        ha='center', fontsize=9, fontweight='bold', color='#e74c3c')

ax.legend(fontsize=10, loc='upper left')
ax.grid(axis='y', alpha=0.3, linestyle='--')

add_footer(fig, '2025-06', '2026-02', 'payment_allocations.csv + monthly_activity_adjusted',
           caveats='Ajuste remove test-only e requer engajamento minimo')

comparison.to_csv(OUTPUT_DIR / "viz8_active_clinics_comparison.csv", index=False)
save_figure(fig, OUTPUT_DIR / "viz8_active_clinics_comparison.png")
plt.close()

print("   OK Viz 8 salva")

print("\n" + "=" * 80)
print("METRICAS PRINCIPAIS CONCLUIDAS")
print("=" * 80)
print(f"\nImpacto do ajuste (ultimo mes completo):")
idx_last_full = comparison[~comparison['is_partial']].index[-1]
last_full = comparison.iloc[idx_last_full]
print(f"  Mes: {last_full['month'].strftime('%Y-%m')}")
print(f"  Antes: {last_full['active_clinics_old']:.0f} clinicas")
print(f"  Depois: {last_full['active_clinics_adjusted']:.0f} clinicas")
print(f"  Delta: {last_full['active_clinics_old'] - last_full['active_clinics_adjusted']:.0f} ({100*(last_full['active_clinics_old'] - last_full['active_clinics_adjusted'])/last_full['active_clinics_old']:.1f}%)")
print("\n" + "=" * 80)
