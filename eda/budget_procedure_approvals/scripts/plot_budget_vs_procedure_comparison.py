from __future__ import annotations

from dataclasses import dataclass
from math import ceil
from pathlib import Path
import sys

import matplotlib.dates as mdates
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[4]
BASE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from src.utils.snowflake_connection import run_query


@dataclass(frozen=True)
class PlotConfig:
    # Filters consistent with previous charts
    budget_finreg_source: str = "budget"
    procedure_finreg_source: str = "procedure"
    finreg_kind: str = "revenue"

    # Faceting
    facet_cols: int = 3

    # Histogram controls (procedures per budget)
    max_proc_per_budget_bin: int = 4  # values above go to "4+"


SQL_START_MONTH = """
SELECT
  MIN(DATE_TRUNC('month', fr.created_at))::DATE AS start_month
FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS pc
JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  ON fr.id = pc.financial_registry_id
WHERE pc.financial_registry_id IS NOT NULL
  AND fr.created_at IS NOT NULL
  AND fr.source = 'procedure'
  AND fr.kind = 'revenue';
"""


SQL_BY_PAYMENT_METHOD = """
WITH params AS (
  SELECT %(start_month)s::DATE AS start_month
),

budget_finregs AS (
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
  JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
    ON b.id = fr.budget_id
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_OPERATIONS fo
    ON fo.financial_registry_id = fr.id
  CROSS JOIN params p
  WHERE fr.budget_id IS NOT NULL
    AND fr.created_at IS NOT NULL
    AND fr.created_at >= p.start_month
    AND fr.source = %(budget_source)s
    AND fr.kind = %(kind)s
    AND b.status = 'finished'
    AND b.discarded_at IS NULL
  GROUP BY 1, 2, 3, 4
),

procedure_finregs AS (
  SELECT
    fr.id AS financial_registry_id,
    pc.procedure_id,
    DATE_TRUNC('month', fr.created_at)::DATE AS month,
    (fr.amount / 100.0) AS amount_reais,
    CASE
      WHEN COUNT(DISTINCT fo.payment_method) = 0 THEN '__NULL__'
      WHEN COUNT(DISTINCT fo.payment_method) = 1 THEN MIN(fo.payment_method)
      ELSE '__MULTI__'
    END AS payment_method
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS pc
  JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
    ON fr.id = pc.financial_registry_id
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_OPERATIONS fo
    ON fo.financial_registry_id = fr.id
  CROSS JOIN params p
  WHERE pc.procedure_id IS NOT NULL
    AND pc.financial_registry_id IS NOT NULL
    AND fr.created_at IS NOT NULL
    AND fr.created_at >= p.start_month
    AND fr.source = %(procedure_source)s
    AND fr.kind = %(kind)s
  GROUP BY 1, 2, 3, 4
)

SELECT
  'budget' AS entity,
  month,
  payment_method,
  COUNT(DISTINCT budget_id)::NUMBER AS entity_cnt,
  COUNT(DISTINCT financial_registry_id)::NUMBER AS finregs,
  APPROX_PERCENTILE(amount_reais, 0.25) AS p25_reais,
  APPROX_PERCENTILE(amount_reais, 0.50) AS p50_reais,
  APPROX_PERCENTILE(amount_reais, 0.75) AS p75_reais,
  APPROX_PERCENTILE(amount_reais, 0.90) AS p90_reais
FROM budget_finregs
GROUP BY 1, 2, 3

UNION ALL

SELECT
  'procedure' AS entity,
  month,
  payment_method,
  COUNT(DISTINCT procedure_id)::NUMBER AS entity_cnt,
  COUNT(DISTINCT financial_registry_id)::NUMBER AS finregs,
  APPROX_PERCENTILE(amount_reais, 0.25) AS p25_reais,
  APPROX_PERCENTILE(amount_reais, 0.50) AS p50_reais,
  APPROX_PERCENTILE(amount_reais, 0.75) AS p75_reais,
  APPROX_PERCENTILE(amount_reais, 0.90) AS p90_reais
FROM procedure_finregs
GROUP BY 1, 2, 3

ORDER BY entity, month, payment_method;
"""


