"""
Refazer viz_pattern_vs_status_heatmap.png COM REGRAS no rodapé

MELHORIA:
- Adicionar explicação das regras de cada padrão no footer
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
import matplotlib.pyplot as plt
import seaborn as sns

from scripts.plot_utils import setup_capim_theme, save_figure
from src.utils.snowflake_connection import run_query

OUTPUT_DIR = EDA_DIR / "plots" / "board_2026q1_activation_adjusted"

setup_capim_theme()

print("Gerando viz_pattern_vs_status com REGRAS...")

# ---------------------------------------------------------------------------
# Buscar dados
# ---------------------------------------------------------------------------

query_patterns = """
SELECT
    transaction_pattern,
    clinic_pos_status
FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1
WHERE transaction_pattern IS NOT NULL
  AND clinic_pos_status IS NOT NULL
"""

df_data = run_query(query_patterns)

# Crosstab
pattern_status = pd.crosstab(
    df_data['TRANSACTION_PATTERN'],
    df_data['CLINIC_POS_STATUS'],
    margins=True
)

# Reordenar linhas por prevalência
pattern_order = pattern_status.iloc[:-1, -1].sort_values(ascending=False).index
pattern_status = pattern_status.loc[list(pattern_order) + ['All']]

# ---------------------------------------------------------------------------
# Criar figura
# ---------------------------------------------------------------------------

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

# ---------------------------------------------------------------------------
# FOOTER padrão com caveats sobre as regras
# ---------------------------------------------------------------------------

plt.tight_layout(rect=[0, 0.06, 1, 1])

# Caveats explicando as regras
caveats = """Padrões calculados das primeiras 3 transações | 
TEST_THEN_REAL (37%): 1ª txn ≤R$10 + depois >R$100 (parceiro testou, clínica usou) | 
REAL_FROM_START: 1ª txn >R$100 (direto ao uso real) | 
TEST_PATTERN_*X_LOW: Apenas testes ≤R$10, nunca ativou | 
LOW_START: Valores baixos sem encaixar nos padrões | OTHER: Diversos | NO_TRANSACTIONS: Sem txn"""

fig.text(
    0.5, 0.01,
    f'Period: 2025-06 → 2026-02 | Source: CAPIM_POS_ENHANCED_V1 | Caveats: {caveats}',
    ha='center',
    fontsize=8,
    style='italic',
    color='0.4'
)

pattern_status.to_csv(OUTPUT_DIR / "viz_pattern_vs_status_crosstab.csv")
save_figure(fig, OUTPUT_DIR / "viz_pattern_vs_status_heatmap.png")
plt.close()

print("   OK viz_pattern_vs_status_heatmap.png atualizado com REGRAS!")
