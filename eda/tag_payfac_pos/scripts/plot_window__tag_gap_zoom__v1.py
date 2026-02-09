from __future__ import annotations

from pathlib import Path
import sys
from datetime import datetime

import pandas as pd
import seaborn as sns
import matplotlib.pyplot as plt


ROOT = Path(__file__).resolve().parents[3]  # repo root (ontologia-cf)
sys.path.insert(0, str(ROOT))

from src.utils.snowflake_connection import run_query  # noqa: E402
from eda.tag_payfac_pos.scripts.out_paths import resolve_out_dir  # noqa: E402


def _read_sql(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8").strip()


def _lower_cols(df: pd.DataFrame) -> pd.DataFrame:
    out = df.copy()
    out.columns = [str(c).lower() for c in out.columns]
    return out


def _fmt_int_ptbr(x: int | float) -> str:
    try:
        return f"{int(x):,}".replace(",", ".")
    except Exception:
        return str(x)


def _fmt_pct_ptbr(x: float) -> str:
    return f"{x:.1f}%".replace(".", ",")


def main() -> None:
    """
    03a — Zoom-in (janela móvel):
      Dentro de Payfac ativa, destacar apenas:
        - TAG só fora da janela (ever=1, sem settled na janela)
        - TAG ausente (ever=0)
      Mostra contagem e share (% dentro de Payfac ativa) por window_days (7/15/30).
    """
    import argparse

    ap = argparse.ArgumentParser(description="03a: Zoom-in TAG (only_outside vs absent) dentro de Payfac ativa — janela móvel.")
    ap.add_argument(
        "--saas-min-tx-per-source",
        type=int,
        default=3,
        help="K usado apenas para compilar o wide SQL (não afeta os grupos TAG aqui).",
    )
    ap.add_argument(
        "--out-dir",
        type=str,
        default="@temp",
        help=(
            "Diretório para salvar o PNG. "
            "Use \"@temp\" (default) para pasta temporária do sistema, "
            "ou um caminho (relativo ao repo ou absoluto)."
        ),
    )
    args = ap.parse_args()
    k = int(args.saas_min_tx_per_source)

    sql = _read_sql("eda/tag_payfac_pos/sql/window__divide_balcao__wide_summary__v1.sql").replace(
        "<<SAAS_MIN_TX_PER_SOURCE>>", str(k)
    )
    df = run_query(sql)
    if df is None or df.empty:
        raise SystemExit("wide_summary retornou vazio/None; não foi possível plotar.")

    df = _lower_cols(df)
    required = {"clinic_id", "window_days", "window_end", "payfac_active_window", "tag_visibility_class_window"}
    missing = sorted(required - set(df.columns))
    if missing:
        raise SystemExit(f"Colunas esperadas ausentes: {missing}")

    df["window_days"] = pd.to_numeric(df["window_days"], errors="coerce").astype("Int64")
    df["payfac_active_window"] = df["payfac_active_window"].astype(bool)

    window_order = [7, 15, 30]
    df = df[df["window_days"].isin(window_order)].copy()
    df_active = df[df["payfac_active_window"]].copy()

    # contagem base (denominador)
    base = (
        df_active.groupby("window_days")["clinic_id"]
        .nunique()
        .reindex(window_order)
        .fillna(0)
        .astype(int)
        .rename("n_payfac_active")
        .reset_index()
    )

    keep = ["tag_only_outside_window", "tag_absent"]
    dfg = df_active[df_active["tag_visibility_class_window"].isin(keep)].copy()

    gap = (
        dfg.groupby(["window_days", "tag_visibility_class_window"])["clinic_id"]
        .nunique()
        .rename("n_clinics")
        .reset_index()
    )

    # pivot (counts)
    gap_pivot = (
        gap.pivot(index="window_days", columns="tag_visibility_class_window", values="n_clinics")
        .fillna(0)
        .reindex(window_order)
    )
    for c in keep:
        if c not in gap_pivot.columns:
            gap_pivot[c] = 0
    gap_pivot = gap_pivot[keep]

    # shares
    denom = base.set_index("window_days")["n_payfac_active"]
    share_pivot = (gap_pivot.div(denom.replace(0, pd.NA), axis=0) * 100).fillna(0)

    # --- Plot
    sns.set_theme(style="whitegrid", context="talk", palette="pastel")
    plt.rcParams.update(
        {
            "grid.alpha": 0.25,
            "axes.edgecolor": "0.85",
            "axes.linewidth": 1.0,
            "xtick.color": "0.25",
            "ytick.color": "0.25",
        }
    )

    fig, axes = plt.subplots(2, 1, figsize=(12, 8.5), sharex=True)
    # reservar mais espaço à direita para legenda (evitar sobreposição)
    fig.subplots_adjust(right=0.76, hspace=0.24, bottom=0.16, top=0.90)

    x = list(range(len(window_order)))
    x_labels = [f"{d}d" for d in window_order]

    colors = {
        "tag_only_outside_window": "#fdb462",
        "tag_absent": "#636363",
    }
    labels = {
        "tag_only_outside_window": "TAG só fora da janela (ever=1)",
        "tag_absent": "TAG ausente (ever=0)",
    }

    # Painel 1: contagens (stack)
    ax1 = axes[0]
    bottom = [0] * len(window_order)
    for key in keep:
        vals = gap_pivot[key].astype(int).tolist()
        bars = ax1.bar(x, vals, bottom=bottom, label=labels[key], color=colors[key], edgecolor="white")
        for b, v, bt in zip(bars, vals, bottom):
            if v >= 15:
                ax1.text(
                    b.get_x() + b.get_width() / 2,
                    bt + v / 2,
                    _fmt_int_ptbr(v),
                    ha="center",
                    va="center",
                    fontsize=11,
                    color="0.15",
                    bbox=dict(boxstyle="round,pad=0.18", facecolor="white", edgecolor="none", alpha=0.65),
                )
        bottom = [bt + v for bt, v in zip(bottom, vals)]

    # anotar denominador (Payfac ativa) acima de cada barra
    for xi, wd in enumerate(window_order):
        n_active = int(denom.loc[wd]) if wd in denom.index else 0
        gap_sum = int(gap_pivot.sum(axis=1).loc[wd]) if wd in gap_pivot.index else 0
        pct_gap = (100 * gap_sum / n_active) if n_active else 0.0
        ax1.text(
            xi,
            (gap_sum + max(1, max(gap_pivot.sum(axis=1).tolist())) * 0.02),
            f"Payfac ativa: {_fmt_int_ptbr(n_active)} | Gap TAG: {_fmt_int_ptbr(gap_sum)} ({_fmt_pct_ptbr(pct_gap)})",
            ha="center",
            va="bottom",
            fontsize=10.5,
            color="0.25",
        )

    title_text = ax1.set_title(
        "Zoom-in do ‘gap TAG’ (janela móvel) — dentro de Payfac ativa",
        fontsize=16,
        pad=22,
    )
    ax1.set_ylabel("Clínicas distintas", fontsize=12, labelpad=14)

    # Painel 2: shares (stack)
    ax2 = axes[1]
    bottom = [0.0] * len(window_order)
    for key in keep:
        vals = share_pivot[key].astype(float).tolist()
        bars = ax2.bar(x, vals, bottom=bottom, label=labels[key], color=colors[key], edgecolor="white", alpha=0.9)
        for b, v, bt in zip(bars, vals, bottom):
            if v >= 4:
                ax2.text(
                    b.get_x() + b.get_width() / 2,
                    bt + v / 2,
                    _fmt_pct_ptbr(v),
                    ha="center",
                    va="center",
                    fontsize=10.5,
                    color="0.15",
                    bbox=dict(boxstyle="round,pad=0.18", facecolor="white", edgecolor="none", alpha=0.65),
                )
        bottom = [bt + v for bt, v in zip(bottom, vals)]

    ax2.set_ylabel("% dentro de Payfac ativa", fontsize=12, labelpad=14)
    ax2.set_xticks(x)
    ax2.set_xticklabels(x_labels)
    ax2.set_ylim(0, 100)

    # Legenda fora
    h, l = ax1.get_legend_handles_labels()
    fig.legend(
        h,
        l,
        loc="upper left",
        bbox_to_anchor=(0.78, 0.92),
        frameon=False,
        fontsize=11,
        title="Grupos TAG (clínicas distintas)",
        title_fontsize=11,
    )

    # Rodapé curto
    try:
        window_end = pd.to_datetime(df["window_end"].max()).date()
    except Exception:
        window_end = None
    asof = window_end.isoformat() if window_end else datetime.utcnow().date().isoformat()
    footnote_color = title_text.get_color()
    fig.text(
        0.01,
        0.03,
        " | ".join(
            [
                f"As-of: {asof}",
                "Janelas: 7/15/30d",
                "Denom: Payfac ativa na janela",
                "TAG na janela: settled (por settlement_date)",
            ]
        ),
        ha="left",
        va="bottom",
        fontsize=10,
        color=footnote_color,
    )

    out_dir = resolve_out_dir(root=ROOT, out_dir=str(args.out_dir), default_rel="eda/tag_payfac_pos/plots")
    out_dir.mkdir(parents=True, exist_ok=True)
    out_path = out_dir / "02a__zoom_tag_gap__only_outside_vs_absent__janela_movel.png"
    fig.savefig(out_path, dpi=220, bbox_inches="tight")
    plt.close(fig)
    print(f"Saved: {out_path}")


if __name__ == "__main__":
    main()

