from __future__ import annotations

from dataclasses import dataclass
from math import ceil
from pathlib import Path
import sys

import matplotlib.dates as mdates
import matplotlib.pyplot as plt
import pandas as pd
import numpy as np

ROOT = Path(__file__).resolve().parents[4]
BASE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from src.utils.snowflake_connection import run_query


@dataclass(frozen=True)
class PlotConfig:
    # Domain filters (keep explicit so the plot is interpretable)
    financial_registry_source: str = "budget"
    financial_registry_kind: str = "revenue"
    # Bucketing
    max_methods_to_facet: int = 12
    facet_cols: int = 3


SQL = """
WITH finreg_payment_method AS (
  SELECT
    fr.id AS financial_registry_id,
    fr.budget_id,
    DATE_TRUNC('month', fr.created_at)::DATE AS month,
    (fr.amount / 100.0) AS amount_reais,
    CASE
      WHEN COUNT(DISTINCT fo.payment_method) = 0 THEN '__NULL__'
      WHEN COUNT(DISTINCT fo.payment_method) = 1 THEN MIN(fo.payment_method)
      ELSE '__MULTI__'
    END AS payment_method
  FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_OPERATIONS fo
    ON fo.financial_registry_id = fr.id
  JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
    ON b.id = fr.budget_id
  WHERE fr.budget_id IS NOT NULL
    AND fr.created_at IS NOT NULL
    AND fr.source = %(source)s
    AND fr.kind = %(kind)s
    AND b.status = 'finished'
    AND b.discarded_at IS NULL
  GROUP BY 1, 2, 3, 4
)
SELECT
  month,
  payment_method,
  COUNT(DISTINCT budget_id)::NUMBER AS budgets,
  COUNT(DISTINCT financial_registry_id)::NUMBER AS finregs,
  APPROX_PERCENTILE(amount_reais, 0.25) AS p25_reais,
  APPROX_PERCENTILE(amount_reais, 0.50) AS p50_reais,
  APPROX_PERCENTILE(amount_reais, 0.75) AS p75_reais,
  APPROX_PERCENTILE(amount_reais, 0.90) AS p90_reais
FROM finreg_payment_method
GROUP BY 1, 2
ORDER BY 1, 2;
"""


def _format_month_axis(ax) -> None:
    ax.xaxis.set_major_locator(mdates.MonthLocator(interval=3))
    ax.xaxis.set_major_formatter(mdates.DateFormatter("%Y-%m"))
    ax.tick_params(axis="x", rotation=45, labelsize=8)


def _maybe_bucket_methods(df: pd.DataFrame, cfg: PlotConfig) -> pd.DataFrame:
    methods = (
        df.groupby("payment_method", as_index=False)["budgets"]
        .sum()
        .sort_values("budgets", ascending=False)
    )
    if len(methods) <= cfg.max_methods_to_facet:
        return df

    keep = set(methods.head(cfg.max_methods_to_facet - 1)["payment_method"].tolist())
    df = df.copy()
    df["payment_method_bucketed"] = df["payment_method"].where(
        df["payment_method"].isin(keep), "__OTHER__"
    )

    agg = (
        df.groupby(["month", "payment_method_bucketed"], as_index=False)
        .agg(
            budgets=("budgets", "sum"),
            finregs=("finregs", "sum"),
            # quantiles can't be re-aggregated correctly; keep NaN for __OTHER__
            p25_reais=("p25_reais", "mean"),
            p50_reais=("p50_reais", "mean"),
            p75_reais=("p75_reais", "mean"),
            p90_reais=("p90_reais", "mean"),
        )
        .rename(columns={"payment_method_bucketed": "payment_method"})
    )
    return agg


def main() -> None:
    cfg = PlotConfig()

    # Snowflake connector doesn't support param-binding in our helper, so interpolate safely.
    query = (
        SQL.replace("%(source)s", f"'{cfg.financial_registry_source}'")
        .replace("%(kind)s", f"'{cfg.financial_registry_kind}'")
        .strip()
    )

    df = run_query(query)
    if df is None or df.empty:
        raise SystemExit("Query returned no data.")

    df = df.copy()
    df["month"] = pd.to_datetime(df["MONTH"])
    df["payment_method"] = df["PAYMENT_METHOD"].astype("string").fillna("__NULL__")
    for col in [
        "BUDGETS",
        "FINREGS",
        "P25_REAIS",
        "P50_REAIS",
        "P75_REAIS",
        "P90_REAIS",
    ]:
        df[col.lower()] = pd.to_numeric(df[col], errors="coerce")

    df = df[
        [
            "month",
            "payment_method",
            "budgets",
            "finregs",
            "p25_reais",
            "p50_reais",
            "p75_reais",
            "p90_reais",
        ]
    ].sort_values(["payment_method", "month"])

    df = _maybe_bucket_methods(df, cfg)

    method_totals = (
        df.groupby("payment_method", as_index=True)["budgets"].sum().sort_values(ascending=False)
    )
    total_all = float(method_totals.sum()) if len(method_totals) else 0.0
    method_share_pct = (
        (method_totals / total_all * 100.0).to_dict() if total_all > 0 else {}
    )

    methods = method_totals.index.tolist()
    n = len(methods)
    ncols = cfg.facet_cols
    nrows = ceil(n / ncols)

    fig, axes = plt.subplots(
        nrows=nrows,
        ncols=ncols,
        figsize=(5.6 * ncols, 2.6 * nrows),
        sharex=True,
        constrained_layout=True,
    )
    if isinstance(axes, np.ndarray):
        axes = axes
    else:
        axes = np.array([[axes]])

    for i, method in enumerate(methods):
        r, c = divmod(i, ncols)
        ax = axes[r][c]
        sub = df[df["payment_method"] == method].sort_values("month")

        # Left axis: budgets count
        ax.bar(
            sub["month"],
            sub["budgets"],
            width=25,  # days (approx); works ok for monthly buckets
            alpha=0.35,
            color="#4C78A8",
            label="budgets",
        )
        share = method_share_pct.get(method, 0.0)
        ax.set_title(f"payment_method = {method} ({share:.1f}%)", fontsize=10)
        ax.set_ylabel("budgets (count)", fontsize=9)
        ax.tick_params(axis="y", labelsize=8)

        # Right axis: amounts in reais (quantiles)
        ax2 = ax.twinx()
        ax2.plot(sub["month"], sub["p50_reais"], color="#F58518", linewidth=1.8, label="p50")
        ax2.fill_between(
            sub["month"],
            sub["p25_reais"],
            sub["p75_reais"],
            color="#F58518",
            alpha=0.20,
            label="p25–p75",
        )
        ax2.plot(
            sub["month"],
            sub["p90_reais"],
            color="#F58518",
            linewidth=1.2,
            linestyle="--",
            label="p90",
        )
        ax2.set_ylabel("amount (R$)", fontsize=9)
        ax2.tick_params(axis="y", labelsize=8)

        _format_month_axis(ax)

    # Hide any empty subplots
    for j in range(n, nrows * ncols):
        r, c = divmod(j, ncols)
        axes[r][c].axis("off")

    fig.suptitle(
        "Budgets finalizados: volume e distribuição de valores por método de pagamento\n"
        "Barras = budgets/mês; Linhas = p25/p50/p75/p90 do amount do registry (R$)",
        fontsize=12,
    )

    out_path = BASE / "plots" / "budget_finreg_timeseries.png"
    fig.savefig(out_path, dpi=160)
    plt.close(fig)
    print(f"Saved: {out_path}")


if __name__ == "__main__":
    main()

