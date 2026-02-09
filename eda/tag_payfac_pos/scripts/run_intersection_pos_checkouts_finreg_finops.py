"""
Executa, no Snowflake, a query de interseção entre wide_summary e sinais POS
(checkouts, finreg, finops) e imprime contagens por window_days e K.

Uso:
  python -m eda.tag_payfac_pos.scripts.run_intersection_pos_checkouts_finreg_finops
  python -m eda.tag_payfac_pos.scripts.run_intersection_pos_checkouts_finreg_finops --k 1
  python -m eda.tag_payfac_pos.scripts.run_intersection_pos_checkouts_finreg_finops --k 1 3
"""
from __future__ import annotations

from pathlib import Path
import re
import sys

import pandas as pd

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT))

from src.utils.snowflake_connection import run_query  # noqa: E402
from eda.tag_payfac_pos.scripts.out_paths import resolve_out_dir  # noqa: E402


def _read_sql(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8").strip()


def _wide_sql_as_cte(k: int) -> str:
    raw = _read_sql("eda/tag_payfac_pos/sql/window__divide_balcao__wide_summary__v1.sql")
    raw = raw.replace("<<SAAS_MIN_TX_PER_SOURCE>>", str(k))
    # Remove trailing ORDER BY ; (só o do SELECT final)
    m = re.search(r"\nORDER BY\s+payfac_active_window DESC,", raw)
    if m:
        raw = raw[: m.start()].rstrip()
    if raw.rstrip().endswith(";"):
        raw = raw.rstrip()[:-1].rstrip()
    return raw


def _build_intersection_sql(k: int) -> str:
    wide_cte = _wide_sql_as_cte(k)
    return f"""
WITH
window_params AS (
  SELECT
    window_end::DATE     AS window_end,
    window_days,
    DATEADD('day', -window_days, window_end)::DATE AS window_start
  FROM (
    SELECT * FROM VALUES
      (CURRENT_DATE()::DATE, 7::NUMBER),
      (CURRENT_DATE()::DATE, 15::NUMBER),
      (CURRENT_DATE()::DATE, 30::NUMBER)
  ) v(window_end, window_days)
),

wide AS (
{wide_cte}
),

-- Eventos de checkout com POS (procedure + budget)
checkout_pos_events AS (
  SELECT clinic_id, DATEADD('hour', -3, created_at) AS created_at
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS
  WHERE point_of_sale_id IS NOT NULL AND discarded_at IS NULL
  UNION ALL
  SELECT clinic_id, DATEADD('hour', -3, created_at) AS created_at
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS
  WHERE point_of_sale_id IS NOT NULL
  -- sem discarded_at em BUDGET_CHECKOUTS
),

pos_checkouts_window AS (
  SELECT c.clinic_id, p.window_days, COUNT(*)::NUMBER AS cnt
  FROM checkout_pos_events c
  CROSS JOIN window_params p
  WHERE c.created_at IS NOT NULL
    AND c.created_at::DATE BETWEEN p.window_start AND p.window_end
  GROUP BY 1, 2
),

finreg_pos_window AS (
  SELECT f.clinic_id, p.window_days, COUNT(*)::NUMBER AS cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES f
  CROSS JOIN window_params p
  WHERE f.registry_type = 'point_of_sale'
    AND f.discarded_at IS NULL
    AND f.created_at IS NOT NULL
    AND f.created_at::DATE BETWEEN p.window_start AND p.window_end
  GROUP BY 1, 2
),

finops_pos_window AS (
  SELECT o.clinic_id, p.window_days, COUNT(*)::NUMBER AS cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_OPERATIONS o
  CROSS JOIN window_params p
  WHERE o.payment_method = 'point_of_sale'
    AND o.discarded_at IS NULL
    AND o.created_at IS NOT NULL
    AND o.created_at::DATE BETWEEN p.window_start AND p.window_end
  GROUP BY 1, 2
),

joined AS (
  SELECT
    w.clinic_id,
    w.window_days,
    w.payfac_active_window,
    COALESCE(pc.cnt, 0) AS pos_checkout_cnt,
    COALESCE(fr.cnt, 0) AS finreg_pos_cnt,
    COALESCE(fo.cnt, 0) AS finops_pos_cnt
  FROM wide w
  LEFT JOIN pos_checkouts_window pc ON pc.clinic_id = w.clinic_id AND pc.window_days = w.window_days
  LEFT JOIN finreg_pos_window   fr ON fr.clinic_id = w.clinic_id AND fr.window_days = w.window_days
  LEFT JOIN finops_pos_window   fo ON fo.clinic_id = w.clinic_id AND fo.window_days = w.window_days
)

SELECT
  window_days,
  COUNT(*) AS n_clinics,
  COUNT_IF(payfac_active_window) AS n_payfac_active,
  COUNT_IF(pos_checkout_cnt > 0) AS n_pos_checkout,
  COUNT_IF(finreg_pos_cnt > 0)   AS n_finreg_pos,
  COUNT_IF(finops_pos_cnt > 0)   AS n_finops_pos,
  COUNT_IF(payfac_active_window AND pos_checkout_cnt > 0) AS n_payfac_and_checkout,
  COUNT_IF(payfac_active_window AND finreg_pos_cnt > 0)   AS n_payfac_and_finreg_pos,
  COUNT_IF(payfac_active_window AND finops_pos_cnt > 0)   AS n_payfac_and_finops_pos
FROM joined
GROUP BY 1
ORDER BY 1
"""


def main() -> None:
    import argparse

    ap = argparse.ArgumentParser(description="Interseção wide_summary × checkouts/finreg/finops POS.")
    ap.add_argument("--k", type=int, nargs="+", default=[1, 3], help="Valores de K (saas_min_tx_per_source).")
    ap.add_argument(
        "--out-dir",
        type=str,
        default="@temp",
        help=(
            "Diretório para escrever CSV (se --write-csv for usado). "
            "Use \"@temp\" (default) para pasta temporária do sistema."
        ),
    )
    ap.add_argument(
        "--write-csv",
        action="store_true",
        help="Se definido, salva um CSV com o resultado (concatena Ks).",
    )
    args = ap.parse_args()

    rows: list[pd.DataFrame] = []
    for k in args.k:
        print(f"\n=== K = {k} ===")
        sql = _build_intersection_sql(k)
        df = run_query(sql)
        if df is None:
            print("run_query retornou None.")
            continue
        df.columns = [str(c).lower() for c in df.columns]
        df["k"] = int(k)
        print(df.to_string(index=False))
        rows.append(df)

    if args.write_csv and rows:
        out_dir = resolve_out_dir(root=ROOT, out_dir=str(args.out_dir), default_rel="eda/tag_payfac_pos/outputs")
        out_dir.mkdir(parents=True, exist_ok=True)
        out_path = out_dir / "window__intersection_pos_checkouts_finreg_finops.csv"
        pd.concat(rows, ignore_index=True).to_csv(out_path, index=False, encoding="utf-8")
        print(f"\nSaved: {out_path}")

    print("\nFim.")


if __name__ == "__main__":
    main()
