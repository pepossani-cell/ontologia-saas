"""
Board Visualizations V2 - Activation Adjusted (2026-Q1)

ALTERAÇÕES vs V1:
1. Filtro base: Excluir clínicas test-only (<=3 txn, <R$30)
2. Ativação real: 2ª txn >R$100 ou 3ª txn (fallback)
3. Retenção ajustada: >=2 txn OU volume >R$100 no mês

Novas visualizações sobre testes logísticos:
- Distribuição de padrões de transação
- Impacto de filtros (antes/depois)
- Perfil de clínicas test-only vs real

Fontes:
- payment_allocations.csv (local)
- CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1 (Snowflake - padrões)
- CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS (Snowflake - métricas)
"""

import sys
import os
from pathlib import Path
from datetime import datetime, timedelta
import warnings

warnings.filterwarnings("ignore")

# Force non-interactive backend
import matplotlib
matplotlib.use("Agg")

# Paths
SCRIPT_DIR = Path(__file__).resolve().parent
EDA_DIR = SCRIPT_DIR.parent
PROJECT_ROOT = EDA_DIR.parents[1]

sys.path.insert(0, str(PROJECT_ROOT))

import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
import matplotlib.ticker as mtick
import seaborn as sns
from matplotlib.patches import Patch

from scripts.plot_utils import (
    setup_capim_theme,
    create_single_panel_figure,
    format_axis_labels,
    format_date_axis,
    add_footer,
    adjust_layout_single_panel,
    save_figure,
)

from src.utils.snowflake_connection import run_query

DATA_DIR = EDA_DIR / "data"
OUTPUT_DIR = EDA_DIR / "plots" / "board_2026q1_activation_adjusted"
CSV_FILE = DATA_DIR / "payment_allocations.csv"

OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

# Setup theme
setup_capim_theme()

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def _parse_num(v):
    if pd.isna(v):
        return np.nan
    if isinstance(v, (int, float)):
        return v
    return float(str(v).replace("\xa0", "").replace(" ", "").replace(",", "."))


def _parse_date(v):
    if pd.isna(v):
        return pd.NaT
    try:
        return pd.to_datetime(v, format="%B %d, %Y, %I:%M %p")
    except Exception:
        try:
            return pd.to_datetime(v)
        except Exception:
            return pd.NaT


def _fmt_brl(v, decimals=0):
    """Format number as pt-BR (R$ 1.234,56)."""
    if pd.isna(v):
        return ""
    if decimals == 0:
        s = f"{v:,.0f}"
    else:
        s = f"{v:,.{decimals}f}"
    return "R$ " + s.replace(",", "X").replace(".", ",").replace("X", ".")


# ---------------------------------------------------------------------------
# Carregar dados
# ---------------------------------------------------------------------------

print("=" * 80)
print("BOARD V2 - ACTIVATION ADJUSTED")
print("=" * 80)
print("\n1. Carregando payment_allocations.csv...")

df = pd.read_csv(CSV_FILE)
print(f"   Linhas carregadas: {len(df):,}")

# Parse
df['amount'] = df['amount'].apply(_parse_num)
df['fee_amount'] = df.get('fee_amount', pd.Series([0]*len(df))).apply(_parse_num)
df['created_at'] = df['created_at'].apply(_parse_date)
df['month'] = pd.to_datetime(df['created_at']).dt.to_period('M').dt.to_timestamp()

# Converter centavos → R$
df['transaction_amount_brl'] = df['amount'] / 100
df['fee_amount_brl'] = df['fee_amount'] / 100

print(f"   Range: {df['month'].min()} a {df['month'].max()}")
print(f"   Clínicas únicas: {df['capim_id'].nunique():,}")

# ---------------------------------------------------------------------------
# AJUSTE 1: Filtrar clínicas test-only
# ---------------------------------------------------------------------------

print("\n2. Aplicando Ajuste 1: Filtro de clínicas test-only...")

df_clean = df[df['status'] != 'canceled'].copy()
print(f"   Após remover canceled: {len(df_clean):,} linhas")

# Identificar test-only: <=3 txn E volume <R$30
clinic_totals = df_clean.groupby('capim_id').agg({
    'transaction_amount_brl': ['count', 'sum']
}).reset_index()
clinic_totals.columns = ['capim_id', 'n_txn', 'total_volume_brl']

