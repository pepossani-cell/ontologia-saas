from __future__ import annotations

from pathlib import Path

import matplotlib.pyplot as plt
from matplotlib import colors as mcolors
from matplotlib import patheffects as pe
from matplotlib.patches import Rectangle
import numpy as np
import pandas as pd
import seaborn as sns


HERE = Path(__file__).resolve()
BASE_DIR = HERE.parents[1]

DATA_CSV = BASE_DIR / "data" / "data__ceo__payfac_weekly_distributions__monthly_cohorts_tag_other_settled_v1.csv"
OUT_PNG = BASE_DIR / "plots" / "payfac__distribuicoes_semanais_com_tag_outros__coortes_mensais.png"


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
        raise ValueError(f"Colunas ausentes: {missing}. Disponíveis: {list(df.columns)}")


def _ptbr_int(n: float | int) -> str:
    try:
        return f"{int(round(float(n))):,}".replace(",", ".")
    except Exception:
        return str(n)


def _ptbr_compact(n: float | int) -> str:
    try:
        v = float(n)
    except Exception:
        return str(n)
    sign = "-" if v < 0 else ""
    v = abs(v)
    if v >= 1_000_000:
        return f"{sign}{v/1_000_000:.1f}M".replace(".", ",")
    if v >= 10_000:
        return f"{sign}{v/1_000:.1f}k".replace(".", ",")
    if v >= 1_000:
        return f"{sign}{v/1_000:.1f}k".replace(".", ",")
    return f"{sign}{int(round(v))}"


def _ptbr_pct(x: float, *, decimals: int = 1) -> str:
    try:
        v = float(x) * 100.0
    except Exception:
        return ""
    s = f"{v:.{decimals}f}".replace(".", ",")
    return f"{s}%"


def _cell_share_str(clinics_active: float | int, cohort_n: float | int) -> str:
    try:
        ca = float(clinics_active)
        cn = float(cohort_n)
    except Exception:
        return ""
    if not (np.isfinite(ca) and np.isfinite(cn)) or cn <= 0:
        return ""
    return _ptbr_pct(ca / cn, decimals=0)


def _truncate_cmap(cmap: mcolors.Colormap, minval: float, maxval: float, n: int = 256) -> mcolors.Colormap:
    if minval < 0 or maxval > 1 or minval >= maxval:
        raise ValueError(f"Intervalo inválido: minval={minval}, maxval={maxval}")
    return mcolors.LinearSegmentedColormap.from_list(
        f"trunc({getattr(cmap, 'name', 'cmap')},{minval:.2f},{maxval:.2f})",
        cmap(np.linspace(minval, maxval, n)),
    )


def _make_mat(df: pd.DataFrame, value_col: str, col_max: int) -> pd.DataFrame:
    mat = df.pivot_table(index="cohort_month_start", columns="week_index", values=value_col, aggfunc="max").sort_index().copy()
    for w in range(0, col_max + 1):
        if w not in mat.columns:
            mat[w] = np.nan
    mat = mat[[w for w in range(0, col_max + 1)]]
    return mat.astype(float)


def _nanminmax(a: np.ndarray) -> tuple[float, float]:
    if a.size == 0 or np.all(np.isnan(a)):
        return (0.0, 1.0)
    return (float(np.nanmin(a)), float(np.nanmax(a)))


def _annot_iqr(p25: float, p50: float, p75: float, *, kind: str) -> str:
    if not (pd.notna(p25) and pd.notna(p50) and pd.notna(p75)):
        return ""
    if kind == "tx":
        return f"{int(round(p50))}\n({int(round(p25))}–{int(round(p75))})"
    return f"{_ptbr_compact(p50)}\n({_ptbr_compact(p25)}–{_ptbr_compact(p75)})"


def _annot_amount(p25: float, p50: float, p75: float, *, include_iqr: bool) -> str:
    if not pd.notna(p50):
        return ""
    if not include_iqr:
        return f"{_ptbr_compact(p50)}"
    if not (pd.notna(p25) and pd.notna(p75)):
        return f"{_ptbr_compact(p50)}"
    return f"{_ptbr_compact(p50)}\n({_ptbr_compact(p25)}–{_ptbr_compact(p75)})"


