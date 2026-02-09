"""
Viz 1-alt: TPV Total Mes a Mes (fonte: PAYFAC_TRANSACTIONS no Snowflake)

Guardrails (DECISION_TREE.md):
- dedup por payfac_transaction_id (duplicatas exatas)
- status = 'processed'
- transaction_amount: escala verificada no profiling (centavos? reais?)

Output: plots/board_2026q1/viz1_alt_tpv_payfac_transactions.png + .csv
"""

import sys
from pathlib import Path
import warnings

warnings.filterwarnings("ignore")

import matplotlib
matplotlib.use("Agg")

SCRIPT_DIR = Path(__file__).resolve().parent
EDA_DIR = SCRIPT_DIR.parent
PROJECT_ROOT = EDA_DIR.parents[1]
sys.path.insert(0, str(PROJECT_ROOT))

import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
import matplotlib.ticker as mtick
from matplotlib.patches import Patch

from scripts.plot_utils import (
    setup_capim_theme,
    create_single_panel_figure,
    format_axis_labels,
    format_date_axis,
    add_footer,
    adjust_layout_single_panel,
    save_figure,
)
from src.utils.snowflake_connection import run_query

OUTPUT_DIR = EDA_DIR / "plots" / "board_2026q1"
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)


# -----------------------------------------------------------------------
# 1. Query + profiling
# -----------------------------------------------------------------------

def fetch_tpv_monthly() -> pd.DataFrame:
    """Query PAYFAC_TRANSACTIONS, dedup, aggregate monthly."""

    # Profiling: amostra para verificar escala
    print("[profile] Verificando escala de transaction_amount ...")
    prof_q = """
    WITH dedup AS (
        SELECT *
        FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
        WHERE status = 'processed'
          AND payfac_transaction_date IS NOT NULL
          AND clinic_id IS NOT NULL
        QUALIFY ROW_NUMBER() OVER (
            PARTITION BY payfac_transaction_id
            ORDER BY payfac_transaction_date
        ) = 1
    )
    SELECT
        COUNT(*)::NUMBER                         AS n_rows,
        MIN(transaction_amount)::FLOAT           AS min_amt,
        APPROX_PERCENTILE(transaction_amount, 0.01)::FLOAT AS p01,
        APPROX_PERCENTILE(transaction_amount, 0.10)::FLOAT AS p10,
        APPROX_PERCENTILE(transaction_amount, 0.50)::FLOAT AS p50,
        APPROX_PERCENTILE(transaction_amount, 0.90)::FLOAT AS p90,
        APPROX_PERCENTILE(transaction_amount, 0.99)::FLOAT AS p99,
        MAX(transaction_amount)::FLOAT           AS max_amt,
        SUM(transaction_amount)::FLOAT           AS sum_amt,
        MIN(payfac_transaction_date)::DATE       AS min_date,
        MAX(payfac_transaction_date)::DATE       AS max_date
    FROM dedup
    """
    prof = run_query(prof_q)
    if prof is None:
        raise RuntimeError("Snowflake profile query failed")
    prof.columns = prof.columns.str.lower()
    print(prof.to_string(index=False))
    print()

    # Decidir escala automaticamente
    p50 = float(prof["p50"].iloc[0])
    if p50 > 500:
        # provavel centavos (mediana > R$5 seria estranho se ja fosse reais
        # com mediana de ~5000 centavos = R$50, faz sentido)
        scale_label = "centavos"
        divisor = 100.0
    else:
        scale_label = "reais"
        divisor = 1.0
    print(f"[profile] Escala inferida: {scale_label} (p50={p50:.2f}, divisor={divisor})")

    # TPV mensal
    print("\n[query] TPV mensal (dedup, processed) ...")
    q = """
    WITH dedup AS (
        SELECT
            payfac_transaction_id,
            clinic_id,
            payfac_transaction_date,
            transaction_amount,
            status
        FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
        WHERE status = 'processed'
          AND payfac_transaction_date IS NOT NULL
          AND clinic_id IS NOT NULL
        QUALIFY ROW_NUMBER() OVER (
            PARTITION BY payfac_transaction_id
            ORDER BY payfac_transaction_date
        ) = 1
    )
    SELECT
        DATE_TRUNC('month', payfac_transaction_date)::DATE AS month,
        SUM(transaction_amount)::FLOAT                     AS tpv_raw,
        COUNT(*)::NUMBER                                   AS n_tx,
        COUNT(DISTINCT clinic_id)::NUMBER                  AS n_clinics
    FROM dedup
    GROUP BY 1
    ORDER BY 1
    """
    df = run_query(q)
    if df is None:
        raise RuntimeError("Snowflake monthly query failed")
    df.columns = df.columns.str.lower()
    df["month"] = pd.to_datetime(df["month"])
    df["tpv"] = df["tpv_raw"] / divisor
    df["scale"] = scale_label
    df["divisor"] = divisor

    print(df[["month", "tpv", "n_tx", "n_clinics"]].to_string(index=False))
    return df


