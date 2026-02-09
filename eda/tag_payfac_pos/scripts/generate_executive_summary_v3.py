"""
Executive Summary V3 - Versão COMPLETA com Coortes

INCLUI:
1. Heatmap status × transações
2. Scorecards menores
3. Evolução temporal das inconsistências
4. Comparação de coortes (2ª txn vs ajustada)
5. HEATMAPS DE COORTE: Retenção (2 versões lado a lado)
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
import matplotlib.patches as mpatches
import matplotlib.ticker as mtick
import seaborn as sns
from matplotlib.gridspec import GridSpec

from scripts.plot_utils import setup_capim_theme, save_figure
from src.utils.snowflake_connection import run_query

OUTPUT_DIR = EDA_DIR / "plots" / "board_2026q1_activation_adjusted"

setup_capim_theme()

print("=" * 80)
print("GERANDO EXECUTIVE SUMMARY V3 - COM COORTES")
print("=" * 80)

# ---------------------------------------------------------------------------
# Buscar dados
# ---------------------------------------------------------------------------

print("\n1. Buscando dados do Snowflake...")

query = """
SELECT
    clinic_id,
    clinic_pos_status,
    payfac_n_transactions,
    transaction_pattern,
    first_pos_order_created_at
FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1
WHERE clinic_pos_status IS NOT NULL
"""

df = run_query(query)
df['month_created'] = pd.to_datetime(df['FIRST_POS_ORDER_CREATED_AT']).dt.to_period('M').dt.to_timestamp()

print(f"   OK {len(df):,} clinicas")

# ---------------------------------------------------------------------------
# Calcular métricas
# ---------------------------------------------------------------------------

print("\n2. Calculando metricas...")

df['txn_range'] = pd.cut(
    df['PAYFAC_N_TRANSACTIONS'].fillna(0),
    bins=[-1, 0, 3, 10, 1000],
    labels=['Sem txn', '1-3 txn', '4-10 txn', '>10 txn']
)

df['is_active_zero'] = (df['CLINIC_POS_STATUS'] == 'active') & (df['PAYFAC_N_TRANSACTIONS'].fillna(0) == 0)
df['is_sent_high'] = (df['CLINIC_POS_STATUS'].isin(['sent', 'delivered'])) & (df['PAYFAC_N_TRANSACTIONS'] > 10)

inconsistencies_by_month = df[df['month_created'].notna()].groupby('month_created').agg({
    'is_active_zero': 'sum',
    'is_sent_high': 'sum',
    'CLINIC_ID': 'count'
}).reset_index()
inconsistencies_by_month.columns = ['month', 'active_zero', 'sent_high', 'total']
inconsistencies_by_month['pct_inconsistent'] = 100 * (inconsistencies_by_month['active_zero'] + inconsistencies_by_month['sent_high']) / inconsistencies_by_month['total']

# KPIs
n_active_zero = df['is_active_zero'].sum()
n_sent_high = df['is_sent_high'].sum()
n_test_then_real = (df['TRANSACTION_PATTERN'] == 'TEST_THEN_REAL').sum()
pct_test_real = 100 * n_test_then_real / len(df)

print(f"   Inconsistencias: {n_active_zero + n_sent_high}")

# ---------------------------------------------------------------------------
# Carregar dados de coorte
# ---------------------------------------------------------------------------

print("\n3. Carregando dados de coorte...")

df_txn = pd.read_csv(OUTPUT_DIR / "transactions_filtered.csv")
df_txn['created_at'] = pd.to_datetime(df_txn['created_at'])
df_txn['month'] = pd.to_datetime(df_txn['month'])
df_txn['activation_month'] = pd.to_datetime(df_txn['activation_month'])

df_activity = pd.read_csv(OUTPUT_DIR / "monthly_activity_adjusted.csv")
df_activity['month'] = pd.to_datetime(df_activity['month'])

# Calcular ativação pela 2ª transação
df_txn_sorted = df_txn.sort_values(['capim_id', 'created_at'])
df_2nd_txn = df_txn_sorted.groupby('capim_id').nth(1).reset_index()
df_2nd_txn['activation_2nd'] = df_2nd_txn['month']

# Coortes ajustadas
cohort_sizes_adj = df_txn[['capim_id', 'activation_month']].drop_duplicates()
cohort_counts_adj = cohort_sizes_adj.groupby('activation_month').size().reset_index()
cohort_counts_adj.columns = ['month', 'count_adj']

cohort_counts_2nd = df_2nd_txn.groupby('activation_2nd').size().reset_index()
cohort_counts_2nd.columns = ['month', 'count_2nd']

cohorts_comparison = cohort_counts_2nd.merge(cohort_counts_adj, on='month', how='outer').fillna(0)
cohorts_comparison = cohorts_comparison.sort_values('month').tail(8)

# Retenção para ambos critérios
# 2ª transação
df_retention_2nd = df_2nd_txn[['capim_id', 'activation_2nd']].merge(
    df_activity[df_activity['is_active_adjusted']][['capim_id', 'month']],
    on='capim_id', how='left'
)
df_retention_2nd['month_offset'] = (
    (df_retention_2nd['month'].dt.year - df_retention_2nd['activation_2nd'].dt.year) * 12 +
    (df_retention_2nd['month'].dt.month - df_retention_2nd['activation_2nd'].dt.month)
)

retention_2nd = df_retention_2nd.groupby(['activation_2nd', 'month_offset']).agg({
    'capim_id': 'nunique'
}).reset_index()
retention_2nd.columns = ['cohort', 'offset', 'active']

cohort_sizes_2nd = df_retention_2nd.groupby('activation_2nd')['capim_id'].nunique().reset_index()
cohort_sizes_2nd.columns = ['cohort', 'size']

retention_2nd = retention_2nd.merge(cohort_sizes_2nd, on='cohort')
retention_2nd['retention_pct'] = 100 * retention_2nd['active'] / retention_2nd['size']

# Ajustada
df_retention_adj = df_txn[['capim_id', 'activation_month']].drop_duplicates().merge(
    df_activity[df_activity['is_active_adjusted']][['capim_id', 'month']],
    on='capim_id', how='left'
)
df_retention_adj['month_offset'] = (
    (df_retention_adj['month'].dt.year - df_retention_adj['activation_month'].dt.year) * 12 +
    (df_retention_adj['month'].dt.month - df_retention_adj['activation_month'].dt.month)
)

retention_adj = df_retention_adj.groupby(['activation_month', 'month_offset']).agg({
    'capim_id': 'nunique'
}).reset_index()
retention_adj.columns = ['cohort', 'offset', 'active']

cohort_sizes_adj_full = df_retention_adj.groupby('activation_month')['capim_id'].nunique().reset_index()
cohort_sizes_adj_full.columns = ['cohort', 'size']

retention_adj = retention_adj.merge(cohort_sizes_adj_full, on='cohort')
retention_adj['retention_pct'] = 100 * retention_adj['active'] / retention_adj['size']

print(f"   Coortes processadas")

# ---------------------------------------------------------------------------
# Criar figura - LAYOUT EXTENDIDO
# ---------------------------------------------------------------------------

print("\n4. Criando visualizacao...")

fig = plt.figure(figsize=(24, 18))
gs = GridSpec(6, 4, figure=fig, hspace=0.5, wspace=0.4,
              left=0.05, right=0.97, top=0.95, bottom=0.05)

# ---------------------------------------------------------------------------
# ROW 0-1: HEATMAP + SCORECARDS
# ---------------------------------------------------------------------------

# Heatmap (top left)
ax_main = fig.add_subplot(gs[0:2, 0:2])

crosstab = pd.crosstab(df['CLINIC_POS_STATUS'], df['txn_range'])
crosstab = crosstab[['Sem txn', '1-3 txn', '4-10 txn', '>10 txn']]

sns.heatmap(crosstab, annot=True, fmt='.0f', cmap='YlOrRd',
            cbar_kws={'label': 'N Clínicas'}, ax=ax_main,
            linewidths=1.5, linecolor='white', annot_kws={'fontsize': 7})

ax_main.set_xlabel('Faixa de Transações', fontsize=10, fontweight='bold')
ax_main.set_ylabel('Status', fontsize=10, fontweight='bold')
ax_main.set_title('Status × Transações', fontsize=11, fontweight='bold', pad=8)
ax_main.set_xticklabels(ax_main.get_xticklabels(), rotation=0, fontsize=8)
ax_main.set_yticklabels(ax_main.get_yticklabels(), rotation=0, fontsize=8)

# Scorecards COMPACTOS (top right, 4 cards)
scorecards = [
    (gs[0, 2], n_active_zero, '"active"\n0 txn', '#e74c3c', '#ffe6e6'),
    (gs[0, 3], n_sent_high, '"sent/del"\n>10 txn', '#e67e22', '#fff3e6'),
    (gs[1, 2], n_active_zero + n_sent_high, 'Total\ninconsist.', '#9b59b6', '#f4ecf7'),
    (gs[1, 3], pct_test_real, f'{pct_test_real:.0f}%\nTest→Real', '#27ae60', '#e8f8f5'),
]

for pos, value, label, edge_color, bg_color in scorecards:
    ax = fig.add_subplot(pos)
    ax.axis('off')
    
    # Valor principal
    display_val = f'{int(value)}' if value >= 1 else f'{value:.0f}%'
    ax.text(0.5, 0.6, display_val,
            ha='center', va='center', fontsize=28, fontweight='bold', color=edge_color)
    ax.text(0.5, 0.3, label,
            ha='center', va='center', fontsize=8, color='#555')
    
    rect = mpatches.FancyBboxPatch((0.12, 0.12), 0.76, 0.76,
                                    boxstyle='round,pad=0.02',
                                    edgecolor=edge_color, facecolor=bg_color,
                                    linewidth=1.8, transform=ax.transAxes)
    ax.add_patch(rect)

# ---------------------------------------------------------------------------
# ROW 2: EVOLUÇÃO TEMPORAL (left) + COMPARAÇÃO COORTES (right)
# ---------------------------------------------------------------------------

# Evolução temporal
ax_temporal = fig.add_subplot(gs[2, 0:2])

ax_temporal.plot(inconsistencies_by_month['month'],
                inconsistencies_by_month['pct_inconsistent'],
                'o-', linewidth=2.5, markersize=6, color='#e74c3c',
                markeredgecolor='white', markeredgewidth=1.5)

ax_temporal.fill_between(inconsistencies_by_month['month'],
                         0, inconsistencies_by_month['pct_inconsistent'],
                         alpha=0.15, color='#e74c3c')

ax_temporal.set_xlabel('Mês de Criação (POS Order)', fontsize=10, fontweight='bold')
ax_temporal.set_ylabel('% Inconsistências', fontsize=10, fontweight='bold')
ax_temporal.set_title('Evolução Temporal das Inconsistências', fontsize=11, fontweight='bold', pad=8)
ax_temporal.yaxis.set_major_formatter(mtick.FuncFormatter(lambda x, p: f'{x:.0f}%'))
ax_temporal.grid(axis='y', alpha=0.2, linestyle='--')
ax_temporal.spines['top'].set_visible(False)
ax_temporal.spines['right'].set_visible(False)

# Comparação coortes
ax_cohorts_comp = fig.add_subplot(gs[2, 2:4])

x = range(len(cohorts_comparison))
width = 0.35

bars1 = ax_cohorts_comp.bar([i - width/2 for i in x], cohorts_comparison['count_2nd'],
                            width, label='2ª Transação', color='#95a5a6', alpha=0.7)
bars2 = ax_cohorts_comp.bar([i + width/2 for i in x], cohorts_comparison['count_adj'],
                            width, label='Ativação Ajustada', color='#3498db', alpha=0.85)

ax_cohorts_comp.set_xticks(x)
ax_cohorts_comp.set_xticklabels([m.strftime('%Y-%m') for m in cohorts_comparison['month']],
                                rotation=45, ha='right', fontsize=7)
ax_cohorts_comp.set_xlabel('Mês de Ativação', fontsize=10, fontweight='bold')
ax_cohorts_comp.set_ylabel('N Clínicas Ativadas', fontsize=10, fontweight='bold')
ax_cohorts_comp.set_title('Comparação: Critérios de Ativação', fontsize=11, fontweight='bold', pad=8)
ax_cohorts_comp.legend(fontsize=8, loc='upper left')
ax_cohorts_comp.grid(axis='y', alpha=0.2, linestyle='--')
ax_cohorts_comp.spines['top'].set_visible(False)
ax_cohorts_comp.spines['right'].set_visible(False)

# ---------------------------------------------------------------------------
# ROW 3-5: HEATMAPS DE RETENÇÃO (lado a lado)
# ---------------------------------------------------------------------------

# Pivot 2ª transação (últimas 6 coortes)
pivot_2nd = retention_2nd.pivot(index='cohort', columns='offset', values='retention_pct')
pivot_2nd = pivot_2nd.sort_index().tail(6)

# Pivot ajustada (últimas 6 coortes)
pivot_adj = retention_adj.pivot(index='cohort', columns='offset', values='retention_pct')
pivot_adj = pivot_adj.sort_index().tail(6)

# Heatmap 1: 2ª transação
ax_ret1 = fig.add_subplot(gs[3:6, 0:2])

sns.heatmap(pivot_2nd, annot=True, fmt='.0f', cmap='RdYlGn',
            vmin=0, vmax=100, cbar_kws={'label': 'Retenção (%)'}, ax=ax_ret1,
            linewidths=0.5, linecolor='white', annot_kws={'fontsize': 7})

ax_ret1.set_xlabel('Meses Após Ativação', fontsize=10, fontweight='bold')
ax_ret1.set_ylabel('Coorte (com N)', fontsize=10, fontweight='bold')
ax_ret1.set_title('Retenção: Critério 2ª Transação', fontsize=11, fontweight='bold', pad=8)

# Y-labels com N
ylabels_2nd = []
for cohort in pivot_2nd.index:
    n = cohort_sizes_2nd[cohort_sizes_2nd['cohort'] == cohort]['size'].values
    n_val = int(n[0]) if len(n) > 0 else 0
    ylabels_2nd.append(f"{pd.to_datetime(cohort).strftime('%Y-%m')} (n={n_val})")

ax_ret1.set_yticklabels(ylabels_2nd, rotation=0, fontsize=8)
ax_ret1.set_xticklabels(ax_ret1.get_xticklabels(), rotation=0, fontsize=8)

# Heatmap 2: Ajustada
ax_ret2 = fig.add_subplot(gs[3:6, 2:4])

sns.heatmap(pivot_adj, annot=True, fmt='.0f', cmap='RdYlGn',
            vmin=0, vmax=100, cbar_kws={'label': 'Retenção (%)'}, ax=ax_ret2,
            linewidths=0.5, linecolor='white', annot_kws={'fontsize': 7})

ax_ret2.set_xlabel('Meses Após Ativação', fontsize=10, fontweight='bold')
ax_ret2.set_ylabel('Coorte (com N)', fontsize=10, fontweight='bold')
ax_ret2.set_title('Retenção: Critério Ajustado (2ª txn >R$100 ou 3ª txn)', 
                  fontsize=11, fontweight='bold', pad=8)

ylabels_adj = []
for cohort in pivot_adj.index:
    n = cohort_sizes_adj_full[cohort_sizes_adj_full['cohort'] == cohort]['size'].values
    n_val = int(n[0]) if len(n) > 0 else 0
    ylabels_adj.append(f"{pd.to_datetime(cohort).strftime('%Y-%m')} (n={n_val})")

ax_ret2.set_yticklabels(ylabels_adj, rotation=0, fontsize=8)
ax_ret2.set_xticklabels(ax_ret2.get_xticklabels(), rotation=0, fontsize=8)

# ---------------------------------------------------------------------------
# Título e footer
# ---------------------------------------------------------------------------

fig.suptitle('Executive Summary: Validação Status × Comparação de Critérios de Ativação',
             fontsize=15, fontweight='bold', y=0.975)

fig.text(0.5, 0.01,
         'Period: 2025-06 → 2026-02 | Source: CAPIM_POS_ENHANCED_V1 + transactions_filtered | Análise: 2026-02-06',
         ha='center', fontsize=8, style='italic', color='0.4')

# ---------------------------------------------------------------------------
# Salvar
# ---------------------------------------------------------------------------

save_figure(fig, OUTPUT_DIR / "executive_summary_complete_v3.png")
plt.close()

print("\n" + "=" * 80)
print("EXECUTIVE SUMMARY V3 CRIADO!")
print("=" * 80)
print("\nComponentes:")
print("  - Heatmap status x transacoes")
print("  - 4 scorecards compactos")
print("  - Evolucao temporal inconsistencias")
print("  - Comparacao de coortes (barras)")
print("  - 2 heatmaps de retencao (2a txn vs ajustada)")
print("\n" + "=" * 80)
