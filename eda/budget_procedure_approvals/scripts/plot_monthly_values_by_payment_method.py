"""Plot: Valores mensais por payment_method - Aprovados vs Não Aprovados"""

from pathlib import Path
import sys

import pandas as pd
import matplotlib.pyplot as plt
import numpy as np

ROOT = Path(__file__).resolve().parents[4]
BASE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from src.utils.snowflake_connection import run_query

# Query SQL
SQL_QUERY = """
WITH budgets_com_payment_method AS (
  SELECT
    b.id AS budget_id,
    DATE_TRUNC('month', b.created_at)::DATE AS month,
    b.status,
    CASE
      WHEN b.status = 'finished' THEN 'aprovado'
      ELSE 'nao_aprovado'
    END AS status_grupo,
    COALESCE(b.metadata:checkouts[0].payment_method::STRING, 'NULL') AS payment_method,
    b.total_amount / 100.0 AS amount_reais,
    b.created_at
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  WHERE b.discarded_at IS NULL
    AND b.created_at >= '2024-01-01'::DATE
    AND b.created_at < DATE_TRUNC('month', CURRENT_DATE())::DATE
)

SELECT
  month,
  status_grupo,
  payment_method,
  COUNT(DISTINCT budget_id)::NUMBER AS budgets_count,
  SUM(amount_reais)::NUMBER AS total_amount,
  APPROX_PERCENTILE(amount_reais, 0.50) AS p50_amount,
  APPROX_PERCENTILE(amount_reais, 0.90) AS p90_amount
FROM budgets_com_payment_method
GROUP BY 1, 2, 3
ORDER BY month DESC, status_grupo, payment_method;
"""


def main():
    print("Executando query...")
    df = run_query(SQL_QUERY)
    
    if df is None or df.empty:
        print("Nenhum dado retornado.")
        return
    
    # Preparar dados
    df["month"] = pd.to_datetime(df["MONTH"])
    df["status_grupo"] = df["STATUS_GRUPO"].astype("string")
    df["payment_method"] = df["PAYMENT_METHOD"].astype("string")
    df["budgets_count"] = pd.to_numeric(df["BUDGETS_COUNT"], errors="coerce").fillna(0)
    df["total_amount"] = pd.to_numeric(df["TOTAL_AMOUNT"], errors="coerce").fillna(0)
    df["p50_amount"] = pd.to_numeric(df["P50_AMOUNT"], errors="coerce").fillna(0)
    df["p90_amount"] = pd.to_numeric(df["P90_AMOUNT"], errors="coerce").fillna(0)
    
    # Filtrar últimos 12 meses
    max_month = df["month"].max()
    min_month = max_month - pd.DateOffset(months=11)
    df = df[df["month"] >= min_month].copy()
    
    # Ordenar payment_methods por volume total (aprovados)
    aprovados_totals = df[df["status_grupo"] == "aprovado"].groupby("payment_method")["total_amount"].sum().sort_values(ascending=False)
    payment_methods_ordered = aprovados_totals.index.tolist()
    
    # Criar figura com subplots
    n_methods = len(payment_methods_ordered)
    n_cols = 3
    n_rows = (n_methods + n_cols - 1) // n_cols
    
    fig, axes = plt.subplots(n_rows, n_cols, figsize=(18, 6 * n_rows))
    fig.suptitle('Valores Mensais por Payment Method: Aprovados vs Não Aprovados\n(Últimos 12 meses)', 
                 fontsize=16, fontweight='bold')
    
    if not isinstance(axes, np.ndarray):
        axes = np.array([[axes]])
    axes_flat = axes.flatten()
    
    for idx, method in enumerate(payment_methods_ordered):
        ax = axes_flat[idx]
        
        # Dados para este payment_method
        df_method = df[df["payment_method"] == method].copy()
        
        # Aprovados
        df_aprovados = df_method[df_method["status_grupo"] == "aprovado"].sort_values("month")
        # Não aprovados
        df_nao_aprovados = df_method[df_method["status_grupo"] == "nao_aprovado"].sort_values("month")
        
        # Calcular percentual de representatividade (aprovados)
        total_aprovados = df_aprovados["total_amount"].sum()
        total_geral = df_method["total_amount"].sum()
        pct_aprovados = (total_aprovados / total_geral * 100) if total_geral > 0 else 0
        
        # Plotar valores totais
        if not df_aprovados.empty:
            ax.plot(df_aprovados["month"], df_aprovados["total_amount"] / 1e6, 
                   marker='o', label='Aprovados', linewidth=2, markersize=4, color='#2ecc71')
        
        if not df_nao_aprovados.empty:
            ax.plot(df_nao_aprovados["month"], df_nao_aprovados["total_amount"] / 1e6, 
                   marker='s', label='Não Aprovados', linewidth=2, markersize=4, color='#e74c3c')
        
        ax.set_title(f'{method}\n({pct_aprovados:.1f}% aprovados)', fontsize=11, fontweight='bold')
        ax.set_xlabel('Mês', fontsize=9)
        ax.set_ylabel('Valor Total (R$ milhões)', fontsize=9)
        ax.grid(True, alpha=0.3)
        ax.legend(fontsize=8)
        ax.tick_params(axis='x', rotation=45, labelsize=8)
        ax.tick_params(axis='y', labelsize=8)
        
        # Formatar eixo X
        ax.xaxis.set_major_formatter(plt.matplotlib.dates.DateFormatter('%Y-%m'))
    
    # Ocultar subplots vazios
    for idx in range(len(payment_methods_ordered), len(axes_flat)):
        axes_flat[idx].set_visible(False)
    
    plt.tight_layout()
    
    # Salvar
    output_file = BASE / "plots" / "monthly_values_by_payment_method.png"
    plt.savefig(output_file, dpi=300, bbox_inches='tight')
    print(f"Grafigo salvo em: {output_file}")
    
    plt.close()


if __name__ == "__main__":
    main()
