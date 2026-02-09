"""
Board Visualizations - PayFac Metrics (2026-Q1)

Gera visualizações executivas para apresentação do board da Capim.

Visualizações:
1. TPV total mês a mês (realizado até hoje do mês atual)
2. Revenue total mês a mês (discriminando spot vs não-spot)
3. Take rate médio mês a mês
4. Coortes por ativação (2ª tx) — heatmap: TPV médio, p25, p75
5. Coortes por ativação (2ª tx) — heatmap: Take rate médio, p25, p75
6. Coortes por ativação (2ª tx) — heatmap: % ativas (>=1 tx)
7. Mês a mês — clínicas distintas com POS (has_capim_pos) [Snowflake]
8. Mês a mês — clínicas distintas ativas na payfac (>=1 tx)

Fontes:
- payment_allocations.csv (local)
- CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS (Snowflake, itens 7-8)

Convenções:
- Valores no CSV em **centavos** (dividir por 100 → R$)
- Status 'canceled' = excluir; 'pending' = válido (allocation processada)
- Ativação = mês da 2ª transação processada por capim_id
"""

import sys
import os
from pathlib import Path
from datetime import datetime, timedelta
import warnings

warnings.filterwarnings("ignore")

# Force non-interactive backend (must come BEFORE any matplotlib import)
import matplotlib
matplotlib.use("Agg")

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
SCRIPT_DIR = Path(__file__).resolve().parent
EDA_DIR = SCRIPT_DIR.parent          # eda/tag_payfac_pos
PROJECT_ROOT = EDA_DIR.parents[1]    # ontologia-saas

sys.path.insert(0, str(PROJECT_ROOT))

import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
import matplotlib.ticker as mtick
import seaborn as sns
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

DATA_DIR = EDA_DIR / "data"
OUTPUT_DIR = EDA_DIR / "plots" / "board_2026q1"
CSV_FILE = DATA_DIR / "payment_allocations.csv"

OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def _parse_num(v):
    if pd.isna(v):
        return np.nan
    if isinstance(v, (int, float)):
        return v
    return float(str(v).replace("\xa0", "").replace(" ", "").replace(",", "."))


def _parse_date(v):
    if pd.isna(v):
        return pd.NaT
    try:
        return pd.to_datetime(v, format="%B %d, %Y, %I:%M %p")
    except Exception:
        try:
            return pd.to_datetime(v)
        except Exception:
            return pd.NaT


def _fmt_brl(v, decimals=0):
    """Format number as pt-BR (R$ 1.234,56)."""
    if pd.isna(v):
        return ""
    if decimals == 0:
        s = f"{v:,.0f}"
    else:
        s = f"{v:,.{decimals}f}"
    # swap , and .
    s = s.replace(",", "X").replace(".", ",").replace("X", ".")
    return f"R$ {s}"


def _fmt_pct(v, decimals=1):
    if pd.isna(v):
        return ""
    return f"{v:.{decimals}f}%"


# ---------------------------------------------------------------------------
# DATA LOADING
# ---------------------------------------------------------------------------

def load_csv() -> pd.DataFrame:
    """Load and preprocess payment_allocations.csv."""
    print(f"[load] {CSV_FILE} ...")
    df = pd.read_csv(CSV_FILE, dtype=str)

    # Numeric columns → float
    for col in ["id", "capim_id", "transaction_id", "amount",
                 "split_member_id", "fee_amount", "spot_fee_amount",
                 "fee_config_id", "anticipation_type_change_fee_amount"]:
        if col in df.columns:
            df[col] = df[col].apply(_parse_num)

    # Dates
    for col in ["due_date", "created_at", "updated_at"]:
        if col in df.columns:
            df[col] = df[col].apply(_parse_date)

    # Boolean
    if "spot_anticipated" in df.columns:
        df["spot_anticipated"] = df["spot_anticipated"].str.strip().str.lower() == "true"

    # Centavos → R$
    for col in ["amount", "fee_amount", "spot_fee_amount",
                 "anticipation_type_change_fee_amount"]:
        if col in df.columns:
            df[col] = df[col] / 100.0

    # Filtrar canceled
    n_before = len(df)
    df = df[df["status"] != "canceled"].copy()
    print(f"  Dropped {n_before - len(df):,} canceled -> {len(df):,} rows")

    # Derived
    df["month"] = df["created_at"].dt.to_period("M").dt.to_timestamp()
    df["total_fee"] = df["fee_amount"].fillna(0) + df["spot_fee_amount"].fillna(0)
    df["take_rate"] = np.where(df["amount"] > 0, df["fee_amount"] / df["amount"], np.nan)

    print(f"  Range: {df['created_at'].min():%Y-%m-%d} -> {df['created_at'].max():%Y-%m-%d}")
    print(f"  TPV total: {_fmt_brl(df['amount'].sum())}")
    return df


