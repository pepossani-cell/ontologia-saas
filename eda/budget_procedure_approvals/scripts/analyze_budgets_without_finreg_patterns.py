"""Análise de padrões históricos: budgets finished sem finreg"""

from pathlib import Path
import sys

import pandas as pd

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT))

from src.utils.snowflake_connection import run_query

SQL_TEMPORAL = """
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

budgets_with_finreg_monthly AS (
  SELECT
    DATE_TRUNC('month', b.created_at)::DATE AS created_month,
    COUNT(*)::NUMBER AS budgets_count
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
    AND b.created_at >= p.start_month
  GROUP BY 1
),

budgets_without_finreg_monthly AS (
  SELECT
    DATE_TRUNC('month', b.created_at)::DATE AS created_month,
    COUNT(*)::NUMBER AS budgets_count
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
  GROUP BY 1
)

SELECT
  COALESCE(w.month, wo.month) AS created_month,
  COALESCE(w.budgets_count, 0) AS with_finreg,
  COALESCE(wo.budgets_count, 0) AS without_finreg,
  COALESCE(wo.budgets_count, 0)::FLOAT / NULLIF(COALESCE(w.budgets_count, 0) + COALESCE(wo.budgets_count, 0), 0) * 100.0 AS pct_without_finreg
FROM (
  SELECT created_month AS month, budgets_count
  FROM budgets_with_finreg_monthly
) w
FULL OUTER JOIN (
  SELECT created_month AS month, budgets_count
  FROM budgets_without_finreg_monthly
) wo
  ON w.month = wo.month
ORDER BY created_month;
"""

SQL_CHARACTERISTICS = """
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

budgets_without_finreg AS (
  SELECT
    b.id AS budget_id,
    b.total_amount / 100.0 AS amount_reais,
    IFF(TYPEOF(b.metadata:procedures) = 'ARRAY', ARRAY_SIZE(b.metadata:procedures), NULL) AS procedures_cnt,
    b.clinic_id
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
)

SELECT
  COUNT(*)::NUMBER AS total_budgets,
  COUNT(DISTINCT clinic_id)::NUMBER AS distinct_clinics,
  APPROX_PERCENTILE(amount_reais, 0.25) AS p25_amount_reais,
  APPROX_PERCENTILE(amount_reais, 0.50) AS p50_amount_reais,
  APPROX_PERCENTILE(amount_reais, 0.75) AS p75_amount_reais,
  APPROX_PERCENTILE(amount_reais, 0.90) AS p90_amount_reais,
  APPROX_PERCENTILE(procedures_cnt, 0.25) AS p25_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.75) AS p75_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.90) AS p90_procedures,
  COUNT_IF(amount_reais = 0 OR amount_reais IS NULL)::NUMBER AS zero_amount_count,
  COUNT_IF(procedures_cnt IS NULL OR procedures_cnt = 0)::NUMBER AS zero_procedures_count
FROM budgets_without_finreg;
"""

SQL_TOP_CLINICS = """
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

budgets_without_finreg AS (
  SELECT
    b.id AS budget_id,
    b.clinic_id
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
)

SELECT
  clinic_id,
  COUNT(*)::NUMBER AS budgets_without_finreg_count
FROM budgets_without_finreg
GROUP BY 1
ORDER BY 2 DESC
LIMIT 20;
"""


def main():
    print("\n" + "=" * 80)
    print("ANALISE: Padroes historicos de budgets finished sem finreg")
    print("=" * 80)

    # 1) Análise temporal
    print("\n1. DISTRIBUICAO TEMPORAL (por mes de criacao)")
    print("-" * 80)
    df_temporal = run_query(SQL_TEMPORAL)
    if df_temporal is not None and not df_temporal.empty:
        df_temporal = df_temporal.copy()
        df_temporal["created_month"] = pd.to_datetime(df_temporal["CREATED_MONTH"])
        df_temporal["with_finreg"] = pd.to_numeric(df_temporal["WITH_FINREG"], errors="coerce").fillna(0)
        df_temporal["without_finreg"] = pd.to_numeric(df_temporal["WITHOUT_FINREG"], errors="coerce").fillna(0)
        df_temporal["pct_without_finreg"] = pd.to_numeric(df_temporal["PCT_WITHOUT_FINREG"], errors="coerce").fillna(0)

        # Mostrar últimos 12 meses ou todos se menos
        display_df = df_temporal.tail(12) if len(df_temporal) > 12 else df_temporal
        for _, row in display_df.iterrows():
            month_str = row["created_month"].strftime("%Y-%m")
            print(f"  {month_str}: COM={row['with_finreg']:>6.0f} | SEM={row['without_finreg']:>5.0f} | %SEM={row['pct_without_finreg']:>5.2f}%")

        # Identificar meses com maior % sem finreg
        max_pct_month = df_temporal.loc[df_temporal["pct_without_finreg"].idxmax()]
        print(f"\n  Mes com maior % sem finreg: {max_pct_month['created_month'].strftime('%Y-%m')} ({max_pct_month['pct_without_finreg']:.2f}%)")

    # 2) Características
    print("\n2. CARACTERISTICAS DOS BUDGETS SEM FINREG")
    print("-" * 80)
    df_char = run_query(SQL_CHARACTERISTICS)
    if df_char is not None and not df_char.empty:
        row = df_char.iloc[0]
        print(f"  Total budgets: {row['TOTAL_BUDGETS']:,.0f}")
        print(f"  Clinicas distintas: {row['DISTINCT_CLINICS']:,.0f}")
        print(f"\n  Valor (R$):")
        print(f"    p25={row['P25_AMOUNT_REAIS']:.2f} | p50={row['P50_AMOUNT_REAIS']:.2f} | p75={row['P75_AMOUNT_REAIS']:.2f} | p90={row['P90_AMOUNT_REAIS']:.2f}")
        print(f"    Budgets com valor zero/NULL: {row['ZERO_AMOUNT_COUNT']:,.0f} ({row['ZERO_AMOUNT_COUNT']/row['TOTAL_BUDGETS']*100:.2f}%)")
        print(f"\n  Procedures por budget:")
        print(f"    p25={row['P25_PROCEDURES']:.0f} | p50={row['P50_PROCEDURES']:.0f} | p75={row['P75_PROCEDURES']:.0f} | p90={row['P90_PROCEDURES']:.0f}")
        print(f"    Budgets sem procedures: {row['ZERO_PROCEDURES_COUNT']:,.0f} ({row['ZERO_PROCEDURES_COUNT']/row['TOTAL_BUDGETS']*100:.2f}%)")

    # 3) Top clinics
    print("\n3. TOP 10 CLINICAS COM MAIS BUDGETS SEM FINREG")
    print("-" * 80)
    df_clinics = run_query(SQL_TOP_CLINICS)
    if df_clinics is not None and not df_clinics.empty:
        for i, (_, row) in enumerate(df_clinics.head(10).iterrows(), 1):
            print(f"  {i:2d}. clinic_id={row['CLINIC_ID']:>10} | budgets={row['BUDGETS_WITHOUT_FINREG_COUNT']:>4.0f}")

    print("\n" + "=" * 80)


if __name__ == "__main__":
    main()