# -----------------------------------------------------------------------
# 2. Plot
# -----------------------------------------------------------------------

def plot_tpv(df: pd.DataFrame):
    today = pd.Timestamp.today().normalize()
    current_month = today.to_period("M").to_timestamp()
    df["is_partial"] = df["month"] == current_month

    scale_label = df["scale"].iloc[0]

    setup_capim_theme()
    fig, ax = create_single_panel_figure(figsize=(14, 7))

    colors = ["lightcoral" if p else "steelblue" for p in df["is_partial"]]
    ax.bar(df["month"], df["tpv"] / 1e6, color=colors, width=20, alpha=0.85,
           edgecolor="white", linewidth=0.5)
    ax.plot(df["month"], df["tpv"] / 1e6, color="navy",
            linewidth=2, marker="o", markersize=6, zorder=5)

    format_axis_labels(ax, ylabel="TPV (R$ milhoes)")
    format_date_axis(ax, interval=1)
    ax.set_title("TPV Total Mes a Mes (PAYFAC_TRANSACTIONS)", fontsize=15, fontweight="bold", pad=15)
    ax.yaxis.set_major_formatter(mtick.FuncFormatter(lambda x, _: f"R$ {x:,.1f}M"))

    # Annotate each bar
    for _, row in df.iterrows():
        val_m = row["tpv"] / 1e6
        label = f"R$ {val_m:,.2f}M"
        if row["is_partial"]:
            label += "\n(parcial)"
        ax.annotate(
            label, xy=(row["month"], val_m),
            xytext=(0, 10), textcoords="offset points",
            fontsize=8, ha="center", fontweight="bold",
            bbox=dict(boxstyle="round,pad=0.2", fc="white", ec="none", alpha=0.85),
        )

    ax.legend(
        handles=[Patch(facecolor="steelblue", label="Mes completo"),
                 Patch(facecolor="lightcoral", label="Mes atual (parcial)")],
        loc="upper left", fontsize=9,
    )

    adjust_layout_single_panel(fig)
    add_footer(fig,
               period_start=df["month"].min().strftime("%Y-%m"),
               period_end=df["month"].max().strftime("%Y-%m"),
               source="CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS (Snowflake)",
               caveats=f"status=processed, dedup payfac_transaction_id, escala={scale_label}")

    out_png = OUTPUT_DIR / "viz1_alt_tpv_payfac_transactions.png"
    save_figure(fig, out_png)
    plt.close(fig)

    out_csv = OUTPUT_DIR / "viz1_alt_tpv_payfac_transactions.csv"
    df.to_csv(out_csv, index=False)

    print(f"\n  -> {out_png}")
    print(f"  -> {out_csv}")


# -----------------------------------------------------------------------
# Main
# -----------------------------------------------------------------------

def main():
    print("=" * 65)
    print("  VIZ 1-ALT: TPV from PAYFAC_TRANSACTIONS (Snowflake)")
    print("=" * 65)
    df = fetch_tpv_monthly()
    plot_tpv(df)
    print("\n  DONE")


if __name__ == "__main__":
    main()
