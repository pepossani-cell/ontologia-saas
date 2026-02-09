from __future__ import annotations

from pathlib import Path

import matplotlib.pyplot as plt
import matplotlib.ticker as mtick
import pandas as pd
import seaborn as sns


HERE = Path(__file__).resolve()
BASE_DIR = HERE.parents[1]

DATA_CSV = BASE_DIR / "data" / "data__divide_balcao_post_optin_vs_any_v1.csv"
OUT_PNG = BASE_DIR / "plots" / "tag__divide_balcao_pos_vs_pre_optin__segmentos_payfac.png"


def _setup_theme() -> None:
    sns.set_theme(
        style="whitegrid",
        context="talk",
        palette="pastel",
        rc={
            "grid.alpha": 0.25,
            "axes.edgecolor": "0.85",
            "axes.linewidth": 1.0,
            "xtick.color": "0.25",
            "ytick.color": "0.25",
        },
    )


def _require_cols(df: pd.DataFrame, cols: list[str]) -> None:
    missing = [c for c in cols if c not in df.columns]
    if missing:
        raise ValueError(f"Colunas ausentes no CSV: {missing}. Colunas disponíveis: {list(df.columns)}")


def _ptbr_int(n: float | int) -> str:
    try:
        return f"{int(round(float(n))):,}".replace(",", ".")
    except Exception:
        return str(n)


def _short_name(s: str, max_len: int = 20) -> str:
    s = (s or "").strip()
    if not s:
        return "(sem nome)"
    return s if len(s) <= max_len else (s[: max_len - 1] + "…")


