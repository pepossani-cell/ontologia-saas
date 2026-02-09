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


def _fmt_pct(x: float) -> str:
    return f"{x:.1f}%".replace(".", ",")


def _fmt_int_ptbr(x: int | float) -> str:
    try:
        return f"{int(x):,}".replace(",", ".")
    except Exception:
        return str(x)


def main() -> None:
    """
    Imagem 2:
      Distribuição de `tag_settled_pct_other` (0–100) para clínicas com
      `tag_has_other_debtor_settled_in_window = TRUE`, por janela (7/15/30d).

    Observação: este gráfico depende apenas de TAG (não de SaaS). O SQL do wide
    exige K para compilar; usamos K=3 apenas por conveniência (não afeta o resultado).
    """
    import argparse

    ap = argparse.ArgumentParser(description="Plot: distribuição de tag_settled_pct_other (ECDF) por janela (7/15/30d).")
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

    k = 3
    sql = _read_sql("eda/tag_payfac_pos/sql/window__divide_balcao__wide_summary__v1.sql").replace(
        "<<SAAS_MIN_TX_PER_SOURCE>>", str(k)
    )

    df = run_query(sql)
    if df is None or df.empty:
        raise SystemExit("wide_summary retornou vazio/None; não foi possível plotar.")

    df = _lower_cols(df)

    required = {"clinic_id", "window_days", "window_end", "tag_has_other_debtor_settled_in_window", "tag_settled_pct_other"}
    missing = sorted(required - set(df.columns))
    if missing:
        raise SystemExit(f"Colunas esperadas ausentes: {missing}")

    df["window_days"] = pd.to_numeric(df["window_days"], errors="coerce").astype("Int64")
    df["tag_has_other_debtor_settled_in_window"] = df["tag_has_other_debtor_settled_in_window"].astype(bool)
    df["tag_settled_pct_other"] = pd.to_numeric(df["tag_settled_pct_other"], errors="coerce")

    window_order = [7, 15, 30]
    df = df[df["window_days"].isin(window_order)].copy()

    # universo do gráfico: "divide balcão confirmado via TAG" (outro debtor com settled amount > 0)
    dfx = df[df["tag_has_other_debtor_settled_in_window"] & df["tag_settled_pct_other"].notna()].copy()
    if dfx.empty:
        raise SystemExit("Nenhuma clínica com tag_has_other_debtor_settled_in_window=TRUE na amostra.")

    # Separar a “massa em 100%” (pico) do restante da distribuição.
    # Obs: tag_settled_pct_other vem arredondado (4 casas); usar tolerância para classificar 100%.
    eps_100 = 1e-3
    dfx["is_100"] = dfx["tag_settled_pct_other"] >= (100.0 - eps_100)

    mass = (
        dfx.groupby("window_days")
        .agg(
            n_total=("clinic_id", "count"),
            n_100=("is_100", "sum"),
        )
        .assign(n_lt100=lambda d: d["n_total"] - d["n_100"])
        .reindex(window_order)
        .reset_index()
    )

    dfx_lt100 = dfx[~dfx["is_100"]].copy()
    stats_lt100 = (
        dfx_lt100.groupby("window_days")["tag_settled_pct_other"]
        .agg(n="count", p50=lambda s: s.quantile(0.5), p90=lambda s: s.quantile(0.9))
        .reindex(window_order)
        .reset_index()
    )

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

    fig, axes = plt.subplots(2, 1, figsize=(12, 9), sharex=False)
    fig.subplots_adjust(right=0.80, hspace=0.26, bottom=0.16, top=0.90)

    title_text = axes[0].set_title(
        "Divide balcão (TAG) — massa em 100% vs distribuição parcial (share de ‘outros debtors’, settled)",
        fontsize=16,
        pad=22,
    )

    # Cores fixas por janela
    palette = {7: "#80b1d3", 15: "#fdb462", 30: "#8dd3c7"}

    # Painel 1: massa em 100% vs <100% (contagens, clínicas distintas)
    ax1 = axes[0]
    x = list(range(len(window_order)))
    x_labels = [f"{d}d" for d in window_order]

    mass_100 = mass["n_100"].fillna(0).astype(int).tolist()
    mass_lt100 = mass["n_lt100"].fillna(0).astype(int).tolist()

    b_lt = ax1.bar(x, mass_lt100, label="< 100%", color="#d9d9d9", edgecolor="white")
    b_100 = ax1.bar(x, mass_100, bottom=mass_lt100, label="= 100%", color="#636363", edgecolor="white")

    for xi, nlt, n100, b in zip(x, mass_lt100, mass_100, b_100):
        ntot = nlt + n100
        if ntot == 0:
            continue
        pct100 = 100 * n100 / ntot
        ax1.text(
            xi,
            ntot + max(1, max(mass["n_total"].fillna(0).astype(int).tolist())) * 0.02,
            f"n={_fmt_int_ptbr(ntot)} | 100%: {_fmt_int_ptbr(n100)} ({pct100:.1f}%)".replace(".", ","),
            ha="center",
            va="bottom",
            fontsize=10.5,
            color="0.25",
        )

    # labels internos (quando couber)
    for bars in [b_lt, b_100]:
        for b in bars:
            v = b.get_height()
            if v >= 20:
                ax1.text(
                    b.get_x() + b.get_width() / 2,
                    b.get_y() + v / 2,
                    _fmt_int_ptbr(v),
                    ha="center",
                    va="center",
                    fontsize=11,
                    color="0.15",
                    bbox=dict(boxstyle="round,pad=0.18", facecolor="white", edgecolor="none", alpha=0.65),
                )

    ax1.set_ylabel("Clínicas distintas (TAG: other debtor no settled)", fontsize=12, labelpad=14)
    ax1.set_xticks(x)
    ax1.set_xticklabels(x_labels)
    ax1.legend(loc="upper left", bbox_to_anchor=(1.01, 1.0), frameon=False, title="Share")

    # Painel 2: ECDF apenas do subconjunto < 100%
    ax2 = axes[1]
    for wd in window_order:
        sub = dfx_lt100[dfx_lt100["window_days"] == wd]["tag_settled_pct_other"]
        if sub.empty:
            continue
        sns.ecdfplot(sub.clip(0, 100), ax=ax2, label=f"{wd}d", linewidth=2.2, color=palette[wd])

        row = stats_lt100[stats_lt100["window_days"] == wd]
        if not row.empty:
            p50 = float(row["p50"].iloc[0])
            p90 = float(row["p90"].iloc[0])
            ax2.axvline(p50, color=palette[wd], linestyle="--", linewidth=1.3, alpha=0.65)
            ax2.axvline(p90, color=palette[wd], linestyle=":", linewidth=1.6, alpha=0.65)

    ax2.set_xlabel("Share de ‘outros debtors’ no settled da janela (%) — apenas casos < 100%", fontsize=12, labelpad=14)
    ax2.set_ylabel("CDF (acumulada)", fontsize=12, labelpad=14)
    ax2.set_xlim(0, 100)
    ax2.set_ylim(0, 1.0)

    # legenda rica do ECDF (subset <100)
    handles2, _ = ax2.get_legend_handles_labels()
    rich_labels2: list[str] = []
    for wd in window_order:
        row = stats_lt100[stats_lt100["window_days"] == wd]
        mrow = mass[mass["window_days"] == wd]
        nlt = int(mrow["n_lt100"].iloc[0]) if not mrow.empty else 0
        if row.empty or nlt == 0:
            rich_labels2.append(f"{wd}d (n<100=0)")
            continue
        n = int(row["n"].iloc[0])
        p50 = float(row["p50"].iloc[0])
        p90 = float(row["p90"].iloc[0])
        rich_labels2.append(f"{wd}d (n<100={_fmt_int_ptbr(n)}; p50={_fmt_pct(p50)}; p90={_fmt_pct(p90)})")

    fig.legend(
        handles2,
        rich_labels2,
        loc="upper left",
        bbox_to_anchor=(0.80, 0.52),
        frameon=False,
        fontsize=10.5,
        title="ECDF (clínicas distintas; subset <100%)",
        title_fontsize=11,
    )

    # Rodapé (as-of + critério)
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
                f"As-of (window_end): {asof}",
                "Janelas: 7/15/30d",
                "Universo: clínicas distintas com tag_has_other_debtor_settled_in_window=TRUE",
                "Painel 1: massa em 100% vs <100% | Painel 2: ECDF apenas <100%",
            ]
        ),
        ha="left",
        va="bottom",
        fontsize=10,
        color=footnote_color,
    )

    out_dir = resolve_out_dir(root=ROOT, out_dir=str(args.out_dir), default_rel="eda/tag_payfac_pos/plots")
    out_dir.mkdir(parents=True, exist_ok=True)
    out_path = out_dir / "02__divide_balcao_tag__share_outros_debtors__massa100_vs_lt100_ecdf.png"
    fig.savefig(out_path, dpi=220, bbox_inches="tight")
    plt.close(fig)

    print(f"Saved: {out_path}")


if __name__ == "__main__":
    main()

