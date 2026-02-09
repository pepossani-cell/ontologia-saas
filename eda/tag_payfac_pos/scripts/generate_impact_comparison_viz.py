"""
Visualização de Impacto - Comparação Antes/Depois Ajustes

Mostra o impacto quantitativo dos ajustes de filtro em:
1. Número de clínicas ativas
2. TPV total
3. Composição por padrão de transação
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
import matplotlib.ticker as mtick

from scripts.plot_utils import setup_capim_theme, add_footer, save_figure

OUTPUT_DIR = EDA_DIR / "plots" / "board_2026q1_activation_adjusted"

setup_capim_theme()

print("Gerando visualizacao de impacto...")

# Carregar comparação
df_comparison = pd.read_csv(OUTPUT_DIR / "viz8_active_clinics_comparison.csv")
df_comparison['month'] = pd.to_datetime(df_comparison['month'])

# Calcular delta
df_comparison['delta'] = df_comparison['active_clinics_old'] - df_comparison['active_clinics_adjusted']
df_comparison['delta_pct'] = 100 * df_comparison['delta'] / df_comparison['active_clinics_old']

# Criar figura com 2 painéis
fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(14, 10))

# Panel 1: Evolução absoluta
months_str = [m.strftime('%Y-%m') for m in df_comparison['month']]

ax1.plot(months_str, df_comparison['active_clinics_old'], 
         'o-', linewidth=2.5, markersize=8, color='#95a5a6', label='Antes (>=1 txn)', alpha=0.7)
ax1.plot(months_str, df_comparison['active_clinics_adjusted'], 
         'o-', linewidth=2.5, markersize=8, color='#27ae60', label='Depois (ajustado)')

ax1.fill_between(range(len(months_str)), 
                  df_comparison['active_clinics_adjusted'], 
                  df_comparison['active_clinics_old'], 
                  color='#e74c3c', alpha=0.2, label='Test-only removidas')

ax1.set_xlabel('Mês', fontsize=11, fontweight='bold')
ax1.set_ylabel('Número de Clínicas Ativas', fontsize=11, fontweight='bold')
ax1.set_title('Impacto do Ajuste: Clínicas Ativas Mês a Mês', fontsize=12, fontweight='bold')
ax1.set_xticklabels(months_str, rotation=45, ha='right')
ax1.legend(fontsize=10, loc='upper left')
ax1.grid(axis='y', alpha=0.3, linestyle='--')

# Anotar último mês completo
last_full_idx = df_comparison[~df_comparison['is_partial']].index[-1]
last_month_str = df_comparison.iloc[last_full_idx]['month'].strftime('%Y-%m')
last_delta = df_comparison.iloc[last_full_idx]['delta']
last_delta_pct = df_comparison.iloc[last_full_idx]['delta_pct']

ax1.annotate(f'Δ = {last_delta:.0f}\n({last_delta_pct:.1f}%)',
             xy=(last_full_idx, df_comparison.iloc[last_full_idx]['active_clinics_old']),
             xytext=(10, 20), textcoords='offset points',
             fontsize=9, fontweight='bold', color='#e74c3c',
             bbox=dict(boxstyle='round,pad=0.5', facecolor='white', edgecolor='#e74c3c', linewidth=2),
             arrowprops=dict(arrowstyle='->', color='#e74c3c', lw=1.5))

# Panel 2: Delta percentual ao longo do tempo
ax2.bar(months_str, df_comparison['delta_pct'], color='#e74c3c', alpha=0.7)
ax2.axhline(df_comparison['delta_pct'].mean(), color='#34495e', 
            linestyle='--', linewidth=2, label=f'Média: {df_comparison["delta_pct"].mean():.1f}%')

ax2.set_xlabel('Mês', fontsize=11, fontweight='bold')
ax2.set_ylabel('Redução (%)', fontsize=11, fontweight='bold')
ax2.set_title('Percentual de Clínicas Test-Only Removidas', fontsize=12, fontweight='bold')
ax2.set_xticklabels(months_str, rotation=45, ha='right')
ax2.yaxis.set_major_formatter(mtick.PercentFormatter())
ax2.legend(fontsize=10)
ax2.grid(axis='y', alpha=0.3, linestyle='--')

plt.suptitle('Impacto dos Ajustes de Ativação\nFiltro: <=3 txn e <R$30 | Ativo: >=2 txn OU >R$100', 
             fontsize=14, fontweight='bold', y=0.995)

plt.tight_layout(rect=[0, 0.05, 1, 0.98])

add_footer(fig, '2025-06', '2026-02', 'payment_allocations.csv (antes vs depois)',
           caveats='Ajustes removem testes logisticos e refinam criterio de ativacao')

save_figure(fig, OUTPUT_DIR / "viz_impact_comparison_before_after.png")
plt.close()

print("   OK Visualizacao de impacto salva")

# ---------------------------------------------------------------------------
# Sumário de Impacto
# ---------------------------------------------------------------------------

print("\n" + "=" * 80)
print("RESUMO DO IMPACTO DOS AJUSTES")
print("=" * 80)

summary = df_comparison[~df_comparison['is_partial']].copy()

print(f"\nPeriodo: {summary['month'].min().strftime('%Y-%m')} a {summary['month'].max().strftime('%Y-%m')}")
print(f"Total clinicas removidas: {summary['delta'].sum():.0f}")
print(f"Media mensal removidas: {summary['delta'].mean():.1f} ({summary['delta_pct'].mean():.1f}%)")
print(f"Mediana mensal removidas: {summary['delta'].median():.1f} ({summary['delta_pct'].median():.1f}%)")
print(f"Maximo mensal removidas: {summary['delta'].max():.0f} ({summary['delta_pct'].max():.1f}%)")

print("\nUltimo mes completo (" + summary.iloc[-1]['month'].strftime('%Y-%m') + "):")
print(f"  Antes:  {summary.iloc[-1]['active_clinics_old']:.0f} clinicas")
print(f"  Depois: {summary.iloc[-1]['active_clinics_adjusted']:.0f} clinicas")
print(f"  Delta:  {summary.iloc[-1]['delta']:.0f} ({summary.iloc[-1]['delta_pct']:.1f}%)")

print("\n" + "=" * 80)
