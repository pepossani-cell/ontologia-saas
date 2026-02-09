"""
Board V3 - Visualizações FINAIS com Melhorias

NOVAS MELHORIAS:
1. Explicitar tamanho (n) das coortes em TODOS os gráficos
2. Visualizar relação clinic_pos_status vs transações (escancarar erros)
3. Paletas suaves, sem sobreposição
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
from src.utils.snowflake_connection import run_query

OUTPUT_DIR = EDA_DIR / "plots" / "board_2026q1_activation_adjusted"

setup_capim_theme()

# Paleta suave
COLORS = {
    'primary': '#7FCDCD',
    'secondary': '#FFB6A3',
    'accent': '#B4E7CE',
    'warning': '#FFD4A3',
    'danger': '#FFB3C1',
    'neutral': '#D4D4D4',
    'success': '#A8E6CF',
}

print("=" * 80)
print("BOARD V3 - VISUALIZACOES FINAIS")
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
n_clinics_total = df_txn['capim_id'].nunique()

print(f"   OK {len(df_txn):,} transacoes, {n_clinics_total:,} clinicas")

# ---------------------------------------------------------------------------
# NOVO: Buscar dados de clinic_pos_status
# ---------------------------------------------------------------------------

print("\n2. Buscando dados de clinic_pos_status...")

query_pos_status = """
SELECT
    clinic_id,
    clinic_pos_status,
    payfac_n_transactions,
    payfac_total_volume,
    transaction_pattern,
    is_active_lenient,
    is_active_strict
FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1
WHERE clinic_pos_status IS NOT NULL
"""

df_pos_status = run_query(query_pos_status)
print(f"   OK {len(df_pos_status):,} clinicas com status")

# ---------------------------------------------------------------------------
# VIZ NOVA 1: Status vs Transações (Escancarar Erros)
# ---------------------------------------------------------------------------

print("\n3. Gerando Viz Status: clinic_pos_status vs transacoes...")

# Crosstab
status_txn = pd.crosstab(
    df_pos_status['CLINIC_POS_STATUS'],
    df_pos_status['PAYFAC_N_TRANSACTIONS'].apply(
        lambda x: 'Sem txn' if pd.isna(x) or x == 0 
        else '1-3 txn (test?)' if x <= 3 
        else '4-10 txn' if x <= 10
        else '>10 txn (real)'
    ),
    margins=True
)

# Reordenar colunas
col_order = ['Sem txn', '1-3 txn (test?)', '4-10 txn', '>10 txn (real)', 'All']
status_txn = status_txn[col_order]

# Calcular % por status
status_txn_pct = status_txn.div(status_txn['All'], axis=0) * 100

fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(20, 9))

# Panel 1: Absoluto (heatmap)
sns.heatmap(status_txn.iloc[:-1, :-1], annot=True, fmt='.0f', cmap='YlOrRd',
            cbar_kws={'label': 'Número de Clínicas'}, ax=ax1,
            linewidths=1, linecolor='white')

ax1.set_xlabel('Faixa de Transações PayFac', fontsize=12, fontweight='bold', color='#555')
ax1.set_ylabel('Status (clinic_pos_status)', fontsize=12, fontweight='bold', color='#555')
ax1.set_title('Clínicas por Status × Transações\n(Valores Absolutos)', 
              fontsize=13, fontweight='bold', pad=15, color='#333')
ax1.set_xticklabels(ax1.get_xticklabels(), rotation=45, ha='right')
ax1.set_yticklabels(ax1.get_yticklabels(), rotation=0)

# Panel 2: Percentual (heatmap)
sns.heatmap(status_txn_pct.iloc[:-1, :-1], annot=True, fmt='.1f', cmap='RdYlGn_r',
            vmin=0, vmax=100, cbar_kws={'label': '% do Status'}, ax=ax2,
            linewidths=1, linecolor='white')

ax2.set_xlabel('Faixa de Transações PayFac', fontsize=12, fontweight='bold', color='#555')
ax2.set_ylabel('Status (clinic_pos_status)', fontsize=12, fontweight='bold', color='#555')
ax2.set_title('Composição % por Status\n(% dentro de cada status)', 
              fontsize=13, fontweight='bold', pad=15, color='#333')
ax2.set_xticklabels(ax2.get_xticklabels(), rotation=45, ha='right')
ax2.set_yticklabels(ax2.get_yticklabels(), rotation=0)

plt.suptitle('🚨 Validação: clinic_pos_status vs Transações PayFac\nIdentificando Potenciais Registros Errados', 
             fontsize=15, fontweight='bold', y=0.98, color='#d32f2f')

plt.tight_layout(rect=[0, 0.06, 1, 0.96])

fig.text(0.5, 0.01, 
         'Fonte: CAPIM_POS_ENHANCED_V1 | ⚠️ ATENCAO: "active" com 0 txn e "sent"/"delivered" com >10 txn SAO ERROS', 
         ha='center', fontsize=9, style='italic', color='#d32f2f', fontweight='bold')

status_txn.to_csv(OUTPUT_DIR / "viz_status_validation_crosstab.csv")
save_figure(fig, OUTPUT_DIR / "viz_status_validation_heatmap.png")
plt.close()

print("   OK Viz Status salva")

# ---------------------------------------------------------------------------
# VIZ NOVA 2: Padrões de Transação por Status
# ---------------------------------------------------------------------------

print("\n4. Gerando Viz Padroes: transaction_pattern vs status...")

# Filtrar apenas quem tem padrão
df_with_pattern = df_pos_status[df_pos_status['TRANSACTION_PATTERN'].notna()].copy()

# Crosstab
pattern_status = pd.crosstab(
    df_with_pattern['TRANSACTION_PATTERN'],
    df_with_pattern['CLINIC_POS_STATUS'],
    margins=True
)

# Reordenar linhas por prevalência
pattern_order = pattern_status.iloc[:-1, -1].sort_values(ascending=False).index
pattern_status = pattern_status.loc[list(pattern_order) + ['All']]

fig, ax = plt.subplots(figsize=(16, 10))

# Heatmap
sns.heatmap(pattern_status.iloc[:-1, :-1], annot=True, fmt='.0f', cmap='BuPu',
            cbar_kws={'label': 'Número de Clínicas'}, ax=ax,
            linewidths=1, linecolor='white')

ax.set_xlabel('Status (clinic_pos_status)', fontsize=12, fontweight='bold', color='#555')
ax.set_ylabel('Padrão de Transação', fontsize=12, fontweight='bold', color='#555')
ax.set_title('Padrões de Transação × Status\n(Como os padrões se distribuem pelos status)', 
             fontsize=14, fontweight='bold', pad=20, color='#333')
ax.set_xticklabels(ax.get_xticklabels(), rotation=45, ha='right', fontsize=10)
ax.set_yticklabels(ax.get_yticklabels(), rotation=0, fontsize=10)

plt.tight_layout(rect=[0, 0.06, 1, 1])

add_footer(fig, '2025-06', '2026-02', 'CAPIM_POS_ENHANCED_V1',
           caveats='Padroes calculados das primeiras 3 transacoes')

pattern_status.to_csv(OUTPUT_DIR / "viz_pattern_vs_status_crosstab.csv")
save_figure(fig, OUTPUT_DIR / "viz_pattern_vs_status_heatmap.png")
plt.close()

print("   OK Viz Padroes salva")

# ---------------------------------------------------------------------------
# Viz 1: TPV Mensal (COM N)
# ---------------------------------------------------------------------------

print("\n5. Gerando Viz 1: TPV mensal (com n clinicas)...")

tpv_monthly = df_txn.groupby('month').agg({
    'transaction_amount_brl': 'sum',
    'capim_id': 'nunique'
}).reset_index()
tpv_monthly.columns = ['month', 'tpv', 'n_clinics']
tpv_monthly['is_partial'] = tpv_monthly['month'] == current_month

fig, ax = plt.subplots(figsize=(14, 7))

colors = [COLORS['danger'] if p else COLORS['primary'] for p in tpv_monthly['is_partial']]
bars = ax.bar(tpv_monthly['month'], tpv_monthly['tpv'], color=colors, alpha=0.85, 
              width=20, edgecolor='white', linewidth=0.5)

ax.set_xlabel('Mês', fontsize=12, fontweight='bold', color='#555')
ax.set_ylabel('TPV (R$)', fontsize=12, fontweight='bold', color='#555')
ax.set_title(f'TPV Total Mês a Mês (Ajustado)\nExcluindo Clínicas Test-Only | N total = {n_clinics_total:,} clínicas', 
             fontsize=14, fontweight='bold', pad=20, color='#333')

ax.yaxis.set_major_formatter(mtick.FuncFormatter(lambda x, p: f'R$ {x/1_000_000:.1f}M'))
ax.tick_params(axis='x', rotation=45)

# Anotar com N de clínicas
last_val = tpv_monthly.iloc[-1]['tpv']
last_n = int(tpv_monthly.iloc[-1]['n_clinics'])
last_month = tpv_monthly.iloc[-1]['month']
ax.text(last_month, last_val + last_val*0.05, 
        f'R$ {last_val/1_000_000:.2f}M\nn={last_n} clinicas\n(parcial)',
        ha='center', va='bottom', fontsize=9, fontweight='bold', color=COLORS['danger'],
        bbox=dict(boxstyle='round,pad=0.5', facecolor='white', edgecolor=COLORS['danger'], linewidth=1.5))

ax.grid(axis='y', alpha=0.2, linestyle='--', color='gray')
ax.spines['top'].set_visible(False)
ax.spines['right'].set_visible(False)

plt.tight_layout(rect=[0, 0.08, 1, 1])
add_footer(fig, '2025-06', '2026-02', 'payment_allocations.csv', 
           caveats='Filtro: Exclui clinicas <=3 txn e <R$30')

tpv_monthly.to_csv(OUTPUT_DIR / "viz1_tpv_monthly_with_n.csv", index=False)
save_figure(fig, OUTPUT_DIR / "viz1_tpv_monthly_v3.png")
plt.close()

print("   OK Viz 1 salva")

# ---------------------------------------------------------------------------
# Viz 4: Heatmap TPV por Coorte (COM N)
# ---------------------------------------------------------------------------

print("\n6. Gerando Viz 4: Heatmap TPV coorte (com n)...")

df_cohort = df_txn.copy()
df_cohort['month_offset'] = (
    (df_cohort['month'].dt.year - df_cohort['activation_month'].dt.year) * 12 +
    (df_cohort['month'].dt.month - df_cohort['activation_month'].dt.month)
)

cohort_tpv = df_cohort.groupby(['activation_month', 'month_offset']).agg({
    'transaction_amount_brl': 'sum',
    'capim_id': 'nunique'
}).reset_index()
cohort_tpv.columns = ['activation_cohort', 'month_offset', 'tpv', 'n_clinics']
cohort_tpv['tpv_per_clinic'] = cohort_tpv['tpv'] / cohort_tpv['n_clinics']

# Cohort sizes (M0)
cohort_sizes = cohort_tpv[cohort_tpv['month_offset'] == 0][['activation_cohort', 'n_clinics']].copy()
cohort_sizes.columns = ['activation_cohort', 'cohort_size']

# Pivot
pivot_tpv = cohort_tpv.pivot(
    index='activation_cohort', 
    columns='month_offset', 
    values='tpv_per_clinic'
)

fig, ax = plt.subplots(figsize=(16, 10))

sns.heatmap(pivot_tpv, annot=True, fmt='.0f', cmap='YlGnBu', 
            vmin=0, cbar_kws={'label': 'TPV Médio por Clínica (R$)'}, 
            ax=ax, linewidths=0.5, linecolor='white')

ax.set_xlabel('Meses Após Ativação', fontsize=12, fontweight='bold', color='#555')
ax.set_ylabel('Coorte de Ativação (com N)', fontsize=12, fontweight='bold', color='#555')
ax.set_title('TPV Médio por Clínica - Coortes de Ativação\nAjustado (Ativação Real)', 
             fontsize=14, fontweight='bold', pad=20, color='#333')

# Y-labels COM N
ylabels_with_n = []
for cohort in pivot_tpv.index:
    cohort_n = cohort_sizes[cohort_sizes['activation_cohort'] == cohort]['cohort_size'].values
    n = int(cohort_n[0]) if len(cohort_n) > 0 else 0
    ylabels_with_n.append(f"{pd.to_datetime(cohort).strftime('%Y-%m')} (n={n})")

ax.set_yticklabels(ylabels_with_n, rotation=0, fontsize=10)
ax.set_xticklabels(ax.get_xticklabels(), rotation=0, fontsize=10)

plt.tight_layout(rect=[0, 0.06, 1, 1])
add_footer(fig, '2025-06', '2026-02', 'transactions_filtered.csv', 
           caveats='TPV medio = TPV total coorte / num clinicas no mes | n = tamanho coorte M0')

cohort_tpv.to_csv(OUTPUT_DIR / "viz4_cohort_tpv_with_n.csv", index=False)
save_figure(fig, OUTPUT_DIR / "viz4_cohort_tpv_heatmap_v3.png")
plt.close()

print("   OK Viz 4 salva")

# ---------------------------------------------------------------------------
# Viz 5: Heatmap Take Rate por Coorte (COM N)
# ---------------------------------------------------------------------------

print("\n7. Gerando Viz 5: Heatmap Take Rate coorte (com n)...")

cohort_revenue = df_cohort.groupby(['activation_month', 'month_offset']).agg({
    'fee_amount_brl': 'sum',
    'transaction_amount_brl': 'sum',
    'capim_id': 'nunique'
}).reset_index()
cohort_revenue.columns = ['activation_cohort', 'month_offset', 'revenue', 'tpv', 'n_clinics']
cohort_revenue['take_rate_pct'] = 100 * cohort_revenue['revenue'] / cohort_revenue['tpv']

pivot_tr = cohort_revenue.pivot(
    index='activation_cohort', 
    columns='month_offset', 
    values='take_rate_pct'
)

fig, ax = plt.subplots(figsize=(16, 10))

sns.heatmap(pivot_tr, annot=True, fmt='.2f', cmap='RdYlGn', 
            vmin=0, vmax=10, cbar_kws={'label': 'Take Rate (%)'}, 
            ax=ax, linewidths=0.5, linecolor='white')

ax.set_xlabel('Meses Após Ativação', fontsize=12, fontweight='bold', color='#555')
ax.set_ylabel('Coorte de Ativação (com N)', fontsize=12, fontweight='bold', color='#555')
ax.set_title('Take Rate por Coorte - Evolução Temporal\nAjustado (Ativação Real)', 
             fontsize=14, fontweight='bold', pad=20, color='#333')

ylabels_with_n = []
for cohort in pivot_tr.index:
    cohort_n = cohort_sizes[cohort_sizes['activation_cohort'] == cohort]['cohort_size'].values
    n = int(cohort_n[0]) if len(cohort_n) > 0 else 0
    ylabels_with_n.append(f"{pd.to_datetime(cohort).strftime('%Y-%m')} (n={n})")

ax.set_yticklabels(ylabels_with_n, rotation=0, fontsize=10)
ax.set_xticklabels(ax.get_xticklabels(), rotation=0, fontsize=10)

plt.tight_layout(rect=[0, 0.06, 1, 1])
add_footer(fig, '2025-06', '2026-02', 'transactions_filtered.csv', 
           caveats='Take rate = Revenue / TPV * 100 | n = tamanho coorte M0')

cohort_revenue.to_csv(OUTPUT_DIR / "viz5_cohort_take_rate_with_n.csv", index=False)
save_figure(fig, OUTPUT_DIR / "viz5_cohort_take_rate_heatmap_v3.png")
plt.close()

print("   OK Viz 5 salva")

# ---------------------------------------------------------------------------
# Viz 6: Heatmap Retenção por Coorte (COM N)
# ---------------------------------------------------------------------------

print("\n8. Gerando Viz 6: Heatmap Retencao coorte (com n)...")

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

retention_cohort = retention_cohort.merge(cohort_sizes, on='activation_cohort')
retention_cohort['retention_pct'] = 100 * retention_cohort['active_clinics'] / retention_cohort['cohort_size']

pivot_retention = retention_cohort.pivot(
    index='activation_cohort', 
    columns='month_offset', 
    values='retention_pct'
)

fig, ax = plt.subplots(figsize=(16, 10))

sns.heatmap(pivot_retention, annot=True, fmt='.0f', cmap='RdYlGn', 
            vmin=0, vmax=100, cbar_kws={'label': 'Retenção (%)'}, 
            ax=ax, linewidths=0.5, linecolor='white')

ax.set_xlabel('Meses Após Ativação', fontsize=12, fontweight='bold', color='#555')
ax.set_ylabel('Coorte de Ativação (com N)', fontsize=12, fontweight='bold', color='#555')
ax.set_title('Retenção por Coorte (Ajustada)\nAtivo = ≥2 txn OU volume >R$100 no mês', 
             fontsize=14, fontweight='bold', pad=20, color='#333')

ylabels_with_n = []
for cohort in pivot_retention.index:
    cohort_n = cohort_sizes[cohort_sizes['activation_cohort'] == cohort]['cohort_size'].values
    n = int(cohort_n[0]) if len(cohort_n) > 0 else 0
    ylabels_with_n.append(f"{pd.to_datetime(cohort).strftime('%Y-%m')} (n={n})")

ax.set_yticklabels(ylabels_with_n, rotation=0, fontsize=10)
ax.set_xticklabels(ax.get_xticklabels(), rotation=0, fontsize=10)

plt.tight_layout(rect=[0, 0.06, 1, 1])
add_footer(fig, '2025-06', '2026-02', 'monthly_activity_adjusted', 
           caveats='Criterio ajustado exclui testes logisticos | n = tamanho coorte M0')

retention_cohort.to_csv(OUTPUT_DIR / "viz6_cohort_retention_with_n.csv", index=False)
save_figure(fig, OUTPUT_DIR / "viz6_cohort_retention_heatmap_v3.png")
plt.close()

print("   OK Viz 6 salva")

print("\n" + "=" * 80)
print("BOARD V3 CONCLUIDO")
print("=" * 80)
print("\nNOVAS visualizacoes:")
print("  - viz_status_validation_heatmap.png (STATUS vs TRANSACOES)")
print("  - viz_pattern_vs_status_heatmap.png (PADROES vs STATUS)")
print("\nVisualizacoes COM N das coortes:")
print("  - viz1_tpv_monthly_v3.png")
print("  - viz4_cohort_tpv_heatmap_v3.png")
print("  - viz5_cohort_take_rate_heatmap_v3.png")
print("  - viz6_cohort_retention_heatmap_v3.png")
print("\n" + "=" * 80)
