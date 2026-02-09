from __future__ import annotations

from pathlib import Path
import sys

import pandas as pd
import seaborn as sns
import matplotlib.pyplot as plt


ROOT = Path(__file__).resolve().parents[3]  # repo root (ontologia-cf)
sys.path.insert(0, str(ROOT))

from src.utils.snowflake_connection import run_query  # noqa: E402
from eda.tag_payfac_pos.scripts.out_paths import resolve_out_dir  # noqa: E402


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


def _build_sql(months_back: int) -> str:
    """
    03b — Zoom-in (mês ancorado):
      Dentro de Payfac ativa no mês, destacar apenas:
        - TAG só fora do mês (ever=1, sem settled no mês)
        - TAG ausente (ever=0)
      Inclui mês corrente parcial (month_end = CURRENT_DATE()).
    """
    return f"""
WITH months_closed AS (
  SELECT
    DATE_TRUNC('month', DATEADD('month', -seq4(), DATEADD('month', -1, CURRENT_DATE()::DATE)))::DATE AS month_start
  FROM TABLE(GENERATOR(ROWCOUNT => {int(months_back)}))
),
months AS (
  SELECT month_start FROM months_closed
  UNION ALL
  SELECT DATE_TRUNC('month', CURRENT_DATE()::DATE)::DATE AS month_start
),
month_bounds AS (
  SELECT
    month_start,
    IFF(
      month_start = DATE_TRUNC('month', CURRENT_DATE()::DATE)::DATE,
      CURRENT_DATE()::DATE,
      LAST_DAY(month_start)::DATE
    ) AS month_end
  FROM months
),

payfac_dedup AS (
  SELECT
    payfac_transaction_id,
    clinic_id,
    payfac_transaction_created_at,
    payfac_transaction_date,
    status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY payfac_transaction_id
    ORDER BY payfac_transaction_created_at DESC
  ) = 1
),

payfac_month_active AS (
  SELECT
    m.month_start,
    m.month_end,
    p.clinic_id,
    1::NUMBER AS payfac_active_month
  FROM month_bounds m
  JOIN payfac_dedup p
    ON p.payfac_transaction_date IS NOT NULL
   AND p.payfac_transaction_date::DATE BETWEEN m.month_start AND m.month_end
  WHERE p.status = 'processed'
  GROUP BY 1,2,3
),

tag_dedup AS (
  SELECT t.*
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS t
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY
      t.clinic_id,
      t.due_date,
      t.settlement_date,
      t.payment_scheme,
      t.amount,
      t.status,
      t.asset_holder,
      t.debtor,
      t.is_capim_pos,
      t.bank_account,
      t.doc_recipient,
      t.optin_request_timestamp
    ORDER BY optin_request_timestamp DESC
  ) = 1
),

tag_ever AS (
  SELECT clinic_id, 1::NUMBER AS tag_has_ever
  FROM tag_dedup
  GROUP BY 1
),

tag_settled_month AS (
  SELECT
    m.month_start,
    t.clinic_id,
    1::NUMBER AS tag_has_settled_in_month
  FROM month_bounds m
  JOIN tag_dedup t
    ON t.settlement_date IS NOT NULL
   AND t.settlement_date::DATE BETWEEN m.month_start AND m.month_end
  WHERE t.status = 'settled'
  GROUP BY 1,2
),

joined AS (
  SELECT
    p.month_start,
    p.month_end,
    p.clinic_id,
    COALESCE(te.tag_has_ever, 0) AS tag_has_ever,
    COALESCE(tsm.tag_has_settled_in_month, 0) AS tag_has_settled_in_month
  FROM payfac_month_active p
  LEFT JOIN tag_ever te
    ON te.clinic_id = p.clinic_id
  LEFT JOIN tag_settled_month tsm
    ON tsm.clinic_id = p.clinic_id
   AND tsm.month_start = p.month_start
),

classified AS (
  SELECT
    month_start,
    month_end,
    clinic_id,
    CASE
      WHEN tag_has_settled_in_month = 1 THEN 'tag_contemporary_settled'
      WHEN tag_has_ever = 1 THEN 'tag_only_outside_month'
      ELSE 'tag_absent'
    END AS tag_class
  FROM joined
)

SELECT
  month_start,
  month_end,
  tag_class,
  COUNT(DISTINCT clinic_id)::NUMBER AS n_clinics
FROM classified
WHERE tag_class IN ('tag_only_outside_month', 'tag_absent')
GROUP BY 1,2,3

UNION ALL

SELECT
  month_start,
  month_end,
  'payfac_active_month' AS tag_class,
  COUNT(DISTINCT clinic_id)::NUMBER AS n_clinics
FROM joined
GROUP BY 1,2,3

ORDER BY month_start, tag_class
"""


