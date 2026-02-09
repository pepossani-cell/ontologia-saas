"""
Insights V3 - FINAL com Melhorias

MELHORIAS V3:
1. Explicitar N em todos os gráficos
2. Adicionar análise de erros/inconsistências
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

COLORS = {
    'test': '#FFB3C1',
    'test_real': '#FFD4A3',
    'real': '#A8E6CF',
    'none': '#E8E8E8',
    'other': '#B4E7CE',
}

print("=" * 80)
print("INSIGHTS V3 - FINAL")
print("=" * 80)

# ---------------------------------------------------------------------------
# Viz 1: Distribuição de Padrões (COM N TOTAL)
# ---------------------------------------------------------------------------

print("\n1. Gerando Viz 1: Distribuicao de padroes (com n)...")

query_patterns = """
SELECT
    transaction_pattern,
    COUNT(*) AS n_clinics,
    AVG(payfac_n_transactions) AS avg_n_txn,
    AVG(payfac_total_volume) AS avg_volume
FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1
WHERE transaction_pattern IS NOT NULL
GROUP BY 1
ORDER BY n_clinics DESC
"""

df_patterns = run_query(query_patterns)
n_total_patterns = df_patterns['N_CLINICS'].sum()

df_plot = df_patterns.sort_values('N_CLINICS', ascending=True)

color_map = {
    'TEST_PATTERN_1X_LOW': COLORS['test'],
    'TEST_PATTERN_2X_LOW': COLORS['test'],
    'TEST_PATTERN_3X_LOW': COLORS['test'],
    'TEST_THEN_REAL': COLORS['test_real'],
    'REAL_FROM_START': COLORS['real'],
    'NO_TRANSACTIONS': COLORS['none'],
}

colors = [color_map.get(p, COLORS['other']) for p in df_plot['TRANSACTION_PATTERN']]

fig, ax = plt.subplots(figsize=(14, 9))

bars = ax.barh(range(len(df_plot)), df_plot['N_CLINICS'], color=colors, alpha=0.85, 
               edgecolor='white', linewidth=1)
ax.set_yticks(range(len(df_plot)))
ax.set_yticklabels(df_plot['TRANSACTION_PATTERN'], fontsize=11)
ax.set_xlabel('Número de Clínicas', fontsize=12, fontweight='bold', color='#555')
ax.set_title(f'Distribuição de Padrões de Transação\n(Primeiras 3 Transações PayFac) | N total = {n_total_patterns:,} clínicas', 
             fontsize=14, fontweight='bold', pad=20, color='#333')

for i, (val, pct) in enumerate(zip(df_plot['N_CLINICS'], 
                                     100 * df_plot['N_CLINICS'] / n_total_patterns)):
    ax.text(val + df_plot['N_CLINICS'].max()*0.02, i, f'{int(val):,} ({pct:.1f}%)', 
            va='center', fontsize=10, fontweight='bold', color='#333')

from matplotlib.patches import Patch
legend_elements = [
    Patch(facecolor=COLORS['test'], label='Apenas Testes (test-only)', alpha=0.85),
    Patch(facecolor=COLORS['test_real'], label='Teste → Real (dominante)', alpha=0.85),
    Patch(facecolor=COLORS['real'], label='Real desde início', alpha=0.85),
    Patch(facecolor=COLORS['none'], label='Sem transações', alpha=0.85),
]
ax.legend(handles=legend_elements, loc='lower right', fontsize=10, framealpha=0.95, 
          edgecolor='gray', fancybox=True)

ax.grid(axis='x', alpha=0.2, linestyle='--', color='gray')
ax.spines['top'].set_visible(False)
ax.spines['right'].set_visible(False)
ax.set_xlim(0, df_plot['N_CLINICS'].max() * 1.18)

plt.tight_layout(rect=[0, 0.08, 1, 1])
add_footer(fig, '2022-02', '2026-02', 'CAPIM_POS_ENHANCED_V1', 
           caveats='Analise: Investigacao Testes Logisticos 2026-02-06')

df_patterns.to_csv(OUTPUT_DIR / "viz_test_insights_1_pattern_with_n.csv", index=False)
save_figure(fig, OUTPUT_DIR / "viz_test_insights_1_pattern_distribution_v3.png")
plt.close()

print("   OK Viz 1 salva")

# ---------------------------------------------------------------------------
# Viz 2: Primeira Transação (COM N e INSIGHTS)
# ---------------------------------------------------------------------------

print("\n2. Gerando Viz 2: Distribuicao primeira transacao (com n)...")

query_first_txn = """
SELECT first_txn_amount
FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1
WHERE first_txn_amount IS NOT NULL
  AND first_txn_amount > 0
  AND transaction_pattern NOT IN ('NO_TRANSACTIONS')
