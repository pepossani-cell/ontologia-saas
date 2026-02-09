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

DATA_CSV = BASE_DIR / "data" / "data__ceo__tag_top2_acquirers_heatmap__payfac_activation_monthly_cohorts_v1.csv"
OUT_CNT = BASE_DIR / "plots" / "tag__top2_credenciadoras__share_urs_count__geral.png"
OUT_AMT = BASE_DIR / "plots" / "tag__top2_credenciadoras__share_urs_valor__geral.png"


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
    s = s.replace("PAGAR.ME", "PAGARME").replace("PAGAR.ME", "PAGARME")
    s = re.sub(r"[()\\[\\]{}]", " ", s)
    s = re.sub(r"[\\.,;/\\\\]", " ", s)
    s = _COMMON_DROP.sub(" ", s)
    s = re.sub(r"\\s+", " ", s).strip()
    # pegar 1–2 tokens mais informativos
    toks = s.split(" ")
    if not toks:
        return ""
    if len(toks[0]) <= 3 and len(toks) >= 2:
        out = f"{toks[0]} {toks[1]}"
    else:
        out = toks[0]
    out = out.upper()
    if len(out) > 14:
        out = out[:14]
    return out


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


def _build_annotations(df: pd.DataFrame, *, metric: str, mmax: int, cohort_index: pd.Index) -> tuple[pd.DataFrame, pd.DataFrame]:
    d = df[df["metric"] == metric].copy()
    d["rank"] = pd.to_numeric(d["rank"], errors="coerce").astype("Int64")
    d["share"] = pd.to_numeric(d["share"], errors="coerce")
    d["month_index"] = pd.to_numeric(d["month_index"], errors="coerce").astype("Int64")
    d["is_last_30d"] = pd.to_numeric(d["is_last_30d"], errors="coerce").fillna(0).astype(int)

    # Top1 share para cor
    d1 = d[d["rank"] == 1].copy()
    mat_top1 = _make_mat(d1, "share", mmax).reindex(index=cohort_index)

    # Anotação com Top1/Top2
    ann = (mat_top1.copy() * np.nan).astype(object)
    key = d.set_index(["cohort_month_start", "month_index", "is_last_30d", "rank"])

    for cm in ann.index:
        for mi in ann.columns:
            # preferir rolling quando existir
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
                # achou em rolling ou month; não tentar o outro
                break
            ann.loc[cm, mi] = "\n".join(lines) if lines else ""

    return mat_top1, ann