def main() -> None:
    import argparse

    ap = argparse.ArgumentParser(description="03b: Zoom-in TAG (only_outside vs absent) dentro de Payfac ativa — mês ancorado.")
    ap.add_argument("--months-back", type=int, default=12, help="Quantos meses fechados (default: 12).")
    ap.add_argument("--start-month", type=str, default="2025-07", help="Primeiro mês (YYYY-MM) a exibir (default: 2025-07).")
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

    months_back = int(args.months_back)
    if months_back <= 0 or months_back > 36:
        raise SystemExit("--months-back deve estar entre 1 e 36.")

    df = run_query(_build_sql(months_back))
    if df is None or df.empty:
        raise SystemExit("Query mensal retornou vazio/None; não foi possível plotar.")

    df = _lower_cols(df)
    df["month_start"] = pd.to_datetime(df["month_start"])
    df["n_clinics"] = pd.to_numeric(df["n_clinics"], errors="coerce").fillna(0).astype(int)

    try:
        start_month = pd.to_datetime(f"{args.start_month}-01")
    except Exception:
        raise SystemExit("--start-month inválido. Use YYYY-MM (ex.: 2025-07).")
    df = df[df["month_start"] >= start_month].copy()
    if df.empty:
        raise SystemExit("Filtro de start-month removeu todos os meses; ajuste --start-month/--months-back.")

    months = sorted(df["month_start"].unique())
    x = list(range(len(months)))
    x_labels = [pd.Timestamp(m).strftime("%Y-%m") for m in months]

    base = df[df["tag_class"] == "payfac_active_month"].set_index("month_start")["n_clinics"].reindex(months).fillna(0).astype(int)

    keep = ["tag_only_outside_month", "tag_absent"]
    gap = (
        df[df["tag_class"].isin(keep)]
        .pivot(index="month_start", columns="tag_class", values="n_clinics")
        .fillna(0)
        .reindex(months)
    )
    for c in keep:
        if c not in gap.columns:
            gap[c] = 0
    gap = gap[keep]

    share = (gap.div(base.replace(0, pd.NA), axis=0) * 100).fillna(0)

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

    fig, axes = plt.subplots(2, 1, figsize=(14, 8.5), sharex=True)
    # reservar mais espaço à direita para legenda (evitar sobreposição)
    fig.subplots_adjust(right=0.76, hspace=0.24, bottom=0.20, top=0.90)

    colors = {"tag_only_outside_month": "#fdb462", "tag_absent": "#636363"}
    labels = {"tag_only_outside_month": "TAG só fora do mês (ever=1)", "tag_absent": "TAG ausente (ever=0)"}

    # Painel 1 (counts)
    ax1 = axes[0]
    bottom = [0] * len(months)
    for key in keep:
        vals = gap[key].astype(float).tolist()
        ax1.bar(x, vals, bottom=bottom, label=labels[key], color=colors[key], edgecolor="white")
        bottom = [b + v for b, v in zip(bottom, vals)]

    # anotação no mês mais recente
    if months:
        last_xi = len(months) - 1
        n_active = int(base.iloc[last_xi])
        gap_sum = int(gap.sum(axis=1).iloc[last_xi])
        pct_gap = (100 * gap_sum / n_active) if n_active else 0.0
        title_text = ax1.set_title("Zoom-in do ‘gap TAG’ (mês ancorado) — dentro de Payfac ativa no mês", fontsize=16, pad=22)
        # Callout no topo do mês mais recente (mantido dentro do eixo, longe da legenda à direita)
        ax1.annotate(
            f"Payfac ativa: {_fmt_int_ptbr(n_active)} | Gap TAG: {_fmt_int_ptbr(gap_sum)} ({_fmt_pct_ptbr(pct_gap)})",
            xy=(last_xi, gap_sum),
            xytext=(-10, 10),
            textcoords="offset points",
            ha="right",
            va="bottom",
            fontsize=10.5,
            color="0.25",
            bbox=dict(boxstyle="round,pad=0.18", facecolor="white", edgecolor="none", alpha=0.65),
        )
    else:
        title_text = ax1.set_title("Zoom-in do ‘gap TAG’ (mês ancorado) — dentro de Payfac ativa no mês", fontsize=16, pad=22)

    ax1.set_ylabel("Clínicas distintas", fontsize=12, labelpad=14)

    # Painel 2 (share)
    ax2 = axes[1]
    bottom = [0.0] * len(months)
    for key in keep:
        vals = share[key].astype(float).tolist()
        ax2.bar(x, vals, bottom=bottom, label=labels[key], color=colors[key], edgecolor="white", alpha=0.9)
        bottom = [b + v for b, v in zip(bottom, vals)]

    # Rótulos (apenas no mês mais recente, para não poluir)
    if months:
        last_xi = len(months) - 1
        running = 0.0
        for key in keep:
            v = float(share[key].iloc[last_xi])
            if v >= 2.0:
                ax2.text(
                    last_xi,
                    running + v / 2,
                    _fmt_pct_ptbr(v),
                    ha="center",
                    va="center",
                    fontsize=10.5,
                    color="0.15",
                    bbox=dict(boxstyle="round,pad=0.18", facecolor="white", edgecolor="none", alpha=0.65),
                )
            running += v

    ax2.set_ylabel("% dentro de Payfac ativa", fontsize=12, labelpad=14)
    ax2.set_xticks(x)
    ax2.set_xticklabels(x_labels)
    ax2.tick_params(axis="x", labelsize=10, rotation=20)
    ax2.set_ylim(0, 100)

    # legenda fora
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

    # rodapé curto
    month_min = months[0].date().isoformat() if months else ""
    month_max = months[-1].date().isoformat() if months else ""
    footnote_color = title_text.get_color()
    fig.text(
        0.01,
        0.03,
        " | ".join(
            [
                f"Período: {month_min} → {month_max}",
                "Denom: Payfac ativa no mês",
                "Inclui mês corrente parcial",
                "TAG no mês: settled (por settlement_date)",
            ]
        ),
        ha="left",
        va="bottom",
        fontsize=10,
        color=footnote_color,
    )

    out_dir = resolve_out_dir(root=ROOT, out_dir=str(args.out_dir), default_rel="eda/tag_payfac_pos/plots")
    out_dir.mkdir(parents=True, exist_ok=True)
    out_path = out_dir / "02b__zoom_tag_gap__only_outside_vs_absent__mensal.png"
    fig.savefig(out_path, dpi=220, bbox_inches="tight")
    plt.close(fig)
    print(f"Saved: {out_path}")


if __name__ == "__main__":
    main()