# ---------------------------------------------------------------------------
# VIZ 1 — TPV Total Mês a Mês
# ---------------------------------------------------------------------------

def viz1_tpv(df: pd.DataFrame):
    print("\n[viz1] TPV total mes a mes")

    monthly = (
        df.groupby("month")
        .agg(tpv=("amount", "sum"), n_tx=("amount", "count"))
        .sort_index()
        .reset_index()
    )

    today = pd.Timestamp.today().normalize()
    current_month = today.to_period("M").to_timestamp()
    monthly["is_partial"] = monthly["month"] == current_month

    setup_capim_theme()
    fig, ax = create_single_panel_figure(figsize=(14, 7))

    colors = ["lightcoral" if p else "steelblue" for p in monthly["is_partial"]]
    ax.bar(monthly["month"], monthly["tpv"] / 1e6, color=colors, width=20, alpha=0.85,
           edgecolor="white", linewidth=0.5)
    ax.plot(monthly["month"], monthly["tpv"] / 1e6, color="navy",
            linewidth=2, marker="o", markersize=6, zorder=5)

    format_axis_labels(ax, ylabel="TPV (R$ milhões)")
    format_date_axis(ax, interval=1)
    ax.set_title("TPV Total Mês a Mês (PayFac)", fontsize=15, fontweight="bold", pad=15)
    ax.yaxis.set_major_formatter(mtick.FuncFormatter(lambda x, _: f"R$ {x:,.1f}M"))

    # Annotate each bar
    for _, row in monthly.iterrows():
        label = f"{_fmt_brl(row['tpv'] / 1e6, 2)}M"
        if row["is_partial"]:
            label += "\n(parcial)"
        ax.annotate(
            label, xy=(row["month"], row["tpv"] / 1e6),
            xytext=(0, 10), textcoords="offset points",
            fontsize=8, ha="center", fontweight="bold",
            bbox=dict(boxstyle="round,pad=0.2", fc="white", ec="none", alpha=0.85),
        )

    ax.legend(
        handles=[Patch(facecolor="steelblue", label="Mês completo"),
                 Patch(facecolor="lightcoral", label="Mês atual (parcial)")],
        loc="upper left", fontsize=9,
    )

    adjust_layout_single_panel(fig)
    add_footer(fig,
               period_start=monthly["month"].min().strftime("%Y-%m"),
               period_end=monthly["month"].max().strftime("%Y-%m"),
               source="payment_allocations.csv (centavos->R$, excl. canceled)")

    out = OUTPUT_DIR / "viz1_tpv_monthly.png"
    save_figure(fig, out)
    plt.close(fig)
    monthly.to_csv(OUTPUT_DIR / "viz1_tpv_monthly.csv", index=False)
    print(f"  -> {out}")
    return monthly


# ---------------------------------------------------------------------------
# VIZ 2 — Revenue (Spot vs Nao-Spot) Mes a Mes
# ---------------------------------------------------------------------------

