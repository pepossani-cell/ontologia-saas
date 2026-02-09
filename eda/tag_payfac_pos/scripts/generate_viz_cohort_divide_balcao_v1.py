"""
Cohort Divide Balcao -- Board Visualization

Coortes por ativacao PayFac (2a tx), cruzadas com TAG (DLT) para
medir "divisao de balcao" (presenca de debtor nao-Capim) ao longo
do tempo pos-ativacao.

Fontes (Snowflake):
- PAYFAC_TRANSACTIONS: coortes + atividade mensal (dedup por payfac_transaction_id)
- DLT_TAG_RECEIVABLES_ENRICHED_V1: settlements por debtor (dedup por obrigacao)
- OPTIN_REQUESTS: 1o opt-in TAG por clinica

Metricas por coorte x offset:
  Heatmap A: % clinicas PayFac-ativas com TAG observavel
  Heatmap B: % clinicas TAG-observaveis que dividem balcao
  Heatmap C: % do volume settled que e nao-Capim (share concorrente)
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
import seaborn as sns

from scripts.plot_utils import (
    setup_capim_theme, add_footer, save_figure,
)
from src.utils.snowflake_connection import run_query

OUTPUT_DIR = EDA_DIR / "plots" / "board_2026q1"
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

CAPIM_DEBTOR = "40634135000123"

# -----------------------------------------------------------------------
# QUERY
# -----------------------------------------------------------------------

QUERY = f"""
WITH
-- 1) PayFac: dedup + ativacao (2a tx)
payfac_dedup AS (
    SELECT
        payfac_transaction_id,
        clinic_id,
        CAST(payfac_transaction_date AS DATE) AS tx_date,
        transaction_amount
    FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
    WHERE status = 'processed'
      AND payfac_transaction_date IS NOT NULL
      AND clinic_id IS NOT NULL
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY payfac_transaction_id
        ORDER BY payfac_transaction_date
    ) = 1
),
payfac_ranked AS (
    SELECT
        clinic_id,
        tx_date,
        ROW_NUMBER() OVER (PARTITION BY clinic_id ORDER BY tx_date, payfac_transaction_id) AS tx_rank
    FROM payfac_dedup
),
activations AS (
    -- Ativacao = 2a tx
    SELECT clinic_id, tx_date AS activation_date, DATE_TRUNC('month', tx_date)::DATE AS activation_cohort
    FROM payfac_ranked
    WHERE tx_rank = 2
),
-- Clinicas ativas por mes (>=1 tx)
payfac_clinic_month AS (
    SELECT
        clinic_id,
        DATE_TRUNC('month', tx_date)::DATE AS cal_month,
        SUM(transaction_amount)::FLOAT AS payfac_amount,
        COUNT(*)::NUMBER AS payfac_tx_cnt
    FROM payfac_dedup
    GROUP BY 1, 2
),
-- 2) TAG: settlements dedup por obrigacao
tag_obligations AS (
    SELECT
        clinic_id,
        debtor::TEXT AS debtor,
        unique_id,
        obligation_key,
        MIN(min_settlement_date_non_rejected)::DATE AS settlement_date,
        MAX(COALESCE(settlement_amount_sum_non_rejected, 0))::FLOAT AS settled_amount
    FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
    WHERE clinic_id IS NOT NULL
      AND debtor IS NOT NULL
      AND unique_id IS NOT NULL
      AND obligation_key IS NOT NULL
      AND min_settlement_date_non_rejected IS NOT NULL
    GROUP BY 1, 2, 3, 4
),
-- Agregado clinic x mes x debtor_group
tag_clinic_month AS (
    SELECT
        clinic_id,
        DATE_TRUNC('month', settlement_date)::DATE AS cal_month,
        SUM(settled_amount)::FLOAT AS tag_total_settled,
        SUM(IFF(debtor = '{CAPIM_DEBTOR}', settled_amount, 0))::FLOAT AS tag_capim_settled,
        SUM(IFF(debtor <> '{CAPIM_DEBTOR}', settled_amount, 0))::FLOAT AS tag_other_settled,
        COUNT(DISTINCT IFF(debtor <> '{CAPIM_DEBTOR}', debtor, NULL))::NUMBER AS n_other_debtors
    FROM tag_obligations
    GROUP BY 1, 2
),
-- 3) Join: coorte x offset
cohort_base AS (
    SELECT
        a.clinic_id,
        a.activation_cohort,
        pcm.cal_month,
        DATEDIFF('month', a.activation_cohort, pcm.cal_month) AS month_offset,
        pcm.payfac_amount,
        pcm.payfac_tx_cnt,
        tcm.tag_total_settled,
        tcm.tag_capim_settled,
        tcm.tag_other_settled,
        tcm.n_other_debtors,
        IFF(tcm.clinic_id IS NOT NULL AND tcm.tag_total_settled > 0, TRUE, FALSE) AS has_tag,
        IFF(tcm.tag_other_settled > 0, TRUE, FALSE) AS divide_balcao,
        IFF(tcm.tag_total_settled > 0, tcm.tag_other_settled / tcm.tag_total_settled, NULL)::FLOAT AS share_other
    FROM activations a
    JOIN payfac_clinic_month pcm
      ON pcm.clinic_id = a.clinic_id
    LEFT JOIN tag_clinic_month tcm
      ON tcm.clinic_id = a.clinic_id
     AND tcm.cal_month = pcm.cal_month
    WHERE DATEDIFF('month', a.activation_cohort, pcm.cal_month) BETWEEN 0 AND 8
)
SELECT
    activation_cohort,
    month_offset,
    COUNT(DISTINCT clinic_id)::NUMBER                       AS n_payfac_active,
    COUNT(DISTINCT IFF(has_tag, clinic_id, NULL))::NUMBER   AS n_tag_observable,
    COUNT(DISTINCT IFF(divide_balcao, clinic_id, NULL))::NUMBER AS n_divide_balcao,
    SUM(tag_total_settled)::FLOAT                           AS sum_tag_total,
    SUM(tag_capim_settled)::FLOAT                           AS sum_tag_capim,
    SUM(tag_other_settled)::FLOAT                           AS sum_tag_other
