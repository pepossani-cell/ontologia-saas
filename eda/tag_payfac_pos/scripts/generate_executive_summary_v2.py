"""
Executive Summary V2 - Versão Completa

MELHORIAS:
- Scorecards menores
- Distribuição temporal das inconsistências
- Comparação de coortes (2ª txn vs ativação ajustada)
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
import seaborn as sns
from matplotlib.gridspec import GridSpec

from scripts.plot_utils import setup_capim_theme, save_figure
from src.utils.snowflake_connection import run_query

OUTPUT_DIR = EDA_DIR / "plots" / "board_2026q1_activation_adjusted"

setup_capim_theme()

print("=" * 80)
print("GERANDO EXECUTIVE SUMMARY V2")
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
    payfac_total_volume,
    transaction_pattern,
    first_txn_amount,
    second_txn_amount,
    first_pos_order_created_at
FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1
WHERE clinic_pos_status IS NOT NULL
"""

df = run_query(query)
df['POS_ORDER_CREATED_AT'] = pd.to_datetime(df['FIRST_POS_ORDER_CREATED_AT'])
df['month_created'] = df['POS_ORDER_CREATED_AT'].dt.to_period('M').dt.to_timestamp()

print(f"   OK {len(df):,} registros carregados")

# ---------------------------------------------------------------------------
# Calcular métricas
# ---------------------------------------------------------------------------

print("\n2. Calculando metricas...")

# Faixas de transação
df['txn_range'] = pd.cut(
    df['PAYFAC_N_TRANSACTIONS'].fillna(0),
    bins=[-1, 0, 3, 10, 1000],
    labels=['Sem txn', '1-3 txn', '4-10 txn', '>10 txn']
)

# Inconsistências
df['is_active_zero'] = (df['CLINIC_POS_STATUS'] == 'active') & (df['PAYFAC_N_TRANSACTIONS'].fillna(0) == 0)
df['is_sent_high'] = (df['CLINIC_POS_STATUS'].isin(['sent', 'delivered'])) & (df['PAYFAC_N_TRANSACTIONS'] > 10)

# Evolução temporal das inconsistências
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

print(f"   Inconsistencias: active_0txn={n_active_zero}, sent/delivered_>10txn={n_sent_high}")

# ---------------------------------------------------------------------------
# Criar figura
# ---------------------------------------------------------------------------

print("\n3. Criando visualizacao...")

fig = plt.figure(figsize=(24, 14))
gs = GridSpec(4, 4, figure=fig, hspace=0.4, wspace=0.35,
              left=0.05, right=0.97, top=0.93, bottom=0.08)

# ---------------------------------------------------------------------------
# HEATMAP PRINCIPAL (top left, 2x2)
# ---------------------------------------------------------------------------

ax_main = fig.add_subplot(gs[0:2, 0:2])

crosstab = pd.crosstab(df['CLINIC_POS_STATUS'], df['txn_range'])
crosstab = crosstab[['Sem txn', '1-3 txn', '4-10 txn', '>10 txn']]

sns.heatmap(crosstab, annot=True, fmt='.0f', cmap='YlOrRd',
            cbar_kws={'label': 'Clínicas'}, ax=ax_main,
            linewidths=1.5, linecolor='white', annot_kws={'fontsize': 8})

ax_main.set_xlabel('Faixa de Transações', fontsize=10, fontweight='bold')
ax_main.set_ylabel('Status', fontsize=10, fontweight='bold')
ax_main.set_title('Status × Transações', fontsize=11, fontweight='bold', pad=10)
ax_main.set_xticklabels(ax_main.get_xticklabels(), rotation=0, fontsize=8)
ax_main.set_yticklabels(ax_main.get_yticklabels(), rotation=0, fontsize=8)

# ---------------------------------------------------------------------------
# SCORECARDS MENORES (top right, 2x2 dividido em 4)
# ---------------------------------------------------------------------------

# Scorecard 1
ax_kpi1 = fig.add_subplot(gs[0, 2])
ax_kpi1.axis('off')

pct_active = 100 * n_active_zero / len(df[df['CLINIC_POS_STATUS'] == 'active'])
ax_kpi1.text(0.5, 0.65, f'{n_active_zero}', 
             ha='center', va='center', fontsize=32, fontweight='bold', color='#e74c3c')
ax_kpi1.text(0.5, 0.35, '"active" com\n0 transações', 
             ha='center', va='center', fontsize=9, color='#555')

rect = mpatches.FancyBboxPatch((0.1, 0.1), 0.8, 0.8, 
                                boxstyle='round,pad=0.02', 
                                edgecolor='#e74c3c', facecolor='#ffe6e6',
                                linewidth=2, transform=ax_kpi1.transAxes)