def _plot_heatmap(df: pd.DataFrame, *, metric: str, out_png: Path) -> None:
    title_color = "0.25"
    base_cmap = sns.light_palette("#2563EB", as_cmap=True)
    cmap = _truncate_cmap(base_cmap, 0.05, 0.98)

    d0 = df[df["metric"] == metric].copy()
    if d0.empty:
        raise ValueError(f"Sem linhas para metric={metric}")

    cohort_index = pd.to_datetime(d0["cohort_month_start"]).sort_values().unique()
    cohort_index = pd.Index(pd.to_datetime(cohort_index))
    mmax = int(pd.to_numeric(d0["month_index"], errors="coerce").max())

    mat_top1, ann = _build_annotations(df, metric=metric, mmax=mmax, cohort_index=cohort_index)

    # y labels com N do coorte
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

    xlabels = [f"M{m}" for m in mat_top1.columns]

    n_rows = int(mat_top1.shape[0])
    n_cols = int(mat_top1.shape[1])
    fig_h = max(7.8, 0.60 * n_rows + 2.8)
    fig_w = max(13.8, 0.55 * n_cols + 7.0)
    annot_fs = 7 if n_cols <= 12 else (6 if n_cols <= 18 else (5 if n_cols <= 24 else 4))
    annot_linespacing = 0.98

    fig, ax = plt.subplots(1, 1, figsize=(fig_w, fig_h))
    fig.patch.set_facecolor("white")

    hm = sns.heatmap(
        mat_top1,
        ax=ax,
        cmap=cmap,
        vmin=max(0.0, _nanminmax(mat_top1.to_numpy())[0]),
        vmax=min(1.0, _nanminmax(mat_top1.to_numpy())[1]) if np.isfinite(_nanminmax(mat_top1.to_numpy())[1]) else 1.0,
        mask=mat_top1.isna(),
        linewidths=0.55,
        linecolor="white",
        annot=ann,
        fmt="",
        annot_kws={"fontsize": annot_fs, "color": "black", "fontweight": "bold", "linespacing": annot_linespacing},
        cbar_kws={"label": "Concentração (share do Top 1)"},
    )

    ax.set_yticks(np.arange(len(ylabels)) + 0.5)
    ax.set_yticklabels(ylabels, rotation=0, fontsize=10)
    ax.set_xticks(np.arange(len(xlabels)) + 0.5)
    ax.set_xticklabels(xlabels, rotation=0, fontsize=10 if n_cols <= 18 else 9)
    ax.set_xlabel("Meses desde ativação (M0 = mês da 2ª transação)", fontsize=11, labelpad=14, color=title_color)
    ax.set_ylabel("")

    if metric == "urs_cnt":
        title = "TAG — Top 2 credenciadoras por share de URs (contagem) por coorte de ativação Payfac"
    else:
        title = "TAG — Top 2 credenciadoras por share de URs (valor) por coorte de ativação Payfac"
    ax.set_title(title, fontsize=14, weight="bold", pad=12, color=title_color)

    # Badge 30d (rolling): marca células onde is_last_30d=1 (se existirem)
    roll_pairs = (
        df[(df["metric"] == metric) & (pd.to_numeric(df["is_last_30d"], errors="coerce").fillna(0).astype(int) == 1)][
            ["cohort_month_start", "month_index"]
        ]
        .drop_duplicates()
        .copy()
    )
    if not roll_pairs.empty:
        roll_pairs["cohort_month_start"] = pd.to_datetime(roll_pairs["cohort_month_start"])
        roll_set = {(r["cohort_month_start"], int(r["month_index"])) for _, r in roll_pairs.iterrows()}
        badge_color = "#F6D54A"
        badge_edge = "#C9A400"
        for yi, cm in enumerate(cohort_index):
            cols = [m for m in mat_top1.columns if (cm, int(m)) in roll_set and pd.notna(mat_top1.loc[cm, m])]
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

    cbar = hm.collections[0].colorbar if hm.collections else None
    if cbar is not None:
        cbar.ax.tick_params(labelsize=9)
        cbar.set_label(cbar.ax.get_ylabel(), fontsize=10, color=title_color, labelpad=10)

    asof = pd.to_datetime(d0["asof_date"].dropna().iloc[0]).date() if d0["asof_date"].notna().any() else None
    foot = (
        f"As-of: {asof.isoformat()} | "
        "URs (proxy): DISTINCT obligation_dlt_id com settlement não rejeitado >0; "
        "valor: soma de settlements. Top 2 por bucket (coorte×M)."
    )
    fig.text(0.08, 0.012, foot, fontsize=9, color=title_color, ha="left", va="bottom")

    fig.subplots_adjust(left=0.22, right=0.93, top=0.90, bottom=0.12)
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
            "--sql-file \"queries/audit/tag_payfac_pos/diagnostics__ceo__tag_top2_acquirers_heatmap__payfac_activation_monthly_cohorts_v1.sql\" "
            f"--out-csv \"{DATA_CSV}\""
        )

    df = pd.read_csv(DATA_CSV)
    df.columns = [c.lower() for c in df.columns]

    required = [
        "metric",
        "cohort_month_start",
        "month_index",
        "is_last_30d",
        "rank",
        "debtor_name",
        "share",
        "urs_cnt_total",
        "amount_sum_total",
        "cohort_clinics_cnt",
        "asof_date",
    ]
    missing = [c for c in required if c not in df.columns]
    if missing:
        raise ValueError(f"Colunas ausentes: {missing}. Disponíveis: {list(df.columns)}")

    df["cohort_month_start"] = pd.to_datetime(df["cohort_month_start"])
    df["month_index"] = pd.to_numeric(df["month_index"], errors="coerce")
    df["share"] = pd.to_numeric(df["share"], errors="coerce").clip(lower=0, upper=1)

    _plot_heatmap(df, metric="urs_cnt", out_png=OUT_CNT)
    _plot_heatmap(df, metric="amount", out_png=OUT_AMT)


if __name__ == "__main__":
    main()