def viz2_revenue(df: pd.DataFrame):
    print("\n[viz2] Revenue (spot vs nao-spot)")

    monthly = (
        df.groupby("month")
        .agg(
            fee_regular=("fee_amount", "sum"),
            fee_spot=("spot_fee_amount", "sum"),
            total_fee=("total_fee", "sum"),
        )
        .sort_index()
        .reset_index()
    )
    today = pd.Timestamp.today().normalize()
    current_month = today.to_period("M").to_timestamp()
    monthly["is_partial"] = monthly["month"] == current_month

    setup_capim_theme()
    fig, ax = create_single_panel_figure(figsize=(14, 7))

    bar_w = 20
    ax.bar(monthly["month"], monthly["fee_regular"] / 1e3, width=bar_w,
           label="Fee Regular", color="steelblue", alpha=0.85, edgecolor="white")
    ax.bar(monthly["month"], monthly["fee_spot"] / 1e3, width=bar_w,
           bottom=monthly["fee_regular"] / 1e3,
           label="Fee Spot (Antecipação)", color="coral", alpha=0.85, edgecolor="white")
    ax.plot(monthly["month"], monthly["total_fee"] / 1e3, color="black",
            linewidth=2.5, marker="o", markersize=5, label="Total Revenue", zorder=5)

    format_axis_labels(ax, ylabel="Revenue (R$ mil)")
    format_date_axis(ax, interval=1)
    ax.set_title("Revenue Total Mês a Mês (Fee Regular + Spot)", fontsize=15, fontweight="bold", pad=15)
    ax.yaxis.set_major_formatter(mtick.FuncFormatter(lambda x, _: f"R$ {x:,.0f}K"))

    # Annotate latest
    last = monthly.iloc[-1]
    label = f"R$ {last['total_fee']/1e3:,.1f}K"
    if last["is_partial"]:
        label += " (parcial)"
    ax.annotate(
        label, xy=(last["month"], last["total_fee"] / 1e3),
        xytext=(15, 15), textcoords="offset points",
        fontsize=10, fontweight="bold",
        bbox=dict(boxstyle="round,pad=0.3", fc="yellow", ec="none", alpha=0.8),
        arrowprops=dict(arrowstyle="->", lw=1, color="gray"),
    )

    ax.legend(loc="upper left", fontsize=9)
    adjust_layout_single_panel(fig)
    add_footer(fig,
               period_start=monthly["month"].min().strftime("%Y-%m"),
               period_end=monthly["month"].max().strftime("%Y-%m"),
               source="payment_allocations.csv",
               caveats="fee_amount + spot_fee_amount; excl. canceled")

    out = OUTPUT_DIR / "viz2_revenue_monthly.png"
    save_figure(fig, out)
    plt.close(fig)
    monthly.to_csv(OUTPUT_DIR / "viz2_revenue_monthly.csv", index=False)
    print(f"  -> {out}")
    return monthly


# ---------------------------------------------------------------------------
# VIZ 3 — Take Rate Médio Mês a Mês
# ---------------------------------------------------------------------------

def viz3_take_rate(df: pd.DataFrame):
    print("\n[viz3] Take rate mes a mes")

    valid = df[(df["amount"] > 0) & (df["fee_amount"] > 0)].copy()
    monthly_agg = valid.groupby("month").apply(
        lambda g: pd.Series({
            "total_amount": g["amount"].sum(),
            "total_fee": g["fee_amount"].sum(),
            "n_tx": len(g),
            "take_rate_weighted": g["fee_amount"].sum() / g["amount"].sum() * 100,
            "take_rate_p25": g["take_rate"].quantile(0.25) * 100,
            "take_rate_p75": g["take_rate"].quantile(0.75) * 100,
        })
    ).reset_index()
    monthly_agg = monthly_agg.sort_values("month")

    setup_capim_theme()
    fig, ax = create_single_panel_figure(figsize=(14, 7))

    ax.fill_between(monthly_agg["month"], monthly_agg["take_rate_p25"],
                    monthly_agg["take_rate_p75"],
                    alpha=0.3, color="steelblue", label="IQR (P25–P75)")
    ax.plot(monthly_agg["month"], monthly_agg["take_rate_weighted"], color="steelblue",
            linewidth=2.5, marker="o", markersize=8, label="Take Rate Ponderado")

    format_axis_labels(ax, ylabel="Take Rate (%)")
    format_date_axis(ax, interval=1)
    ax.set_title("Take Rate Médio Mês a Mês (fee_amount / amount)", fontsize=15, fontweight="bold", pad=15)
    ax.yaxis.set_major_formatter(mtick.FuncFormatter(lambda x, _: f"{x:.1f}%"))

    # Annotate latest
    last = monthly_agg.iloc[-1]
    ax.annotate(
        f"{last['take_rate_weighted']:.2f}%",
        xy=(last["month"], last["take_rate_weighted"]),
        xytext=(15, 15), textcoords="offset points",
        fontsize=11, fontweight="bold",
        bbox=dict(boxstyle="round,pad=0.3", fc="yellow", ec="none", alpha=0.8),
        arrowprops=dict(arrowstyle="->", lw=1, color="gray"),
    )

    ax.legend(loc="lower right", fontsize=10)
    adjust_layout_single_panel(fig)
    add_footer(fig,
               period_start=monthly_agg["month"].min().strftime("%Y-%m"),
               period_end=monthly_agg["month"].max().strftime("%Y-%m"),
               source="payment_allocations.csv",
               caveats="fee_amount / amount; excl. amount=0 ou fee=0")

    out = OUTPUT_DIR / "viz3_take_rate_monthly.png"
    save_figure(fig, out)
    plt.close(fig)
    monthly_agg.to_csv(OUTPUT_DIR / "viz3_take_rate_monthly.csv", index=False)
    print(f"  -> {out}")
    return monthly_agg


