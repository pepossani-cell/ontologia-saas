from __future__ import annotations

from pathlib import Path
import re

import matplotlib.pyplot as plt
from matplotlib import colors as mcolors
from matplotlib import patheffects as pe
from matplotlib.patches import Rectangle
import numpy as np
import pandas as pd
import seaborn as sns


HERE = Path(__file__).resolve()
BASE_DIR = HERE.parents[1]

DATA_CSV = BASE_DIR / "data" / "data__ceo__tag_top2_acquirers_heatmap__payfac_activation_monthly_cohorts__subgroups_v1.csv"
OUT_CNT = BASE_DIR / "plots" / "tag__top2_credenciadoras__share_urs_count__recorrentes_vs_desengajadas.png"
OUT_AMT = BASE_DIR / "plots" / "tag__top2_credenciadoras__share_urs_valor__recorrentes_vs_desengajadas.png"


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


def _truncate_cmap(cmap: mcolors.Colormap, minval: float, maxval: float, n: int = 256) -> mcolors.Colormap:
    if minval < 0 or maxval > 1 or minval >= maxval:
        raise ValueError(f"Intervalo inválido: minval={minval}, maxval={maxval}")
    return mcolors.LinearSegmentedColormap.from_list(
        f"trunc({getattr(cmap, 'name', 'cmap')},{minval:.2f},{maxval:.2f})",
        cmap(np.linspace(minval, maxval, n)),
    )


def _ptbr_int(n: float | int) -> str:
    try:
        return f"{int(round(float(n))):,}".replace(",", ".")
    except Exception:
        return str(n)


def _ptbr_pct(x: float, *, decimals: int = 0) -> str:
    try:
        v = float(x) * 100.0
    except Exception:
        return ""
    s = f"{v:.{decimals}f}".replace(".", ",")
    return f"{s}%"


_COMMON_DROP = re.compile(
    r"\\b(PAGAMENTOS?|PAYMENTS?|INTERNET|ADQUIREN[ÇC]IA|SERVI[ÇC]OS|MEIOS|PAGAMENTO|DO|DA|DE|E|S/A|S\\.A\\.|LTDA|MATRIZ)\\b",
    flags=re.IGNORECASE,
)


def _short_name(name: str) -> str:
    s = (name or "").strip()
    if not s:
        return ""
    if s.upper() == "CAPIM":
        return "CAPIM"
    # Aliases "fortes" (preferir rótulos curtíssimos e estáveis)
    up0 = s.upper()
    if "PAGAR" in up0 and "ME" in up0:
        return "PAGARME"
    if "PAGSEGURO" in up0:
        return "PAGSEGURO"
    if "STONE" in up0:
        return "STONE"
    if "CIELO" in up0:
        return "CIELO"
    if "REDE" in up0 or "REDECARD" in up0:
        return "REDE"
    if "GETNET" in up0:
        return "GETNET"

    s = s.replace("PAGAR.ME", "PAGARME")
    s = re.sub(r"[()\\[\\]{}]", " ", s)
    s = re.sub(r"[\\.,;/\\\\]", " ", s)
    s = _COMMON_DROP.sub(" ", s)
    s = re.sub(r"\\s+", " ", s).strip()
    toks = s.split(" ")
    if not toks:
        return ""
    # Pegar 1 token "principal" (quanto menor, melhor no heatmap)
    out = toks[0] if len(toks[0]) > 3 else (toks[1] if len(toks) >= 2 else toks[0])
    out = out.upper()
    return out[:10] if len(out) > 10 else out


def _nanminmax(a: np.ndarray) -> tuple[float, float]:
    if a.size == 0 or np.all(np.isnan(a)):
        return (0.0, 1.0)
    return (float(np.nanmin(a)), float(np.nanmax(a)))


def _make_mat(df: pd.DataFrame, value_col: str, col_max: int) -> pd.DataFrame:
    mat = df.pivot_table(index="cohort_month_start", columns="month_index", values=value_col, aggfunc="max").sort_index().copy()
    for m in range(0, col_max + 1):
        if m not in mat.columns:
            mat[m] = np.nan
    mat = mat[[m for m in range(0, col_max + 1)]]
    return mat.astype(float)