SQL_PROCEDURES_PER_BUDGET = """
WITH params AS (
  SELECT %(start_month)s::DATE AS start_month
),
budgets_in_window AS (
  SELECT DISTINCT fr.budget_id
  FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
    ON b.id = fr.budget_id
  CROSS JOIN params p
  WHERE fr.budget_id IS NOT NULL
    AND fr.created_at IS NOT NULL
    AND fr.created_at >= p.start_month
    AND fr.source = %(budget_source)s
    AND fr.kind = %(kind)s
    AND b.status = 'finished'
    AND b.discarded_at IS NULL
),
budget_procedures AS (
  SELECT
    b.id AS budget_id,
    IFF(TYPEOF(b.metadata:procedures) = 'ARRAY', ARRAY_SIZE(b.metadata:procedures), NULL) AS procedures_cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  JOIN budgets_in_window w
    ON w.budget_id = b.id
)
SELECT
  procedures_cnt,
  COUNT(*)::NUMBER AS budgets
FROM budget_procedures
GROUP BY 1
ORDER BY procedures_cnt;
"""


SQL_PROCEDURES_PER_BUDGET_TEMPORAL = """
WITH params AS (
  SELECT %(start_month)s::DATE AS start_month
),
budgets_by_month AS (
  SELECT
    DATE_TRUNC('month', fr.created_at)::DATE AS month,
    fr.budget_id
  FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
    ON b.id = fr.budget_id
  CROSS JOIN params p
  WHERE fr.budget_id IS NOT NULL
    AND fr.created_at IS NOT NULL
    AND fr.created_at >= p.start_month
    AND fr.source = %(budget_source)s
    AND fr.kind = %(kind)s
    AND b.status = 'finished'
    AND b.discarded_at IS NULL
  GROUP BY 1, 2
),
budget_procedures_by_month AS (
  SELECT
    bbm.month,
    IFF(TYPEOF(b.metadata:procedures) = 'ARRAY', ARRAY_SIZE(b.metadata:procedures), NULL) AS procedures_cnt
  FROM budgets_by_month bbm
  JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
    ON b.id = bbm.budget_id
  WHERE procedures_cnt IS NOT NULL
)
SELECT
  month,
  APPROX_PERCENTILE(procedures_cnt, 0.25) AS p25,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50,
  APPROX_PERCENTILE(procedures_cnt, 0.75) AS p75,
  APPROX_PERCENTILE(procedures_cnt, 0.90) AS p90
FROM budget_procedures_by_month
GROUP BY 1
ORDER BY month;
"""


def _render_query(sql: str, **params: str) -> str:
    # Our helper doesn't support bind params; do safe literal substitution for controlled inputs.
    out = sql
    for k, v in params.items():
        out = out.replace(f"%({k})s", v)
    return out


def _format_month_axis(ax) -> None:
    ax.xaxis.set_major_locator(mdates.MonthLocator(interval=2))
    ax.xaxis.set_major_formatter(mdates.DateFormatter("%Y-%m"))
    ax.tick_params(axis="x", rotation=45, labelsize=8)