test_only_clinics = clinic_totals[
    (clinic_totals['n_txn'] <= 3) & 
    (clinic_totals['total_volume_brl'] < 30)
]['capim_id'].tolist()

print(f"   Clínicas test-only identificadas: {len(test_only_clinics):,}")
print(f"   Volume test-only: R$ {clinic_totals[clinic_totals['capim_id'].isin(test_only_clinics)]['total_volume_brl'].sum():,.2f}")

# Filtrar
df_filtered = df_clean[~df_clean['capim_id'].isin(test_only_clinics)].copy()
print(f"   Após filtro: {len(df_filtered):,} linhas, {df_filtered['capim_id'].nunique():,} clínicas")

# Salvar lista test-only
pd.DataFrame({
    'capim_id': test_only_clinics,
    'n_txn': clinic_totals[clinic_totals['capim_id'].isin(test_only_clinics)]['n_txn'].values,
    'total_volume_brl': clinic_totals[clinic_totals['capim_id'].isin(test_only_clinics)]['total_volume_brl'].values
}).to_csv(OUTPUT_DIR / "test_only_clinics.csv", index=False)

# ---------------------------------------------------------------------------
# AJUSTE 2: Ativação real (2ª txn >R$100 ou 3ª txn)
# ---------------------------------------------------------------------------

print("\n3. Aplicando Ajuste 2: Ativação real...")

def get_activation_month_adjusted(clinic_df):
    """
    Retorna mês de ativação ajustada:
    - Preferência: 2ª transação >R$100
    - Fallback: 3ª transação (qualquer valor)
    - Última opção: 2ª transação (se <3 txn totais)
    """
    txns = clinic_df.sort_values('created_at')
    
    if len(txns) < 2:
        return None
    
    # Tentar 2ª txn >R$100
    high_value = txns[txns['transaction_amount_brl'] > 100]
    if len(high_value) >= 1:
        # Encontrar qual é a posição dessa txn (pode ser 1ª, 2ª, 3ª...)
        first_high = high_value.iloc[0]['month']
        return first_high
    
    # Fallback: 3ª txn se existir
    if len(txns) >= 3:
        return txns.iloc[2]['month']
    
    # Última opção: 2ª txn
    return txns.iloc[1]['month']


activation_months = df_filtered.groupby('capim_id').apply(
    get_activation_month_adjusted
).reset_index()
activation_months.columns = ['capim_id', 'activation_month']
activation_months = activation_months.dropna(subset=['activation_month'])

print(f"   Clínicas com ativação válida: {len(activation_months):,}")

df_filtered = df_filtered.merge(activation_months, on='capim_id', how='left')

# ---------------------------------------------------------------------------
# AJUSTE 3: Retenção ajustada (>=2 txn OU volume >R$100)
# ---------------------------------------------------------------------------

print("\n4. Calculando retenção ajustada...")

monthly_activity = df_filtered.groupby(['capim_id', 'month']).agg({
    'transaction_amount_brl': ['count', 'sum']
}).reset_index()
monthly_activity.columns = ['capim_id', 'month', 'n_txn_month', 'volume_month']

monthly_activity['is_active_adjusted'] = (
    (monthly_activity['n_txn_month'] >= 2) | 
    (monthly_activity['volume_month'] > 100)
)

print(f"   Meses com atividade: {len(monthly_activity):,}")
print(f"   Meses ativos (ajustado): {monthly_activity['is_active_adjusted'].sum():,}")

# ---------------------------------------------------------------------------
# Exportar datasets base
# ---------------------------------------------------------------------------

print("\n5. Exportando datasets base...")

# Dataset completo filtrado
df_filtered.to_csv(OUTPUT_DIR / "transactions_filtered.csv", index=False)
print(f"   OK transactions_filtered.csv ({len(df_filtered):,} linhas)")

# Ativações
activation_months.to_csv(OUTPUT_DIR / "activation_months_adjusted.csv", index=False)
print(f"   OK activation_months_adjusted.csv ({len(activation_months):,} clinicas)")

# Atividade mensal
monthly_activity.to_csv(OUTPUT_DIR / "monthly_activity_adjusted.csv", index=False)
print(f"   OK monthly_activity_adjusted.csv ({len(monthly_activity):,} linhas)")

print("\n" + "=" * 80)
print("DATASETS BASE CRIADOS - Pronto para visualizações")
print("=" * 80)