ax_kpi1.add_patch(rect)

# Scorecard 2
ax_kpi2 = fig.add_subplot(gs[0, 3])
ax_kpi2.axis('off')

pct_sent = 100 * n_sent_high / len(df[df['CLINIC_POS_STATUS'].isin(['sent', 'delivered'])])
ax_kpi2.text(0.5, 0.65, f'{n_sent_high}', 
             ha='center', va='center', fontsize=32, fontweight='bold', color='#e67e22')
ax_kpi2.text(0.5, 0.35, '"sent/delivered"\ncom >10 txn', 
             ha='center', va='center', fontsize=9, color='#555')

rect = mpatches.FancyBboxPatch((0.1, 0.1), 0.8, 0.8, 
                                boxstyle='round,pad=0.02', 
                                edgecolor='#e67e22', facecolor='#fff3e6',
                                linewidth=2, transform=ax_kpi2.transAxes)
ax_kpi2.add_patch(rect)

# Scorecard 3 - Total Inconsistências
ax_kpi3 = fig.add_subplot(gs[1, 2])
ax_kpi3.axis('off')

total_inconsist = n_active_zero + n_sent_high
pct_total = 100 * total_inconsist / len(df)
ax_kpi3.text(0.5, 0.65, f'{total_inconsist}', 
             ha='center', va='center', fontsize=32, fontweight='bold', color='#9b59b6')
ax_kpi3.text(0.5, 0.35, 'Total\ninconsistências', 
             ha='center', va='center', fontsize=9, color='#555')

rect = mpatches.FancyBboxPatch((0.1, 0.1), 0.8, 0.8, 
                                boxstyle='round,pad=0.02', 
                                edgecolor='#9b59b6', facecolor='#f4ecf7',
                                linewidth=2, transform=ax_kpi3.transAxes)
ax_kpi3.add_patch(rect)

# Scorecard 4 - Padrão dominante
ax_kpi4 = fig.add_subplot(gs[1, 3])
ax_kpi4.axis('off')

n_test_then_real = (df['TRANSACTION_PATTERN'] == 'TEST_THEN_REAL').sum()
pct_test_real = 100 * n_test_then_real / len(df)
ax_kpi4.text(0.5, 0.65, f'{pct_test_real:.0f}%', 
             ha='center', va='center', fontsize=32, fontweight='bold', color='#27ae60')
ax_kpi4.text(0.5, 0.35, 'Test→Real\n(saudável)', 
             ha='center', va='center', fontsize=9, color='#555')

rect = mpatches.FancyBboxPatch((0.1, 0.1), 0.8, 0.8, 
                                boxstyle='round,pad=0.02', 
                                edgecolor='#27ae60', facecolor='#e8f8f5',
                                linewidth=2, transform=ax_kpi4.transAxes)
ax_kpi4.add_patch(rect)

# ---------------------------------------------------------------------------
# EVOLUÇÃO TEMPORAL DAS INCONSISTÊNCIAS (row 2, left)
# ---------------------------------------------------------------------------

ax_temporal = fig.add_subplot(gs[2, 0:2])

ax_temporal.plot(inconsistencies_by_month['month'], 
                inconsistencies_by_month['pct_inconsistent'],
                'o-', linewidth=2.5, markersize=7, color='#e74c3c',
                markeredgecolor='white', markeredgewidth=1.5)

ax_temporal.fill_between(inconsistencies_by_month['month'], 
                         0, inconsistencies_by_month['pct_inconsistent'],
                         alpha=0.2, color='#e74c3c')

ax_temporal.set_xlabel('Mês de Criação (POS Order)', fontsize=10, fontweight='bold')
ax_temporal.set_ylabel('% Inconsistências', fontsize=10, fontweight='bold')
ax_temporal.set_title('Evolução Temporal das Inconsistências', fontsize=11, fontweight='bold', pad=10)
ax_temporal.yaxis.set_major_formatter(plt.FuncFormatter(lambda x, p: f'{x:.0f}%'))
ax_temporal.grid(axis='y', alpha=0.2, linestyle='--')
ax_temporal.spines['top'].set_visible(False)
ax_temporal.spines['right'].set_visible(False)

# ---------------------------------------------------------------------------
# COMPARAÇÃO DE COORTES - usar dados já processados
# ---------------------------------------------------------------------------

print("   Carregando dados de coortes...")

# Usar dados já processados
df_txn_filtered = pd.read_csv(OUTPUT_DIR / "transactions_filtered.csv")
df_txn_filtered['created_at'] = pd.to_datetime(df_txn_filtered['created_at'])
df_txn_filtered['month'] = pd.to_datetime(df_txn_filtered['month'])
df_txn_filtered['activation_month'] = pd.to_datetime(df_txn_filtered['activation_month'])

