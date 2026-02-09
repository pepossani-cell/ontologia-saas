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


def _lower_cols(df: pd.DataFrame) -> pd.DataFrame:
    out = df.copy()
    out.columns = [str(c).lower() for c in out.columns]
    return out


def _fmt_int_ptbr(x: int | float) -> str:
    try:
        return f"{int(x):,}".replace(",", ".")
    except Exception:
        return str(x)


def _build_sql(months_back: int) -> str:
    """
    Retorna 1 linha por mês, com contagens de clínicas distintas para:
    - Payfac: ativa / inativa (já ativou) / inativa (nunca ativou)
    - TAG (apenas dentro de Payfac ativa no mês): settled no mês / só fora do mês (ever) / ausente
    """
    # Observação: usa SOURCE_STAGING para TAG histórico (mesma dependência do wide).
    return f"""
WITH months_closed AS (
  -- últimos N meses fechados (exclui mês corrente)
  SELECT
    DATE_TRUNC('month', DATEADD('month', -seq4(), DATEADD('month', -1, CURRENT_DATE()::DATE)))::DATE AS month_start
  FROM TABLE(GENERATOR(ROWCOUNT => {int(months_back)}))
),
months AS (
  SELECT month_start FROM months_closed
  UNION ALL
  -- incluir mês corrente (parcial)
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

clinics_snap AS (
  SELECT clinic_id, has_capim_pos
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
  WHERE clinic_id IS NOT NULL
),

payfac_dedup AS (
  SELECT
    payfac_transaction_id,
    clinic_id,
    payfac_transaction_created_at,
    payfac_transaction_date,
    transaction_amount,
    status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY payfac_transaction_id
    ORDER BY payfac_transaction_created_at DESC
  ) = 1
),

payfac_all AS (
  SELECT
    clinic_id,
    MIN(payfac_transaction_date)::DATE AS payfac_first_tx_at,
    MAX(payfac_transaction_date)::DATE AS payfac_last_tx_at
  FROM payfac_dedup
  WHERE clinic_id IS NOT NULL
    AND status = 'processed'
    AND payfac_transaction_date IS NOT NULL
  GROUP BY 1
),

universe_clinics AS (
  SELECT clinic_id FROM clinics_snap WHERE has_capim_pos = TRUE
  UNION
  SELECT clinic_id FROM payfac_all
),

payfac_month AS (
  SELECT
    m.month_start,
    m.month_end,
    p.clinic_id,
    COUNT(DISTINCT p.payfac_transaction_id)::NUMBER AS payfac_tx_cnt_month
  FROM month_bounds m
  JOIN payfac_dedup p
    ON p.payfac_transaction_date IS NOT NULL
   AND p.payfac_transaction_date::DATE BETWEEN m.month_start AND m.month_end
  WHERE p.status = 'processed'
  GROUP BY 1,2,3
),

payfac_month_wide AS (
  SELECT
    m.month_start,
    m.month_end,
    u.clinic_id,
    pa.payfac_first_tx_at,
    IFF(pm.payfac_tx_cnt_month > 0, TRUE, FALSE) AS payfac_active_month
  FROM month_bounds m
  CROSS JOIN universe_clinics u
  LEFT JOIN payfac_all pa
    ON pa.clinic_id = u.clinic_id
  LEFT JOIN payfac_month pm
    ON pm.clinic_id = u.clinic_id
   AND pm.month_start = m.month_start
),

-- TAG histórico (dedup) + ever + settled no mês
tag_dedup AS (
  SELECT
    t.*
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS t
  JOIN universe_clinics u
    ON u.clinic_id = t.clinic_id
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
  SELECT
    clinic_id,
    1::NUMBER AS tag_has_ever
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
    p.payfac_first_tx_at,
    p.payfac_active_month,
    COALESCE(te.tag_has_ever, 0) AS tag_has_ever,
    COALESCE(tsm.tag_has_settled_in_month, 0) AS tag_has_settled_in_month
  FROM payfac_month_wide p
  LEFT JOIN tag_ever te
    ON te.clinic_id = p.clinic_id
  LEFT JOIN tag_settled_month tsm
    ON tsm.clinic_id = p.clinic_id
   AND tsm.month_start = p.month_start
),

payfac_classified AS (
  SELECT
    month_start,
    month_end,
    clinic_id,
    payfac_active_month,
    CASE
      WHEN payfac_active_month THEN 'Payfac ativa'
      -- Dinamizar "nunca ativou" como-of o mês: se a 1ª tx acontecer no futuro,
      -- a clínica ainda é "nunca ativou" naquele mês.
      WHEN payfac_first_tx_at IS NULL OR payfac_first_tx_at > month_end THEN 'Payfac inativa (nunca ativou)'
      ELSE 'Payfac inativa (já ativou)'
    END AS payfac_status_class,
    CASE
      WHEN tag_has_settled_in_month = 1 THEN 'TAG settled no mês'
      WHEN tag_has_ever = 1 THEN 'TAG só fora do mês (ever)'
      ELSE 'TAG ausente (ever=0)'
    END AS tag_visibility_class_month
  FROM joined
)

SELECT
  month_start,
  month_end,
  payfac_status_class,
  COUNT(DISTINCT clinic_id)::NUMBER AS n_clinics
FROM payfac_classified
GROUP BY 1,2,3

UNION ALL

SELECT
  month_start,
  month_end,
  CONCAT('TAG__', tag_visibility_class_month) AS payfac_status_class,
  COUNT(DISTINCT clinic_id)::NUMBER AS n_clinics
FROM payfac_classified
WHERE payfac_active_month = TRUE
GROUP BY 1,2,3

ORDER BY month_start, payfac_status_class
"""


