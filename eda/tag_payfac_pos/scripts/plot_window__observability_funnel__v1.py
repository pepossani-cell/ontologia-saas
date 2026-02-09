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


def main() -> None:
    import argparse

    ap = argparse.ArgumentParser(
        description="Plota funil de observabilidade (Payfac → TAG) por janela (7/15/30d) a partir do wide_summary."
    )
    ap.add_argument(
        "--saas-min-tx-per-source",
        type=int,
        default=3,
        help="K: mínimo de remote_transactions approved por POS source (default: 3). Use 1 para 'sem threshold'.",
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

    # Normalizações defensivas
    df["window_days"] = pd.to_numeric(df["window_days"], errors="coerce").astype("Int64")
    df["payfac_active_window"] = df["payfac_active_window"].astype(bool)
    if "payfac_first_tx_at" not in df.columns:
        raise SystemExit("Coluna esperada ausente: payfac_first_tx_at")
    if "tag_visibility_class_window" not in df.columns:
        raise SystemExit("Coluna esperada ausente: tag_visibility_class_window")

    window_order = [7, 15, 30]
    df = df[df["window_days"].isin(window_order)].copy()

    # --- Agregações
    # Payfac: separar inativos entre "nunca ativou" vs "já ativou (ever)".
    df["payfac_status_class"] = "Payfac inativa (já ativou)"
    df.loc[df["payfac_first_tx_at"].isna(), "payfac_status_class"] = "Payfac inativa (nunca ativou)"
    df.loc[df["payfac_active_window"], "payfac_status_class"] = "Payfac ativa"

    g_payfac = (
        df.groupby(["window_days", "payfac_status_class"])["clinic_id"]
        .nunique()
        .rename("n_clinics")
        .reset_index()
    )

    df_active = df[df["payfac_active_window"]].copy()
    g_tag = (
        df_active.groupby(["window_days", "tag_visibility_class_window"])["clinic_id"]
        .nunique()
        .rename("n_clinics")
        .reset_index()
    )

    tag_order = ["tag_contemporary_settled", "tag_only_outside_window", "tag_absent"]
    g_tag["tag_visibility_class_window"] = pd.Categorical(g_tag["tag_visibility_class_window"], categories=tag_order, ordered=True)
    g_tag = g_tag.sort_values(["window_days", "tag_visibility_class_window"])

    # Pivot para stacks
    payfac_order = ["Payfac ativa", "Payfac inativa (já ativou)", "Payfac inativa (nunca ativou)"]
    g_payfac["payfac_status_class"] = pd.Categorical(g_payfac["payfac_status_class"], categories=payfac_order, ordered=True)
    g_payfac = g_payfac.sort_values(["window_days", "payfac_status_class"])

    payfac_pivot = (
        g_payfac.pivot(index="window_days", columns="payfac_status_class", values="n_clinics")
        .fillna(0)
        .reindex(window_order)
    )
    for col in payfac_order:
        if col not in payfac_pivot.columns:
            payfac_pivot[col] = 0
    payfac_pivot = payfac_pivot[payfac_order]

    tag_pivot = (
        g_tag.pivot(index="window_days", columns="tag_visibility_class_window", values="n_clinics")
        .fillna(0)
        .reindex(window_order)
    )
    for col in tag_order:
        if col not in tag_pivot.columns:
            tag_pivot[col] = 0
    tag_pivot = tag_pivot[tag_order]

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

    fig, axes = plt.subplots(2, 1, figsize=(12, 9), sharex=True)
    # Mais respiro no topo (título) e no rodapé (nota/footnote)
    fig.subplots_adjust(right=0.78, hspace=0.32, bottom=0.16, top=0.90)

    x = list(range(len(window_order)))
    x_labels = [f"{d}d" for d in window_order]

    # Painel 1: Payfac ativa vs inativa (no universo U1 + U2)
    ax1 = axes[0]
    bottom = [0] * len(window_order)
    colors_payfac = {
        "Payfac ativa": "#8dd3c7",
        "Payfac inativa (já ativou)": "#fb8072",
        "Payfac inativa (nunca ativou)": "#b3b3b3",
    }
    for label in payfac_order:
        vals = payfac_pivot[label].tolist()
        bars = ax1.bar(x, vals, bottom=bottom, label=label, color=colors_payfac[label], edgecolor="white")
        # labels internos (só se segmento for grande o suficiente)
        for b, v, bt in zip(bars, vals, bottom):
            if v >= 25:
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

    totals = payfac_pivot.sum(axis=1).tolist()
    for xi, tot in zip(x, totals):
        ax1.text(xi, tot + max(totals) * 0.015, f"Total: {_fmt_int_ptbr(tot)}", ha="center", va="bottom", fontsize=11, color="0.25")

    title_text = ax1.set_title("Funil de observabilidade (janela móvel): Payfac → TAG", fontsize=16, pad=22)
    ax1.set_ylabel("Clínicas distintas (U1 + U2)", fontsize=12, labelpad=14)

    # Painel 2: TAG observabilidade dentro das Payfac ativas
    ax2 = axes[1]
    bottom = [0] * len(window_order)
    colors_tag = {
        "tag_contemporary_settled": "#80b1d3",
        "tag_only_outside_window": "#fdb462",
        "tag_absent": "#b3b3b3",
    }
    labels_tag = {
        "tag_contemporary_settled": "TAG settled na janela",
        "tag_only_outside_window": "TAG só fora da janela (ever)",
        "tag_absent": "TAG ausente (ever=0)",
    }
    for key in tag_order:
        vals = tag_pivot[key].tolist()
        bars = ax2.bar(x, vals, bottom=bottom, label=labels_tag[key], color=colors_tag[key], edgecolor="white")
        for b, v, bt in zip(bars, vals, bottom):
            if v >= 20:
                ax2.text(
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

    totals_active = payfac_pivot["Payfac ativa"].tolist()
    for xi, tot in zip(x, totals_active):
        ax2.text(xi, tot + max(totals_active) * 0.02, f"Payfac ativa: {_fmt_int_ptbr(tot)}", ha="center", va="bottom", fontsize=11, color="0.25")

    ax2.set_ylabel("Clínicas distintas (Payfac ativa)", fontsize=12, labelpad=14)
    ax2.set_xticks(x)
    ax2.set_xticklabels(x_labels)

    # Legendas fora do eixo
    handles1, labels1 = ax1.get_legend_handles_labels()
    handles2, labels2 = ax2.get_legend_handles_labels()
    fig.legend(
        handles1 + handles2,
        labels1 + labels2,
        loc="upper left",
        bbox_to_anchor=(0.80, 0.98),
        frameon=False,
        fontsize=11,
        title="Camadas (clínicas distintas)",
        title_fontsize=11,
    )

    # Rodapé (as-of + K)
    try:
        window_end = pd.to_datetime(df["window_end"].max()).date()
    except Exception:
        window_end = None
    asof = window_end.isoformat() if window_end else datetime.utcnow().date().isoformat()
    # Rodapé na mesma cor do título (consistência visual)
    footnote_color = title_text.get_color()
    fig.text(
        0.01,
        0.03,
        f"As-of (window_end): {asof} | Janelas: 7/15/30d | Contagens: COUNT(DISTINCT clinic_id)",
        ha="left",
        va="bottom",
        fontsize=10,
        color=footnote_color,
    )

    out_dir = resolve_out_dir(root=ROOT, out_dir=str(args.out_dir), default_rel="eda/tag_payfac_pos/plots")
    out_dir.mkdir(parents=True, exist_ok=True)
    out_path = out_dir / "01a__funil_observabilidade__payfac_para_tag__janela_movel.png"
    fig.savefig(out_path, dpi=220, bbox_inches="tight")
    plt.close(fig)

    print(f"Saved: {out_path}")


if __name__ == "__main__":
    main()