# ---------------------------------------------------------------------------
# COHORT UTILITIES
# ---------------------------------------------------------------------------

def _compute_activations(df: pd.DataFrame) -> pd.DataFrame:
    """Compute activation cohort = month of 2nd transaction per capim_id."""
    print("\n[cohort] Calculando ativacao (2a tx) por clinica ...")

    # Rank transactions per clinic by date
    ranked = (
        df.sort_values(["capim_id", "created_at"])
        .assign(tx_rank=lambda d: d.groupby("capim_id").cumcount() + 1)
    )

    # 2nd tx
    second = ranked[ranked["tx_rank"] == 2][["capim_id", "created_at", "month"]].copy()
    second.columns = ["capim_id", "activation_date", "activation_cohort"]
    print(f"  {len(second):,} clinicas com ativacao")
    print("  Cohorts:", second["activation_cohort"].dt.strftime("%Y-%m").value_counts().sort_index().to_dict())
    return second


def _build_cohort_base(df: pd.DataFrame, activations: pd.DataFrame):
    """Return df with activation_cohort + month_offset."""
    merged = df.merge(activations[["capim_id", "activation_cohort"]], on="capim_id", how="inner")
    merged["month_offset"] = (
        (merged["month"].dt.year - merged["activation_cohort"].dt.year) * 12
        + (merged["month"].dt.month - merged["activation_cohort"].dt.month)
    )
    return merged


# ---------------------------------------------------------------------------
# VIZ 4 — Cohort TPV Heatmap
# ---------------------------------------------------------------------------

