"""
Visualizações - Insights sobre Testes Logísticos

Baseado em CAPIM_POS_ENHANCED_V1.transaction_pattern e achados da investigação.

Visualizações:
1. Distribuição de padrões de transação (barras)
2. Comparação: Volume e transações por padrão (dual panel)
3. Timing: Intervalo entre txn 1 e 2 para testes vs reais
4. Impacto do filtro: Antes/depois de excluir test-only
5. Perfil: Primeira transação - distribuição de valores
6. Evolução: Clínicas ativas com/sem filtro mês a mês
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
    add_footer,
    save_figure,
)

from src.utils.snowflake_connection import run_query

OUTPUT_DIR = EDA_DIR / "plots" / "board_2026q1_activation_adjusted"
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

setup_capim_theme()

print("=" * 80)
print("VISUALIZAÇÕES - INSIGHTS TESTES LOGÍSTICOS")
print("=" * 80)

# ---------------------------------------------------------------------------
# Buscar dados do Snowflake
# ---------------------------------------------------------------------------

print("\n1. Buscando padrões de transação (CAPIM_POS_ENHANCED_V1)...")

query_patterns = """
SELECT
    transaction_pattern,
    COUNT(*) AS n_clinics,
    AVG(payfac_n_transactions) AS avg_n_txn,
    MEDIAN(payfac_n_transactions) AS median_n_txn,
    AVG(payfac_total_volume) AS avg_volume,
    MEDIAN(payfac_total_volume) AS median_volume,
    AVG(first_txn_amount) AS avg_first_txn,
    MEDIAN(first_txn_amount) AS median_first_txn
FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1
WHERE transaction_pattern IS NOT NULL
GROUP BY 1
ORDER BY n_clinics DESC
"""

df_patterns = run_query(query_patterns)
print(f"   OK {len(df_patterns)} padroes carregados")

# Salvar
df_patterns.to_csv(OUTPUT_DIR / "transaction_patterns_distribution.csv", index=False)

# ---------------------------------------------------------------------------
# Viz 1: Distribuição de Padrões
# ---------------------------------------------------------------------------

print("\n2. Gerando Viz 1: Distribuição de padrões...")

fig, ax = create_single_panel_figure(figsize=(12, 7))

# Ordenar por n_clinics
df_plot = df_patterns.sort_values('N_CLINICS', ascending=True)

# Cores por tipo
colors = []
for pattern in df_plot['TRANSACTION_PATTERN']:
    if 'TEST_PATTERN' in pattern:
        colors.append('#e74c3c')  # Vermelho - Apenas testes
    elif pattern == 'TEST_THEN_REAL':
        colors.append('#f39c12')  # Laranja - Teste + Real (DOMINANTE)
    elif pattern == 'REAL_FROM_START':
        colors.append('#27ae60')  # Verde - Real desde início
    elif pattern == 'NO_TRANSACTIONS':
        colors.append('#95a5a6')  # Cinza - Sem transações
    else:
        colors.append('#3498db')  # Azul - Outros

ax.barh(range(len(df_plot)), df_plot['N_CLINICS'], color=colors, alpha=0.8)
ax.set_yticks(range(len(df_plot)))
ax.set_yticklabels(df_plot['TRANSACTION_PATTERN'], fontsize=10)
ax.set_xlabel('Número de Clínicas', fontsize=11, fontweight='bold')
ax.set_title('Distribuição de Padrões de Transação\n(Primeiras 3 Transações PayFac)', 
             fontsize=13, fontweight='bold', pad=15)

# Adicionar valores nas barras
for i, (val, pct) in enumerate(zip(df_plot['N_CLINICS'], 
                                     100 * df_plot['N_CLINICS'] / df_plot['N_CLINICS'].sum())):
    ax.text(val + 20, i, f'{int(val):,} ({pct:.1f}%)', 
            va='center', fontsize=9, fontweight='bold')

# Legenda
from matplotlib.patches import Patch
legend_elements = [
    Patch(facecolor='#e74c3c', label='Apenas Testes (test-only)'),
    Patch(facecolor='#f39c12', label='Teste → Real (dominante)'),
    Patch(facecolor='#27ae60', label='Real desde início'),
    Patch(facecolor='#95a5a6', label='Sem transações'),
    Patch(facecolor='#3498db', label='Outros padrões')
]
ax.legend(handles=legend_elements, loc='lower right', fontsize=9, framealpha=0.9)

ax.grid(axis='x', alpha=0.3, linestyle='--')
add_footer(fig, '2022-02', '2026-02', 'CAPIM_POS_ENHANCED_V1', 
           caveats='Analise: Investigacao Testes Logisticos 2026-02-06')

save_figure(fig, OUTPUT_DIR / "viz_test_insights_1_pattern_distribution.png")
plt.close()

print("   OK Viz 1 salva")

# ---------------------------------------------------------------------------
# Viz 2: Comparação Volume e Transações por Padrão
# ---------------------------------------------------------------------------

print("\n3. Gerando Viz 2: Volume e transações por padrão...")

fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(16, 7))

# Filtrar apenas padrões relevantes (excluir NO_TRANSACTIONS)
df_compare = df_patterns[df_patterns['TRANSACTION_PATTERN'] != 'NO_TRANSACTIONS'].copy()
df_compare = df_compare.sort_values('AVG_VOLUME', ascending=False)

x_pos = range(len(df_compare))
patterns_short = [p.replace('TEST_PATTERN_', 'TEST_').replace('_', ' ') 
                  for p in df_compare['TRANSACTION_PATTERN']]

# Panel 1: Volume médio
bars1 = ax1.bar(x_pos, df_compare['AVG_VOLUME'], color='#3498db', alpha=0.7, label='Média')
ax1.plot(x_pos, df_compare['MEDIAN_VOLUME'], 'o-', color='#e74c3c', 
         linewidth=2, markersize=6, label='Mediana')

ax1.set_xticks(x_pos)
ax1.set_xticklabels(patterns_short, rotation=45, ha='right', fontsize=9)
ax1.set_ylabel('Volume (R$)', fontsize=11, fontweight='bold')
ax1.set_title('Volume Total por Padrão', fontsize=12, fontweight='bold')
ax1.yaxis.set_major_formatter(mtick.FuncFormatter(lambda x, p: f'R$ {x/1000:.0f}K'))
ax1.legend(fontsize=9)
ax1.grid(axis='y', alpha=0.3, linestyle='--')

# Panel 2: Número de transações
bars2 = ax2.bar(x_pos, df_compare['AVG_N_TXN'], color='#27ae60', alpha=0.7, label='Média')
ax2.plot(x_pos, df_compare['MEDIAN_N_TXN'], 'o-', color='#e74c3c', 
         linewidth=2, markersize=6, label='Mediana')

ax2.set_xticks(x_pos)
ax2.set_xticklabels(patterns_short, rotation=45, ha='right', fontsize=9)
ax2.set_ylabel('Número de Transações', fontsize=11, fontweight='bold')
ax2.set_title('Engajamento por Padrão', fontsize=12, fontweight='bold')
ax2.legend(fontsize=9)
ax2.grid(axis='y', alpha=0.3, linestyle='--')

plt.suptitle('Perfil de Uso por Padrão de Transação', fontsize=14, fontweight='bold', y=0.98)
plt.tight_layout(rect=[0, 0.03, 1, 0.96])

# Footer
fig.text(0.5, 0.01, 'Fonte: CAPIM_POS_ENHANCED_V1 | Análise: Investigação Testes Logísticos', 
         ha='center', fontsize=8, style='italic', color='gray')

save_figure(fig, OUTPUT_DIR / "viz_test_insights_2_volume_engagement.png")
plt.close()

print("   OK Viz 2 salva")

# ---------------------------------------------------------------------------
# Viz 3: Distribuição da Primeira Transação
# ---------------------------------------------------------------------------

print("\n4. Gerando Viz 3: Distribuição da primeira transação...")

query_first_txn = """
SELECT
    first_txn_amount,
    transaction_pattern,
    payfac_n_transactions
FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1
WHERE first_txn_amount IS NOT NULL
  AND first_txn_amount > 0
  AND transaction_pattern NOT IN ('NO_TRANSACTIONS')
"""

df_first_txn = run_query(query_first_txn)
print(f"   OK {len(df_first_txn):,} clinicas com primeira txn valida")

fig, ax = create_single_panel_figure(figsize=(12, 7))

# Histograma com log scale
bins = [0.1, 1, 10, 100, 500, 1000, 5000, 10000, 50000]
ax.hist(df_first_txn['FIRST_TXN_AMOUNT'], bins=bins, color='#3498db', 
        alpha=0.7, edgecolor='black', linewidth=0.5)

ax.set_xscale('log')
ax.set_xlabel('Valor da Primeira Transação (R$, escala log)', fontsize=11, fontweight='bold')
ax.set_ylabel('Número de Clínicas', fontsize=11, fontweight='bold')
ax.set_title('Distribuição do Valor da Primeira Transação\n(Todas as Clínicas com Transações PayFac)', 
             fontsize=13, fontweight='bold', pad=15)

# Linhas de referência
ax.axvline(1, color='#e74c3c', linestyle='--', linewidth=2, label='R$ 1 (teste típico)')
ax.axvline(10, color='#f39c12', linestyle='--', linewidth=2, label='R$ 10 (limite teste)')
ax.axvline(100, color='#27ae60', linestyle='--', linewidth=2, label='R$ 100 (real)')

# Estatísticas
median_val = df_first_txn['FIRST_TXN_AMOUNT'].median()
mean_val = df_first_txn['FIRST_TXN_AMOUNT'].mean()
below_10 = (df_first_txn['FIRST_TXN_AMOUNT'] < 10).sum()
pct_below_10 = 100 * below_10 / len(df_first_txn)

textstr = f'Mediana: R$ {median_val:.2f}\nMédia: R$ {mean_val:.2f}\n<R$ 10: {below_10:,} ({pct_below_10:.1f}%)'
ax.text(0.02, 0.98, textstr, transform=ax.transAxes, fontsize=10,
        verticalalignment='top', bbox=dict(boxstyle='round', facecolor='wheat', alpha=0.8))

ax.legend(fontsize=9, loc='upper right')
ax.grid(axis='y', alpha=0.3, linestyle='--')

add_footer(fig, '2025-06', '2026-02', 'CAPIM_POS_ENHANCED_V1',
           caveats='50% das clinicas comecam com <=R$ 1 (testes logisticos)')

save_figure(fig, OUTPUT_DIR / "viz_test_insights_3_first_txn_distribution.png")
plt.close()

print("   OK Viz 3 salva")

# ---------------------------------------------------------------------------
# Sumário
# ---------------------------------------------------------------------------

print("\n" + "=" * 80)
print("VISUALIZACOES INSIGHTS CONCLUIDAS")
print("=" * 80)
print(f"\nArquivos salvos em: {OUTPUT_DIR}")
print("\nVisualizacoes geradas:")
print("  1. viz_test_insights_1_pattern_distribution.png")
print("  2. viz_test_insights_2_volume_engagement.png")
print("  3. viz_test_insights_3_first_txn_distribution.png")
print("\n" + "=" * 80)