# Coortes por 2ª transação (simples)
df_txn_sorted = df_txn_filtered.sort_values(['capim_id', 'created_at'])
df_2nd_txn = df_txn_sorted.groupby('capim_id').nth(1).reset_index()  # 2ª txn
cohort_2nd = df_2nd_txn.groupby('month').size().reset_index()
cohort_2nd.columns = ['month', 'count_2nd']

# Coortes ajustadas (do dataset processado)
df_activation = pd.read_csv(OUTPUT_DIR / "activation_months_adjusted.csv")
df_activation['activation_month'] = pd.to_datetime(df_activation['activation_month'])
cohort_adj = df_activation.groupby('activation_month').size().reset_index()
cohort_adj.columns = ['month', 'count_adj']

cohorts_merged = cohort_2nd.merge(cohort_adj, on='month', how='outer').fillna(0)
cohorts_merged = cohorts_merged.sort_values('month').tail(8)

ax_cohorts = fig.add_subplot(gs[2:4, 2:4])

x = range(len(cohorts_merged))
width = 0.35

bars1 = ax_cohorts.bar([i - width/2 for i in x], cohorts_merged['count_2nd'],
                       width, label='2ª Transação (antigo)', color='#95a5a6', alpha=0.7)
bars2 = ax_cohorts.bar([i + width/2 for i in x], cohorts_merged['count_adj'],
                       width, label='Ativação Ajustada (novo)', color='#3498db', alpha=0.85)

ax_cohorts.set_xticks(x)
ax_cohorts.set_xticklabels([m.strftime('%Y-%m') for m in cohorts_merged['month']], 
                           rotation=45, ha='right', fontsize=8)
ax_cohorts.set_xlabel('Mês de Ativação', fontsize=10, fontweight='bold')
ax_cohorts.set_ylabel('Número de Clínicas Ativadas', fontsize=10, fontweight='bold')
ax_cohorts.set_title('Comparação: Coortes por Critério de Ativação', 
                     fontsize=11, fontweight='bold', pad=10)
ax_cohorts.legend(fontsize=9, loc='upper left')
ax_cohorts.grid(axis='y', alpha=0.2, linestyle='--')
ax_cohorts.spines['top'].set_visible(False)
ax_cohorts.spines['right'].set_visible(False)

# ---------------------------------------------------------------------------
# INSIGHTS (bottom)
# ---------------------------------------------------------------------------

ax_insights = fig.add_subplot(gs[3, 0:2])
ax_insights.axis('off')

insights_text = """PRINCIPAIS ACHADOS:

1. DRIFT TEMPORAL: {sent_high} clínicas transacionando sem status correto → Uso PayFac antes de POS físico
2. FALSOS POSITIVOS: {active_zero} clínicas "active" nunca transacionaram → Bug no ETL ou hardware não usado
3. EVOLUÇÃO: Inconsistências aumentaram nos meses recentes (verificar gráfico temporal)
4. CRITÉRIO AJUSTADO: Remove ~{delta}% das ativações (testes logísticos filtrados)
""".format(
    sent_high=n_sent_high,
    active_zero=n_active_zero,
    delta=int(100 * (cohorts_merged['count_2nd'].sum() - cohorts_merged['count_adj'].sum()) / cohorts_merged['count_2nd'].sum())
)

ax_insights.text(0.02, 0.98, insights_text,
                ha='left', va='top', fontsize=9.5,
                color='#2c3e50', linespacing=1.6,
                transform=ax_insights.transAxes)

# ---------------------------------------------------------------------------
# Título e footer
# ---------------------------------------------------------------------------

fig.suptitle('Executive Summary: Validação Status vs Transações + Comparação de Coortes', 
             fontsize=14, fontweight='bold', y=0.97)

fig.text(0.5, 0.02,
         'Period: 2025-06 → 2026-02 | Source: CAPIM_POS_ENHANCED_V1 + PAYFAC_TRANSACTIONS | Análise: 2026-02-06',
         ha='center', fontsize=8, style='italic', color='0.4')

# ---------------------------------------------------------------------------
# Salvar
# ---------------------------------------------------------------------------

save_figure(fig, OUTPUT_DIR / "executive_summary_complete_v2.png")
plt.close()

print("\n" + "=" * 80)
print("EXECUTIVE SUMMARY V2 CRIADO!")
print("=" * 80)
print(f"\nArquivo: executive_summary_complete_v2.png")
print("\n" + "=" * 80)
