"""Comparação: distribuição de procedures por budget
(1) Budgets finished COM finreg (atual)
(2) Budgets finished SEM finreg
(3) Todos budgets finished
"""

from pathlib import Path
import sys

import pandas as pd

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT))

from src.utils.snowflake_connection import run_query

SQL_COMPARISON = """
WITH params AS (
  SELECT
    MIN(DATE_TRUNC('month', fr.created_at))::DATE AS start_month,
    'budget' AS budget_source,
    'revenue' AS kind
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS pc
  JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
    ON fr.id = pc.financial_registry_id
  WHERE pc.financial_registry_id IS NOT NULL
    AND fr.created_at IS NOT NULL
    AND fr.source = 'procedure'
    AND fr.kind = 'revenue'
),

-- (1) Budgets finished COM finreg
budgets_with_finreg AS (
  SELECT DISTINCT
    fr.budget_id,
    IFF(TYPEOF(b.metadata:procedures) = 'ARRAY', ARRAY_SIZE(b.metadata:procedures), NULL) AS procedures_cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
    ON b.id = fr.budget_id
  CROSS JOIN params p
  WHERE fr.budget_id IS NOT NULL
    AND fr.created_at IS NOT NULL
    AND fr.created_at >= p.start_month
    AND fr.source = p.budget_source
    AND fr.kind = p.kind
    AND b.status = 'finished'
    AND b.discarded_at IS NULL
),

-- (2) Budgets finished SEM finreg (no período)
budgets_without_finreg AS (
  SELECT
    b.id AS budget_id,
    IFF(TYPEOF(b.metadata:procedures) = 'ARRAY', ARRAY_SIZE(b.metadata:procedures), NULL) AS procedures_cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  CROSS JOIN params p
  WHERE b.status = 'finished'
    AND b.discarded_at IS NULL
    AND b.created_at >= p.start_month
    AND NOT EXISTS (
      SELECT 1
      FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
      WHERE fr.budget_id = b.id
        AND fr.created_at >= p.start_month
        AND fr.source = p.budget_source
        AND fr.kind = p.kind
    )
),

-- (3) Todos budgets finished
all_finished_budgets AS (
  SELECT
    b.id AS budget_id,
    IFF(TYPEOF(b.metadata:procedures) = 'ARRAY', ARRAY_SIZE(b.metadata:procedures), NULL) AS procedures_cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  CROSS JOIN params p
  WHERE b.status = 'finished'
    AND b.discarded_at IS NULL
    AND b.created_at >= p.start_month
)

-- Resumo agregado por cohort
SELECT
  'with_finreg' AS cohort,
  COUNT(*)::NUMBER AS total_budgets,
  COUNT_IF(procedures_cnt IS NOT NULL)::NUMBER AS budgets_with_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.25) AS p25,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50,
  APPROX_PERCENTILE(procedures_cnt, 0.75) AS p75,
  APPROX_PERCENTILE(procedures_cnt, 0.90) AS p90
FROM budgets_with_finreg

UNION ALL

SELECT
  'without_finreg' AS cohort,
  COUNT(*)::NUMBER AS total_budgets,
  COUNT_IF(procedures_cnt IS NOT NULL)::NUMBER AS budgets_with_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.25) AS p25,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50,
  APPROX_PERCENTILE(procedures_cnt, 0.75) AS p75,
  APPROX_PERCENTILE(procedures_cnt, 0.90) AS p90
FROM budgets_without_finreg

UNION ALL

SELECT
  'all_finished' AS cohort,
  COUNT(*)::NUMBER AS total_budgets,
  COUNT_IF(procedures_cnt IS NOT NULL)::NUMBER AS budgets_with_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.25) AS p25,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50,
  APPROX_PERCENTILE(procedures_cnt, 0.75) AS p75,
  APPROX_PERCENTILE(procedures_cnt, 0.90) AS p90
FROM all_finished_budgets

ORDER BY cohort;
"""


def main():
    df = run_query(SQL_COMPARISON)
    if df is None or df.empty:
        print("Query retornou vazia.")
        return

    print("\n" + "=" * 80)
    print("COMPARAÇÃO: Distribuição de procedures por budget")
    print("=" * 80)
    print("\nCohortes:")
    print("  - with_finreg: Budgets finished COM finreg (atual)")
    print("  - without_finreg: Budgets finished SEM finreg no período")
    print("  - all_finished: Todos budgets finished no período")
    print("\n" + "-" * 80)
    print(df.to_string(index=False))
    print("\n" + "=" * 80)

    # Análise de diferenças
    if len(df) >= 3:
        with_finreg = df[df["COHORT"] == "with_finreg"].iloc[0]
        without_finreg = df[df["COHORT"] == "without_finreg"].iloc[0]
        all_finished = df[df["COHORT"] == "all_finished"].iloc[0]

        print("\nAnálise de diferenças:")
        print(f"\n1. Total de budgets:")
        print(f"   COM finreg: {with_finreg['TOTAL_BUDGETS']:,.0f}")
        print(f"   SEM finreg: {without_finreg['TOTAL_BUDGETS']:,.0f}")
        print(f"   TODOS:      {all_finished['TOTAL_BUDGETS']:,.0f}")
        print(f"   % sem finreg: {(without_finreg['TOTAL_BUDGETS'] / all_finished['TOTAL_BUDGETS'] * 100):.2f}%")

        print(f"\n2. Mediana (p50) de procedures por budget:")
        print(f"   COM finreg: {with_finreg['P50']:.2f}")
        print(f"   SEM finreg: {without_finreg['P50']:.2f}")
        print(f"   TODOS:      {all_finished['P50']:.2f}")

        diff_p50 = abs(with_finreg['P50'] - all_finished['P50'])
        if diff_p50 > 0.1:
            print(f"\n   [ATENCAO] Diferenca significativa na mediana: {diff_p50:.2f}")
        else:
            print(f"\n   [OK] Diferenca pequena na mediana: {diff_p50:.2f}")
        
        print(f"\n3. Percentis superiores (p75, p90):")
        print(f"   COM finreg: p75={with_finreg['P75']:.0f}, p90={with_finreg['P90']:.0f}")
        print(f"   SEM finreg: p75={without_finreg['P75']:.0f}, p90={without_finreg['P90']:.0f}")
        print(f"   TODOS:      p75={all_finished['P75']:.0f}, p90={all_finished['P90']:.0f}")


if __name__ == "__main__":
    main()
