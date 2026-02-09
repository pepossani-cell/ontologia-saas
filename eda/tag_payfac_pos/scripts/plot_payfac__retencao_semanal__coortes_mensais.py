from __future__ import annotations

from pathlib import Path

import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle
from matplotlib import patheffects as pe
from matplotlib import colors as mcolors
import numpy as np
import pandas as pd
import seaborn as sns

HERE = Path(__file__).resolve()
BASE_DIR = HERE.parents[1]

DATA_CSV = BASE_DIR / "data" / "data__ceo__payfac_weekly_retention_monthly_cohorts_all_history_v4.csv"
OUT_PNG = BASE_DIR / "plots" / "payfac__retencao_semanal__coortes_mensais.png"

def _truncate_cmap(cmap: mcolors.Colormap, minval: float = 0.0, maxval: float = 1.0, n: int = 256) -> mcolors.Colormap:
    """
    Usa apenas um intervalo do colormap (0..1) para evitar extremos muito escuros/fortes.
    """
    if minval < 0 or maxval > 1 or minval >= maxval:
        raise ValueError(f"Intervalo inválido para truncate_cmap: minval={minval}, maxval={maxval}")
    return mcolors.LinearSegmentedColormap.from_list(
        f"trunc({getattr(cmap, 'name', 'cmap')},{minval:.2f},{maxval:.2f})",
        cmap(np.linspace(minval, maxval, n)),
    )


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


def _ptbr_int(n: float | int) -> str:
    try:
        return f"{int(round(float(n))):,}".replace(",", ".")
    except Exception:
        return str(n)


def _require_cols(df: pd.DataFrame, cols: list[str]) -> None:
    missing = [c for c in cols if c not in df.columns]
    if missing:
        raise ValueError(f"Colunas ausentes: {missing}. Disponíveis: {list(df.columns)}")