def viz4_cohort_tpv(df: pd.DataFrame, activations: pd.DataFrame):
    print("\n[viz4] Cohort TPV (heatmap)")

    base = _build_cohort_base(df, activations)
    base = base[(base["month_offset"] >= 0) & (base["month_offset"] <= 8)]

    # Aggregate TPV per clinic × cohort × offset
    cm = (
        base.groupby(["capim_id", "activation_cohort", "month_offset"])
        .agg(tpv=("amount", "sum"))
        .reset_index()
    )

    # Stats per cohort × offset
    stats = (
        cm.groupby(["activation_cohort", "month_offset"])
        .agg(
            tpv_mean=("tpv", "mean"),
            tpv_p25=("tpv", lambda x: x.quantile(0.25)),
            tpv_p75=("tpv", lambda x: x.quantile(0.75)),
            n_clinics=("capim_id", "nunique"),
        )
        .reset_index()
    )

    # Pivot for heatmap
    pivot_mean = stats.pivot(index="activation_cohort", columns="month_offset", values="tpv_mean")
    pivot_p25 = stats.pivot(index="activation_cohort", columns="month_offset", values="tpv_p25")
    pivot_p75 = stats.pivot(index="activation_cohort", columns="month_offset", values="tpv_p75")
    pivot_n = stats.pivot(index="activation_cohort", columns="month_offset", values="n_clinics")

    # Cohort sizes for annotation
    cohort_sizes = activations.groupby("activation_cohort").size()

    # Labels
    pivot_mean.index = pivot_mean.index.strftime("%Y-%m")
    pivot_mean.columns = [f"M{c}" for c in pivot_mean.columns]

    # -- Heatmap mean --
    setup_capim_theme()
    fig, ax = plt.subplots(1, 1, figsize=(16, max(6, len(pivot_mean) * 0.8 + 2)))

    annot_labels = pivot_mean.map(lambda v: _fmt_brl(v, 0) if not pd.isna(v) else "")
    sns.heatmap(pivot_mean, annot=annot_labels, fmt="", cmap="Blues", linewidths=0.5,
                ax=ax, cbar_kws={"label": "TPV Médio (R$)"})

    # Add cohort size on Y axis
    new_labels = [f"{lbl.get_text()}  (n={int(cohort_sizes.get(pd.Timestamp(lbl.get_text()), 0))})"
                  for lbl in ax.get_yticklabels()]
    ax.set_yticklabels(new_labels, fontsize=10)
    ax.set_xticklabels(ax.get_xticklabels(), fontsize=10)
    ax.set_ylabel("Safra (mês da 2ª tx)", fontsize=12)
    ax.set_xlabel("Meses após ativação", fontsize=12)
    ax.set_title("Coortes PayFac — TPV Médio por Clínica", fontsize=14, fontweight="bold", pad=12)

    fig.tight_layout(rect=[0, 0.04, 1, 1])
    add_footer(fig,
               period_start=df["month"].min().strftime("%Y-%m"),
               period_end=df["month"].max().strftime("%Y-%m"),
               source="payment_allocations.csv",
               caveats="Ativação = 2ª tx; excl. canceled")

    out = OUTPUT_DIR / "viz4_cohort_tpv_heatmap.png"
    save_figure(fig, out)
    plt.close(fig)
    stats.to_csv(OUTPUT_DIR / "viz4_cohort_tpv_stats.csv", index=False)
    print(f"  -> {out}")
    return stats


# ---------------------------------------------------------------------------
# VIZ 5 — Cohort Take Rate Heatmap
# ---------------------------------------------------------------------------

def viz5_cohort_take_rate(df: pd.DataFrame, activations: pd.DataFrame):
    print("\n[viz5] Cohort Take Rate (heatmap)")

    valid = df[(df["amount"] > 0) & (df["fee_amount"] > 0)].copy()
    base = _build_cohort_base(valid, activations)
    base = base[(base["month_offset"] >= 0) & (base["month_offset"] <= 8)]

    # Weighted take rate per clinic × offset
    cm = (
        base.groupby(["capim_id", "activation_cohort", "month_offset"])
        .agg(total_amt=("amount", "sum"), total_fee=("fee_amount", "sum"))
        .reset_index()
    )
    cm["take_rate"] = cm["total_fee"] / cm["total_amt"] * 100

    stats = (
        cm.groupby(["activation_cohort", "month_offset"])
        .agg(
            tr_mean=("take_rate", "mean"),
            tr_p25=("take_rate", lambda x: x.quantile(0.25)),
            tr_p75=("take_rate", lambda x: x.quantile(0.75)),
            n_clinics=("capim_id", "nunique"),
        )
        .reset_index()
    )

    pivot = stats.pivot(index="activation_cohort", columns="month_offset", values="tr_mean")
    cohort_sizes = activations.groupby("activation_cohort").size()
    pivot.index = pivot.index.strftime("%Y-%m")
    pivot.columns = [f"M{c}" for c in pivot.columns]

    setup_capim_theme()
    fig, ax = plt.subplots(1, 1, figsize=(16, max(6, len(pivot) * 0.8 + 2)))

    annot_labels = pivot.map(lambda v: f"{v:.1f}%" if not pd.isna(v) else "")
    sns.heatmap(pivot, annot=annot_labels, fmt="", cmap="YlOrRd", linewidths=0.5,
                ax=ax, cbar_kws={"label": "Take Rate (%)"})

    new_labels = [f"{lbl.get_text()}  (n={int(cohort_sizes.get(pd.Timestamp(lbl.get_text()), 0))})"
                  for lbl in ax.get_yticklabels()]
    ax.set_yticklabels(new_labels, fontsize=10)
    ax.set_xticklabels(ax.get_xticklabels(), fontsize=10)
    ax.set_ylabel("Safra (mês da 2ª tx)", fontsize=12)
    ax.set_xlabel("Meses após ativação", fontsize=12)
    ax.set_title("Coortes PayFac — Take Rate Médio", fontsize=14, fontweight="bold", pad=12)

    fig.tight_layout(rect=[0, 0.04, 1, 1])
    add_footer(fig,
               period_start=df["month"].min().strftime("%Y-%m"),
               period_end=df["month"].max().strftime("%Y-%m"),
               source="payment_allocations.csv",
               caveats="Take Rate = fee / amount; Ativação = 2ª tx")

    out = OUTPUT_DIR / "viz5_cohort_take_rate_heatmap.png"
    save_figure(fig, out)
    plt.close(fig)
    stats.to_csv(OUTPUT_DIR / "viz5_cohort_take_rate_stats.csv", index=False)
    print(f"  -> {out}")
    return stats