FROM cohort_base
GROUP BY 1, 2
ORDER BY 1, 2
"""


def fetch_data() -> pd.DataFrame:
    print("[query] Cohort divide balcao ...")
    df = run_query(QUERY)
    if df is None:
        raise RuntimeError("Snowflake query failed")
    df.columns = df.columns.str.lower()
    df["activation_cohort"] = pd.to_datetime(df["activation_cohort"])

    # Force numeric (Snowflake returns Decimal)
    for col in ["n_payfac_active", "n_tag_observable", "n_divide_balcao",
                 "sum_tag_total", "sum_tag_capim", "sum_tag_other"]:
        df[col] = pd.to_numeric(df[col], errors="coerce").fillna(0)

    # Derived metrics — mask cells where TAG has no data (load boundary)
    has_tag_data = df["n_tag_observable"] > 0

    df["pct_tag_observable"] = np.where(
        has_tag_data,
        df["n_tag_observable"] / df["n_payfac_active"] * 100, np.nan)
    df["pct_divide_balcao"] = np.where(
        has_tag_data,
        df["n_divide_balcao"] / df["n_tag_observable"] * 100, np.nan)
    df["share_other_pct"] = np.where(
        has_tag_data & (df["sum_tag_total"] > 0),
        df["sum_tag_other"] / df["sum_tag_total"] * 100, np.nan)

    print(f"  {len(df)} rows, cohorts: {df['activation_cohort'].dt.strftime('%Y-%m').nunique()}")
    return df


# -----------------------------------------------------------------------
# PLOTS
# -----------------------------------------------------------------------

def _pivot_and_label(df, value_col):
    """Pivot cohort x offset and build cohort labels with sizes."""
    pivot = df.pivot(index="activation_cohort", columns="month_offset", values=value_col)
    sizes = df.groupby("activation_cohort")["n_payfac_active"].max()
    pivot.index = pivot.index.strftime("%Y-%m")
    pivot.columns = [f"M{c}" for c in pivot.columns]
    y_labels = []
    for idx in pivot.index:
        ts = pd.Timestamp(idx)
        n = int(sizes.get(ts, 0))
        y_labels.append(f"{idx}  (n={n})")
    return pivot, y_labels


def _draw_heatmap_on_ax(ax, pivot, y_labels, title, cmap, fmt_func,
                        vmin=None, vmax=None, cbar_label="", cbar=True):
    """Draw a heatmap on the given axes."""
    annot = pivot.map(fmt_func)
    sns.heatmap(pivot, annot=annot, fmt="", cmap=cmap, linewidths=0.5,
                ax=ax, vmin=vmin, vmax=vmax,
                cbar=cbar,
                cbar_kws={"label": cbar_label, "shrink": 0.8} if cbar else {})
    ax.set_yticklabels(y_labels, fontsize=9)
    ax.set_xticklabels(ax.get_xticklabels(), fontsize=9)
    ax.set_ylabel("")
    ax.set_xlabel("Meses apos ativacao", fontsize=10)
    ax.set_title(title, fontsize=11, fontweight="bold", pad=8)


def _make_heatmap(df, value_col, title, cmap, fmt_func, vmin=None, vmax=None,
                  cbar_label="", filename=""):
    """Standalone heatmap."""
    pivot, y_labels = _pivot_and_label(df, value_col)

    setup_capim_theme()
    fig, ax = plt.subplots(1, 1, figsize=(14, max(6, len(pivot) * 0.7 + 2)))

    _draw_heatmap_on_ax(ax, pivot, y_labels, title, cmap, fmt_func,
                        vmin=vmin, vmax=vmax, cbar_label=cbar_label)
    ax.set_ylabel("Safra (mes da 2a tx PayFac)", fontsize=11)

    fig.tight_layout(rect=[0, 0.04, 1, 1])
    add_footer(fig,
               period_start=df["activation_cohort"].min().strftime("%Y-%m"),
               period_end=df["activation_cohort"].max().strftime("%Y-%m"),
               source="PAYFAC_TRANSACTIONS + DLT_TAG_RECEIVABLES_ENRICHED_V1 (Snowflake)",
               caveats="TAG-first; debtor Capim=40634135000123; ativacao=2a tx; celulas cinza=sem carga TAG")

    out = OUTPUT_DIR / filename
    save_figure(fig, out)
    plt.close(fig)
    print(f"  -> {out}")


def _filter_small_cohorts(df, min_n=5):
    """Remove cohorts with fewer than min_n clinics."""
    sizes = df.groupby("activation_cohort")["n_payfac_active"].max()
    keep_cohorts = sizes[sizes >= min_n].index
    return df[df["activation_cohort"].isin(keep_cohorts)].copy()


def _filter_empty_tail(df):
    """Remove cohorts where ALL cells are NaN (no TAG data at all)."""
    has_any = df.groupby("activation_cohort")["pct_divide_balcao"].apply(
        lambda x: x.notna().any())
    keep = has_any[has_any].index
    return df[df["activation_cohort"].isin(keep)].copy()


def plot_all(df: pd.DataFrame):
    # Filter for board quality: n>=5 and has at least 1 TAG cell
    df_board = _filter_small_cohorts(df, min_n=5)
    df_board = _filter_empty_tail(df_board)

    # A) % TAG observavel
    _make_heatmap(
        df_board, "pct_tag_observable",
        title="Coortes PayFac — % Clinicas com TAG Observavel",
        cmap="Purples", vmin=0, vmax=100,
        fmt_func=lambda v: f"{v:.0f}%" if not pd.isna(v) else "",
        cbar_label="% com TAG",
        filename="viz_cohort_divide_balcao__tag_observable.png",
    )

    # B) % divide balcao (dado TAG observavel) — KEY CHART
    _make_heatmap(
        df_board, "pct_divide_balcao",
        title="Coortes PayFac — % que Divide Balcao (dado TAG observavel)",
        cmap="OrRd", vmin=0, vmax=60,
        fmt_func=lambda v: f"{v:.0f}%" if not pd.isna(v) else "",
        cbar_label="% divide balcao",
        filename="viz_cohort_divide_balcao__pct_divide.png",
    )

    # C) Share de volume nao-Capim
    _make_heatmap(
        df_board, "share_other_pct",
        title="Coortes PayFac — Share de Volume Nao-Capim na TAG",
        cmap="YlOrRd", vmin=0, vmax=40,
        fmt_func=lambda v: f"{v:.0f}%" if not pd.isna(v) else "",
        cbar_label="% volume nao-Capim",
        filename="viz_cohort_divide_balcao__share_other.png",
    )

    # D) Combined panel for board (3 heatmaps side-by-side)
    _make_combined_panel(df_board)

    # Export CSV
    csv_out = OUTPUT_DIR / "viz_cohort_divide_balcao_stats.csv"
    df.to_csv(csv_out, index=False)
    print(f"  -> {csv_out}")


def _make_combined_panel(df: pd.DataFrame):
    """3-panel combined view: observability, divide balcao %, share concorrente."""
    fmt_pct = lambda v: f"{v:.0f}%" if not pd.isna(v) else ""

    pivot_a, y_labels = _pivot_and_label(df, "pct_tag_observable")
    pivot_b, _ = _pivot_and_label(df, "pct_divide_balcao")
    pivot_c, _ = _pivot_and_label(df, "share_other_pct")

    n_rows = len(pivot_a)

    setup_capim_theme()
    fig, axes = plt.subplots(1, 3, figsize=(28, max(5, n_rows * 0.65 + 2)),
                             gridspec_kw={"wspace": 0.35})

    _draw_heatmap_on_ax(axes[0], pivot_a, y_labels,
                        "A) % com TAG Observavel", "Purples", fmt_pct,
                        vmin=0, vmax=100, cbar_label="% TAG")
    axes[0].set_ylabel("Safra (mes da 2a tx PayFac)", fontsize=11)

    _draw_heatmap_on_ax(axes[1], pivot_b, y_labels,
                        "B) % que Divide Balcao\n(dado TAG observavel)", "OrRd", fmt_pct,
                        vmin=0, vmax=60, cbar_label="% divide")

    _draw_heatmap_on_ax(axes[2], pivot_c, y_labels,
                        "C) Share Volume Nao-Capim\n(na TAG)", "YlOrRd", fmt_pct,
                        vmin=0, vmax=40, cbar_label="% vol nao-Capim")

    fig.suptitle("Coortes PayFac — Divide Balcao (TAG-first)",
                 fontsize=16, fontweight="bold", y=1.02)
    fig.tight_layout(rect=[0, 0.04, 1, 0.98])
    add_footer(fig,
               period_start=df["activation_cohort"].min().strftime("%Y-%m"),
               period_end=df["activation_cohort"].max().strftime("%Y-%m"),
               source="PAYFAC_TRANSACTIONS + DLT_TAG_RECEIVABLES_ENRICHED_V1 (Snowflake)",
               caveats="TAG-first; debtor Capim=40634135000123; ativacao=2a tx; cinza=sem carga TAG; n<5 omitido")

    out = OUTPUT_DIR / "viz_cohort_divide_balcao__combined_panel.png"
    save_figure(fig, out)
    plt.close(fig)
    print(f"  -> {out}")


# -----------------------------------------------------------------------
# MAIN
# -----------------------------------------------------------------------

def main():
    print("=" * 65)
    print("  COHORT DIVIDE BALCAO (TAG x PayFac)")
    print("=" * 65)
    df = fetch_data()
    plot_all(df)
    print("\n  DONE")


if __name__ == "__main__":
    main()
