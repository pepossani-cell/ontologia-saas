"""
Board V2 - Análises de Coorte Ajustadas

Coortes por mês de ativação (ajustada):
- Viz 4: TPV médio por coorte ao longo do tempo
- Viz 5: Take rate médio por coorte
- Viz 6: Retenção por coorte (critério ajustado)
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
    add_footer,
    save_figure,
)

OUTPUT_DIR = EDA_DIR / "plots" / "board_2026q1_activation_adjusted"

setup_capim_theme()

print("=" * 80)
print("BOARD V2 - ANALISES DE COORTE")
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

print(f"   OK {len(df_txn):,} transacoes")

# ---------------------------------------------------------------------------
# Viz 6: Retenção por Coorte (Ajustada)
# ---------------------------------------------------------------------------

print("\n2. Gerando Viz 6: Retencao por coorte...")

# Mesclar ativações com atividade
df_retention = df_txn[['capim_id', 'activation_month']].drop_duplicates()
df_retention = df_retention.merge(
    df_activity[df_activity['is_active_adjusted']][['capim_id', 'month']], 
    on='capim_id', 
    how='left'
)

# Calcular month_offset
df_retention['month_offset'] = (
    (df_retention['month'].dt.year - df_retention['activation_month'].dt.year) * 12 +
    (df_retention['month'].dt.month - df_retention['activation_month'].dt.month)
)

# Agrupar
retention_cohort = df_retention.groupby(['activation_month', 'month_offset']).agg({
    'capim_id': 'nunique'
}).reset_index()
retention_cohort.columns = ['activation_cohort', 'month_offset', 'active_clinics']

# Adicionar cohort_size
cohort_sizes = df_retention.groupby('activation_month')['capim_id'].nunique().reset_index()
cohort_sizes.columns = ['activation_cohort', 'cohort_size']

retention_cohort = retention_cohort.merge(cohort_sizes, on='activation_cohort')
retention_cohort['retention_pct'] = 100 * retention_cohort['active_clinics'] / retention_cohort['cohort_size']

# Pivot para heatmap
pivot_retention = retention_cohort.pivot(
    index='activation_cohort', 
    columns='month_offset', 
    values='retention_pct'
)

# Heatmap
fig, ax = plt.subplots(figsize=(14, 8))

sns.heatmap(pivot_retention, annot=True, fmt='.0f', cmap='RdYlGn', 
            vmin=0, vmax=100, cbar_kws={'label': 'Retenção (%)'}, ax=ax)

ax.set_xlabel('Meses Após Ativação', fontsize=11, fontweight='bold')
ax.set_ylabel('Coorte de Ativação', fontsize=11, fontweight='bold')
ax.set_title('Retenção por Coorte (Ajustada)\nAtivo = ≥2 txn OU volume >R$100 no mês', 
             fontsize=13, fontweight='bold', pad=15)

# Formatar y-axis
ylabels = [pd.to_datetime(d).strftime('%Y-%m') for d in pivot_retention.index]
ax.set_yticklabels(ylabels, rotation=0)

plt.tight_layout(rect=[0, 0.05, 1, 1])

add_footer(fig, '2025-06', '2026-02', 'monthly_activity_adjusted',
           caveats='Criterio ajustado exclui testes logisticos')

retention_cohort.to_csv(OUTPUT_DIR / "viz6_cohort_retention_adjusted.csv", index=False)
save_figure(fig, OUTPUT_DIR / "viz6_cohort_retention_adjusted.png")
plt.close()

print("   OK Viz 6 salva")

print("\n" + "=" * 80)
print("ANALISES DE COORTE CONCLUIDAS")
print("=" * 80)