"""

df_first_txn = run_query(query_first_txn)
n_total_first = len(df_first_txn)

fig, ax = plt.subplots(figsize=(14, 8))

bins = np.arange(0, 1000, 10)
ax.hist(df_first_txn['FIRST_TXN_AMOUNT'], bins=bins, color=COLORS['test_real'], 
        alpha=0.75, edgecolor='white', linewidth=0.3)

ax.set_xlabel('Valor da Primeira Transação (R$)', fontsize=12, fontweight='bold', color='#555')
ax.set_ylabel('Número de Clínicas', fontsize=12, fontweight='bold', color='#555')
ax.set_title(f'Distribuição do Valor da Primeira Transação\n(Eixo Linear) | N total = {n_total_first:,} clínicas com txn', 
             fontsize=14, fontweight='bold', pad=20, color='#333')

ax.axvline(1, color='#E74C3C', linestyle='--', linewidth=2, label='R$ 1 (teste típico)')
ax.axvline(10, color='#F39C12', linestyle='--', linewidth=2, label='R$ 10 (limite teste)')
ax.axvline(100, color='#27AE60', linestyle='--', linewidth=2, label='R$ 100 (real)')

median_val = df_first_txn['FIRST_TXN_AMOUNT'].median()
mean_val = df_first_txn['FIRST_TXN_AMOUNT'].mean()
below_1 = (df_first_txn['FIRST_TXN_AMOUNT'] <= 1).sum()
below_10 = (df_first_txn['FIRST_TXN_AMOUNT'] < 10).sum()
above_100 = (df_first_txn['FIRST_TXN_AMOUNT'] >= 100).sum()

pct_below_1 = 100 * below_1 / n_total_first
pct_below_10 = 100 * below_10 / n_total_first
pct_above_100 = 100 * above_100 / n_total_first

textstr = f'Mediana: R$ {median_val:.2f}\nMédia: R$ {mean_val:.2f}\n\n≤R$ 1: {below_1:,} ({pct_below_1:.1f}%)\n<R$ 10: {below_10:,} ({pct_below_10:.1f}%)\n≥R$ 100: {above_100:,} ({pct_above_100:.1f}%)'
ax.text(0.98, 0.97, textstr, transform=ax.transAxes, fontsize=10,
        verticalalignment='top', horizontalalignment='right',
        bbox=dict(boxstyle='round,pad=0.6', facecolor='white', edgecolor='gray', linewidth=1.5, alpha=0.95))

ax.legend(fontsize=10, loc='upper right', bbox_to_anchor=(0.98, 0.65), framealpha=0.95)
ax.grid(axis='y', alpha=0.2, linestyle='--', color='gray')
ax.spines['top'].set_visible(False)
ax.spines['right'].set_visible(False)
ax.set_xlim(0, 500)

plt.tight_layout(rect=[0, 0.08, 1, 1])
add_footer(fig, '2025-06', '2026-02', 'CAPIM_POS_ENHANCED_V1',
           caveats='50% das clinicas comecam com <=R$ 1 (testes logisticos)')

save_figure(fig, OUTPUT_DIR / "viz_test_insights_2_first_txn_distribution_v3.png")
plt.close()

print("   OK Viz 2 salva")

# ---------------------------------------------------------------------------
# Viz 3: Impacto Comparativo (COM N)
# ---------------------------------------------------------------------------

print("\n3. Gerando Viz 3: Impacto comparativo (com n)...")

df_comparison = pd.read_csv(OUTPUT_DIR / "viz8_active_clinics_comparison_v2.csv")
df_comparison['month'] = pd.to_datetime(df_comparison['month'])
df_comparison['delta'] = df_comparison['active_clinics_old'] - df_comparison['active_clinics_adjusted']
df_comparison['delta_pct'] = 100 * df_comparison['delta'] / df_comparison['active_clinics_old']

fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(16, 11))

months_str = [m.strftime('%Y-%m') for m in df_comparison['month']]

# Panel 1: Evolução com N
ax1.plot(months_str, df_comparison['active_clinics_old'], 
         'o-', linewidth=3, markersize=9, color=COLORS['none'], 
         label='Antes (≥1 txn)', alpha=0.7, markeredgecolor='white', markeredgewidth=1.5)
ax1.plot(months_str, df_comparison['active_clinics_adjusted'], 
         'o-', linewidth=3, markersize=9, color=COLORS['real'], 
         label='Depois (ajustado)', markeredgecolor='white', markeredgewidth=1.5)

ax1.fill_between(range(len(months_str)), 
                  df_comparison['active_clinics_adjusted'], 
                  df_comparison['active_clinics_old'], 
                  color=COLORS['test'], alpha=0.3, label='Test-only removidas')

# Anotar N no último mês
last_idx = len(df_comparison) - 1
last_old = int(df_comparison.iloc[last_idx]['active_clinics_old'])
last_new = int(df_comparison.iloc[last_idx]['active_clinics_adjusted'])
last_delta = int(df_comparison.iloc[last_idx]['delta'])

ax1.text(last_idx, last_old + 30, f'n={last_old}', ha='center', fontsize=9, 
         color=COLORS['none'], fontweight='bold')
ax1.text(last_idx, last_new - 30, f'n={last_new}', ha='center', fontsize=9, 
         color=COLORS['real'], fontweight='bold')

ax1.set_xlabel('Mês', fontsize=12, fontweight='bold', color='#555')
ax1.set_ylabel('Número de Clínicas Ativas', fontsize=12, fontweight='bold', color='#555')
ax1.set_title('Impacto do Ajuste: Clínicas Ativas Mês a Mês', 
              fontsize=13, fontweight='bold', pad=15, color='#333')
ax1.set_xticklabels(months_str, rotation=45, ha='right', fontsize=10)
ax1.legend(fontsize=11, loc='upper left', framealpha=0.95)
ax1.grid(axis='y', alpha=0.2, linestyle='--', color='gray')
ax1.spines['top'].set_visible(False)
ax1.spines['right'].set_visible(False)

# Panel 2: Delta com N removido
ax2.bar(months_str, df_comparison['delta'], color=COLORS['test'], alpha=0.75, 
        edgecolor='white', linewidth=1, label='N removido')
ax2.axhline(df_comparison['delta'].mean(), color='#555', 
            linestyle='--', linewidth=2, label=f'Média: {df_comparison["delta"].mean():.1f} clinicas')

# Anotar último valor
ax2.text(last_idx, last_delta + 1, f'n={last_delta}', ha='center', va='bottom',
         fontsize=10, fontweight='bold', color=COLORS['test'])

ax2.set_xlabel('Mês', fontsize=12, fontweight='bold', color='#555')
ax2.set_ylabel('N Clínicas Removidas', fontsize=12, fontweight='bold', color='#555')
ax2.set_title('Clínicas Test-Only Removidas por Mês', fontsize=13, fontweight='bold', pad=15, color='#333')
ax2.set_xticklabels(months_str, rotation=45, ha='right', fontsize=10)
ax2.legend(fontsize=11, framealpha=0.95)
ax2.grid(axis='y', alpha=0.2, linestyle='--', color='gray')
ax2.spines['top'].set_visible(False)
ax2.spines['right'].set_visible(False)

plt.suptitle('Impacto dos Ajustes de Ativação\nFiltro: ≤3 txn e <R$30 | Ativo: ≥2 txn OU >R$100', 
             fontsize=15, fontweight='bold', y=0.995)

plt.tight_layout(rect=[0, 0.05, 1, 0.98])

add_footer(fig, '2025-06', '2026-02', 'payment_allocations.csv',
           caveats='Ajustes removem testes logisticos e refinam criterio de ativacao')

save_figure(fig, OUTPUT_DIR / "viz_impact_comparison_before_after_v3.png")
plt.close()

print("   OK Viz 3 salva")

# ---------------------------------------------------------------------------
# Viz 4: Revenue e Take Rate (COM N)
# ---------------------------------------------------------------------------

print("\n4. Gerando Viz 4 e 5: Revenue e Take Rate mensais (com n)...")

df_txn = pd.read_csv(OUTPUT_DIR / "transactions_filtered.csv")
df_txn['month'] = pd.to_datetime(df_txn['month'])

revenue_monthly = df_txn.groupby('month').agg({
    'fee_amount_brl': 'sum',
    'transaction_amount_brl': 'sum',
    'capim_id': 'nunique'
}).reset_index()
revenue_monthly.columns = ['month', 'revenue', 'tpv', 'n_clinics']
revenue_monthly['take_rate_pct'] = 100 * revenue_monthly['revenue'] / revenue_monthly['tpv']

# Viz 4: Revenue
fig, ax = plt.subplots(figsize=(14, 7))

bars = ax.bar(revenue_monthly['month'], revenue_monthly['revenue'], 
              color=COLORS['other'], alpha=0.85, width=20, edgecolor='white', linewidth=0.5)

ax.set_xlabel('Mês', fontsize=12, fontweight='bold', color='#555')
ax.set_ylabel('Revenue (R$)', fontsize=12, fontweight='bold', color='#555')

n_total = df_txn['capim_id'].nunique()
ax.set_title(f'Revenue Total Mês a Mês (Ajustado)\nTaxas de Pagamento | N total = {n_total:,} clínicas', 
             fontsize=14, fontweight='bold', pad=20, color='#333')

ax.yaxis.set_major_formatter(mtick.FuncFormatter(lambda x, p: f'R$ {x/1_000:.0f}K'))
ax.tick_params(axis='x', rotation=45)

last_val = revenue_monthly.iloc[-1]['revenue']
last_n = int(revenue_monthly.iloc[-1]['n_clinics'])
last_month = revenue_monthly.iloc[-1]['month']
ax.text(last_month, last_val + last_val*0.05, 
        f'R$ {last_val/1_000:.1f}K\nn={last_n}',
        ha='center', va='bottom', fontsize=9, fontweight='bold', color=COLORS['other'],
        bbox=dict(boxstyle='round,pad=0.4', facecolor='white', edgecolor=COLORS['other'], linewidth=1.5))

ax.grid(axis='y', alpha=0.2, linestyle='--', color='gray')
ax.spines['top'].set_visible(False)
ax.spines['right'].set_visible(False)

plt.tight_layout(rect=[0, 0.08, 1, 1])
add_footer(fig, '2025-06', '2026-02', 'payment_allocations.csv', 
           caveats='Revenue = soma de fee_amount (taxas cobradas)')

revenue_monthly.to_csv(OUTPUT_DIR / "viz2_revenue_monthly_with_n.csv", index=False)
save_figure(fig, OUTPUT_DIR / "viz2_revenue_monthly_v3.png")
plt.close()

# Viz 5: Take Rate
fig, ax = plt.subplots(figsize=(14, 7))

ax.plot(revenue_monthly['month'], revenue_monthly['take_rate_pct'], 
        'o-', linewidth=2.5, markersize=8, color=COLORS['test_real'], 
        markeredgecolor='white', markeredgewidth=1.5)

ax.set_xlabel('Mês', fontsize=12, fontweight='bold', color='#555')
ax.set_ylabel('Take Rate (%)', fontsize=12, fontweight='bold', color='#555')
ax.set_title(f'Take Rate Médio Mês a Mês (Ajustado)\nRevenue / TPV | N total = {n_total:,} clínicas', 
             fontsize=14, fontweight='bold', pad=20, color='#333')

ax.yaxis.set_major_formatter(mtick.PercentFormatter())
ax.tick_params(axis='x', rotation=45)

mean_tr = revenue_monthly['take_rate_pct'].mean()
ax.axhline(mean_tr, color='gray', linestyle='--', linewidth=1.5, alpha=0.5, 
           label=f'Média: {mean_tr:.2f}%')

last_val = revenue_monthly.iloc[-1]['take_rate_pct']
last_n = int(revenue_monthly.iloc[-1]['n_clinics'])
last_month = revenue_monthly.iloc[-1]['month']
ax.text(last_month, last_val + 0.1, f'{last_val:.2f}%\nn={last_n}',
        ha='center', va='bottom', fontsize=9, fontweight='bold', color=COLORS['test_real'],
        bbox=dict(boxstyle='round,pad=0.4', facecolor='white', edgecolor=COLORS['test_real'], linewidth=1.5))

ax.legend(fontsize=10, loc='best', framealpha=0.95)
ax.grid(axis='y', alpha=0.2, linestyle='--', color='gray')
ax.spines['top'].set_visible(False)
ax.spines['right'].set_visible(False)

plt.tight_layout(rect=[0, 0.08, 1, 1])
add_footer(fig, '2025-06', '2026-02', 'payment_allocations.csv', 
           caveats='Take rate = Revenue / TPV * 100')

save_figure(fig, OUTPUT_DIR / "viz3_take_rate_monthly_v3.png")
plt.close()

print("   OK Viz 4 e 5 salvas")

print("\n" + "=" * 80)
print("INSIGHTS V3 CONCLUIDO")
print("=" * 80)
print("\nVisualizacoes COM N explicito:")
print("  - viz_test_insights_1_pattern_distribution_v3.png")
print("  - viz_test_insights_2_first_txn_distribution_v3.png")
print("  - viz_impact_comparison_before_after_v3.png")
print("  - viz2_revenue_monthly_v3.png")
print("  - viz3_take_rate_monthly_v3.png")
print("\n" + "=" * 80)
