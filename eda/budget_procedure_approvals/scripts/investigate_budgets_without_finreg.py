"""Investigação adicional: budgets finished sem finreg
- Clínicas com budgets sem finreg têm POS da Capim?
- Ainda observamos budgets aprovados com finreg?
"""

from pathlib import Path
import sys

import pandas as pd

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT))

from src.utils.snowflake_connection import run_query

SQL_CLINICS_WITH_POS = """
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

-- Clínicas com budgets sem finreg
clinics_without_finreg AS (
  SELECT DISTINCT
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
),

-- Verificar se essas clínicas têm POS da Capim
-- (via POINTS_OF_SALE onde source = 'capim')
clinics_pos_info AS (
  SELECT
    cwf.clinic_id,
    COUNT(DISTINCT pos.id)::NUMBER AS pos_count,
    COUNT_IF(pos.source = 'capim')::NUMBER AS capim_pos_count
  FROM clinics_without_finreg cwf
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
    ON pos.clinic_id = cwf.clinic_id
      AND pos.discarded_at IS NULL
  GROUP BY 1
)

SELECT
  COUNT(*)::NUMBER AS total_clinics_without_finreg,
  COUNT_IF(pos_count > 0)::NUMBER AS clinics_with_any_pos,
  COUNT_IF(capim_pos_count > 0)::NUMBER AS clinics_with_capim_pos,
  COUNT_IF(pos_count = 0 OR pos_count IS NULL)::NUMBER AS clinics_without_pos,
  COUNT_IF(pos_count > 0 AND capim_pos_count = 0)::NUMBER AS clinics_with_pos_but_not_capim
FROM clinics_pos_info;
"""

SQL_RECENT_BUDGETS_WITH_FINREG = """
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
)

-- Budgets finished COM finreg por mês (últimos meses)
SELECT
  DATE_TRUNC('month', b.created_at)::DATE AS created_month,
  COUNT(DISTINCT b.id)::NUMBER AS budgets_with_finreg,
  COUNT(DISTINCT fr.id)::NUMBER AS finregs_count,
  COUNT(DISTINCT b.clinic_id)::NUMBER AS distinct_clinics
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
ORDER BY created_month DESC
LIMIT 12;
"""

SQL_COMPARISON_RECENT_MONTHS = """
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
    COUNT(DISTINCT b.id)::NUMBER AS budgets_count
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
    COUNT(DISTINCT b.id)::NUMBER AS budgets_count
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
  COALESCE(w.budgets_count, 0) + COALESCE(wo.budgets_count, 0) AS total_finished,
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
ORDER BY created_month DESC
LIMIT 6;
"""


def main():
    print("\n" + "=" * 80)
    print("INVESTIGACAO: Budgets finished sem finreg - Questoes adicionais")
    print("=" * 80)

    # 1) Clínicas com budgets sem finreg têm POS da Capim?
    print("\n1. CLINICAS COM BUDGETS SEM FINREG: Possuem POS da Capim?")
    print("-" * 80)
    df_pos = run_query(SQL_CLINICS_WITH_POS)
    if df_pos is not None and not df_pos.empty:
        row = df_pos.iloc[0]
        total = row['TOTAL_CLINICS_WITHOUT_FINREG']
        with_any_pos = row['CLINICS_WITH_ANY_POS']
        with_capim_pos = row['CLINICS_WITH_CAPIM_POS']
        without_pos = row['CLINICS_WITHOUT_POS']
        with_pos_not_capim = row['CLINICS_WITH_POS_BUT_NOT_CAPIM']
        
        print(f"  Total de clinicas com budgets sem finreg: {total:,.0f}")
        print(f"\n  Distribuicao por POS:")
        print(f"    - Com POS da Capim: {with_capim_pos:,.0f} ({with_capim_pos/total*100:.2f}%)")
        print(f"    - Com POS (mas nao Capim): {with_pos_not_capim:,.0f} ({with_pos_not_capim/total*100:.2f}%)")
        print(f"    - Sem POS: {without_pos:,.0f} ({without_pos/total*100:.2f}%)")
        print(f"    - Com qualquer POS: {with_any_pos:,.0f} ({with_any_pos/total*100:.2f}%)")

    # 2) Ainda observamos budgets aprovados com finreg?
    print("\n2. BUDGETS APROVADOS COM FINREG (ultimos 6 meses)")
    print("-" * 80)
    df_recent = run_query(SQL_COMPARISON_RECENT_MONTHS)
    if df_recent is not None and not df_recent.empty:
        df_recent = df_recent.copy()
        df_recent["created_month"] = pd.to_datetime(df_recent["CREATED_MONTH"])
        df_recent["with_finreg"] = pd.to_numeric(df_recent["WITH_FINREG"], errors="coerce").fillna(0)
        df_recent["without_finreg"] = pd.to_numeric(df_recent["WITHOUT_FINREG"], errors="coerce").fillna(0)
        df_recent["total_finished"] = pd.to_numeric(df_recent["TOTAL_FINISHED"], errors="coerce").fillna(0)
        df_recent["pct_without_finreg"] = pd.to_numeric(df_recent["PCT_WITHOUT_FINREG"], errors="coerce").fillna(0)

        print(f"  Mes       | COM finreg | SEM finreg | Total | % SEM")
        print(f"  {'-' * 60}")
        for _, row in df_recent.iterrows():
            month_str = row["created_month"].strftime("%Y-%m")
            print(f"  {month_str} | {row['with_finreg']:>10.0f} | {row['without_finreg']:>10.0f} | {row['total_finished']:>5.0f} | {row['pct_without_finreg']:>5.2f}%")
        
        # Resumo
        avg_with_finreg = df_recent["with_finreg"].mean()
        avg_without_finreg = df_recent["without_finreg"].mean()
        avg_pct_without = df_recent["pct_without_finreg"].mean()
        
        print(f"\n  Media (ultimos 6 meses):")
        print(f"    COM finreg: {avg_with_finreg:,.0f} budgets/mes")
        print(f"    SEM finreg: {avg_without_finreg:,.0f} budgets/mes")
        print(f"    % SEM finreg: {avg_pct_without:.2f}%")
        
        if avg_with_finreg > 0:
            print(f"\n  [CONFIRMADO] Sim, continuamos observando budgets aprovados com finreg.")
            print(f"    Volume medio: {avg_with_finreg:,.0f} budgets/mes com finreg")
        else:
            print(f"\n  [ATENCAO] Nao observamos budgets com finreg nos ultimos meses!")

    print("\n" + "=" * 80)


if __name__ == "__main__":
    main()
