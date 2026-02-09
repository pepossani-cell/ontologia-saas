"""
Board V2 - Visualizações Completas (Ajustadas)

REFATORAÇÃO COMPLETA com:
- Paletas mais leves (pastéis)
- Eixos lineares (não log)
- Todos os heatmaps do board original
- Cuidado com sobreposição de elementos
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

from scripts.plot_utils import setup_capim_theme, add_footer, save_figure

OUTPUT_DIR = EDA_DIR / "plots" / "board_2026q1_activation_adjusted"

setup_capim_theme()

# Paleta suave personalizada
COLORS_LIGHT = {
    'primary': '#7FCDCD',     # Azul turquesa claro
    'secondary': '#FFB6A3',   # Coral claro
    'accent': '#B4E7CE',      # Verde menta
    'warning': '#FFD4A3',     # Laranja claro
    'danger': '#FFB3C1',      # Rosa claro
    'neutral': '#D4D4D4',     # Cinza claro
    'success': '#A8E6CF',     # Verde água
}

print("=" * 80)
print("BOARD V2 - VISUALIZACOES COMPLETAS")
print("=" * 80)

# ---------------------------------------------------------------------------
# Carregar dados
# ---------------------------------------------------------------------------

print("\n1. Carregando datasets...")

df_txn = pd.read_csv(OUTPUT_DIR / "transactions_filtered.csv")
df_txn['month'] = pd.to_datetime(df_txn['month'])
df_txn['activation_month'] = pd.to_datetime(df_txn['activation_month'])

df_activity = pd.read_csv(OUTPUT_DIR / "monthly_activity_adjusted.csv")
df_activity['month'] = pd.to_datetime(df_activity['month'])

current_month = pd.Timestamp.now().to_period('M').to_timestamp()

print(f"   OK {len(df_txn):,} transacoes, {df_txn['capim_id'].nunique():,} clinicas")

# ---------------------------------------------------------------------------
# Viz 1: TPV Mensal
# ---------------------------------------------------------------------------

print("\n2. Gerando Viz 1: TPV mensal...")

tpv_monthly = df_txn.groupby('month').agg({
    'transaction_amount_brl': 'sum'
}).reset_index()
tpv_monthly.columns = ['month', 'tpv']
tpv_monthly['is_partial'] = tpv_monthly['month'] == current_month

fig, ax = plt.subplots(figsize=(14, 7))

colors = [COLORS_LIGHT['danger'] if p else COLORS_LIGHT['primary'] for p in tpv_monthly['is_partial']]
bars = ax.bar(tpv_monthly['month'], tpv_monthly['tpv'], color=colors, alpha=0.85, width=20, edgecolor='white', linewidth=0.5)

ax.set_xlabel('Mês', fontsize=12, fontweight='bold', color='#555')
ax.set_ylabel('TPV (R$)', fontsize=12, fontweight='bold', color='#555')
ax.set_title('TPV Total Mês a Mês (Ajustado)\nExcluindo Clínicas Test-Only', 
             fontsize=14, fontweight='bold', pad=20, color='#333')

ax.yaxis.set_major_formatter(mtick.FuncFormatter(lambda x, p: f'R$ {x/1_000_000:.1f}M'))
ax.tick_params(axis='x', rotation=45)

# Anotar último valor
last_val = tpv_monthly.iloc[-1]['tpv']
last_month = tpv_monthly.iloc[-1]['month']
ax.text(last_month, last_val + last_val*0.05, f'R$ {last_val/1_000_000:.2f}M\n(parcial)',
        ha='center', va='bottom', fontsize=10, fontweight='bold', color=COLORS_LIGHT['danger'],
        bbox=dict(boxstyle='round,pad=0.4', facecolor='white', edgecolor=COLORS_LIGHT['danger'], linewidth=1.5))

ax.grid(axis='y', alpha=0.2, linestyle='--', color='gray')
ax.spines['top'].set_visible(False)
ax.spines['right'].set_visible(False)

plt.tight_layout(rect=[0, 0.08, 1, 1])
add_footer(fig, '2025-06', '2026-02', 'payment_allocations.csv', 
           caveats='Filtro: Exclui clinicas <=3 txn e <R$30')

save_figure(fig, OUTPUT_DIR / "viz1_tpv_monthly_adjusted_v2.png")
plt.close()

print("   OK Viz 1 salva")

# ---------------------------------------------------------------------------
# Viz 2: Revenue Mensal
# ---------------------------------------------------------------------------

print("\n3. Gerando Viz 2: Revenue mensal...")

revenue_monthly = df_txn.groupby('month').agg({
    'fee_amount_brl': 'sum'
}).reset_index()
revenue_monthly.columns = ['month', 'revenue']
revenue_monthly['is_partial'] = revenue_monthly['month'] == current_month

fig, ax = plt.subplots(figsize=(14, 7))

colors = [COLORS_LIGHT['danger'] if p else COLORS_LIGHT['accent'] for p in revenue_monthly['is_partial']]
bars = ax.bar(revenue_monthly['month'], revenue_monthly['revenue'], color=colors, alpha=0.85, width=20, edgecolor='white', linewidth=0.5)

ax.set_xlabel('Mês', fontsize=12, fontweight='bold', color='#555')
ax.set_ylabel('Revenue (R$)', fontsize=12, fontweight='bold', color='#555')
ax.set_title('Revenue Total Mês a Mês (Ajustado)\nTaxas de Pagamento', 
             fontsize=14, fontweight='bold', pad=20, color='#333')

ax.yaxis.set_major_formatter(mtick.FuncFormatter(lambda x, p: f'R$ {x/1_000:.0f}K'))
ax.tick_params(axis='x', rotation=45)

# Anotar último valor
last_val = revenue_monthly.iloc[-1]['revenue']
last_month = revenue_monthly.iloc[-1]['month']
ax.text(last_month, last_val + last_val*0.05, f'R$ {last_val/1_000:.1f}K\n(parcial)',
        ha='center', va='bottom', fontsize=10, fontweight='bold', color=COLORS_LIGHT['danger'],
        bbox=dict(boxstyle='round,pad=0.4', facecolor='white', edgecolor=COLORS_LIGHT['danger'], linewidth=1.5))

ax.grid(axis='y', alpha=0.2, linestyle='--', color='gray')
ax.spines['top'].set_visible(False)
ax.spines['right'].set_visible(False)

plt.tight_layout(rect=[0, 0.08, 1, 1])
add_footer(fig, '2025-06', '2026-02', 'payment_allocations.csv', 
           caveats='Soma de fee_amount (taxas cobradas)')

save_figure(fig, OUTPUT_DIR / "viz2_revenue_monthly_adjusted_v2.png")
plt.close()

print("   OK Viz 2 salva")

# ---------------------------------------------------------------------------
# Viz 3: Take Rate Mensal
# ---------------------------------------------------------------------------

print("\n4. Gerando Viz 3: Take rate mensal...")

# Calcular take rate
combined = tpv_monthly.merge(revenue_monthly[['month', 'revenue']], on='month')
combined['take_rate_pct'] = 100 * combined['revenue'] / combined['tpv']
combined['is_partial'] = combined['month'] == current_month

fig, ax = plt.subplots(figsize=(14, 7))

ax.plot(combined['month'], combined['take_rate_pct'], 
        'o-', linewidth=2.5, markersize=8, color=COLORS_LIGHT['secondary'], 
        markeredgecolor='white', markeredgewidth=1.5)

ax.set_xlabel('Mês', fontsize=12, fontweight='bold', color='#555')
ax.set_ylabel('Take Rate (%)', fontsize=12, fontweight='bold', color='#555')
ax.set_title('Take Rate Médio Mês a Mês (Ajustado)\nRevenue / TPV', 
             fontsize=14, fontweight='bold', pad=20, color='#333')

ax.yaxis.set_major_formatter(mtick.PercentFormatter())
ax.tick_params(axis='x', rotation=45)

# Linha de referência (média)
mean_tr = combined['take_rate_pct'].mean()
ax.axhline(mean_tr, color='gray', linestyle='--', linewidth=1.5, alpha=0.5, label=f'Média: {mean_tr:.2f}%')

# Anotar último valor
last_val = combined.iloc[-1]['take_rate_pct']
last_month = combined.iloc[-1]['month']
ax.text(last_month, last_val + 0.1, f'{last_val:.2f}%\n(parcial)',
        ha='center', va='bottom', fontsize=10, fontweight='bold', color=COLORS_LIGHT['danger'],
        bbox=dict(boxstyle='round,pad=0.4', facecolor='white', edgecolor=COLORS_LIGHT['danger'], linewidth=1.5))

ax.legend(fontsize=10, loc='best', framealpha=0.95)
ax.grid(axis='y', alpha=0.2, linestyle='--', color='gray')
ax.spines['top'].set_visible(False)
ax.spines['right'].set_visible(False)

plt.tight_layout(rect=[0, 0.08, 1, 1])
add_footer(fig, '2025-06', '2026-02', 'payment_allocations.csv', 
           caveats='Take rate = Revenue / TPV * 100')

combined.to_csv(OUTPUT_DIR / "viz3_take_rate_monthly_adjusted.csv", index=False)
save_figure(fig, OUTPUT_DIR / "viz3_take_rate_monthly_adjusted_v2.png")
plt.close()

print("   OK Viz 3 salva")

# ---------------------------------------------------------------------------
# Viz 4: Heatmap TPV por Coorte
# ---------------------------------------------------------------------------

print("\n5. Gerando Viz 4: Heatmap TPV por coorte...")

# Preparar dados de coorte
df_cohort = df_txn.copy()
df_cohort['month_offset'] = (
    (df_cohort['month'].dt.year - df_cohort['activation_month'].dt.year) * 12 +
    (df_cohort['month'].dt.month - df_cohort['activation_month'].dt.month)
)

# TPV por coorte e offset
cohort_tpv = df_cohort.groupby(['activation_month', 'month_offset']).agg({
    'transaction_amount_brl': 'sum',
    'capim_id': 'nunique'
}).reset_index()
cohort_tpv.columns = ['activation_cohort', 'month_offset', 'tpv', 'n_clinics']
cohort_tpv['tpv_per_clinic'] = cohort_tpv['tpv'] / cohort_tpv['n_clinics']

# Pivot
pivot_tpv = cohort_tpv.pivot(
    index='activation_cohort', 
    columns='month_offset', 
    values='tpv_per_clinic'
)

# Heatmap
fig, ax = plt.subplots(figsize=(16, 9))

# Paleta suave para heatmap
sns.heatmap(pivot_tpv, annot=True, fmt='.0f', cmap='YlGnBu', 
            vmin=0, cbar_kws={'label': 'TPV Médio por Clínica (R$)'}, 
            ax=ax, linewidths=0.5, linecolor='white')

ax.set_xlabel('Meses Após Ativação', fontsize=12, fontweight='bold', color='#555')
ax.set_ylabel('Coorte de Ativação', fontsize=12, fontweight='bold', color='#555')
ax.set_title('TPV Médio por Clínica - Coortes de Ativação\nAjustado (Ativação Real)', 
             fontsize=14, fontweight='bold', pad=20, color='#333')

# Formatar y-axis
ylabels = [pd.to_datetime(d).strftime('%Y-%m') for d in pivot_tpv.index]
ax.set_yticklabels(ylabels, rotation=0, fontsize=10)
ax.set_xticklabels(ax.get_xticklabels(), rotation=0, fontsize=10)

plt.tight_layout(rect=[0, 0.06, 1, 1])
add_footer(fig, '2025-06', '2026-02', 'transactions_filtered.csv', 
           caveats='TPV medio = TPV total da coorte / num clinicas no mes')

cohort_tpv.to_csv(OUTPUT_DIR / "viz4_cohort_tpv_adjusted.csv", index=False)
save_figure(fig, OUTPUT_DIR / "viz4_cohort_tpv_heatmap_adjusted_v2.png")
plt.close()

print("   OK Viz 4 salva")

# ---------------------------------------------------------------------------
# Viz 5: Heatmap Take Rate por Coorte
# ---------------------------------------------------------------------------

print("\n6. Gerando Viz 5: Heatmap Take Rate por coorte...")

# Revenue por coorte
cohort_revenue = df_cohort.groupby(['activation_month', 'month_offset']).agg({
    'fee_amount_brl': 'sum',
    'transaction_amount_brl': 'sum'
}).reset_index()
cohort_revenue.columns = ['activation_cohort', 'month_offset', 'revenue', 'tpv']
cohort_revenue['take_rate_pct'] = 100 * cohort_revenue['revenue'] / cohort_revenue['tpv']

# Pivot
pivot_tr = cohort_revenue.pivot(
    index='activation_cohort', 
    columns='month_offset', 
    values='take_rate_pct'
)

# Heatmap
fig, ax = plt.subplots(figsize=(16, 9))

sns.heatmap(pivot_tr, annot=True, fmt='.2f', cmap='RdYlGn', 
            vmin=0, vmax=10, cbar_kws={'label': 'Take Rate (%)'}, 
            ax=ax, linewidths=0.5, linecolor='white')

ax.set_xlabel('Meses Após Ativação', fontsize=12, fontweight='bold', color='#555')
ax.set_ylabel('Coorte de Ativação', fontsize=12, fontweight='bold', color='#555')
ax.set_title('Take Rate por Coorte - Evolução Temporal\nAjustado (Ativação Real)', 
             fontsize=14, fontweight='bold', pad=20, color='#333')

ylabels = [pd.to_datetime(d).strftime('%Y-%m') for d in pivot_tr.index]
ax.set_yticklabels(ylabels, rotation=0, fontsize=10)
ax.set_xticklabels(ax.get_xticklabels(), rotation=0, fontsize=10)

plt.tight_layout(rect=[0, 0.06, 1, 1])
add_footer(fig, '2025-06', '2026-02', 'transactions_filtered.csv', 
           caveats='Take rate = Revenue / TPV * 100 por coorte e mes')

cohort_revenue.to_csv(OUTPUT_DIR / "viz5_cohort_take_rate_adjusted.csv", index=False)
save_figure(fig, OUTPUT_DIR / "viz5_cohort_take_rate_heatmap_adjusted_v2.png")
plt.close()

print("   OK Viz 5 salva")

# ---------------------------------------------------------------------------
# Viz 6: Heatmap Retenção por Coorte
# ---------------------------------------------------------------------------

print("\n7. Gerando Viz 6: Heatmap Retencao por coorte...")

# Retenção (já calculado antes)
df_retention = df_txn[['capim_id', 'activation_month']].drop_duplicates()
df_retention = df_retention.merge(
    df_activity[df_activity['is_active_adjusted']][['capim_id', 'month']], 
    on='capim_id', 
    how='left'
)

df_retention['month_offset'] = (
    (df_retention['month'].dt.year - df_retention['activation_month'].dt.year) * 12 +
    (df_retention['month'].dt.month - df_retention['activation_month'].dt.month)
)

retention_cohort = df_retention.groupby(['activation_month', 'month_offset']).agg({
    'capim_id': 'nunique'
}).reset_index()
retention_cohort.columns = ['activation_cohort', 'month_offset', 'active_clinics']

cohort_sizes = df_retention.groupby('activation_month')['capim_id'].nunique().reset_index()
cohort_sizes.columns = ['activation_cohort', 'cohort_size']

retention_cohort = retention_cohort.merge(cohort_sizes, on='activation_cohort')
retention_cohort['retention_pct'] = 100 * retention_cohort['active_clinics'] / retention_cohort['cohort_size']

# Pivot
pivot_retention = retention_cohort.pivot(
    index='activation_cohort', 
    columns='month_offset', 
    values='retention_pct'
)

# Heatmap
fig, ax = plt.subplots(figsize=(16, 9))

sns.heatmap(pivot_retention, annot=True, fmt='.0f', cmap='RdYlGn', 
            vmin=0, vmax=100, cbar_kws={'label': 'Retenção (%)'}, 
            ax=ax, linewidths=0.5, linecolor='white')

ax.set_xlabel('Meses Após Ativação', fontsize=12, fontweight='bold', color='#555')
ax.set_ylabel('Coorte de Ativação', fontsize=12, fontweight='bold', color='#555')
ax.set_title('Retenção por Coorte (Ajustada)\nAtivo = ≥2 txn OU volume >R$100 no mês', 
             fontsize=14, fontweight='bold', pad=20, color='#333')

ylabels = [pd.to_datetime(d).strftime('%Y-%m') for d in pivot_retention.index]
ax.set_yticklabels(ylabels, rotation=0, fontsize=10)
ax.set_xticklabels(ax.get_xticklabels(), rotation=0, fontsize=10)

plt.tight_layout(rect=[0, 0.06, 1, 1])
add_footer(fig, '2025-06', '2026-02', 'monthly_activity_adjusted', 
           caveats='Criterio ajustado exclui testes logisticos')

retention_cohort.to_csv(OUTPUT_DIR / "viz6_cohort_retention_adjusted_v2.csv", index=False)
save_figure(fig, OUTPUT_DIR / "viz6_cohort_retention_heatmap_adjusted_v2.png")
plt.close()

print("   OK Viz 6 salva")

# ---------------------------------------------------------------------------
# Viz 8: Clínicas Ativas (Comparação)
# ---------------------------------------------------------------------------

print("\n8. Gerando Viz 8: Clinicas ativas mensais...")

active_monthly = df_activity[df_activity['is_active_adjusted']].groupby('month').agg({
    'capim_id': 'nunique'
}).reset_index()
active_monthly.columns = ['month', 'active_clinics_adjusted']

active_monthly_old = df_activity.groupby('month').agg({
    'capim_id': 'nunique'
}).reset_index()
active_monthly_old.columns = ['month', 'active_clinics_old']

comparison = active_monthly.merge(active_monthly_old, on='month', how='outer')

fig, ax = plt.subplots(figsize=(14, 7))

x = range(len(comparison))
width = 0.35

bars1 = ax.bar([i - width/2 for i in x], comparison['active_clinics_old'], 
               width, label='Critério Antigo (≥1 txn)', color=COLORS_LIGHT['neutral'], alpha=0.7, edgecolor='white')
bars2 = ax.bar([i + width/2 for i in x], comparison['active_clinics_adjusted'], 
               width, label='Critério Ajustado (≥2 txn OU >R$100)', color=COLORS_LIGHT['success'], alpha=0.85, edgecolor='white')

ax.set_xticks(x)
ax.set_xticklabels([m.strftime('%Y-%m') for m in comparison['month']], rotation=45, ha='right', fontsize=10)
ax.set_xlabel('Mês', fontsize=12, fontweight='bold', color='#555')
ax.set_ylabel('Número de Clínicas Ativas', fontsize=12, fontweight='bold', color='#555')
ax.set_title('Clínicas Ativas Mês a Mês\nComparação: Antes vs Depois do Ajuste', 
             fontsize=14, fontweight='bold', pad=20, color='#333')

ax.legend(fontsize=11, loc='upper left', framealpha=0.95)
ax.grid(axis='y', alpha=0.2, linestyle='--', color='gray')
ax.spines['top'].set_visible(False)
ax.spines['right'].set_visible(False)

plt.tight_layout(rect=[0, 0.08, 1, 1])
add_footer(fig, '2025-06', '2026-02', 'monthly_activity_adjusted', 
           caveats='Ajuste remove test-only e requer engajamento minimo')

comparison.to_csv(OUTPUT_DIR / "viz8_active_clinics_comparison_v2.csv", index=False)
save_figure(fig, OUTPUT_DIR / "viz8_active_clinics_comparison_v2.png")
plt.close()

print("   OK Viz 8 salva")

print("\n" + "=" * 80)
print("VISUALIZACOES COMPLETAS - BOARD V2")
print("=" * 80)
print("\nArquivos gerados:")
print("  1. viz1_tpv_monthly_adjusted_v2.png")
print("  2. viz2_revenue_monthly_adjusted_v2.png")
print("  3. viz3_take_rate_monthly_adjusted_v2.png")
print("  4. viz4_cohort_tpv_heatmap_adjusted_v2.png")
print("  5. viz5_cohort_take_rate_heatmap_adjusted_v2.png")
print("  6. viz6_cohort_retention_heatmap_adjusted_v2.png")
print("  7. viz8_active_clinics_comparison_v2.png")
print("\n" + "=" * 80)