def main() -> None:
    _setup_theme()
    title_color = "0.25"

    if not DATA_CSV.exists():
        raise SystemExit(
            f"CSV não encontrado: {DATA_CSV}. Gere-o com:\n"
            "python -m src.cli.run_sql_file "
            "--sql-file \"queries/audit/tag_payfac_pos/diagnostics__ceo__payfac_weekly_distributions__monthly_cohorts_tag_other_settled_v1.sql\" "
            f"--out-csv \"{DATA_CSV}\""
        )

    df = pd.read_csv(DATA_CSV)
    df.columns = [c.lower() for c in df.columns]
    _require_cols(
        df,
        [
            "section",
            "cohort_month_start",
            "week_index",
            "is_last_7d",
            "cohort_clinics_cnt",
            "clinics_active",
            "tx_cnt_p25_per_clinic",
            "tx_cnt_p50_per_clinic",
            "tx_cnt_p75_per_clinic",
            "amount_sum_p25_per_clinic",
            "amount_sum_p50_per_clinic",
            "amount_sum_p75_per_clinic",
            "clinics_disengaged_cnt",
            "clinics_disengaged_other_settled_cnt",
        ],
    )

    df["cohort_month_start"] = pd.to_datetime(df["cohort_month_start"])
    df["week_index"] = pd.to_numeric(df["week_index"], errors="coerce").astype("Int64")
    df["is_last_7d"] = pd.to_numeric(df["is_last_7d"], errors="coerce").fillna(0).astype(int)
    df["cohort_clinics_cnt"] = pd.to_numeric(df["cohort_clinics_cnt"], errors="coerce")
    df["clinics_active"] = pd.to_numeric(df["clinics_active"], errors="coerce")
    df["clinics_disengaged_cnt"] = pd.to_numeric(df["clinics_disengaged_cnt"], errors="coerce")
    df["clinics_disengaged_other_settled_cnt"] = pd.to_numeric(df["clinics_disengaged_other_settled_cnt"], errors="coerce")
    for c in [
        "tx_cnt_p25_per_clinic",
        "tx_cnt_p50_per_clinic",
        "tx_cnt_p75_per_clinic",
        "amount_sum_p25_per_clinic",
        "amount_sum_p50_per_clinic",
        "amount_sum_p75_per_clinic",
    ]:
        df[c] = pd.to_numeric(df[c], errors="coerce")
    df = df[df["week_index"].notna()].copy()
    df["week_index"] = df["week_index"].astype(int)

    df_all = df[df["section"] == "cohort_week"].copy()
    df_other = df[df["section"] == "cohort_week_tag_other_settled"].copy()
    df_dis = df[df["section"] == "cohort_week_disengaged"].copy()

    if df_all.empty:
        raise ValueError("Não encontrei linhas com section=cohort_week no CSV.")
    if df_dis.empty:
        raise ValueError("Não encontrei linhas com section=cohort_week_disengaged no CSV.")

    wmax = int(pd.to_numeric(df_all["week_index"], errors="coerce").max())

    cohort_sizes = df_all[["cohort_month_start", "cohort_clinics_cnt"]].drop_duplicates()
    cohort_sizes = cohort_sizes.dropna(subset=["cohort_month_start"]).copy()
    cohort_size_map = {
        r["cohort_month_start"]: float(r["cohort_clinics_cnt"])
        for _, r in cohort_sizes.iterrows()
        if pd.notna(r["cohort_clinics_cnt"])
    }

    mat_tx_p50 = _make_mat(df_all, "tx_cnt_p50_per_clinic", wmax)
    mat_amt_p50 = _make_mat(df_all, "amount_sum_p50_per_clinic", wmax)
    mat_other_amt_p50 = (
        _make_mat(df_other, "amount_sum_p50_per_clinic", wmax) if not df_other.empty else mat_amt_p50.copy() * np.nan
    )
    mat_other_amt_p50 = mat_other_amt_p50.reindex(index=mat_tx_p50.index)

    df_dis["disengaged_share"] = (df_dis["clinics_disengaged_cnt"] / df_dis["cohort_clinics_cnt"]).clip(lower=0, upper=1)
    df_dis["disengaged_other_share"] = np.where(
        df_dis["clinics_disengaged_cnt"] > 0,
        df_dis["clinics_disengaged_other_settled_cnt"] / df_dis["clinics_disengaged_cnt"],
        np.nan,
    )
    df_dis["disengaged_other_share"] = pd.to_numeric(df_dis["disengaged_other_share"], errors="coerce").clip(lower=0, upper=1)
    mat_dis_share = _make_mat(df_dis, "disengaged_share", wmax).reindex(index=mat_tx_p50.index)

    n_cols = int(mat_tx_p50.shape[1])
    amt_include_iqr = n_cols <= 18
    # Fonte das células: reduzir para melhorar legibilidade/overflow (2–3 linhas por célula).
    tx_annot_fs = 5 if n_cols <= 24 else 4
    amt_annot_fs = 5 if n_cols <= 24 else 4

    mat_tx_color = np.log1p(mat_tx_p50)
    mat_amt_color = np.log1p(mat_amt_p50)
    mat_other_amt_color = np.log1p(mat_other_amt_p50)

    ann_tx = (mat_tx_p50.copy() * np.nan).astype(object)
    ann_amt = (mat_amt_p50.copy() * np.nan).astype(object)
    ann_other_amt = (mat_other_amt_p50.copy() * np.nan).astype(object)
    ann_dis = (mat_dis_share.copy() * np.nan).astype(object)

    key_cols = ["cohort_month_start", "week_index"]
    df_idx = df_all.set_index(key_cols)
    for cm in mat_tx_p50.index:
        for wi in mat_tx_p50.columns:
            try:
                r = df_idx.loc[(cm, int(wi))]
            except Exception:
                continue
            if isinstance(r, pd.DataFrame):
                r = r.sort_values("is_last_7d", ascending=False).iloc[0]
            share_s = _cell_share_str(r["clinics_active"], r["cohort_clinics_cnt"])
            base_tx = _annot_iqr(r["tx_cnt_p25_per_clinic"], r["tx_cnt_p50_per_clinic"], r["tx_cnt_p75_per_clinic"], kind="tx")
            ann_tx.loc[cm, wi] = (base_tx + f"\n{share_s}") if (base_tx and share_s) else base_tx

            base_amt = _annot_amount(
                r["amount_sum_p25_per_clinic"],
                r["amount_sum_p50_per_clinic"],
                r["amount_sum_p75_per_clinic"],
                include_iqr=amt_include_iqr,
            )
            ann_amt.loc[cm, wi] = (base_amt + f"\n{share_s}") if (base_amt and share_s) else base_amt

    if not df_other.empty:
        df_other_idx = df_other.set_index(key_cols)
        for cm in mat_other_amt_p50.index:
            for wi in mat_other_amt_p50.columns:
                try:
                    r = df_other_idx.loc[(cm, int(wi))]
                except Exception:
                    continue
                if isinstance(r, pd.DataFrame):
                    r = r.sort_values("is_last_7d", ascending=False).iloc[0]
                share_s = _cell_share_str(r["clinics_active"], r["cohort_clinics_cnt"])
                base_amt = _annot_amount(
                    r["amount_sum_p25_per_clinic"],
                    r["amount_sum_p50_per_clinic"],
                    r["amount_sum_p75_per_clinic"],
                    include_iqr=amt_include_iqr,
                )
                ann_other_amt.loc[cm, wi] = (base_amt + f"\n{share_s}") if (base_amt and share_s) else base_amt

    df_dis_idx = df_dis.set_index(key_cols)
    for cm in mat_dis_share.index:
        for wi in mat_dis_share.columns:
            try:
                r = df_dis_idx.loc[(cm, int(wi))]
            except Exception:
                continue
            if isinstance(r, pd.DataFrame):
                r = r.sort_values("is_last_7d", ascending=False).iloc[0]
            dis_s = _ptbr_pct(r["disengaged_share"], decimals=0) if pd.notna(r["disengaged_share"]) else ""
            other_s = _ptbr_pct(r["disengaged_other_share"], decimals=0) if pd.notna(r["disengaged_other_share"]) else ""
            if dis_s and other_s:
                ann_dis.loc[cm, wi] = f"{dis_s}\nOutros {other_s}"
            elif dis_s:
                ann_dis.loc[cm, wi] = f"{dis_s}"

    base_cmap = sns.light_palette("#2563EB", as_cmap=True)
    cmap = _truncate_cmap(base_cmap, 0.00, 0.98)
    base_cmap_dis = sns.light_palette("#DC2626", as_cmap=True)
    cmap_dis = _truncate_cmap(base_cmap_dis, 0.00, 0.92)

    n_rows = int(mat_tx_p50.shape[0])
    fig_h = max(12.0, 0.70 * n_rows + 6.2)
    fig_w = max(15.2, 0.46 * n_cols + 9.0)

    fig, axes = plt.subplots(4, 1, figsize=(fig_w, fig_h), sharex=True)
    fig.patch.set_facecolor("white")
    ax_tx, ax_amt, ax_other, ax_dis = axes

    ylabels = []
    for d in mat_tx_p50.index:
        n = float(cohort_size_map.get(d, float("nan")))
        ylabels.append(f"{d.strftime('%Y-%m')}  (N={_ptbr_int(n)})")
    xlabels = [f"W{w}" for w in mat_tx_p50.columns]

    hm1 = sns.heatmap(
        mat_tx_color,
        ax=ax_tx,
        cmap=cmap,
        vmin=_nanminmax(mat_tx_color.to_numpy())[0],
        vmax=_nanminmax(mat_tx_color.to_numpy())[1],
        mask=mat_tx_p50.isna(),
        linewidths=0.55,
        linecolor="white",
        annot=ann_tx,
        fmt="",
        annot_kws={"fontsize": tx_annot_fs, "color": "black", "fontweight": "bold"},
        cbar_kws={"label": "Mediana (log) — volume (tx/semana)"},
    )
    ax_tx.set_title("Volume processed por clínica/semana — distribuição (P25/P50/P75)", fontsize=11, pad=10, color=title_color)
    ax_tx.set_ylabel("")
    ax_tx.set_yticks(np.arange(len(ylabels)) + 0.5)
    ax_tx.set_yticklabels(ylabels, rotation=0, fontsize=10)
    ax_tx.set_xlabel("")

    hm2 = sns.heatmap(
        mat_amt_color,
        ax=ax_amt,
        cmap=cmap,
        vmin=_nanminmax(np.concatenate([mat_amt_color.to_numpy(), mat_other_amt_color.to_numpy()]))[0],
        vmax=_nanminmax(np.concatenate([mat_amt_color.to_numpy(), mat_other_amt_color.to_numpy()]))[1],
        mask=mat_amt_p50.isna(),
        linewidths=0.55,
        linecolor="white",
        annot=ann_amt,
        fmt="",
        annot_kws={"fontsize": amt_annot_fs, "color": "black", "fontweight": "bold"},
        cbar_kws={"label": "Mediana (log) — valor total (R$/semana)"},
    )
    ax_amt.set_title("Valor total por clínica/semana — distribuição (P25/P50/P75)", fontsize=11, pad=10, color=title_color)
    ax_amt.set_ylabel("")
    ax_amt.set_yticks(np.arange(len(ylabels)) + 0.5)
    ax_amt.set_yticklabels(ylabels, rotation=0, fontsize=10)
    ax_amt.set_xlabel("")

    hm3 = sns.heatmap(
        mat_other_amt_color,
        ax=ax_other,
        cmap=cmap,
        vmin=_nanminmax(np.concatenate([mat_amt_color.to_numpy(), mat_other_amt_color.to_numpy()]))[0],
        vmax=_nanminmax(np.concatenate([mat_amt_color.to_numpy(), mat_other_amt_color.to_numpy()]))[1],
        mask=mat_other_amt_p50.isna(),
        linewidths=0.55,
        linecolor="white",
        annot=ann_other_amt,
        fmt="",
        annot_kws={"fontsize": amt_annot_fs, "color": "black", "fontweight": "bold"},
        cbar_kws={"label": "Mediana (log) — valor total (R$/semana)"},
    )
    ax_other.set_title(
        "Valor total por clínica/semana — subset com settlements NÃO-Capim na TAG (mesma semana/7d)",
        fontsize=11,
        pad=10,
        color=title_color,
    )
    ax_other.set_ylabel("")
    ax_other.set_yticks(np.arange(len(ylabels)) + 0.5)
    ax_other.set_yticklabels(ylabels, rotation=0, fontsize=10)
    ax_other.set_xlabel("")

    dis_vmax = _nanminmax(mat_dis_share.to_numpy())[1]
    if not np.isfinite(dis_vmax) or dis_vmax <= 0:
        dis_vmax = 1.0
    dis_vmax = float(min(1.0, max(0.10, dis_vmax)))
    hm4 = sns.heatmap(
        mat_dis_share,
        ax=ax_dis,
        cmap=cmap_dis,
        vmin=0.0,
        vmax=dis_vmax,
        mask=mat_dis_share.isna(),
        linewidths=0.55,
        linecolor="white",
        annot=ann_dis,
        fmt="",
        annot_kws={"fontsize": 5 if n_cols <= 28 else 4, "color": "black", "fontweight": "bold", "linespacing": 0.92},
        cbar_kws={"label": "Desengajadas — % do coorte"},
    )
    ax_dis.set_title(
        "Clínicas desengajadas — % do coorte e % com settlements NÃO-Capim na TAG (mesmo período)",
        fontsize=11,
        pad=10,
        color=title_color,
    )
    ax_dis.set_ylabel("")
    ax_dis.set_yticks(np.arange(len(ylabels)) + 0.5)
    ax_dis.set_yticklabels(ylabels, rotation=0, fontsize=10)

    x_fs = 10 if n_cols <= 18 else (9 if n_cols <= 28 else 8)
    ax_dis.set_xticks(np.arange(len(xlabels)) + 0.5)
    ax_dis.set_xticklabels(xlabels, rotation=0, fontsize=x_fs)
    ax_dis.set_xlabel("Semanas desde ativação (W0 = semana da 2ª transação)", fontsize=11, labelpad=14, color=title_color)

    roll_pairs = df_all[df_all["is_last_7d"] == 1][["cohort_month_start", "week_index"]].drop_duplicates()
    roll_set = {(pd.to_datetime(r["cohort_month_start"]), int(r["week_index"])) for _, r in roll_pairs.iterrows()}
    rolling_color = "#2C4A5F"
    badge_color = "#F6D54A"
    badge_edge = "#C9A400"
    for yi, cm in enumerate(mat_tx_p50.index):
        cols = [w for w in mat_tx_p50.columns if (cm, int(w)) in roll_set and pd.notna(mat_tx_p50.loc[cm, w])]
        if not cols:
            continue
        for w in cols:
            ax_tx.add_patch(Rectangle((w, yi), 1, 1, fill=True, facecolor=rolling_color, alpha=0.10, edgecolor="none", zorder=10))
            ax_other.add_patch(Rectangle((w, yi), 1, 1, fill=True, facecolor=rolling_color, alpha=0.10, edgecolor="none", zorder=10))
            ax_dis.add_patch(Rectangle((w, yi), 1, 1, fill=True, facecolor=rolling_color, alpha=0.10, edgecolor="none", zorder=10))
        w_badge = max(cols)
        ax_tx.add_patch(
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
        ax_tx.text(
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

    for hm in (hm1, hm2, hm3, hm4):
        cbar = hm.collections[0].colorbar if hm.collections else None
        if cbar is not None:
            cbar.ax.tick_params(labelsize=8)
            cbar.set_label(cbar.ax.get_ylabel(), fontsize=9, color=title_color, labelpad=10)

    title = "Payfac — Distribuições por coorte (mensal) ao longo das semanas desde ativação"
    fig.suptitle(title, fontsize=16, weight="bold", y=0.985, color=title_color)

    cmin = pd.to_datetime(df_all["cohort_month_start"].min()).strftime("%Y-%m")
    cmax = pd.to_datetime(df_all["cohort_month_start"].max()).strftime("%Y-%m")
    foot = (
        f"Coortes: {cmin}→{cmax} | Eixo X: W0..W{wmax} | Payfac: processed. "
        "Painéis 3/4: TAG 'outros' = settlement não rejeitado >0 com debtor != Capim no mesmo recorte."
    )
    fig.text(0.08, 0.012, foot, fontsize=9, color=title_color, ha="left", va="bottom")

    fig.subplots_adjust(left=0.22, right=0.93, top=0.92, bottom=0.12, hspace=0.34)
    OUT_PNG.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(OUT_PNG, dpi=220, bbox_inches="tight")
    plt.close(fig)
    print(f"[ok] wrote: {OUT_PNG}")


if __name__ == "__main__":
    main()