def main() -> None:
    cfg = PlotConfig()

    df_start = run_query(SQL_START_MONTH)
    if df_start is None or df_start.empty or pd.isna(df_start.iloc[0, 0]):
        raise SystemExit("Could not infer start_month for procedure data.")
    start_month = pd.to_datetime(df_start.iloc[0, 0]).date()

    by_method_sql = _render_query(
        SQL_BY_PAYMENT_METHOD,
        start_month=f"'{start_month}'",
        budget_source=f"'{cfg.budget_finreg_source}'",
        procedure_source=f"'{cfg.procedure_finreg_source}'",
        kind=f"'{cfg.finreg_kind}'",
    )
    by_method = run_query(by_method_sql)
    if by_method is None or by_method.empty:
        raise SystemExit("By-payment-method query returned no data.")

    by_method = by_method.copy()
    by_method["entity"] = by_method["ENTITY"].astype("string")
    by_method["month"] = pd.to_datetime(by_method["MONTH"])
    by_method["payment_method"] = by_method["PAYMENT_METHOD"].astype("string").fillna("__NULL__")
    for col in ["ENTITY_CNT", "FINREGS", "P25_REAIS", "P50_REAIS", "P75_REAIS", "P90_REAIS"]:
        by_method[col.lower()] = pd.to_numeric(by_method[col], errors="coerce")

    by_method = by_method[
        [
            "entity",
            "month",
            "payment_method",
            "entity_cnt",
            "finregs",
            "p25_reais",
            "p50_reais",
            "p75_reais",
            "p90_reais",
        ]
    ]

    # Order methods by combined historical count (budgets + procedures) in the window.
    method_totals = (
        by_method.groupby("payment_method", as_index=True)["entity_cnt"]
        .sum()
        .sort_values(ascending=False)
    )
    total_all = float(method_totals.sum()) if len(method_totals) else 0.0
    method_share_pct = (
        (method_totals / total_all * 100.0).to_dict() if total_all > 0 else {}
    )
    methods = method_totals.index.tolist()

    dist_sql = _render_query(
        SQL_PROCEDURES_PER_BUDGET,
        start_month=f"'{start_month}'",
        budget_source=f"'{cfg.budget_finreg_source}'",
        kind=f"'{cfg.finreg_kind}'",
    )
    dist = run_query(dist_sql)
    if dist is None or dist.empty:
        raise SystemExit("Distribution query returned no data.")

    dist = dist.copy()
    dist["procedures_cnt"] = pd.to_numeric(dist["PROCEDURES_CNT"], errors="coerce")
    dist["budgets"] = pd.to_numeric(dist["BUDGETS"], errors="coerce").fillna(0)

    # Build histogram-like bins: 1, 2, 3, 4+
    max_bin = cfg.max_proc_per_budget_bin
    dist["bin"] = dist["procedures_cnt"].apply(
        lambda x: (
            None if pd.isna(x) or x < 1
            else (max_bin + 1 if x > max_bin else int(x))
        )
    )
    dist_binned = (
        dist.groupby("bin", as_index=False)["budgets"].sum().sort_values("bin")
    )

    labels = []
    x = []
    y = []
    for _, row in dist_binned.iterrows():
        b = row["bin"]
        if pd.isna(b):
            labels.append("NULL")
        elif b == max_bin + 1:
            labels.append(f"{max_bin}+")
        else:
            labels.append(str(int(b)))
        x.append(len(x))
        y.append(float(row["budgets"]))

    # Stats on procedures_cnt (excluding NULLs)
    expanded = dist[dist["procedures_cnt"].notna()].loc[:, ["procedures_cnt", "budgets"]]
    total_nonnull = expanded["budgets"].sum()
    if total_nonnull > 0:
        # weighted quantiles (simple approximation by expanding counts for robust readability)
        # Note: counts are moderate (procedures per budget), so expansion is ok.
        vals = np.repeat(expanded["procedures_cnt"].astype(int).to_numpy(), expanded["budgets"].astype(int).to_numpy())
        p50 = float(np.percentile(vals, 50))
        p90 = float(np.percentile(vals, 90))
    else:
        p50 = float("nan")
        p90 = float("nan")

    # Temporal distribution of procedures per budget
    temporal_dist_sql = _render_query(
        SQL_PROCEDURES_PER_BUDGET_TEMPORAL,
        start_month=f"'{start_month}'",
        budget_source=f"'{cfg.budget_finreg_source}'",
        kind=f"'{cfg.finreg_kind}'",
    )
    temporal_dist = run_query(temporal_dist_sql)
    if temporal_dist is None or temporal_dist.empty:
        raise SystemExit("Temporal distribution query returned no data.")

    temporal_dist = temporal_dist.copy()
    temporal_dist["month"] = pd.to_datetime(temporal_dist["MONTH"])
    for col in ["P25", "P50", "P75", "P90"]:
        temporal_dist[col.lower()] = pd.to_numeric(temporal_dist[col], errors="coerce")

    # Layout: payment_method facets (3 columns) + temporal dist + histogram for procedures per budget.
    ncols = cfg.facet_cols
    nrows_methods = ceil(len(methods) / ncols) if methods else 1

    fig = plt.figure(figsize=(18, 3.2 * (nrows_methods + 2)), constrained_layout=True)
    gs = fig.add_gridspec(nrows_methods + 2, ncols, height_ratios=[1.0] * nrows_methods + [1.0, 1.05])

    # Global legend handles (shared style)
    color_budget = "#4C78A8"
    color_proc = "#F58518"

    # Create legend elements for reference (will be shown in first facet)
    from matplotlib.lines import Line2D
    legend_elements_volume = [
        Line2D([0], [0], color=color_budget, linewidth=1.8, label="Volume: Budgets (count)"),
        Line2D([0], [0], color=color_proc, linewidth=1.8, label="Volume: Procedures (count)"),
    ]
    legend_elements_value = [
        Line2D([0], [0], color=color_budget, linewidth=1.5, label="Valor: Budgets p50 (R$)"),
        Line2D([0], [0], color=color_budget, linewidth=1.0, linestyle="--", label="Valor: Budgets p90 (R$)"),
        Line2D([0], [0], color=color_proc, linewidth=1.5, label="Valor: Procedures p50 (R$)"),
        Line2D([0], [0], color=color_proc, linewidth=1.0, linestyle="--", label="Valor: Procedures p90 (R$)"),
    ]

    for i, method in enumerate(methods):
        r, c = divmod(i, ncols)
        ax = fig.add_subplot(gs[r, c])

        sub_b = by_method[(by_method["payment_method"] == method) & (by_method["entity"] == "budget")].sort_values("month")
        sub_p = by_method[(by_method["payment_method"] == method) & (by_method["entity"] == "procedure")].sort_values("month")

        # Left axis: volumes
        ax.plot(sub_b["month"], sub_b["entity_cnt"], color=color_budget, linewidth=1.8, label="Budgets (count)")
        ax.plot(sub_p["month"], sub_p["entity_cnt"], color=color_proc, linewidth=1.8, label="Procedures (count)")
        ax.set_ylabel("Quantidade", fontsize=8)
        ax.tick_params(axis="y", labelsize=7)
        ax.grid(True, axis="y", alpha=0.20)
        _format_month_axis(ax)

        # Right axis: amount quantiles in R$
        ax2 = ax.twinx()
        # Budget quantiles
        ax2.plot(sub_b["month"], sub_b["p50_reais"], color=color_budget, linewidth=1.5, alpha=0.95)
        ax2.fill_between(sub_b["month"], sub_b["p25_reais"], sub_b["p75_reais"], color=color_budget, alpha=0.12)
        ax2.plot(sub_b["month"], sub_b["p90_reais"], color=color_budget, linewidth=1.0, linestyle="--", alpha=0.8)
        # Procedure quantiles
        ax2.plot(sub_p["month"], sub_p["p50_reais"], color=color_proc, linewidth=1.5, alpha=0.95)
        ax2.fill_between(sub_p["month"], sub_p["p25_reais"], sub_p["p75_reais"], color=color_proc, alpha=0.12)
        ax2.plot(sub_p["month"], sub_p["p90_reais"], color=color_proc, linewidth=1.0, linestyle="--", alpha=0.8)
        ax2.set_ylabel("Valor (R$)", fontsize=8)
        ax2.tick_params(axis="y", labelsize=7)

        share = method_share_pct.get(method, 0.0)
        ax.set_title(f"payment_method = {method} ({share:.1f}%)", fontsize=9)

        # Add legend to first facet only
        if i == 0:
            leg1 = ax.legend(handles=legend_elements_volume, loc="upper left", fontsize=7, framealpha=0.9)
            leg2 = ax2.legend(handles=legend_elements_value, loc="upper right", fontsize=7, framealpha=0.9)
            ax.add_artist(leg1)

    # Hide empty facet cells
    for j in range(len(methods), nrows_methods * ncols):
        r, c = divmod(j, ncols)
        ax_off = fig.add_subplot(gs[r, c])
        ax_off.axis("off")

    # Temporal distribution of procedures per budget
    ax_temporal = fig.add_subplot(gs[nrows_methods, :])
    ax_temporal.plot(temporal_dist["month"], temporal_dist["p50"], color="#72B7B2", linewidth=2.0, label="p50")
    ax_temporal.fill_between(temporal_dist["month"], temporal_dist["p25"], temporal_dist["p75"], color="#72B7B2", alpha=0.25, label="p25-p75")
    ax_temporal.plot(temporal_dist["month"], temporal_dist["p90"], color="#72B7B2", linewidth=1.5, linestyle="--", label="p90")
    ax_temporal.set_ylabel("Procedures por budget", fontsize=10)
    ax_temporal.set_xlabel("Mês", fontsize=10)
    ax_temporal.grid(True, axis="y", alpha=0.25)
    ax_temporal.legend(loc="upper left", fontsize=9)
    _format_month_axis(ax_temporal)
    ax_temporal.set_title("Distribuição temporal de procedures por budget (quantis)", fontsize=11)

    # Bottom: Distribution of procedures per budget (histogram)
    ax_hist = fig.add_subplot(gs[nrows_methods + 1, :])
    ax_hist.bar(x, y, color="#72B7B2", alpha=0.85)
    ax_hist.set_xticks(x)
    ax_hist.set_xticklabels(labels, rotation=0, fontsize=8)
    ax_hist.set_xlabel("Procedures por budget (metadata.procedures)", fontsize=10)
    ax_hist.set_ylabel("Budgets (count)", fontsize=10)
    ax_hist.grid(True, axis="y", alpha=0.25)

    if not np.isnan(p50):
        ax_hist.set_title(f"Distribuição global — p50={p50:.0f}, p90={p90:.0f} (exclui NULL)", fontsize=10)

    fig.suptitle(
        f"Budgets finalizados vs Procedures cobrados — volume e valores por método de pagamento (desde {start_month:%Y-%m})",
        fontsize=14,
    )

    out_path = BASE / "plots" / "budget_vs_procedure_comparison.png"
    fig.savefig(out_path, dpi=170)
    plt.close(fig)
    print(f"Saved: {out_path}")


if __name__ == "__main__":
    main()

