"""Gráfico: Quantidade de procedimentos em orçamentos aprovados vs não aprovados"""

from pathlib import Path
import sys

import pandas as pd
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
import numpy as np

ROOT = Path(__file__).resolve().parents[4]
BASE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from src.utils.snowflake_connection import run_query

# Query SQL
SQL_QUERY = """
WITH budgets_com_procedures AS (
  SELECT
    b.id AS budget_id,
    b.status,
    CASE
      WHEN b.status = 'finished' THEN 'aprovado'
      ELSE 'nao_aprovado'
    END AS status_grupo,
    COALESCE(b.metadata:checkouts[0].payment_method::STRING, 'NULL') AS payment_method,
    IFF(TYPEOF(b.metadata:procedures) = 'ARRAY', ARRAY_SIZE(b.metadata:procedures), 0) AS procedures_cnt,
    b.total_amount / 100.0 AS amount_reais
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  WHERE b.discarded_at IS NULL
    AND b.created_at >= '2024-01-01'::DATE
    AND b.created_at < DATE_TRUNC('month', CURRENT_DATE())::DATE
)

SELECT
  status_grupo,
  payment_method,
  COUNT(DISTINCT budget_id)::NUMBER AS budgets_count,
  APPROX_PERCENTILE(procedures_cnt, 0.25) AS p25_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.75) AS p75_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.90) AS p90_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.95) AS p95_procedures,
  MAX(procedures_cnt) AS max_procedures,
  COUNT_IF(procedures_cnt = 0)::NUMBER AS budgets_sem_procedures,
  COUNT_IF(procedures_cnt = 1)::NUMBER AS budgets_1_procedure,
  COUNT_IF(procedures_cnt BETWEEN 2 AND 5)::NUMBER AS budgets_2_5_procedures,
  COUNT_IF(procedures_cnt > 5)::NUMBER AS budgets_mais_5_procedures
FROM budgets_com_procedures
GROUP BY 1, 2
ORDER BY status_grupo, payment_method;
"""


