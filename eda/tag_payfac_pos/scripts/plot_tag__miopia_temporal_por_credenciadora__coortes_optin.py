from __future__ import annotations

from pathlib import Path

import matplotlib.pyplot as plt
import matplotlib.ticker as mtick
import pandas as pd
import seaborn as sns


HERE = Path(__file__).resolve()
BASE_DIR = HERE.parents[1]

DATA_CSV = BASE_DIR / "data" / "data__tag_optin_temporal_myopia_cohort_offset_v2.csv"
OUT_PNG = BASE_DIR / "plots" / "tag__miopia_temporal_por_credenciadora__coortes_optin.png"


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


def _annotate_share(
    ax: plt.Axes,
    *,
    x: int,
    y: float,
    text: str,
    text_color: str = "white",
    fontsize: float = 11,
) -> None:
    ax.text(
        x,
        y,
        text,
        ha="center",
        va="center",
        fontsize=fontsize,
        fontweight="bold",
        color=text_color,
    )


def main() -> None:
    _setup_theme()
    title_color = "0.25"

    if not DATA_CSV.exists():
        raise SystemExit(
            f"CSV não encontrado: {DATA_CSV}.\n\n"
            "Gere o CSV com:\n"
            "python -m src.cli.run_sql_file "
            "--sql-file \"queries/audit/tag_payfac_pos/diagnostics__tag_optin_temporal_myopia_cohort_offset_v1.sql\" "
            f'--out-csv "{DATA_CSV}"\n'
        )

    df = pd.read_csv(DATA_CSV)
    df.columns = [c.lower() for c in df.columns]
    _require_cols(
        df,
        [
            "section",
            "first_optin_month",
            "month_offset",
            "debtor_group",
            "urs_cnt",
            "urs_total_cnt",
            "urs_share",
            "cohort_clinics_cnt",
            "cohort_clinics_in_latest_tag_cnt",
            "cohort_urs_in_latest_tag_cnt",
        ],
    )
    df = df[df["section"] == "cohort_offset"].copy()

    df["first_optin_month"] = pd.to_datetime(df["first_optin_month"])
    df["month_offset"] = pd.to_numeric(df["month_offset"], errors="coerce")
    df["urs_cnt"] = pd.to_numeric(df["urs_cnt"], errors="coerce")
    df["urs_total_cnt"] = pd.to_numeric(df["urs_total_cnt"], errors="coerce")
    df["urs_share"] = pd.to_numeric(df["urs_share"], errors="coerce")
    df["cohort_clinics_cnt"] = pd.to_numeric(df["cohort_clinics_cnt"], errors="coerce")
    df["cohort_clinics_in_latest_tag_cnt"] = pd.to_numeric(df["cohort_clinics_in_latest_tag_cnt"], errors="coerce")
    df["cohort_urs_in_latest_tag_cnt"] = pd.to_numeric(df["cohort_urs_in_latest_tag_cnt"], errors="coerce")
    df = df.dropna(subset=["first_optin_month", "month_offset", "urs_share"])

    group_label = {"capim": "Capim", "stone_pagarme": "Stone/PagarMe", "other": "Outros"}
    group_order = ["Capim", "Stone/PagarMe", "Outros"]
    df["debtor_group_label"] = df["debtor_group"].map(group_label).fillna(df["debtor_group"])

    # Mostrar até 5 coortes mais recentes (mais legível e já inclui 2025-09/10 se existirem)
    cohorts = sorted(df["first_optin_month"].dt.to_period("M").unique())
    cohorts = [pd.Period(c, freq="M").to_timestamp() for c in cohorts]
    cohorts = cohorts[-5:] if len(cohorts) > 5 else cohorts
    # Remover coorte mais antigo (pedido): 2025-08
    cohorts = [c for c in cohorts if pd.Timestamp(c).strftime("%Y-%m") != "2025-08"]
    df = df[df["first_optin_month"].isin(cohorts)].copy()

    pivot = (
        df.pivot_table(
            index=["first_optin_month", "month_offset"],
            columns="debtor_group_label",
            values="urs_share",
            aggfunc="sum",
            fill_value=0.0,
        )
        .reset_index()
        .sort_values(["first_optin_month", "month_offset"])
    )
    for g in group_order:
        if g not in pivot.columns:
            pivot[g] = 0.0

    tot = df.groupby(["first_optin_month", "month_offset"], as_index=False)["urs_total_cnt"].max()
    cohort_n = df.groupby(["first_optin_month"], as_index=False)["cohort_clinics_cnt"].max()
    cohort_n_latest = df.groupby(["first_optin_month"], as_index=False)["cohort_clinics_in_latest_tag_cnt"].max()
    cohort_urs_latest = df.groupby(["first_optin_month"], as_index=False)["cohort_urs_in_latest_tag_cnt"].max()
    pivot = pivot.merge(tot, on=["first_optin_month", "month_offset"], how="left")
    pivot = pivot.merge(cohort_n, on=["first_optin_month"], how="left")
    pivot = pivot.merge(cohort_n_latest, on=["first_optin_month"], how="left")
    pivot = pivot.merge(cohort_urs_latest, on=["first_optin_month"], how="left")

    n = len(cohorts)
    fig, axes = plt.subplots(n, 1, figsize=(14.8, 3.25 * n), sharex=True, sharey=True)
    if n == 1:
        axes = [axes]
    fig.patch.set_facecolor("white")

    title = fig.suptitle(
        "Antes e depois do 1º opt-in: composição das liquidações por credenciadora",
        fontsize=16,
        weight="bold",
        y=0.985,
    )
    subtitle = (
        "Cada painel é uma coorte (mês do 1º opt-in). Eixo X = distância em meses entre a liquidação e o 1º opt-in (M).\n"
        "À esquerda: antes do opt-in. À direita: depois do opt-in. Barras empilhadas somam 100% por mês."
    )
    fig.text(0.08, 0.935, subtitle, fontsize=11, color=title_color)

    # Cores:
    # - Capim: roxo oficial (já usado em outros plots do repo)
    # - Stone/PagarMe e Outros: tons invertidos (pedido)
    colors = {"Capim": "#32205F", "Stone/PagarMe": "#9CA3AF", "Outros": "#111827"}
    capim_label_green = "#BEE41E"  # verde oficial (já usado em outros plots do repo)
    min_label_share = 0.06  # evita poluição visual; ainda destaca fatias relevantes
    label_fontsize = 9.5

    for ax, cohort_month in zip(axes, cohorts, strict=False):
        sub = pivot[pivot["first_optin_month"] == cohort_month].copy()
        if sub.empty:
            continue

        x = sub["month_offset"].astype(int).tolist()
        bottom = [0.0] * len(sub)
        for g in group_order:
            y = sub[g].astype(float).tolist()
            ax.bar(x, y, bottom=bottom, color=colors[g], alpha=1.0, width=0.85, label=g)
            bottom = [b + yy for b, yy in zip(bottom, y, strict=False)]

        ax.axvline(0, color="0.35", lw=1.2, ls="--")
        ax.set_ylim(0.0, 1.0)
        ax.yaxis.set_major_formatter(mtick.PercentFormatter(1.0))
        ax.set_ylabel("Share", fontsize=11, labelpad=14)
        ax.tick_params(labelsize=10)
        ax.set_title(
            f"Coorte 1º opt-in = {pd.Timestamp(cohort_month).strftime('%Y-%m')}  "
            f"(n clínicas: {_ptbr_int(sub['cohort_clinics_cnt'].max() or 0)} | "
            f"na TAG hoje: {_ptbr_int(sub['cohort_clinics_in_latest_tag_cnt'].max() or 0)})",
            fontsize=11,
            pad=10,
            color=title_color,
        )

        # Rótulos de dados: a partir do M0, mostrar Capim e Outros (shares)
        # (apenas quando a fatia é material, para manter legibilidade)
        for xi, capim_share, stone_share, other_share in zip(
            x,
            sub["Capim"].astype(float).tolist(),
            sub["Stone/PagarMe"].astype(float).tolist(),
            sub["Outros"].astype(float).tolist(),
            strict=False,
        ):
            xi = int(xi)
            # Para manter a imagem legível, rotular apenas M0..M+2.
            if xi < 0 or xi > 2:
                continue

            if capim_share >= min_label_share:
                _annotate_share(
                    ax,
                    x=xi,
                    y=float(capim_share) / 2.0,
                    text=f"{capim_share:.0%}",
                    text_color=capim_label_green,
                    fontsize=label_fontsize,
                )

            if other_share >= min_label_share:
                y0_other = float(capim_share + stone_share)
                _annotate_share(
                    ax,
                    x=xi,
                    y=y0_other + float(other_share) / 2.0,
                    text=f"{other_share:.0%}",
                    text_color="white",
                    fontsize=label_fontsize,
                )

        row0 = sub[sub["month_offset"] == 0]
        if not row0.empty and pd.notna(row0["urs_total_cnt"].iloc[0]):
            n0 = _ptbr_int(row0["urs_total_cnt"].iloc[0])
            n_latest = _ptbr_int(sub["cohort_urs_in_latest_tag_cnt"].max() or 0)
            ax.text(
                0.01,
                0.93,
                f"URs (M0): {n0} | URs na TAG hoje: {n_latest}",
                transform=ax.transAxes,
                fontsize=9.5,
                color=title_color,
                bbox=dict(boxstyle="round,pad=0.20", fc="white", ec="0.90", alpha=0.9),
            )

    for ax in axes:
        if ax.get_legend() is not None:
            ax.get_legend().remove()

    fig.subplots_adjust(left=0.08, right=0.78, top=0.90, bottom=0.16, hspace=0.55)
    fig.legend(
        handles=[
            plt.Rectangle((0, 0), 1, 1, fc=colors["Capim"], alpha=0.85),
            plt.Rectangle((0, 0), 1, 1, fc=colors["Stone/PagarMe"], alpha=0.85),
            plt.Rectangle((0, 0), 1, 1, fc=colors["Outros"], alpha=0.85),
            plt.Line2D([0], [0], color="0.35", lw=1.2, ls="--"),
        ],
        labels=["Capim", "Stone/PagarMe", "Outros", "M (1º opt-in)"],
        loc="upper left",
        bbox_to_anchor=(0.80, 0.90),
        frameon=False,
        fontsize=9.5,
    )

    # Eixo X: usar range do próprio pivot (deve ser ~[-18, +18])
    xmin = int(pivot["month_offset"].min())
    xmax = int(pivot["month_offset"].max())
    axes[-1].set_xticks(list(range(xmin, xmax + 1, 2)))
    axes[-1].set_xlabel("Distância em meses (mês da liquidação − mês do 1º opt-in)", fontsize=11, labelpad=12)

    foot = (
        "Definições: 1º opt-in = MIN(createdAt) por clínica em OPTIN_REQUESTS | "
        "Liquidação = settlement não rejeitado no DLT TAG (unidade: obrigação unique_id×obligation_key)."
    )
    fig.text(0.08, 0.02, foot, fontsize=10, color=title_color)

    x0_axes = min(ax.get_position().x0 for ax in axes)
    x1_axes = max(ax.get_position().x1 for ax in axes)
    title.set_x((x0_axes + x1_axes) / 2.0)

    OUT_PNG.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(OUT_PNG, dpi=220, bbox_inches="tight")
    plt.close(fig)
    print(f"[ok] wrote: {OUT_PNG}")


if __name__ == "__main__":
    main()

