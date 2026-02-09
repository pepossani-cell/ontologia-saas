"""
Insights sobre Testes Logísticos - V2 Refatorado

MELHORIAS:
- Paletas mais leves
- Eixos lineares (não log)
- Sem sobreposição de elementos
- Layout mais espaçado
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
COLORS_LIGHT = {
    'test': '#FFB3C1',        # Rosa claro (apenas testes)
    'test_real': '#FFD4A3',   # Laranja claro (teste → real)
    'real': '#A8E6CF',        # Verde água (real desde início)
    'none': '#E8E8E8',        # Cinza muito claro (sem txn)
    'other': '#B4E7CE',       # Menta (outros)
}

print("=" * 80)
print("INSIGHTS TESTES LOGISTICOS - V2 REFATORADO")
print("=" * 80)

# ---------------------------------------------------------------------------
# Viz 1: Distribuição de Padrões
# ---------------------------------------------------------------------------

print("\n1. Gerando Viz 1: Distribuicao de padroes...")

query_patterns = """
SELECT
    transaction_pattern,
    COUNT(*) AS n_clinics,
    AVG(payfac_n_transactions) AS avg_n_txn,
    MEDIAN(payfac_n_transactions) AS median_n_txn,
    AVG(payfac_total_volume) AS avg_volume,
    MEDIAN(payfac_total_volume) AS median_volume
FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1
WHERE transaction_pattern IS NOT NULL
GROUP BY 1
ORDER BY n_clinics DESC
"""

df_patterns = run_query(query_patterns)
df_plot = df_patterns.sort_values('N_CLINICS', ascending=True)

# Mapear cores
color_map = {
    'TEST_PATTERN_1X_LOW': COLORS_LIGHT['test'],
    'TEST_PATTERN_2X_LOW': COLORS_LIGHT['test'],
    'TEST_PATTERN_3X_LOW': COLORS_LIGHT['test'],
    'TEST_THEN_REAL': COLORS_LIGHT['test_real'],
    'REAL_FROM_START': COLORS_LIGHT['real'],
    'NO_TRANSACTIONS': COLORS_LIGHT['none'],
}

colors = [color_map.get(p, COLORS_LIGHT['other']) for p in df_plot['TRANSACTION_PATTERN']]

fig, ax = plt.subplots(figsize=(14, 8))

bars = ax.barh(range(len(df_plot)), df_plot['N_CLINICS'], color=colors, alpha=0.85, edgecolor='white', linewidth=1)
ax.set_yticks(range(len(df_plot)))
ax.set_yticklabels(df_plot['TRANSACTION_PATTERN'], fontsize=11)
ax.set_xlabel('Número de Clínicas', fontsize=12, fontweight='bold', color='#555')
ax.set_title('Distribuição de Padrões de Transação\n(Primeiras 3 Transações PayFac)', 
             fontsize=14, fontweight='bold', pad=20, color='#333')

# Adicionar valores COM ESPAÇO suficiente
for i, (val, pct) in enumerate(zip(df_plot['N_CLINICS'], 
                                     100 * df_plot['N_CLINICS'] / df_plot['N_CLINICS'].sum())):
    # Posicionar à direita da barra com margem
    ax.text(val + df_plot['N_CLINICS'].max()*0.02, i, f'{int(val):,} ({pct:.1f}%)', 
            va='center', fontsize=10, fontweight='bold', color='#333')

# Legenda sem sobreposição
from matplotlib.patches import Patch
legend_elements = [
    Patch(facecolor=COLORS_LIGHT['test'], label='Apenas Testes (test-only)', alpha=0.85),
    Patch(facecolor=COLORS_LIGHT['test_real'], label='Teste → Real (dominante)', alpha=0.85),
    Patch(facecolor=COLORS_LIGHT['real'], label='Real desde início', alpha=0.85),
    Patch(facecolor=COLORS_LIGHT['none'], label='Sem transações', alpha=0.85),
]
ax.legend(handles=legend_elements, loc='lower right', fontsize=10, framealpha=0.95, 
          edgecolor='gray', fancybox=True)

ax.grid(axis='x', alpha=0.2, linestyle='--', color='gray')
ax.spines['top'].set_visible(False)
ax.spines['right'].set_visible(False)

# Expandir xlim para comportar anotações
ax.set_xlim(0, df_plot['N_CLINICS'].max() * 1.15)

plt.tight_layout(rect=[0, 0.08, 1, 1])
add_footer(fig, '2022-02', '2026-02', 'CAPIM_POS_ENHANCED_V1', 
           caveats='Analise: Investigacao Testes Logisticos 2026-02-06')

df_patterns.to_csv(OUTPUT_DIR / "viz_test_insights_1_pattern_distribution_v2.csv", index=False)
save_figure(fig, OUTPUT_DIR / "viz_test_insights_1_pattern_distribution_v2.png")
plt.close()

print("   OK Viz 1 salva")

# ---------------------------------------------------------------------------
# Viz 2: Volume e Transações por Padrão (Dual Panel)
# ---------------------------------------------------------------------------

print("\n2. Gerando Viz 2: Volume e transacoes por padrao...")

df_compare = df_patterns[df_patterns['TRANSACTION_PATTERN'] != 'NO_TRANSACTIONS'].copy()
df_compare = df_compare.sort_values('AVG_VOLUME', ascending=False)

x_pos = range(len(df_compare))
patterns_short = [p.replace('TEST_PATTERN_', 'T_').replace('_', ' ') 
                  for p in df_compare['TRANSACTION_PATTERN']]

fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(18, 8))

# Panel 1: Volume médio
bars1 = ax1.bar(x_pos, df_compare['AVG_VOLUME'], color=COLORS_LIGHT['test_real'], alpha=0.7, 
                edgecolor='white', linewidth=1, label='Média')
ax1.plot(x_pos, df_compare['MEDIAN_VOLUME'], 'o-', color='#E74C3C', 
         linewidth=2.5, markersize=7, label='Mediana', markeredgecolor='white', markeredgewidth=1)

ax1.set_xticks(x_pos)
ax1.set_xticklabels(patterns_short, rotation=45, ha='right', fontsize=10)
ax1.set_ylabel('Volume (R$)', fontsize=12, fontweight='bold', color='#555')
ax1.set_title('Volume Total por Padrão', fontsize=13, fontweight='bold', color='#333')
ax1.yaxis.set_major_formatter(mtick.FuncFormatter(lambda x, p: f'R$ {x/1000:.0f}K'))
ax1.legend(fontsize=10, framealpha=0.95)
ax1.grid(axis='y', alpha=0.2, linestyle='--', color='gray')
ax1.spines['top'].set_visible(False)
ax1.spines['right'].set_visible(False)

# Panel 2: Número de transações
bars2 = ax2.bar(x_pos, df_compare['AVG_N_TXN'], color=COLORS_LIGHT['real'], alpha=0.7, 
                edgecolor='white', linewidth=1, label='Média')
ax2.plot(x_pos, df_compare['MEDIAN_N_TXN'], 'o-', color='#E74C3C', 
         linewidth=2.5, markersize=7, label='Mediana', markeredgecolor='white', markeredgewidth=1)

ax2.set_xticks(x_pos)
ax2.set_xticklabels(patterns_short, rotation=45, ha='right', fontsize=10)
ax2.set_ylabel('Número de Transações', fontsize=12, fontweight='bold', color='#555')
ax2.set_title('Engajamento por Padrão', fontsize=13, fontweight='bold', color='#333')
ax2.legend(fontsize=10, framealpha=0.95)
ax2.grid(axis='y', alpha=0.2, linestyle='--', color='gray')
ax2.spines['top'].set_visible(False)
ax2.spines['right'].set_visible(False)

plt.suptitle('Perfil de Uso por Padrão de Transação', fontsize=15, fontweight='bold', y=0.98)
plt.tight_layout(rect=[0, 0.06, 1, 0.96])

fig.text(0.5, 0.01, 'Fonte: CAPIM_POS_ENHANCED_V1 | Analise: Investigacao Testes Logisticos', 
         ha='center', fontsize=9, style='italic', color='gray')

save_figure(fig, OUTPUT_DIR / "viz_test_insights_2_volume_engagement_v2.png")
plt.close()

print("   OK Viz 2 salva")

# ---------------------------------------------------------------------------
# Viz 3: Distribuição da Primeira Transação (LINEAR, não log!)
# ---------------------------------------------------------------------------

print("\n3. Gerando Viz 3: Distribuicao da primeira transacao...")

query_first_txn = """
SELECT first_txn_amount
FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1
WHERE first_txn_amount IS NOT NULL
  AND first_txn_amount > 0
  AND transaction_pattern NOT IN ('NO_TRANSACTIONS')