def main() -> None:
    import argparse

    ap = argparse.ArgumentParser(description="Plota funil de observabilidade ancorado em mês (Payfac → TAG).")
    ap.add_argument("--months-back", type=int, default=12, help="Quantos meses fechados (default: 12).")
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
    ap.add_argument(
        "--start-month",
        type=str,
        default="2025-07",
        help="Primeiro mês (YYYY-MM) a exibir no eixo X (default: 2025-07).",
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

    # Filtrar janela temporal exibida (ex.: começar em 2025-07).
    try:
        start_month = pd.to_datetime(f"{args.start_month}-01")
    except Exception:
        raise SystemExit("--start-month inválido. Use YYYY-MM (ex.: 2025-07).")
    df = df[df["month_start"] >= start_month].copy()
    if df.empty:
        raise SystemExit("Filtro de start-month removeu todos os meses; ajuste --start-month/--months-back.")

    # Separar blocos Payfac vs TAG (prefixo TAG__); case-insensitive (SQL usa "TAG__")
    mask_tag = df["payfac_status_class"].astype(str).str.lower().str.startswith("tag__", na=False)
    df_payfac = df[~mask_tag].copy()
    df_tag = df[mask_tag].copy()
    df_tag["tag_class"] = df_tag["payfac_status_class"].astype(str).str.replace("(?i)^tag__", "", regex=True)

    # Ordens
    payfac_order = ["Payfac ativa", "Payfac inativa (já ativou)", "Payfac inativa (nunca ativou)"]
    tag_order = ["TAG settled no mês", "TAG só fora do mês (ever)", "TAG ausente (ever=0)"]

    months = sorted(df["month_start"].unique())
    x = list(range(len(months)))
    x_labels = [pd.Timestamp(m).strftime("%Y-%m") for m in months]

    # Pivot
    payfac_pivot = (
        df_payfac.pivot(index="month_start", columns="payfac_status_class", values="n_clinics")
        .fillna(0)
        .reindex(months)
    )
    for c in payfac_order:
        if c not in payfac_pivot.columns:
            payfac_pivot[c] = 0
    payfac_pivot = payfac_pivot[payfac_order]

    tag_pivot = (
        df_tag.pivot(index="month_start", columns="tag_class", values="n_clinics")
        .fillna(0)
        .reindex(months)
    )
    for c in tag_order:
        if c not in tag_pivot.columns:
            tag_pivot[c] = 0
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

    fig, axes = plt.subplots(2, 1, figsize=(14, 9), sharex=True)
    fig.subplots_adjust(right=0.80, hspace=0.30, bottom=0.20, top=0.90)

    ax1, ax2 = axes
    title_text = ax1.set_title("Funil de observabilidade (mês ancorado): Payfac → TAG", fontsize=16, pad=22)

    # Painel 1 (Payfac)
    bottom = [0] * len(months)
    colors_payfac = {
        "Payfac ativa": "#8dd3c7",
        "Payfac inativa (já ativou)": "#fb8072",
        "Payfac inativa (nunca ativou)": "#b3b3b3",
    }
    for label in payfac_order:
        vals = payfac_pivot[label].astype(float).tolist()
        ax1.bar(x, vals, bottom=bottom, label=label, color=colors_payfac[label], edgecolor="white")
        bottom = [b + v for b, v in zip(bottom, vals)]
    ax1.set_ylabel("Clínicas distintas (U1 + U2)", fontsize=12, labelpad=14)

    # Totais no topo (último mês)
    totals = payfac_pivot.sum(axis=1).astype(float).tolist()
    if totals:
        last_xi = len(months) - 1
        ax1.annotate(
            f"Total (mês mais recente): {_fmt_int_ptbr(int(totals[last_xi]))}",
            xy=(last_xi, float(totals[last_xi])),
            # callout acima do último mês (sem competir com a legenda)
            xytext=(0, 10),
            textcoords="offset points",
            ha="center",
            va="bottom",
            fontsize=10.5,
            color="0.25",
            bbox=dict(boxstyle="round,pad=0.18", facecolor="white", edgecolor="none", alpha=0.65),
        )

        # Rótulos (apenas no mês mais recente, para não poluir)
        running = 0.0
        for label in payfac_order:
            v = float(payfac_pivot[label].iloc[last_xi])
            if v >= 20:
                ax1.text(
                    last_xi,
                    running + v / 2,
                    _fmt_int_ptbr(v),
                    ha="center",
                    va="center",
                    fontsize=11,
                    color="0.15",
                    bbox=dict(boxstyle="round,pad=0.18", facecolor="white", edgecolor="none", alpha=0.65),
                )
            running += v

    # Painel 2 (TAG dentro de Payfac ativa)
    bottom = [0] * len(months)
    colors_tag = {
        "TAG settled no mês": "#80b1d3",
        "TAG só fora do mês (ever)": "#fdb462",
        "TAG ausente (ever=0)": "#636363",
    }
    for label in tag_order:
        vals = tag_pivot[label].astype(float).tolist()
        ax2.bar(x, vals, bottom=bottom, label=label, color=colors_tag[label], edgecolor="white")
        bottom = [b + v for b, v in zip(bottom, vals)]
    ax2.set_ylabel("Clínicas distintas (Payfac ativa no mês)", fontsize=12, labelpad=14)

    # Rótulos (apenas no mês mais recente)
    if months:
        last_xi = len(months) - 1
        running = 0.0
        for label in tag_order:
            v = float(tag_pivot[label].iloc[last_xi])
            if v >= 20:
                ax2.text(
                    last_xi,
                    running + v / 2,
                    _fmt_int_ptbr(v),
                    ha="center",
                    va="center",
                    fontsize=11,
                    color="0.15",
                    bbox=dict(boxstyle="round,pad=0.18", facecolor="white", edgecolor="none", alpha=0.65),
                )
            running += v

    # Eixo X (meses, categórico)
    ax2.set_xticks(x)
    ax2.set_xticklabels(x_labels)
    ax2.tick_params(axis="x", labelsize=10, rotation=20)

    # Legenda única fora
    h1, l1 = ax1.get_legend_handles_labels()
    h2, l2 = ax2.get_legend_handles_labels()
    fig.legend(
        h1 + h2,
        l1 + l2,
        loc="upper left",
        # descer a legenda para evitar sobreposição com título/callouts
        bbox_to_anchor=(0.80, 0.86),
        frameon=False,
        fontsize=11,
        title="Camadas (clínicas distintas)",
        title_fontsize=11,
    )

    # Rodapé
    try:
        month_min = df["month_start"].min().date().isoformat()
        month_max = df["month_start"].max().date().isoformat()
    except Exception:
        month_min, month_max = None, None

    footnote_color = title_text.get_color()
    fig.text(
        0.01,
        0.03,
        " | ".join(
            [
                f"Período: {month_min} → {month_max}",
                "Clínicas distintas",
                "Mês corrente: parcial",
                "Payfac: 'já ativou' se 1ª tx ≤ fim do mês; 'nunca' se 1ª tx > fim do mês/NULL",
                "TAG no mês: settled por settlement_date (data de liquidação/realizado)",
            ]
        ),
        ha="left",
        va="bottom",
        fontsize=10,
        color=footnote_color,
    )

    out_dir = resolve_out_dir(root=ROOT, out_dir=str(args.out_dir), default_rel="eda/tag_payfac_pos/plots")
    out_dir.mkdir(parents=True, exist_ok=True)
    out_path = out_dir / "01b__funil_observabilidade__payfac_para_tag__mensal.png"
    fig.savefig(out_path, dpi=220, bbox_inches="tight")
    plt.close(fig)

    print(f"Saved: {out_path}")


if __name__ == "__main__":
    main()

