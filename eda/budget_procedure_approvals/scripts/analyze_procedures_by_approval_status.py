"""Análise: Quantidade de procedimentos em orçamentos aprovados vs não aprovados"""

from pathlib import Path
import sys

import pandas as pd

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
    print("=" * 80)
    print("ANALISE: Quantidade de procedimentos - Aprovados vs Nao Aprovados")
    print("=" * 80)
    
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
    
    print("\n" + "=" * 80)
    print("1. DISTRIBUICAO DE PROCEDIMENTOS POR STATUS E PAYMENT METHOD")
    print("=" * 80)
    
    # Agrupar por status_grupo e payment_method
    aprovados = df[df["status_grupo"] == "aprovado"]
    nao_aprovados = df[df["status_grupo"] == "nao_aprovado"]
    
    print(f"\n  {'Payment Method':<20} | {'Status':<15} | {'p25':>8} | {'p50':>8} | {'p75':>8} | {'p90':>8} | {'Max':>8}")
    print(f"  {'-' * 95}")
    
    all_methods = sorted(set(aprovados["payment_method"].unique()) | set(nao_aprovados["payment_method"].unique()))
    
    for method in all_methods:
        aprov = aprovados[aprovados["payment_method"] == method]
        nao_aprov = nao_aprovados[nao_aprovados["payment_method"] == method]
        
        if not aprov.empty:
            row = aprov.iloc[0]
            print(f"  {method:<20} | {'Aprovado':<15} | {row['p25_procedures']:>7.0f} | "
                  f"{row['p50_procedures']:>7.0f} | {row['p75_procedures']:>7.0f} | "
                  f"{row['p90_procedures']:>7.0f} | {row['max_procedures']:>7.0f}")
        
        if not nao_aprov.empty:
            row = nao_aprov.iloc[0]
            print(f"  {method:<20} | {'Nao Aprovado':<15} | {row['p25_procedures']:>7.0f} | "
                  f"{row['p50_procedures']:>7.0f} | {row['p75_procedures']:>7.0f} | "
                  f"{row['p90_procedures']:>7.0f} | {row['max_procedures']:>7.0f}")
    
    print("\n" + "=" * 80)
    print("2. DISTRIBUICAO POR FAIXAS DE PROCEDIMENTOS")
    print("=" * 80)
    
    print(f"\n  {'Payment Method':<20} | {'Status':<15} | {'0 proc':>10} | {'1 proc':>10} | {'2-5 proc':>12} | {'>5 proc':>10}")
    print(f"  {'-' * 90}")
    
    for method in all_methods:
        aprov = aprovados[aprovados["payment_method"] == method]
        nao_aprov = nao_aprovados[nao_aprovados["payment_method"] == method]
        
        if not aprov.empty:
            row = aprov.iloc[0]
            total = row["budgets_count"]
            print(f"  {method:<20} | {'Aprovado':<15} | {row['budgets_sem_procedures']:>9.0f} | "
                  f"{row['budgets_1_procedure']:>9.0f} | {row['budgets_2_5_procedures']:>11.0f} | "
                  f"{row['budgets_mais_5_procedures']:>9.0f}")
        
        if not nao_aprov.empty:
            row = nao_aprov.iloc[0]
            total = row["budgets_count"]
            print(f"  {method:<20} | {'Nao Aprovado':<15} | {row['budgets_sem_procedures']:>9.0f} | "
                  f"{row['budgets_1_procedure']:>9.0f} | {row['budgets_2_5_procedures']:>11.0f} | "
                  f"{row['budgets_mais_5_procedures']:>9.0f}")
    
    print("\n" + "=" * 80)
    print("3. COMPARACAO GERAL: Aprovados vs Nao Aprovados")
    print("=" * 80)
    
    # Agregar todos os payment_methods
    aprovados_total = aprovados.groupby("status_grupo").agg({
        "budgets_count": "sum",
        "p25_procedures": lambda x: x.iloc[0] if len(x) > 0 else 0,
        "p50_procedures": lambda x: x.iloc[0] if len(x) > 0 else 0,
        "p75_procedures": lambda x: x.iloc[0] if len(x) > 0 else 0,
        "p90_procedures": lambda x: x.iloc[0] if len(x) > 0 else 0,
        "budgets_sem_procedures": "sum",
        "budgets_1_procedure": "sum",
        "budgets_2_5_procedures": "sum",
        "budgets_mais_5_procedures": "sum"
    }).iloc[0] if not aprovados.empty else pd.Series()
    
    nao_aprovados_total = nao_aprovados.groupby("status_grupo").agg({
        "budgets_count": "sum",
        "p25_procedures": lambda x: x.iloc[0] if len(x) > 0 else 0,
        "p50_procedures": lambda x: x.iloc[0] if len(x) > 0 else 0,
        "p75_procedures": lambda x: x.iloc[0] if len(x) > 0 else 0,
        "p90_procedures": lambda x: x.iloc[0] if len(x) > 0 else 0,
        "budgets_sem_procedures": "sum",
        "budgets_1_procedure": "sum",
        "budgets_2_5_procedures": "sum",
        "budgets_mais_5_procedures": "sum"
    }).iloc[0] if not nao_aprovados.empty else pd.Series()
    
    # Recalcular percentis agregados (precisamos fazer isso na query ou recalcular)
    # Por enquanto, vamos usar a média ponderada ou mostrar por payment_method
    
    print(f"\n  {'Metrica':<30} | {'Aprovados':>15} | {'Nao Aprovados':>18}")
    print(f"  {'-' * 70}")
    
    if not aprovados_total.empty and not nao_aprovados_total.empty:
        print(f"  {'Total budgets':<30} | {aprovados_total['budgets_count']:>14,.0f} | {nao_aprovados_total['budgets_count']:>17,.0f}")
        print(f"  {'Budgets sem procedures':<30} | {aprovados_total['budgets_sem_procedures']:>14,.0f} | {nao_aprovados_total['budgets_sem_procedures']:>17,.0f}")
        print(f"  {'Budgets com 1 procedure':<30} | {aprovados_total['budgets_1_procedure']:>14,.0f} | {nao_aprovados_total['budgets_1_procedure']:>17,.0f}")
        print(f"  {'Budgets com 2-5 procedures':<30} | {aprovados_total['budgets_2_5_procedures']:>14,.0f} | {nao_aprovados_total['budgets_2_5_procedures']:>17,.0f}")
        print(f"  {'Budgets com >5 procedures':<30} | {aprovados_total['budgets_mais_5_procedures']:>14,.0f} | {nao_aprovados_total['budgets_mais_5_procedures']:>17,.0f}")
    
    print("\n" + "=" * 80)
    print("4. INSIGHTS: Payment Method NULL (Ofertas/Propostas Comerciais)")
    print("=" * 80)
    
    null_aprovados = aprovados[aprovados["payment_method"] == "NULL"]
    null_nao_aprovados = nao_aprovados[nao_aprovados["payment_method"] == "NULL"]
    
    if not null_aprovados.empty and not null_nao_aprovados.empty:
        aprov_row = null_aprovados.iloc[0]
        nao_aprov_row = null_nao_aprovados.iloc[0]
        
        print(f"\n  Aprovados (NULL):")
        print(f"    p50 procedures: {aprov_row['p50_procedures']:.0f}")
        print(f"    p90 procedures: {aprov_row['p90_procedures']:.0f}")
        print(f"    % sem procedures: {(aprov_row['budgets_sem_procedures']/aprov_row['budgets_count']*100):.2f}%")
        print(f"    % com 1 procedure: {(aprov_row['budgets_1_procedure']/aprov_row['budgets_count']*100):.2f}%")
        print(f"    % com 2-5 procedures: {(aprov_row['budgets_2_5_procedures']/aprov_row['budgets_count']*100):.2f}%")
        print(f"    % com >5 procedures: {(aprov_row['budgets_mais_5_procedures']/aprov_row['budgets_count']*100):.2f}%")
        
        print(f"\n  Nao Aprovados (NULL):")
        print(f"    p50 procedures: {nao_aprov_row['p50_procedures']:.0f}")
        print(f"    p90 procedures: {nao_aprov_row['p90_procedures']:.0f}")
        print(f"    % sem procedures: {(nao_aprov_row['budgets_sem_procedures']/nao_aprov_row['budgets_count']*100):.2f}%")
        print(f"    % com 1 procedure: {(nao_aprov_row['budgets_1_procedure']/nao_aprov_row['budgets_count']*100):.2f}%")
        print(f"    % com 2-5 procedures: {(nao_aprov_row['budgets_2_5_procedures']/nao_aprov_row['budgets_count']*100):.2f}%")
        print(f"    % com >5 procedures: {(nao_aprov_row['budgets_mais_5_procedures']/nao_aprov_row['budgets_count']*100):.2f}%")
        
        # Comparação
        if nao_aprov_row['p50_procedures'] > aprov_row['p50_procedures'] * 1.2:
            print(f"\n  [INSIGHT] Orcamentos nao aprovados (NULL) tem mais procedures em media:")
            print(f"    p50: {nao_aprov_row['p50_procedures']:.0f} vs {aprov_row['p50_procedures']:.0f} (aprovados)")
            print(f"    Isso pode indicar que ofertas complexas (mais procedures) tem menor taxa de fechamento.")
        
        if nao_aprov_row['budgets_sem_procedures'] / nao_aprov_row['budgets_count'] > 0.3:
            print(f"\n  [OBSERVACAO] {nao_aprov_row['budgets_sem_procedures']/nao_aprov_row['budgets_count']*100:.1f}% dos orcamentos nao aprovados (NULL) nao tem procedures")
            print(f"    Isso pode indicar orcamentos em fase inicial ou apenas de consulta/precificacao.")
    
    # Salvar resultados
    output_file = BASE / "data" / "procedures_analysis_by_approval_status.csv"
    df.to_csv(output_file, index=False)
    print(f"\n  [INFO] Resultados detalhados salvos em: {output_file}")


if __name__ == "__main__":
    main()