"""

df_first_txn = run_query(query_first_txn)

fig, ax = plt.subplots(figsize=(14, 8))

# Histograma LINEAR (não log!)
bins = np.arange(0, 1000, 10)  # Bins de R$10 até R$1000
ax.hist(df_first_txn['FIRST_TXN_AMOUNT'], bins=bins, color=COLORS_LIGHT['test_real'], 
        alpha=0.75, edgecolor='white', linewidth=0.3)

ax.set_xlabel('Valor da Primeira Transação (R$)', fontsize=12, fontweight='bold', color='#555')
ax.set_ylabel('Número de Clínicas', fontsize=12, fontweight='bold', color='#555')
ax.set_title('Distribuição do Valor da Primeira Transação\n(Todas as Clínicas com Transações PayFac)', 
             fontsize=14, fontweight='bold', pad=20, color='#333')

# Linhas de referência
ax.axvline(1, color='#E74C3C', linestyle='--', linewidth=2, label='R$ 1 (teste típico)')
ax.axvline(10, color='#F39C12', linestyle='--', linewidth=2, label='R$ 10 (limite teste)')
ax.axvline(100, color='#27AE60', linestyle='--', linewidth=2, label='R$ 100 (real)')

# Estatísticas SEM sobreposição
median_val = df_first_txn['FIRST_TXN_AMOUNT'].median()
mean_val = df_first_txn['FIRST_TXN_AMOUNT'].mean()
below_10 = (df_first_txn['FIRST_TXN_AMOUNT'] < 10).sum()
pct_below_10 = 100 * below_10 / len(df_first_txn)

textstr = f'Mediana: R$ {median_val:.2f}\nMédia: R$ {mean_val:.2f}\n<R$ 10: {below_10:,} ({pct_below_10:.1f}%)'
ax.text(0.98, 0.97, textstr, transform=ax.transAxes, fontsize=11,
        verticalalignment='top', horizontalalignment='right',
        bbox=dict(boxstyle='round,pad=0.6', facecolor='white', edgecolor='gray', linewidth=1.5, alpha=0.95))

ax.legend(fontsize=10, loc='upper right', bbox_to_anchor=(0.98, 0.75), framealpha=0.95)
ax.grid(axis='y', alpha=0.2, linestyle='--', color='gray')
ax.spines['top'].set_visible(False)
ax.spines['right'].set_visible(False)

# Limitar eixo X para focar na região de interesse
ax.set_xlim(0, 500)

plt.tight_layout(rect=[0, 0.08, 1, 1])
add_footer(fig, '2025-06', '2026-02', 'CAPIM_POS_ENHANCED_V1',
           caveats='50% das clinicas comecam com <=R$ 1 (testes logisticos)')

save_figure(fig, OUTPUT_DIR / "viz_test_insights_3_first_txn_distribution_v2.png")
plt.close()

print("   OK Viz 3 salva")

# ---------------------------------------------------------------------------
# Viz 4: Impacto Comparativo (Antes vs Depois)
# ---------------------------------------------------------------------------

print("\n4. Gerando Viz 4: Impacto comparativo...")

df_comparison = pd.read_csv(OUTPUT_DIR / "viz8_active_clinics_comparison_v2.csv")
df_comparison['month'] = pd.to_datetime(df_comparison['month'])
df_comparison['delta'] = df_comparison['active_clinics_old'] - df_comparison['active_clinics_adjusted']
df_comparison['delta_pct'] = 100 * df_comparison['delta'] / df_comparison['active_clinics_old']

# Criar figura com 2 painéis SEM SOBREPOSIÇÃO
fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(16, 11))

months_str = [m.strftime('%Y-%m') for m in df_comparison['month']]

# Panel 1: Evolução absoluta
ax1.plot(months_str, df_comparison['active_clinics_old'], 
         'o-', linewidth=3, markersize=9, color=COLORS_LIGHT['none'], 
         label='Antes (≥1 txn)', alpha=0.7, markeredgecolor='white', markeredgewidth=1.5)
ax1.plot(months_str, df_comparison['active_clinics_adjusted'], 
         'o-', linewidth=3, markersize=9, color=COLORS_LIGHT['real'], 
         label='Depois (ajustado)', markeredgecolor='white', markeredgewidth=1.5)

ax1.fill_between(range(len(months_str)), 
                  df_comparison['active_clinics_adjusted'], 
                  df_comparison['active_clinics_old'], 
                  color=COLORS_LIGHT['test'], alpha=0.3, label='Test-only removidas')

ax1.set_xlabel('Mês', fontsize=12, fontweight='bold', color='#555')
ax1.set_ylabel('Número de Clínicas Ativas', fontsize=12, fontweight='bold', color='#555')
ax1.set_title('Impacto do Ajuste: Clínicas Ativas Mês a Mês', fontsize=13, fontweight='bold', pad=15, color='#333')
ax1.set_xticklabels(months_str, rotation=45, ha='right', fontsize=10)
ax1.legend(fontsize=11, loc='upper left', framealpha=0.95)
ax1.grid(axis='y', alpha=0.2, linestyle='--', color='gray')
ax1.spines['top'].set_visible(False)
ax1.spines['right'].set_visible(False)

# Panel 2: Delta percentual COM ESPAÇO
ax2.bar(months_str, df_comparison['delta_pct'], color=COLORS_LIGHT['test'], alpha=0.75, edgecolor='white', linewidth=1)
ax2.axhline(df_comparison['delta_pct'].mean(), color='#555', 
            linestyle='--', linewidth=2, label=f'Média: {df_comparison["delta_pct"].mean():.1f}%')

ax2.set_xlabel('Mês', fontsize=12, fontweight='bold', color='#555')
ax2.set_ylabel('Redução (%)', fontsize=12, fontweight='bold', color='#555')
ax2.set_title('Percentual de Clínicas Test-Only Removidas', fontsize=13, fontweight='bold', pad=15, color='#333')
ax2.set_xticklabels(months_str, rotation=45, ha='right', fontsize=10)
ax2.yaxis.set_major_formatter(mtick.PercentFormatter())
ax2.legend(fontsize=11, framealpha=0.95)
ax2.grid(axis='y', alpha=0.2, linestyle='--', color='gray')
ax2.spines['top'].set_visible(False)
ax2.spines['right'].set_visible(False)

plt.suptitle('Impacto dos Ajustes de Ativação\nFiltro: <=3 txn e <R$30 | Ativo: >=2 txn OU >R$100', 
             fontsize=15, fontweight='bold', y=0.995)

plt.tight_layout(rect=[0, 0.05, 1, 0.98])

add_footer(fig, '2025-06', '2026-02', 'payment_allocations.csv',
           caveats='Ajustes removem testes logisticos e refinam criterio de ativacao')

save_figure(fig, OUTPUT_DIR / "viz_impact_comparison_before_after_v2.png")
plt.close()

print("   OK Viz 4 salva")

print("\n" + "=" * 80)
print("INSIGHTS CONCLUIDOS - V2 REFATORADO")
print("=" * 80)
print("\nArquivos gerados:")
print("  1. viz_test_insights_1_pattern_distribution_v2.png")
print("  2. viz_test_insights_2_volume_engagement_v2.png")
print("  3. viz_test_insights_3_first_txn_distribution_v2.png")
print("  4. viz_impact_comparison_before_after_v2.png")
print("\n" + "=" * 80)
