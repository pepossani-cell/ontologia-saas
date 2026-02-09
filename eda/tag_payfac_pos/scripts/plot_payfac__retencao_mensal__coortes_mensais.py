from __future__ import annotations

from pathlib import Path

import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle
from matplotlib import patheffects as pe
from matplotlib import colors as mcolors
import pandas as pd
import seaborn as sns

HERE = Path(__file__).resolve()
BASE_DIR = HERE.parents[1]

DATA_CSV = BASE_DIR / "data" / "data__ceo__payfac_monthly_retention_monthly_cohorts_all_history_v1.csv"
OUT_PNG = BASE_DIR / "plots" / "payfac__retencao_mensal__coortes_mensais.png"

# Heatmap (retenção): vermelho claro (baixo) → neutro → verde claro (alto).
# Para dados concentrados em faixa alta, combinamos com uma normalização (TwoSlopeNorm)
# para dar contraste onde importa (ex.: 0.85–0.95).
HEATMAP_CMAP = mcolors.LinearSegmentedColormap.from_list(
    "retention_light_red_neutral_light_green",
    [
        (0.00, "#F2A7A0"),  # vermelho claro (mais contraste que o anterior)
        (0.55, "#F3EFEA"),  # neutro
        (1.00, "#A8E6C8"),  # verde claro
    ],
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
            "--sql-file \"queries/audit/tag_payfac_pos/diagnostics__ceo__payfac_monthly_retention_monthly_cohorts_all_history_v1.sql\" "
            f"--out-csv \"{DATA_CSV}\""
        )

    df = pd.read_csv(DATA_CSV)
    df.columns = [c.lower() for c in df.columns]
    df = df[df["section"] == "retention"].copy()
    _require_cols(df, ["cohort_month_start", "month_index", "active_clinics", "cohort_size", "retention_pct"])

    df["cohort_month_start"] = pd.to_datetime(df["cohort_month_start"])
    df["month_index"] = pd.to_numeric(df["month_index"], errors="coerce").astype("Int64")
    df["cohort_size"] = pd.to_numeric(df["cohort_size"], errors="coerce")
    df["retention_pct"] = pd.to_numeric(df["retention_pct"], errors="coerce")
    df = df[df["month_index"].notna()].copy()
    df["month_index"] = df["month_index"].astype(int)

    # Remover coorte muito pequena/ruidosa
    df = df[df["cohort_month_start"] >= pd.Timestamp("2025-06-01")].copy()

    # Fixar eixo no mês corrente (evita "futuro" por dado sujo e padroniza a leitura).
    today = pd.Timestamp.today().normalize()
    current_month_start = pd.Timestamp(year=today.year, month=today.month, day=1)

    def _month_diff(a: pd.Timestamp, b: pd.Timestamp) -> int:
        # meses inteiros entre inícios de mês
        return (b.year - a.year) * 12 + (b.month - a.month)

    # Matriz: linhas = coortes mensais, colunas = M0..Mmax, valores = retenção (0..1)
    mat = (
        df.pivot_table(index="cohort_month_start", columns="month_index", values="retention_pct", aggfunc="max")
        .sort_index()
        .copy()
    )
    mat = mat / 100.0

    # Completa colunas M0..Mmax (mmax = mês corrente relativo à coorte mais antiga)
    cmin_ts = pd.to_datetime(df["cohort_month_start"].min())
    mmax = max(0, _month_diff(pd.Timestamp(cmin_ts), current_month_start))
    for m in range(0, mmax + 1):
        if m not in mat.columns:
            mat[m] = pd.NA
    mat = mat[[m for m in range(0, mmax + 1)]]

    # Máscara: células de "últimos 30d" (coluna do mês corrente para cada coorte)
    rolling_mask = pd.DataFrame(False, index=mat.index, columns=mat.columns)
    for d in mat.index:
        mi = _month_diff(pd.Timestamp(d), current_month_start)
        if mi in rolling_mask.columns and mi >= 1:
            rolling_mask.loc[d, mi] = True

    # Tamanho do coorte (M0) por mês
    cohort0 = df[df["month_index"] == 0][["cohort_month_start", "cohort_size"]].drop_duplicates()
    cohort_size_map = {r["cohort_month_start"]: float(r["cohort_size"]) for _, r in cohort0.iterrows()}

    ylabels = [f"{d.strftime('%Y-%m')}  (N={_ptbr_int(cohort_size_map.get(d, float('nan')))})" for d in mat.index]
    xlabels = [f"M{m}" for m in mat.columns]

    # Anotações (%)
    annot = mat.apply(lambda s: s.map(lambda x: "" if pd.isna(x) else f"{100 * float(x):.0f}%"))

    n_rows = int(mat.shape[0])
    n_cols = int(mat.shape[1])
    fig_h = max(6.8, 0.52 * n_rows + 2.4)
    fig_w = max(14.8, 0.55 * n_cols + 8.0)

    fig, ax = plt.subplots(1, 1, figsize=(fig_w, fig_h))
    fig.patch.set_facecolor("white")

    # Best practice para heatmap com valores altos: definir centro perceptual.
    # Aqui, 0.90 é um bom "patamar" (abaixo começa a parecer pior, acima melhor),
    # e evita que tudo fique com a mesma cor.
    norm = mcolors.TwoSlopeNorm(vmin=0.75, vcenter=0.90, vmax=1.0)

    sns.heatmap(
        mat,
        ax=ax,
        cmap=HEATMAP_CMAP,
        norm=norm,
        mask=mat.isna(),
        linewidths=0.55,
        linecolor="white",
        annot=annot,
        fmt="",
        annot_kws={"fontsize": 8, "color": "black", "fontweight": "bold"},
        cbar_kws={"label": "Retenção (vs M0)", "ticks": [0.75, 0.80, 0.85, 0.90, 0.95, 1.00]},
    )

    # Evidencia células calculadas como "últimos 30d" (mês corrente): preenchimento leve + badge "30d"
    rolling_color = "#2C4A5F"
    for yi, d in enumerate(mat.index):
        mi = _month_diff(pd.Timestamp(d), current_month_start)
        if mi in mat.columns and mi >= 1 and pd.notna(mat.loc[d, mi]):
            ax.add_patch(
                Rectangle(
                    (mi, yi),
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
            # Badge no canto (bem visível mesmo em PNG)
            badge_color = "#F6D54A"  # amarelo
            badge_edge = "#C9A400"
            ax.add_patch(
                Rectangle(
                    (mi + 0.04, yi + 0.06),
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
                mi + 0.04 + 0.17,
                yi + 0.06 + 0.11,
                "30d",
                ha="center",
                va="center",
                fontsize=8,
                fontweight="bold",
                color="black",
                path_effects=[pe.withStroke(linewidth=1.0, foreground="white", alpha=0.7)],
                zorder=13,
            )

    x_fs = 10 if n_cols <= 18 else (9 if n_cols <= 28 else 8)
    ax.set_xlabel("Meses desde ativação (M0 = mês da 2ª transação)", fontsize=11, labelpad=14, color=title_color)
    ax.set_ylabel("Coorte (mês da 2ª transação) — tamanho do coorte", fontsize=11, labelpad=14, color=title_color)
    ax.set_xticklabels(xlabels, rotation=0, fontsize=x_fs)
    ax.set_yticklabels(ylabels, rotation=0, fontsize=10)

    title = "Payfac — Retenção por coorte (mensal) após ativação (âncora = 2ª transação)"
    subtitle = "Atividade = ≥1 transação processed. Células em destaque = retenção nos últimos 30 dias (mês corrente)."
    fig.suptitle(title, fontsize=16, weight="bold", y=0.985, color=title_color)
    ax.set_title(subtitle, fontsize=11, pad=12, color=title_color)

    cmin = pd.to_datetime(df["cohort_month_start"].min()).strftime("%Y-%m")
    cmax = pd.to_datetime(df["cohort_month_start"].max()).strftime("%Y-%m")
    foot = (
        f"Coortes (mês da 2ª transação): {cmin}→{cmax} | Eixo X: M0..M{mmax}\n"
        "Meses = DATE_TRUNC('month') (Snowflake). Para o mês corrente (incompleto), usamos últimos 30 dias."
    )
    fig.text(0.08, 0.012, foot, fontsize=9, color=title_color, ha="left", va="bottom")

    fig.subplots_adjust(left=0.22, right=0.93, top=0.90, bottom=0.14)
    OUT_PNG.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(OUT_PNG, dpi=220, bbox_inches="tight")
    plt.close(fig)
    print(f"[ok] wrote: {OUT_PNG}")


if __name__ == "__main__":
    main()

