"""Análise de conversão: Orçamentos aprovados vs não aprovados por payment_method
Interpretação: Orçamento não aprovado = venda não fechada (proxy)
"""

from pathlib import Path
import sys

import pandas as pd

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
  payment_method,
  status_grupo,
  COUNT(DISTINCT budget_id)::NUMBER AS budgets_count,
  SUM(amount_reais)::NUMBER AS total_amount,
  APPROX_PERCENTILE(amount_reais, 0.50) AS p50_amount,
  APPROX_PERCENTILE(amount_reais, 0.90) AS p90_amount
FROM budgets_com_payment_method
GROUP BY 1, 2
ORDER BY payment_method, status_grupo;
"""


def main():
    print("=" * 80)
    print("ANALISE DE CONVERSAO: Orcamentos por Payment Method")
    print("Interpretacao: Orcamento nao aprovado = venda nao fechada (proxy)")
    print("=" * 80)
    
    df = run_query(SQL_QUERY)
    
    if df is None or df.empty:
        print("Nenhum dado retornado.")
        return
    
    # Preparar dados
    df["payment_method"] = df["PAYMENT_METHOD"].astype("string")
    df["status_grupo"] = df["STATUS_GRUPO"].astype("string")
    df["budgets_count"] = pd.to_numeric(df["BUDGETS_COUNT"], errors="coerce").fillna(0)
    df["total_amount"] = pd.to_numeric(df["TOTAL_AMOUNT"], errors="coerce").fillna(0)
    df["p50_amount"] = pd.to_numeric(df["P50_AMOUNT"], errors="coerce").fillna(0)
    df["p90_amount"] = pd.to_numeric(df["P90_AMOUNT"], errors="coerce").fillna(0)
    
    # Agrupar por payment_method
    aprovados = df[df["status_grupo"] == "aprovado"].set_index("payment_method")
    nao_aprovados = df[df["status_grupo"] == "nao_aprovado"].set_index("payment_method")
    
    # Combinar dados
    all_methods = set(aprovados.index) | set(nao_aprovados.index)
    
    results = []
    for method in sorted(all_methods):
        aprov = aprovados.loc[method] if method in aprovados.index else pd.Series({
            "budgets_count": 0, "total_amount": 0, "p50_amount": 0, "p90_amount": 0
        })
        nao_aprov = nao_aprovados.loc[method] if method in nao_aprovados.index else pd.Series({
            "budgets_count": 0, "total_amount": 0, "p50_amount": 0, "p90_amount": 0
        })
        
        total_budgets = aprov["budgets_count"] + nao_aprov["budgets_count"]
        total_amount = aprov["total_amount"] + nao_aprov["total_amount"]
        
        taxa_conversao = (aprov["budgets_count"] / total_budgets * 100) if total_budgets > 0 else 0
        taxa_valor_conversao = (aprov["total_amount"] / total_amount * 100) if total_amount > 0 else 0
        
        oportunidade_perdida = nao_aprov["total_amount"]
        valor_convertido = aprov["total_amount"]
        
        results.append({
            "payment_method": method,
            "budgets_aprovados": aprov["budgets_count"],
            "budgets_nao_aprovados": nao_aprov["budgets_count"],
            "total_budgets": total_budgets,
            "taxa_conversao_volume": taxa_conversao,
            "valor_aprovado": valor_convertido,
            "valor_nao_aprovado": oportunidade_perdida,
            "total_valor": total_amount,
            "taxa_conversao_valor": taxa_valor_conversao,
            "p50_aprovado": aprov["p50_amount"],
            "p50_nao_aprovado": nao_aprov["p50_amount"],
            "p90_aprovado": aprov["p90_amount"],
            "p90_nao_aprovado": nao_aprov["p90_amount"],
        })
    
    df_results = pd.DataFrame(results)
    
    # Ordenar por oportunidade perdida (valor não aprovado)
    df_results = df_results.sort_values("valor_nao_aprovado", ascending=False)
    
    print("\n" + "=" * 80)
    print("1. TAXA DE CONVERSAO POR PAYMENT METHOD")
    print("=" * 80)
    print(f"\n  {'Payment Method':<20} | {'Taxa Conv.':>12} | {'Budgets':>15} | {'Valor (R$)':>18}")
    print(f"  {'-' * 75}")
    
    for _, row in df_results.iterrows():
        print(f"  {row['payment_method']:<20} | {row['taxa_conversao_volume']:>11.2f}% | "
              f"{row['budgets_aprovados']:>7.0f}/{row['total_budgets']:<7.0f} | "
              f"R$ {row['valor_aprovado']:>15,.2f}")
    
    print("\n" + "=" * 80)
    print("2. OPORTUNIDADE PERDIDA (Vendas nao fechadas)")
    print("=" * 80)
    print(f"\n  {'Payment Method':<20} | {'Valor Perdido (R$)':>20} | {'% do Total':>12} | {'Taxa Conv.':>12}")
    print(f"  {'-' * 75}")
    
    total_perdido = df_results["valor_nao_aprovado"].sum()
    
    for _, row in df_results.iterrows():
        if row["valor_nao_aprovado"] > 0:
            pct_total = (row["valor_nao_aprovado"] / total_perdido * 100) if total_perdido > 0 else 0
            print(f"  {row['payment_method']:<20} | {row['valor_nao_aprovado']:>20,.2f} | "
                  f"{pct_total:>11.2f}% | {row['taxa_conversao_valor']:>11.2f}%")
    
    print("\n" + "=" * 80)
    print("3. INSIGHTS DE NEGOCIO")
    print("=" * 80)
    
    # Insight 1: Payment method NULL
    null_row = df_results[df_results["payment_method"] == "NULL"].iloc[0]
    if null_row["taxa_conversao_volume"] < 50:
        print(f"\n  [ALTA PRIORIDADE] Payment Method NULL:")
        print(f"    - Taxa de conversao: {null_row['taxa_conversao_volume']:.2f}% (muito baixa)")
        print(f"    - Oportunidade perdida: R$ {null_row['valor_nao_aprovado']:,.2f}")
        print(f"    - Interpretacao: Orcamentos sem metodo de pagamento definido tem baixa taxa de fechamento")
        print(f"    - Acao sugerida: Incentivar definicao de metodo de pagamento durante criacao do orcamento")
    
    # Insight 2: Métodos com maior oportunidade perdida
    top_3_perdidos = df_results.head(3)
    print(f"\n  [OPORTUNIDADE] Top 3 payment methods com maior valor perdido:")
    for idx, row in top_3_perdidos.iterrows():
        if row["valor_nao_aprovado"] > 0:
            print(f"    {row['payment_method']}: R$ {row['valor_nao_aprovado']:,.2f} "
                  f"(taxa conversao: {row['taxa_conversao_valor']:.2f}%)")
    
    # Insight 3: Comparação de valores médios
    print(f"\n  [OBSERVACAO] Comparacao de valores (p50):")
    for _, row in df_results.iterrows():
        if row["p50_nao_aprovado"] > row["p50_aprovado"] * 1.5:
            print(f"    {row['payment_method']}: Orcamentos nao aprovados sao significativamente maiores")
            print(f"      (p50 aprovado: R$ {row['p50_aprovado']:,.2f} vs nao aprovado: R$ {row['p50_nao_aprovado']:,.2f})")
    
    # Insight 4: Métodos com melhor conversão
    top_conversao = df_results[df_results["total_budgets"] > 100].nlargest(3, "taxa_conversao_volume")
    print(f"\n  [BEST PRACTICE] Top 3 payment methods com melhor taxa de conversao (volume > 100):")
    for idx, row in top_conversao.iterrows():
        print(f"    {row['payment_method']}: {row['taxa_conversao_volume']:.2f}% "
              f"({row['budgets_aprovados']:.0f}/{row['total_budgets']:.0f} budgets)")
    
    print("\n" + "=" * 80)
    print("4. RESUMO EXECUTIVO")
    print("=" * 80)
    
    total_aprovado = df_results["valor_aprovado"].sum()
    total_nao_aprovado = df_results["valor_nao_aprovado"].sum()
    total_geral = total_aprovado + total_nao_aprovado
    
    print(f"\n  Total de orcamentos analisados: {df_results['total_budgets'].sum():,.0f}")
    print(f"  Valor total aprovado (vendas fechadas): R$ {total_aprovado:,.2f}")
    print(f"  Valor total nao aprovado (vendas nao fechadas): R$ {total_nao_aprovado:,.2f}")
    print(f"  Taxa de conversao geral (valor): {(total_aprovado/total_geral*100):.2f}%")
    print(f"\n  [OPORTUNIDADE] Se melhorassemos a taxa de conversao em 10 pontos percentuais:")
    print(f"    Ganho potencial: R$ {total_nao_aprovado * 0.10:,.2f}")
    
    # Salvar resultados
    output_file = BASE / "data" / "conversion_analysis_by_payment_method.csv"
    df_results.to_csv(output_file, index=False)
    print(f"\n  [INFO] Resultados detalhados salvos em: {output_file}")


if __name__ == "__main__":
    main()