def _build_annotations(df: pd.DataFrame, *, group_key: str, metric: str, mmax: int, cohort_index: pd.Index) -> tuple[pd.DataFrame, pd.DataFrame]:
    d = df[(df["group_key"] == group_key) & (df["metric"] == metric)].copy()
    d["rank"] = pd.to_numeric(d["rank"], errors="coerce").astype("Int64")
    d["share"] = pd.to_numeric(d["share"], errors="coerce").clip(lower=0, upper=1)
    d["month_index"] = pd.to_numeric(d["month_index"], errors="coerce").astype("Int64")
    d["is_last_30d"] = pd.to_numeric(d["is_last_30d"], errors="coerce").fillna(0).astype(int)

    d1 = d[d["rank"] == 1].copy()
    mat_top1 = _make_mat(d1, "share", mmax).reindex(index=cohort_index)

    ann = (mat_top1.copy() * np.nan).astype(object)
    key = d.set_index(["cohort_month_start", "month_index", "is_last_30d", "rank"])

    for cm in ann.index:
        for mi in ann.columns:
            lines: list[str] = []
            for is_roll in (1, 0):
                try:
                    r1 = key.loc[(cm, int(mi), is_roll, 1)]
                except Exception:
                    r1 = None
                try:
                    r2 = key.loc[(cm, int(mi), is_roll, 2)]
                except Exception:
                    r2 = None
                if r1 is None and r2 is None:
                    continue
                if r1 is not None and isinstance(r1, pd.DataFrame):
                    r1 = r1.iloc[0]
                if r2 is not None and isinstance(r2, pd.DataFrame):
                    r2 = r2.iloc[0]
                if r1 is not None:
                    n1 = _short_name(str(r1.get("debtor_name", "")))
                    s1 = _ptbr_pct(float(r1.get("share", np.nan)), decimals=0) if pd.notna(r1.get("share", np.nan)) else ""
                    if n1 and s1:
                        lines.append(f"{n1} {s1}")
                if r2 is not None:
                    n2 = _short_name(str(r2.get("debtor_name", "")))
                    s2 = _ptbr_pct(float(r2.get("share", np.nan)), decimals=0) if pd.notna(r2.get("share", np.nan)) else ""
                    if n2 and s2:
                        lines.append(f"{n2} {s2}")
                break
            ann.loc[cm, mi] = "\n".join(lines) if lines else ""

    return mat_top1, ann