def main():
    print("Gerando gráfico: Quantidade de procedimentos - Aprovados vs Não Aprovados")
    
    df = run_query(SQL_QUERY)
    
    if df is None or df.empty:
        print("Nenhum dado retornado.")
        return
    
    # Preparar dados
    df["status_grupo"] = df["STATUS_GRUPO"].astype("string")
    df["payment_method"] = df["PAYMENT_METHOD"].astype("string")
    df["budgets_count"] = pd.to_numeric(df["BUDGETS_COUNT"], errors="coerce").fillna(0)
    df["p25_procedures"] = pd.to_numeric(df["P25_PROCEDURES"], errors="coerce").fillna(0)
    df["p50_procedures"] = pd.to_numeric(df["P50_PROCEDURES"], errors="coerce").fillna(0)
    df["p75_procedures"] = pd.to_numeric(df["P75_PROCEDURES"], errors="coerce").fillna(0)
    df["p90_procedures"] = pd.to_numeric(df["P90_PROCEDURES"], errors="coerce").fillna(0)
    df["p95_procedures"] = pd.to_numeric(df["P95_PROCEDURES"], errors="coerce").fillna(0)
    df["max_procedures"] = pd.to_numeric(df["MAX_PROCEDURES"], errors="coerce").fillna(0)
    df["budgets_sem_procedures"] = pd.to_numeric(df["BUDGETS_SEM_PROCEDURES"], errors="coerce").fillna(0)
    df["budgets_1_procedure"] = pd.to_numeric(df["BUDGETS_1_PROCEDURE"], errors="coerce").fillna(0)
    df["budgets_2_5_procedures"] = pd.to_numeric(df["BUDGETS_2_5_PROCEDURES"], errors="coerce").fillna(0)
    df["budgets_mais_5_procedures"] = pd.to_numeric(df["BUDGETS_MAIS_5_PROCEDURES"], errors="coerce").fillna(0)
    
    # Separar dados
    aprovados = df[df["status_grupo"] == "aprovado"]
    nao_aprovados = df[df["status_grupo"] == "nao_aprovado"]
    
    # Criar figura com múltiplos subplots
    fig = plt.figure(figsize=(16, 10))
    gs = fig.add_gridspec(2, 2, hspace=0.3, wspace=0.3)
    
    # ===== SUBPLOT 1: Percentis por Payment Method (NULL destacado) =====
    ax1 = fig.add_subplot(gs[0, 0])
    
    # Filtrar apenas NULL para destacar
    null_aprov = aprovados[aprovados["payment_method"] == "NULL"]
    null_nao_aprov = nao_aprovados[nao_aprovados["payment_method"] == "NULL"]
    
    if not null_aprov.empty and not null_nao_aprov.empty:
        aprov_row = null_aprov.iloc[0]
        nao_aprov_row = null_nao_aprov.iloc[0]
        
        percentis = ['p25', 'p50', 'p75', 'p90']
        aprov_vals = [
            aprov_row['p25_procedures'],
            aprov_row['p50_procedures'],
            aprov_row['p75_procedures'],
            aprov_row['p90_procedures']
        ]
        nao_aprov_vals = [
            nao_aprov_row['p25_procedures'],
            nao_aprov_row['p50_procedures'],
            nao_aprov_row['p75_procedures'],
            nao_aprov_row['p90_procedures']
        ]
        
        x = np.arange(len(percentis))
        width = 0.35
        
        bars1 = ax1.bar(x - width/2, aprov_vals, width, label='Aprovados', color='#2ecc71', alpha=0.8)
        bars2 = ax1.bar(x + width/2, nao_aprov_vals, width, label='Não Aprovados', color='#e74c3c', alpha=0.8)
        
        ax1.set_xlabel('Percentil', fontsize=11, fontweight='bold')
        ax1.set_ylabel('Quantidade de Procedimentos', fontsize=11, fontweight='bold')
        ax1.set_title('Payment Method NULL: Distribuição de Procedimentos\n(Ofertas/Propostas Comerciais)', 
                      fontsize=12, fontweight='bold', pad=15)
        ax1.set_xticks(x)
        ax1.set_xticklabels(percentis)
        ax1.legend(fontsize=10)
        ax1.grid(axis='y', alpha=0.3, linestyle='--')
        
        # Adicionar valores nas barras
        for bars in [bars1, bars2]:
            for bar in bars:
                height = bar.get_height()
                ax1.text(bar.get_x() + bar.get_width()/2., height,
                        f'{int(height)}',
                        ha='center', va='bottom', fontsize=9)
    
    # ===== SUBPLOT 2: Distribuição por Faixas (NULL) =====
    ax2 = fig.add_subplot(gs[0, 1])
    
    if not null_aprov.empty and not null_nao_aprov.empty:
        aprov_row = null_aprov.iloc[0]
        nao_aprov_row = null_nao_aprov.iloc[0]
        
        faixas = ['0 proc', '1 proc', '2-5 proc', '>5 proc']
        aprov_counts = [
            aprov_row['budgets_sem_procedures'],
            aprov_row['budgets_1_procedure'],
            aprov_row['budgets_2_5_procedures'],
            aprov_row['budgets_mais_5_procedures']
        ]
        nao_aprov_counts = [
            nao_aprov_row['budgets_sem_procedures'],
            nao_aprov_row['budgets_1_procedure'],
            nao_aprov_row['budgets_2_5_procedures'],
            nao_aprov_row['budgets_mais_5_procedures']
        ]
        
        # Calcular percentuais
        total_aprov = sum(aprov_counts)
        total_nao_aprov = sum(nao_aprov_counts)
        
        aprov_pct = [c/total_aprov*100 if total_aprov > 0 else 0 for c in aprov_counts]
        nao_aprov_pct = [c/total_nao_aprov*100 if total_nao_aprov > 0 else 0 for c in nao_aprov_counts]
        
        x = np.arange(len(faixas))
        width = 0.35
        
        bars1 = ax2.bar(x - width/2, aprov_pct, width, label='Aprovados', color='#2ecc71', alpha=0.8)
        bars2 = ax2.bar(x + width/2, nao_aprov_pct, width, label='Não Aprovados', color='#e74c3c', alpha=0.8)
        
        ax2.set_xlabel('Faixa de Procedimentos', fontsize=11, fontweight='bold')
        ax2.set_ylabel('Percentual de Orçamentos (%)', fontsize=11, fontweight='bold')
        ax2.set_title('Payment Method NULL: Distribuição por Faixas\n(% do total de orçamentos)', 
                      fontsize=12, fontweight='bold', pad=15)
        ax2.set_xticks(x)
        ax2.set_xticklabels(faixas)
        ax2.legend(fontsize=10)
        ax2.grid(axis='y', alpha=0.3, linestyle='--')
        
        # Adicionar valores nas barras
        for bars in [bars1, bars2]:
            for bar in bars:
                height = bar.get_height()
                ax2.text(bar.get_x() + bar.get_width()/2., height,
                        f'{height:.1f}%',
                        ha='center', va='bottom', fontsize=9)
    
    # ===== SUBPLOT 3: Comparação Geral (todos payment_methods) =====
    ax3 = fig.add_subplot(gs[1, 0])
    
    # Agregar todos os payment_methods
    aprovados_total = aprovados.groupby("status_grupo").agg({
        "budgets_sem_procedures": "sum",
        "budgets_1_procedure": "sum",
        "budgets_2_5_procedures": "sum",
        "budgets_mais_5_procedures": "sum"
    }).iloc[0] if not aprovados.empty else pd.Series()
    
    nao_aprovados_total = nao_aprovados.groupby("status_grupo").agg({
        "budgets_sem_procedures": "sum",
        "budgets_1_procedure": "sum",
        "budgets_2_5_procedures": "sum",
        "budgets_mais_5_procedures": "sum"
    }).iloc[0] if not nao_aprovados.empty else pd.Series()
    
    if not aprovados_total.empty and not nao_aprovados_total.empty:
        faixas = ['0 proc', '1 proc', '2-5 proc', '>5 proc']
        aprov_counts = [
            aprovados_total['budgets_sem_procedures'],
            aprovados_total['budgets_1_procedure'],
            aprovados_total['budgets_2_5_procedures'],
            aprovados_total['budgets_mais_5_procedures']
        ]
        nao_aprov_counts = [
            nao_aprovados_total['budgets_sem_procedures'],
            nao_aprovados_total['budgets_1_procedure'],
            nao_aprovados_total['budgets_2_5_procedures'],
            nao_aprovados_total['budgets_mais_5_procedures']
        ]
        
        # Calcular percentuais
        total_aprov = sum(aprov_counts)
        total_nao_aprov = sum(nao_aprov_counts)
        
        aprov_pct = [c/total_aprov*100 if total_aprov > 0 else 0 for c in aprov_counts]
        nao_aprov_pct = [c/total_nao_aprov*100 if total_nao_aprov > 0 else 0 for c in nao_aprov_counts]
        
        x = np.arange(len(faixas))
        width = 0.35
        
        bars1 = ax3.bar(x - width/2, aprov_pct, width, label='Aprovados', color='#2ecc71', alpha=0.8)
        bars2 = ax3.bar(x + width/2, nao_aprov_pct, width, label='Não Aprovados', color='#e74c3c', alpha=0.8)
        
        ax3.set_xlabel('Faixa de Procedimentos', fontsize=11, fontweight='bold')
        ax3.set_ylabel('Percentual de Orçamentos (%)', fontsize=11, fontweight='bold')
        ax3.set_title('Comparação Geral: Todos os Payment Methods\n(% do total de orçamentos)', 
                      fontsize=12, fontweight='bold', pad=15)
        ax3.set_xticks(x)
        ax3.set_xticklabels(faixas)
        ax3.legend(fontsize=10)
        ax3.grid(axis='y', alpha=0.3, linestyle='--')
        
        # Adicionar valores nas barras
        for bars in [bars1, bars2]:
            for bar in bars:
                height = bar.get_height()
                ax3.text(bar.get_x() + bar.get_width()/2., height,
                        f'{height:.1f}%',
                        ha='center', va='bottom', fontsize=9)
    
    # ===== SUBPLOT 4: Comparação p50 por Payment Method =====
    ax4 = fig.add_subplot(gs[1, 1])
    
    # Preparar dados para comparação
    all_methods = sorted(set(aprovados["payment_method"].unique()) | set(nao_aprovados["payment_method"].unique()))
    
    aprov_p50 = []
    nao_aprov_p50 = []
    methods_plot = []
    
    for method in all_methods:
        aprov = aprovados[aprovados["payment_method"] == method]
        nao_aprov = nao_aprovados[nao_aprovados["payment_method"] == method]
        
        if not aprov.empty and not nao_aprov.empty:
            methods_plot.append(method)
            aprov_p50.append(aprov.iloc[0]['p50_procedures'])
            nao_aprov_p50.append(nao_aprov.iloc[0]['p50_procedures'])
    
    if methods_plot:
        x = np.arange(len(methods_plot))
        width = 0.35
        
        # Destacar NULL
        colors_aprov = ['#f39c12' if m == 'NULL' else '#2ecc71' for m in methods_plot]
        colors_nao_aprov = ['#e67e22' if m == 'NULL' else '#e74c3c' for m in methods_plot]
        
        bars1 = ax4.bar(x - width/2, aprov_p50, width, label='Aprovados', color=colors_aprov, alpha=0.8)
        bars2 = ax4.bar(x + width/2, nao_aprov_p50, width, label='Não Aprovados', color=colors_nao_aprov, alpha=0.8)
        
        ax4.set_xlabel('Payment Method', fontsize=11, fontweight='bold')
        ax4.set_ylabel('p50 Procedimentos', fontsize=11, fontweight='bold')
        ax4.set_title('Mediana (p50) de Procedimentos por Payment Method\n(NULL destacado em laranja)', 
                      fontsize=12, fontweight='bold', pad=15)
        ax4.set_xticks(x)
        ax4.set_xticklabels(methods_plot, rotation=45, ha='right')
        ax4.legend(fontsize=10)
        ax4.grid(axis='y', alpha=0.3, linestyle='--')
        
        # Adicionar valores nas barras
        for bars in [bars1, bars2]:
            for bar in bars:
                height = bar.get_height()
                ax4.text(bar.get_x() + bar.get_width()/2., height,
                        f'{int(height)}',
                        ha='center', va='bottom', fontsize=8)
    
    # Título geral
    fig.suptitle('Orçamentos Não Aprovados têm Mais Procedimentos\n(Ofertas/Propostas Comerciais são mais complexas)', 
                 fontsize=14, fontweight='bold', y=0.98)
    
    # Salvar
    output_file = BASE / "plots" / "procedures_by_approval_status.png"
    plt.savefig(output_file, dpi=300, bbox_inches='tight')
    print(f"\nGráfico salvo em: {output_file}")
    
    plt.close()


if __name__ == "__main__":
    main()