# ---------------------------------------------------------------------------
# VIZ 6 — Cohort Retention (% ativas)
# ---------------------------------------------------------------------------

def viz6_cohort_retention(df: pd.DataFrame, activations: pd.DataFrame):
    print("\n[viz6] Cohort Retention (% ativas)")

    # Active months per clinic
    clinic_months = df.groupby(["capim_id", "month"]).size().reset_index(name="tx_count")

    base = clinic_months.merge(activations[["capim_id", "activation_cohort"]], on="capim_id", how="inner")
    base["month_offset"] = (
        (base["month"].dt.year - base["activation_cohort"].dt.year) * 12
        + (base["month"].dt.month - base["activation_cohort"].dt.month)
    )
    base = base[(base["month_offset"] >= 0) & (base["month_offset"] <= 8)]

    # Cohort sizes
    cohort_sizes = activations.groupby("activation_cohort").size().rename("cohort_size")

    # Active clinics per cohort × offset
    active = (
        base.groupby(["activation_cohort", "month_offset"])["capim_id"]
        .nunique()
        .reset_index(name="active_clinics")
    )
    active = active.merge(cohort_sizes, left_on="activation_cohort", right_index=True)
    active["retention_pct"] = active["active_clinics"] / active["cohort_size"] * 100

    pivot = active.pivot(index="activation_cohort", columns="month_offset", values="retention_pct")
    pivot.index = pivot.index.strftime("%Y-%m")
    pivot.columns = [f"M{c}" for c in pivot.columns]

    setup_capim_theme()
    fig, ax = plt.subplots(1, 1, figsize=(16, max(6, len(pivot) * 0.8 + 2)))

    annot_labels = pivot.map(lambda v: f"{v:.0f}%" if not pd.isna(v) else "")
    sns.heatmap(pivot, annot=annot_labels, fmt="", cmap="Greens", linewidths=0.5,
                vmin=0, vmax=100, ax=ax,
                cbar_kws={"label": "% Clínicas Ativas"})

    new_labels = [f"{lbl.get_text()}  (n={int(cohort_sizes.get(pd.Timestamp(lbl.get_text()), 0))})"
                  for lbl in ax.get_yticklabels()]
    ax.set_yticklabels(new_labels, fontsize=10)
    ax.set_xticklabels(ax.get_xticklabels(), fontsize=10)
    ax.set_ylabel("Safra (mês da 2ª tx)", fontsize=12)
    ax.set_xlabel("Meses após ativação", fontsize=12)
    ax.set_title("Coortes PayFac — Retenção (% com ≥1 tx)", fontsize=14, fontweight="bold", pad=12)

    fig.tight_layout(rect=[0, 0.04, 1, 1])
    add_footer(fig,
               period_start=df["month"].min().strftime("%Y-%m"),
               period_end=df["month"].max().strftime("%Y-%m"),
               source="payment_allocations.csv",
               caveats="Ativa = ≥1 tx no mês; Ativação = 2ª tx")

    out = OUTPUT_DIR / "viz6_cohort_retention_heatmap.png"
    save_figure(fig, out)
    plt.close(fig)
    active.to_csv(OUTPUT_DIR / "viz6_cohort_retention_stats.csv", index=False)
    print(f"  -> {out}")
    return active