def _plot_two_panels(df: pd.DataFrame, *, metric: str, out_png: Path) -> None:
    title_color = "0.25"
    base_cmap = sns.light_palette("#2563EB", as_cmap=True)
    cmap = _truncate_cmap(base_cmap, 0.05, 0.98)

    d0 = df[df["metric"] == metric].copy()
    cohort_index = pd.to_datetime(d0["cohort_month_start"]).sort_values().unique()
    cohort_index = pd.Index(pd.to_datetime(cohort_index))
    mmax = int(pd.to_numeric(d0["month_index"], errors="coerce").max())

    cohort_sizes = (
        d0[["cohort_month_start", "cohort_clinics_cnt"]]
        .drop_duplicates()
        .assign(cohort_month_start=lambda x: pd.to_datetime(x["cohort_month_start"]))
        .set_index("cohort_month_start")["cohort_clinics_cnt"]
    )
    ylabels = []
    for cm in cohort_index:
        n = float(cohort_sizes.get(cm, np.nan))
        ylabels.append(f"{cm.strftime('%Y-%m')}  (N={_ptbr_int(n)})")
    xlabels = [f"M{m}" for m in range(0, mmax + 1)]

    # Panels
    groups = [
        ("recorrentes_com_outros_tag", "Recorrentes (Payfac ativas) com 'outros' na TAG"),
        ("desengajadas_com_outros_tag", "Desengajadas (Payfac inativas) com 'outros' na TAG"),
    ]

    mats = []
    anns = []
    for gk, _ in groups:
        mat_top1, ann = _build_annotations(df, group_key=gk, metric=metric, mmax=mmax, cohort_index=cohort_index)
        mats.append(mat_top1)
        anns.append(ann)

    # shared vmax for better comparability
    vmax = _nanminmax(np.concatenate([m.to_numpy() for m in mats]))[1]
    if not np.isfinite(vmax) or vmax <= 0:
        vmax = 1.0
    vmax = float(min(1.0, max(0.30, vmax)))

    n_rows = int(len(cohort_index))
    n_cols = int(mmax + 1)
    fig_h = max(10.5, 0.70 * n_rows + 6.0)
    fig_w = max(13.8, 0.55 * n_cols + 7.0)
    # Fonte das células: 2 linhas (Top1/Top2) por célula -> reduzir para evitar overflow.
    annot_fs = 5 if n_cols <= 12 else (4 if n_cols <= 18 else (3 if n_cols <= 24 else 2))
    # Se tiver muitas coortes, reduzir ainda mais para caber visualmente.
    if n_rows >= 18:
        annot_fs = max(2, annot_fs - 1)
    # Espaçamento entre Top 1 e Top 2 (leve aumento para legibilidade).
    annot_linespacing = 0.90

    fig, axes = plt.subplots(2, 1, figsize=(fig_w, fig_h), sharex=True)
    fig.patch.set_facecolor("white")
    ax1, ax2 = axes

    for ax, (gk, gtitle), mat, ann in zip(axes, groups, mats, anns, strict=False):
        hm = sns.heatmap(
            mat,
            ax=ax,
            cmap=cmap,
            vmin=0.0,
            vmax=vmax,
            mask=mat.isna(),
            linewidths=0.55,
            linecolor="white",
            annot=ann,
            fmt="",
            annot_kws={"fontsize": annot_fs, "color": "black", "fontweight": "bold", "linespacing": annot_linespacing},
            cbar_kws={"label": "Concentração (share do Top 1)"},
        )
        ax.set_title(gtitle, fontsize=12, pad=10, color=title_color)
        ax.set_ylabel("")
        ax.set_yticks(np.arange(len(ylabels)) + 0.5)
        ax.set_yticklabels(ylabels, rotation=0, fontsize=10)

        cbar = hm.collections[0].colorbar if hm.collections else None
        if cbar is not None:
            cbar.ax.tick_params(labelsize=9)
            cbar.set_label(cbar.ax.get_ylabel(), fontsize=10, color=title_color, labelpad=10)

    ax2.set_xticks(np.arange(len(xlabels)) + 0.5)
    ax2.set_xticklabels(xlabels, rotation=0, fontsize=10 if n_cols <= 18 else 9)
    ax2.set_xlabel("Meses desde ativação (M0 = mês da 2ª transação)", fontsize=11, labelpad=14, color=title_color)

    if metric == "urs_cnt":
        supt = "TAG — Top 2 credenciadoras (≠ Capim) por share de URs (contagem) — por coorte de ativação Payfac"
    else:
        supt = "TAG — Top 2 credenciadoras (≠ Capim) por share de URs (valor) — por coorte de ativação Payfac"
    fig.suptitle(supt, fontsize=14, weight="bold", y=0.98, color=title_color)

    # Badge rolling 30d
    roll_pairs = df[pd.to_numeric(df["is_last_30d"], errors="coerce").fillna(0).astype(int) == 1][
        ["group_key", "metric", "cohort_month_start", "month_index"]
    ].drop_duplicates()
    if not roll_pairs.empty:
        roll_pairs["cohort_month_start"] = pd.to_datetime(roll_pairs["cohort_month_start"])
        roll_set = {(r["group_key"], r["metric"], r["cohort_month_start"], int(r["month_index"])) for _, r in roll_pairs.iterrows()}
        badge_color = "#F6D54A"
        badge_edge = "#C9A400"
        for ax, (gk, _), mat in zip(axes, groups, mats, strict=False):
            for yi, cm in enumerate(cohort_index):
                cols = [m for m in mat.columns if (gk, metric, cm, int(m)) in roll_set and pd.notna(mat.loc[cm, m])]
                if not cols:
                    continue
                m_badge = max(cols)
                ax.add_patch(
                    Rectangle(
                        (m_badge + 0.04, yi + 0.06),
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
                    m_badge + 0.04 + 0.17,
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

    asof = pd.to_datetime(df["asof_date"].dropna().iloc[0]).date() if df["asof_date"].notna().any() else None
    window_days = int(pd.to_numeric(df["window_days"], errors="coerce").dropna().iloc[0]) if df["window_days"].notna().any() else None
    foot = (
        f"As-of: {asof.isoformat()} | Janela rolling: últimos {window_days} dias | "
        "URs (proxy): DISTINCT obligation_dlt_id com settlement não rejeitado >0 | "
        "Somente debtors != Capim (foco em 'outros')."
    )
    fig.text(0.08, 0.012, foot, fontsize=9, color=title_color, ha="left", va="bottom")

    fig.subplots_adjust(left=0.22, right=0.93, top=0.90, bottom=0.12, hspace=0.28)
    out_png.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(out_png, dpi=220, bbox_inches="tight")
    plt.close(fig)
    print(f"[ok] wrote: {out_png}")


def main() -> None:
    _setup_theme()

    if not DATA_CSV.exists():
        raise SystemExit(
            f"CSV não encontrado: {DATA_CSV}. Gere-o com:\n"
            "python -m src.cli.run_sql_file "
            "--sql-file \"queries/audit/tag_payfac_pos/diagnostics__ceo__tag_top2_acquirers_heatmap__payfac_activation_monthly_cohorts__subgroups_v1.sql\" "
            f"--out-csv \"{DATA_CSV}\""
        )

    df = pd.read_csv(DATA_CSV)
    df.columns = [c.lower() for c in df.columns]

    required = [
        "group_key",
        "metric",
        "cohort_month_start",
        "month_index",
        "is_last_30d",
        "rank",
        "debtor_name",
        "share",
        "cohort_clinics_cnt",
        "subgroup_clinics_cnt",
        "window_days",
        "asof_date",
    ]
    missing = [c for c in required if c not in df.columns]
    if missing:
        raise ValueError(f"Colunas ausentes: {missing}. Disponíveis: {list(df.columns)}")

    df["cohort_month_start"] = pd.to_datetime(df["cohort_month_start"])
    df["month_index"] = pd.to_numeric(df["month_index"], errors="coerce")
    df["share"] = pd.to_numeric(df["share"], errors="coerce").clip(lower=0, upper=1)

    _plot_two_panels(df, metric="urs_cnt", out_png=OUT_CNT)
    _plot_two_panels(df, metric="amount", out_png=OUT_AMT)


if __name__ == "__main__":
    main()