def main() -> None:
    _setup_theme()
    title_color = "0.25"

    if not DATA_CSV.exists():
        raise SystemExit(
            f"CSV não encontrado: {DATA_CSV}.\n\n"
            "Gere com:\n"
            "python -m src.cli.run_sql_file "
            "--sql-file \"queries/audit/tag_payfac_pos/diagnostics__divide_balcao_post_optin_vs_any_v1.sql\" "
            f'--out-csv "{DATA_CSV}"\n'
        )

    df = pd.read_csv(DATA_CSV)
    df.columns = [c.lower() for c in df.columns]
    _require_cols(
        df,
        [
            "section",
            "pct_divide_balcao_any_given_capim",
            "pct_divide_balcao_post_given_capim",
            "delta_pp_post_minus_any",
            "debtor",
            "debtor_name",
            "debtor_settlement_amount_sum",
        ],
    )

    # -------------------------
    # Summary (panel A)
    # -------------------------
    s = df[df["section"] == "summary"].copy()
    if len(s) != 1:
        raise ValueError(f"Esperava 1 linha em section=summary, encontrei {len(s)}")
    s = s.iloc[0]

    pct_any = float(s["pct_divide_balcao_any_given_capim"])
    pct_post = float(s["pct_divide_balcao_post_given_capim"])
    delta_pp = float(s["delta_pp_post_minus_any"]) * 100.0

    # -------------------------
    # Debtors (panel B)
    # -------------------------
    any_debtors = df[df["section"] == "top_debtors_any"].copy()
    post_debtors = df[df["section"] == "top_debtors_post_m0_m2"].copy()
    for d in (any_debtors, post_debtors):
        d["debtor_settlement_amount_sum"] = pd.to_numeric(d["debtor_settlement_amount_sum"], errors="coerce").fillna(0.0)
        d["debtor_name"] = d["debtor_name"].astype(str)
        d["label"] = d.apply(lambda r: _short_name(r["debtor_name"]), axis=1)

    # Normaliza como share dentro do top-N do próprio painel (evita discutir unidade)
    def _share_within_top(x: pd.DataFrame) -> pd.DataFrame:
        tot = float(x["debtor_settlement_amount_sum"].sum())
        x = x.copy()
        x["share_within_top"] = (x["debtor_settlement_amount_sum"] / tot) if tot > 0 else 0.0
        return x

    any_debtors = _share_within_top(any_debtors).sort_values("share_within_top", ascending=True).tail(10)
    post_debtors = _share_within_top(post_debtors).sort_values("share_within_top", ascending=True).tail(10)

    # -------------------------
    # Plot
    # -------------------------
    capim_purple = "#32205F"
    neutral = "#9CA3AF"
    dark = "#111827"

    fig, axes = plt.subplots(1, 2, figsize=(15.8, 6.2), gridspec_kw={"width_ratios": [1.0, 2.2]})
    fig.patch.set_facecolor("white")
    ax_a, ax_b = axes

    # Evitar hifens "non-breaking" (U+2011) que podem nao existir na fonte padrao (Windows/Arial).
    title = fig.suptitle(
        "Divide balcão cai 27 p.p. ao medir só pós-opt-in",
        fontsize=16,
        weight="bold",
        y=0.98,
    )

    # Panel A: barras com percent e delta
    ax_a.bar(["Sem recorte", "Pos-opt-in\n(M0..M+2)"], [pct_any, pct_post], color=[neutral, capim_purple], alpha=0.95)
    ax_a.set_ylim(0.0, max(0.70, pct_any + 0.05))
    ax_a.yaxis.set_major_formatter(mtick.PercentFormatter(1.0))
    ax_a.set_ylabel("% clínicas 'divide balcao'\n(dado que Capim aparece)", fontsize=11, labelpad=14)
    ax_a.set_title("Taxa (sem recorte vs pós-opt-in)", fontsize=11, pad=10, color=title_color)
    ax_a.tick_params(axis="x", labelsize=10)
    ax_a.tick_params(axis="y", labelsize=10)

    for x, y in zip([0, 1], [pct_any, pct_post], strict=False):
        ax_a.text(x, y + 0.015, f"{y:.1%}", ha="center", va="bottom", fontsize=11, fontweight="bold", color=dark)

    ax_a.text(
        0.5,
        0.02,
        f"Δ = {delta_pp:+.1f} p.p.",
        transform=ax_a.transAxes,
        ha="center",
        va="bottom",
        fontsize=12,
        fontweight="bold",
        color=dark,
        bbox=dict(boxstyle="round,pad=0.25", fc="white", ec="0.90", alpha=0.95),
    )

    # Panel B: dois rankings (any vs post) em barh
    y0 = list(range(len(any_debtors)))
    y1 = list(range(len(post_debtors)))

    ax_b.barh([yy + 0.15 for yy in y0], any_debtors["share_within_top"], height=0.28, color=neutral, label="Sem recorte")
    ax_b.barh([yy - 0.15 for yy in y1], post_debtors["share_within_top"], height=0.28, color=capim_purple, label="Pos-opt-in (M0..M+2)")

    # Eixo y: usar labels do post (mais relevante para decisão), mas garantir que tamanho bata
    labels = list(post_debtors["label"])
    ax_b.set_yticks(list(range(len(labels))))
    ax_b.set_yticklabels(labels, fontsize=8.5)
    ax_b.tick_params(axis="y", labelsize=8.5, pad=2)

    ax_b.xaxis.set_major_formatter(mtick.PercentFormatter(1.0))
    ax_b.set_xlabel("Share dentro do top-10 (%)", fontsize=11, labelpad=12)
    ax_b.set_title("Top 10 credenciadoras nao-Capim", fontsize=11, pad=10, color=title_color)
    ax_b.tick_params(axis="x", labelsize=10)

    # Anotar barras (percent)
    for yy, v in zip([y + 0.15 for y in y0], any_debtors["share_within_top"].tolist(), strict=False):
        if v >= 0.08:
            ax_b.text(v + 0.005, yy, f"{v:.0%}", va="center", ha="left", fontsize=9, color=dark)
    for yy, v in zip([y - 0.15 for y in y1], post_debtors["share_within_top"].tolist(), strict=False):
        if v >= 0.08:
            ax_b.text(v + 0.005, yy, f"{v:.0%}", va="center", ha="left", fontsize=9, color=dark)

    ax_b.legend(loc="lower right", frameon=False, fontsize=10)

    # Layout + footnote
    # Mais espaço entre painéis para evitar sobreposição dos labels do painel direito.
    fig.subplots_adjust(left=0.08, right=0.98, top=0.86, bottom=0.14, wspace=0.52)
    foot = (
        "Leitura: pós-opt-in = M0..M+2 (M = mes do 1o opt-in). "
        "Base: liquidações (settlement) nao rejeitadas na TAG (DLT)."
    )
    fig.text(0.08, 0.02, foot, fontsize=10, color=title_color)

    # Centraliza título no miolo dos eixos
    x0_axes = min(ax.get_position().x0 for ax in axes)
    x1_axes = max(ax.get_position().x1 for ax in axes)
    title.set_x((x0_axes + x1_axes) / 2.0)

    OUT_PNG.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(OUT_PNG, dpi=220, bbox_inches="tight")
    plt.close(fig)
    print(f"[ok] wrote: {OUT_PNG}")


if __name__ == "__main__":
    main()