# ---------------------------------------------------------------------------
# VIZ 7 — Clínicas com POS (has_capim_pos) [Snowflake]
# ---------------------------------------------------------------------------

def viz7_clinics_with_pos():
    print("\n[viz7] Clinicas com POS (Snowflake)")
    try:
        from src.utils.snowflake_connection import run_query as sf_query
    except ImportError:
        print("  [!] snowflake_connection nao disponivel, skipping")
        return None

    # Proxy: clínicas cuja 1ª PAYFAC_TRANSACTION (processed) acontece até cada mês
    query = """
    WITH first_tx AS (
        SELECT
            clinic_id,
            MIN(payfac_transaction_date)::DATE AS first_tx_date
        FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
        WHERE status = 'processed'
        GROUP BY clinic_id
    ),
    months AS (
        SELECT DISTINCT DATE_TRUNC('month', payfac_transaction_date)::DATE AS month
        FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
        WHERE status = 'processed'
    )
    SELECT
        m.month,
        COUNT(DISTINCT f.clinic_id) AS cumulative_clinics,
        COUNT(DISTINCT CASE WHEN DATE_TRUNC('month', f.first_tx_date)::DATE = m.month THEN f.clinic_id END) AS new_clinics
    FROM months m
    JOIN first_tx f ON DATE_TRUNC('month', f.first_tx_date)::DATE <= m.month
    GROUP BY m.month
    ORDER BY m.month
    """
    df_sf = sf_query(query)
    if df_sf is None:
        print("  [!] Query falhou, skipping")
        return None

    df_sf.columns = df_sf.columns.str.lower()
    df_sf["month"] = pd.to_datetime(df_sf["month"])

    # Also get current snapshot count
    snap = sf_query("""
        SELECT COUNT(DISTINCT clinic_id) AS pos_snap
        FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
        WHERE has_capim_pos = TRUE
    """)
    if snap is not None:
        snap.columns = snap.columns.str.lower()
        pos_snap = int(snap["pos_snap"].iloc[0])
        print(f"  Snapshot has_capim_pos=TRUE: {pos_snap}")

    setup_capim_theme()
    fig, ax = create_single_panel_figure(figsize=(14, 7))

    ax.fill_between(df_sf["month"], 0, df_sf["cumulative_clinics"],
                    alpha=0.3, color="purple")
    ax.plot(df_sf["month"], df_sf["cumulative_clinics"], color="purple",
            linewidth=2.5, marker="o", markersize=6, label="Acumulado (1ª tx)")

    # Twin axis for new clinics
    ax2 = ax.twinx()
    ax2.bar(df_sf["month"], df_sf["new_clinics"], alpha=0.35, color="gray", width=20,
            label="Novas no mês")
    ax2.set_ylabel("Novas clínicas (barras)", fontsize=10, color="gray")
    ax2.tick_params(axis="y", labelcolor="gray")

    format_axis_labels(ax, ylabel="Clínicas com POS (acumulado)")
    format_date_axis(ax, interval=1)
    ax.set_title("Clínicas Distintas com POS (has_capim_pos)", fontsize=15, fontweight="bold", pad=15)

    # Annotate latest
    last = df_sf.iloc[-1]
    ax.annotate(
        f"{int(last['cumulative_clinics']):,}",
        xy=(last["month"], last["cumulative_clinics"]),
        xytext=(15, 10), textcoords="offset points",
        fontsize=11, fontweight="bold",
        bbox=dict(boxstyle="round,pad=0.3", fc="yellow", ec="none", alpha=0.8),
        arrowprops=dict(arrowstyle="->", lw=1, color="gray"),
    )

    ax.legend(loc="upper left", fontsize=9)
    ax2.legend(loc="upper right", fontsize=9)
    fig.subplots_adjust(right=0.88, bottom=0.15)
    add_footer(fig,
               period_start=df_sf["month"].min().strftime("%Y-%m"),
               period_end=df_sf["month"].max().strftime("%Y-%m"),
               source="PAYFAC_TRANSACTIONS + CLINICS.has_capim_pos (Snowflake)",
               caveats="Acumulado = 1ª tx processada")

    out = OUTPUT_DIR / "viz7_clinics_with_pos.png"
    save_figure(fig, out)
    plt.close(fig)
    df_sf.to_csv(OUTPUT_DIR / "viz7_clinics_with_pos.csv", index=False)
    print(f"  -> {out}")
    return df_sf