def main() -> None:
    _setup_theme()
    title_color = "0.25"

    if not DATA_CSV.exists():
        raise SystemExit(
            f"CSV não encontrado: {DATA_CSV}. Gere-o com:\n"
            "python -m src.cli.run_sql_file "
            "--sql-file \"queries/audit/tag_payfac_pos/diagnostics__ceo__payfac_weekly_retention_monthly_cohorts_all_history_v4.sql\" "
            f"--out-csv \"{DATA_CSV}\""
        )

    df = pd.read_csv(DATA_CSV)
    df.columns = [c.lower() for c in df.columns]
    df = df[df["section"] == "retention"].copy()
    _require_cols(df, ["cohort_month_start", "week_index", "active_clinics", "cohort_size", "retention_pct", "is_last_7d"])

    df["cohort_month_start"] = pd.to_datetime(df["cohort_month_start"])
    df["week_index"] = pd.to_numeric(df["week_index"], errors="coerce").astype("Int64")
    df["cohort_size"] = pd.to_numeric(df["cohort_size"], errors="coerce")
    df["retention_pct"] = pd.to_numeric(df["retention_pct"], errors="coerce")
    df["is_last_7d"] = pd.to_numeric(df["is_last_7d"], errors="coerce").fillna(0).astype(int)
    df = df[df["week_index"].notna()].copy()
    df["week_index"] = df["week_index"].astype(int)

    # Mantém consistência com a visão mensal: desconsidera 2025-05 (muito pequena/ruidosa)
    df = df[df["cohort_month_start"] >= pd.Timestamp("2025-06-01")].copy()

    # Matriz: linhas = coortes mensais, colunas = W0..Wmax, valores = retenção (0..1)
    mat = (
        df.pivot_table(index="cohort_month_start", columns="week_index", values="retention_pct", aggfunc="max")
        .sort_index()
        .copy()
    )
    mat = mat / 100.0

    wmax = int(pd.to_numeric(df["week_index"], errors="coerce").max())
    for w in range(0, wmax + 1):
        if w not in mat.columns:
            mat[w] = pd.NA
    mat = mat[[w for w in range(0, wmax + 1)]]

    cohort0 = df[df["week_index"] == 0][["cohort_month_start", "cohort_size"]].drop_duplicates()
    cohort_size_map = {r["cohort_month_start"]: float(r["cohort_size"]) for _, r in cohort0.iterrows()}

    ylabels = [f"{d.strftime('%Y-%m')}  (N={_ptbr_int(cohort_size_map.get(d, float('nan')))})" for d in mat.index]
    xlabels = [f"W{w}" for w in mat.columns]

    annot = mat.apply(lambda s: s.map(lambda x: "" if pd.isna(x) else f"{100 * float(x):.0f}%"))

    # Máscara das células calculadas como "últimos 7 dias" (rolling) para evitar semana corrente parcial.
    roll_pairs = df[df["is_last_7d"] == 1][["cohort_month_start", "week_index"]].drop_duplicates()
    rolling_mask = pd.DataFrame(False, index=mat.index, columns=mat.columns)
    for _, r in roll_pairs.iterrows():
        d = pd.to_datetime(r["cohort_month_start"])
        w = int(r["week_index"])
        if d in rolling_mask.index and w in rolling_mask.columns:
            rolling_mask.loc[d, w] = True

    n_rows = int(mat.shape[0])
    n_cols = int(mat.shape[1])
    fig_h = max(6.8, 0.52 * n_rows + 2.4)
    fig_w = max(14.8, 0.42 * n_cols + 9.0)

    fig, ax = plt.subplots(1, 1, figsize=(fig_w, fig_h))
    fig.patch.set_facecolor("white")

    # Paleta do Seaborn (divergente) com transições mais graduais:
    # - `icefire` / `vlag` são colormaps divergentes desenhados para serem suaves e perceptualmente bem comportados.
    # - Pedido: azul → vermelho para queda (percentuais menores), mantendo leitura leve.
    # Truncamos levemente os extremos para evitar tons muito escuros e preservar legibilidade dos rótulos em preto.
    # Referência: `vlag`/`icefire` são colormaps divergentes do Seaborn com transições suaves.
    # Usamos `vlag_r` para que "alto" (melhor retenção) fique em azul e "baixo" em vermelho.
    base_cmap = sns.color_palette("vlag_r", as_cmap=True)
    cmap = _truncate_cmap(base_cmap, 0.04, 0.96)

    # Normalização:
    # - centro perceptual em 0.50 (pedido): acima tende ao azul, abaixo ao vermelho.
    norm = mcolors.TwoSlopeNorm(vmin=0.0, vcenter=0.50, vmax=1.0)
    hm = sns.heatmap(
        mat,
        ax=ax,
        cmap=cmap,
        norm=norm,
        mask=mat.isna(),
        linewidths=0.55,
        linecolor="white",
        annot=annot,
        fmt="",
        annot_kws={"fontsize": 8, "color": "black", "fontweight": "bold"},
        cbar_kws={"label": "Retenção (vs W0)", "ticks": [0.0, 0.5, 0.70, 0.80, 0.85, 0.90, 0.95, 1.00]},
    )

    # Reduzir fonte dos valores do colorbar (extremidade direita).
    cbar = hm.collections[0].colorbar if hm.collections else None
    if cbar is not None:
        cbar.ax.tick_params(labelsize=8)

    # Evidencia células calculadas como "últimos 7 dias": sombreado leve + badge "7d" (1 por linha, no ponto mais à direita)
    rolling_color = "#2C4A5F"
    badge_color = "#F6D54A"
    badge_edge = "#C9A400"
    for yi, d in enumerate(mat.index):
        cols = [w for w in mat.columns if bool(rolling_mask.loc[d, w]) and pd.notna(mat.loc[d, w])]
        if not cols:
            continue
        for w in cols:
            ax.add_patch(
                Rectangle(
                    (w, yi),
                    1,
                    1,
                    fill=True,
                    facecolor=rolling_color,
                    alpha=0.14,
                    edgecolor="none",
                    linewidth=0.0,
                    zorder=10,
                )
            )
        # Badge apenas no mais à direita (evita poluir).
        w_badge = max(cols)
        ax.add_patch(
            Rectangle(
                (w_badge + 0.04, yi + 0.06),
                0.34,
                0.22,
                fill=True,
                facecolor=badge_color,
                alpha=0.95,
                edgecolor=badge_edge,
                linewidth=0.8,
                zorder=12,
            )
        )
        ax.text(
            w_badge + 0.04 + 0.17,
            yi + 0.06 + 0.11,
            "7d",
            ha="center",
            va="center",
            fontsize=8,
            fontweight="bold",
            color="black",
            path_effects=[pe.withStroke(linewidth=1.0, foreground="white", alpha=0.7)],
            zorder=13,
        )

    x_fs = 10 if n_cols <= 18 else (9 if n_cols <= 28 else 8)
    ax.set_xlabel("Semanas desde ativação (W0 = semana da 2ª transação)", fontsize=11, labelpad=14, color=title_color)
    ax.set_ylabel("Coorte (mês da 2ª transação) — tamanho do coorte", fontsize=11, labelpad=14, color=title_color)
    ax.set_xticklabels(xlabels, rotation=0, fontsize=x_fs)
    ax.set_yticklabels(ylabels, rotation=0, fontsize=10)

    title = "Payfac — Retenção semanal por coorte MENSAL após ativação (âncora = 2ª transação)"
    subtitle = (
        "Atividade = ≥1 transação Payfac com status='processed'. "
        "Células em destaque = retenção nos últimos 7 dias (rolling), substitui a semana corrente parcial."
    )
    fig.suptitle(title, fontsize=16, weight="bold", y=0.985, color=title_color)
    ax.set_title(subtitle, fontsize=11, pad=12, color=title_color)

    cmin = pd.to_datetime(df["cohort_month_start"].min()).strftime("%Y-%m")
    cmax = pd.to_datetime(df["cohort_month_start"].max()).strftime("%Y-%m")
    foot = (
        f"Coortes (mês da 2ª transação): {cmin}→{cmax} | Eixo X: W0..W{wmax}\n"
        "Semanas = DATE_TRUNC('week') (Snowflake). Para a semana corrente (incompleta), usamos últimos 7 dias."
    )
    fig.text(0.08, 0.012, foot, fontsize=9, color=title_color, ha="left", va="bottom")

    fig.subplots_adjust(left=0.22, right=0.93, top=0.90, bottom=0.14)
    OUT_PNG.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(OUT_PNG, dpi=220, bbox_inches="tight")
    plt.close(fig)
    print(f"[ok] wrote: {OUT_PNG}")


if __name__ == "__main__":
    main()