# ---------------------------------------------------------------------------
# VIZ 8 — Clínicas Ativas na PayFac Mês a Mês
# ---------------------------------------------------------------------------

def viz8_active_clinics(df: pd.DataFrame):
    print("\n[viz8] Clinicas ativas na PayFac mes a mes")

    monthly = (
        df.groupby("month")["capim_id"]
        .nunique()
        .reset_index(name="active_clinics")
        .sort_values("month")
    )

    today = pd.Timestamp.today().normalize()
    current_month = today.to_period("M").to_timestamp()
    monthly["is_partial"] = monthly["month"] == current_month

    setup_capim_theme()
    fig, ax = create_single_panel_figure(figsize=(14, 7))

    colors = ["lightcoral" if p else "teal" for p in monthly["is_partial"]]
    ax.bar(monthly["month"], monthly["active_clinics"], color=colors, width=20, alpha=0.85,
           edgecolor="white", linewidth=0.5)
    ax.plot(monthly["month"], monthly["active_clinics"], color="darkcyan",
            linewidth=2, marker="o", markersize=6, zorder=5)

    format_axis_labels(ax, ylabel="Clínicas Ativas (≥1 tx)")
    format_date_axis(ax, interval=1)
    ax.set_title("Clínicas Distintas Ativas na PayFac Mês a Mês", fontsize=15, fontweight="bold", pad=15)

    # Annotate each bar
    for _, row in monthly.iterrows():
        label = f"{int(row['active_clinics']):,}"
        if row["is_partial"]:
            label += "\n(parcial)"
        ax.annotate(
            label, xy=(row["month"], row["active_clinics"]),
            xytext=(0, 10), textcoords="offset points",
            fontsize=9, ha="center", fontweight="bold",
            bbox=dict(boxstyle="round,pad=0.2", fc="white", ec="none", alpha=0.85),
        )

    ax.legend(
        handles=[Patch(facecolor="teal", label="Mês completo"),
                 Patch(facecolor="lightcoral", label="Mês atual (parcial)")],
        loc="upper left", fontsize=9,
    )

    adjust_layout_single_panel(fig)
    add_footer(fig,
               period_start=monthly["month"].min().strftime("%Y-%m"),
               period_end=monthly["month"].max().strftime("%Y-%m"),
               source="payment_allocations.csv",
               caveats="Ativa = ≥1 tx (excl. canceled) no mês")

    out = OUTPUT_DIR / "viz8_active_clinics_monthly.png"
    save_figure(fig, out)
    plt.close(fig)
    monthly.to_csv(OUTPUT_DIR / "viz8_active_clinics_monthly.csv", index=False)
    print(f"  -> {out}")
    return monthly


# ===========================================================================
# MAIN
# ===========================================================================

def main():
    skip_sf = "--skip-snowflake" in sys.argv

    print("=" * 65)
    print("  BOARD VISUALIZATIONS -- PayFac (2026-Q1)")
    print("=" * 65)

    df = load_csv()
    activations = _compute_activations(df)

    # CSV-based (1-6, 8)
    viz1_tpv(df)
    viz2_revenue(df)
    viz3_take_rate(df)
    viz4_cohort_tpv(df, activations)
    viz5_cohort_take_rate(df, activations)
    viz6_cohort_retention(df, activations)
    viz8_active_clinics(df)

    # Snowflake (7)
    if not skip_sf:
        print("\n" + "-" * 65)
        print("  SNOWFLAKE -- Clinicas com POS")
        print("-" * 65)
        viz7_clinics_with_pos()
    else:
        print("\n  [skip] Snowflake (--skip-snowflake)")

    print("\n" + "=" * 65)
    print(f"  DONE -- outputs em {OUTPUT_DIR}")
    print("=" * 65)


if __name__ == "__main__":
    main()
