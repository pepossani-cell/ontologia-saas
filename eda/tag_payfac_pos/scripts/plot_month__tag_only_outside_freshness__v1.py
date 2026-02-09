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


def _fmt_int_ptbr(x: int | float) -> str:
    try:
        return f"{int(x):,}".replace(",", ".")
    except Exception:
        return str(x)


def _fmt_pct_ptbr(x: float) -> str:
    return f"{x:.1f}%".replace(".", ",")


def _bucket_delta_months(s: pd.Series) -> pd.Categorical:
    """
    Buckets padronizados para delta em meses (end - last_seen).

    Categorias (ordem):
      futuro (<0m), 0–1m, 2–3m, 4–6m, 7–12m, 13m+, sem data
    """
    out = pd.Series(pd.NA, index=s.index, dtype="object")
    out[s.isna()] = "sem data"
    out[(~s.isna()) & (s < 0)] = "<0m (futuro)"
    out[(~s.isna()) & (s >= 0) & (s <= 1)] = "0–1m"
    out[(~s.isna()) & (s >= 2) & (s <= 3)] = "2–3m"
    out[(~s.isna()) & (s >= 4) & (s <= 6)] = "4–6m"
    out[(~s.isna()) & (s >= 7) & (s <= 12)] = "7–12m"
    out[(~s.isna()) & (s >= 13)] = "13m+"
    order = ["<0m (futuro)", "0–1m", "2–3m", "4–6m", "7–12m", "13m+", "sem data"]
    return pd.Categorical(out, categories=order, ordered=True)


def _build_sql() -> str:
    """
    Universo:
      - Payfac ativa no mês corrente (parcial): status='processed' e payfac_transaction_date no intervalo
        [month_start, CURRENT_DATE]
      - TAG "só fora do mês": tag_has_ever=1 e tag_has_settled_in_month=0

    Saída:
      1 linha por clinic_id com:
        - delta_months_last_settlement (month_end - max(settlement_date))
        - delta_months_last_due        (month_end - max(due_date))
        - anticipation_type (snapshot por clínica via CAPIM_ANALYTICS.CAPIM_POS)
    """
    return """
WITH month_bounds AS (
  SELECT
    DATE_TRUNC('month', CURRENT_DATE()::DATE)::DATE AS month_start,
    CURRENT_DATE()::DATE AS month_end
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

payfac_active_month AS (
  SELECT
    p.clinic_id,
    1::NUMBER AS payfac_active_month
  FROM month_bounds m
  JOIN payfac_dedup p
    ON p.payfac_transaction_date IS NOT NULL
   AND p.payfac_transaction_date::DATE BETWEEN m.month_start AND m.month_end
  WHERE p.status = 'processed'
    AND p.clinic_id IS NOT NULL
  GROUP BY 1
),

capim_pos_by_clinic AS (
  -- Pode haver mais de 1 tipo por clínica; simplificar (1 tipo -> valor; >1 -> 'multi')
  SELECT
    clinic_id,
    CASE
      WHEN COUNT(DISTINCT anticipation_type) = 0 THEN NULL
      WHEN COUNT(DISTINCT anticipation_type) = 1 THEN MAX(anticipation_type)
      ELSE 'multi'
    END AS anticipation_type
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),

tag_dedup AS (
  SELECT
    t.*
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
  SELECT
    clinic_id,
    1::NUMBER AS tag_has_ever,
    MAX(settlement_date)::DATE AS tag_last_seen_settlement_date,
    MAX(due_date)::DATE AS tag_last_seen_due_date
  FROM tag_dedup
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),

tag_settled_in_month AS (
  SELECT
    t.clinic_id,
    1::NUMBER AS tag_has_settled_in_month
  FROM month_bounds m
  JOIN tag_dedup t
    ON t.settlement_date IS NOT NULL
   AND t.settlement_date::DATE BETWEEN m.month_start AND m.month_end
  WHERE t.status = 'settled'
    AND t.clinic_id IS NOT NULL
  GROUP BY 1
),

joined AS (
  SELECT
    m.month_start,
    m.month_end,
    p.clinic_id,
    COALESCE(te.tag_has_ever, 0) AS tag_has_ever,
    COALESCE(tsm.tag_has_settled_in_month, 0) AS tag_has_settled_in_month,
    te.tag_last_seen_settlement_date,
    te.tag_last_seen_due_date,
    cp.anticipation_type
  FROM month_bounds m
  JOIN payfac_active_month p
    ON 1=1
  LEFT JOIN tag_ever te
    ON te.clinic_id = p.clinic_id
  LEFT JOIN tag_settled_in_month tsm
    ON tsm.clinic_id = p.clinic_id
  LEFT JOIN capim_pos_by_clinic cp
    ON cp.clinic_id = p.clinic_id
)

SELECT
  clinic_id,
  month_start,
  month_end,
  tag_last_seen_settlement_date,
  tag_last_seen_due_date,
  anticipation_type,
  DATEDIFF('month', tag_last_seen_settlement_date, month_end)::NUMBER AS delta_months_last_settlement,
  DATEDIFF('month', tag_last_seen_due_date, month_end)::NUMBER AS delta_months_last_due
FROM joined
WHERE tag_has_ever = 1
  AND tag_has_settled_in_month = 0
;
"""


def _collapse_anticipation_types(df: pd.DataFrame, *, max_types: int = 4) -> tuple[pd.DataFrame, list[str]]:
    """
    Colapsa anticipation_type em:
      - top N tipos por volume
      - 'multi', 'desconhecido' (sempre preservados se existirem)
      - 'outros' para o resto
    """
    d = df.copy()
    d["anticipation_type"] = d["anticipation_type"].astype("string").fillna("desconhecido")
    d.loc[d["anticipation_type"].str.strip().isin(["", "<null>", "nan"]), "anticipation_type"] = "desconhecido"

    # Rotular de forma mais legível (sem inflar a legenda)
    pretty = {
        "automatic": "auto",
        "manual": "manual",
        "no_anticipation": "sem antecipação",
        "multi": "multi",
        "desconhecido": "desconhecido",
    }
    d["anticipation_type"] = d["anticipation_type"].map(lambda x: pretty.get(str(x), str(x)))

    # contagem por tipo
    counts = (
        d.groupby("anticipation_type", dropna=False)["clinic_id"]
        .nunique()
        .sort_values(ascending=False)
    )

    always_keep = [t for t in ["multi", "desconhecido"] if t in counts.index.tolist()]
    candidates = [t for t in counts.index.tolist() if t not in always_keep]
    top = candidates[:max_types]
    keep = set(top + always_keep)

    d["anticipation_type_slim"] = d["anticipation_type"].where(d["anticipation_type"].isin(keep), "outros")

    # ordem de legendas: top (em ordem), depois 'outros', depois always_keep
    order: list[str] = []
    order.extend(top)
    if "outros" in d["anticipation_type_slim"].unique().tolist():
        order.append("outros")
    for t in always_keep:
        if t not in order:
            order.append(t)
    return d, order


def main() -> None:
    """
    02c — TAG só fora do mês (Payfac ativa no mês corrente):
      Distribuição por buckets de defasagem (em meses), ancorando "último registro" por:
        - settlement_date (realizado/liquidado)
        - due_date (agenda/posição)
    """
    import argparse

    ap = argparse.ArgumentParser(description="02c: TAG só fora do mês — freshness (last settlement vs last due).")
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

    df = run_query(_build_sql())
    if df is None or df.empty:
        raise SystemExit("Query retornou vazio/None; não foi possível plotar (02c).")

    df.columns = [str(c).lower() for c in df.columns]
    df["delta_months_last_settlement"] = pd.to_numeric(df["delta_months_last_settlement"], errors="coerce")
    df["delta_months_last_due"] = pd.to_numeric(df["delta_months_last_due"], errors="coerce")

    df["bucket_settlement"] = _bucket_delta_months(df["delta_months_last_settlement"])
    df["bucket_due"] = _bucket_delta_months(df["delta_months_last_due"])

    n = int(df["clinic_id"].nunique())

    # Estratificação por tipo de antecipação
    df, type_order = _collapse_anticipation_types(df, max_types=3)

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

    fig, axes = plt.subplots(1, 2, figsize=(14, 6.8), sharey=True)
    # reservar espaço à direita para legenda (evitar sobreposição)
    fig.subplots_adjust(right=0.78, wspace=0.22, bottom=0.26, top=0.86)

    # Título menos técnico e mais direto (o "porquê" do gráfico)
    fig.suptitle(
        "TAG não aparece no mês (Payfac ativa): quão antigo é o último registro disponível? (por tipo de antecipação)",
        fontsize=16,
        y=0.96,
    )

    cats = df["bucket_settlement"].cat.categories.tolist()
    x = list(range(len(cats)))

    # Paleta de cores por tipo (consistente entre painéis)
    base_palette = sns.color_palette("Set2", n_colors=max(3, len(type_order)))
    color_map = {t: base_palette[i % len(base_palette)] for i, t in enumerate(type_order)}

    # Painel A: settlement_date (liquidação/realizado)
    ax = axes[0]
    g_set = (
        df.groupby(["bucket_settlement", "anticipation_type_slim"], observed=True)["clinic_id"]
        .nunique()
        .unstack("anticipation_type_slim")
        .reindex(cats)
        .fillna(0)
    )
    for t in type_order:
        if t not in g_set.columns:
            g_set[t] = 0
    g_set = g_set[type_order]

    bottom = [0.0] * len(cats)
    for t in type_order:
        vals = g_set[t].astype(float).tolist()
        ax.bar(x, vals, bottom=bottom, label=t, color=color_map[t], edgecolor="white")
        bottom = [b + v for b, v in zip(bottom, vals)]

    ax.set_xticks(x)
    ax.set_xticklabels(cats, rotation=15, ha="right")
    ax.tick_params(axis="x", labelsize=9)
    ax.set_ylabel("Clínicas distintas", fontsize=12, labelpad=12)
    ax.set_xlabel("Defasagem (Δ meses)", fontsize=12, labelpad=12)
    ax.set_title("Por liquidação (settlement_date)", fontsize=13, pad=10)
    totals_set = g_set.sum(axis=1).astype(int).tolist()
    ymax_set = max(1, max(totals_set)) if totals_set else 1
    for xi, tot in enumerate(totals_set):
        if tot > 0:
            ax.annotate(
                _fmt_int_ptbr(tot),
                xy=(xi, tot),
                xytext=(0, 3),
                textcoords="offset points",
                ha="center",
                va="bottom",
                fontsize=10.0,
                color="0.25",
            )
    ax.set_ylim(0, ymax_set * 1.35)

    # Painel B: due_date (agenda/posição)
    ax = axes[1]
    g_due = (
        df.groupby(["bucket_due", "anticipation_type_slim"], observed=True)["clinic_id"]
        .nunique()
        .unstack("anticipation_type_slim")
        .reindex(cats)
        .fillna(0)
    )
    for t in type_order:
        if t not in g_due.columns:
            g_due[t] = 0
    g_due = g_due[type_order]

    bottom = [0.0] * len(cats)
    for t in type_order:
        vals = g_due[t].astype(float).tolist()
        ax.bar(x, vals, bottom=bottom, label=t, color=color_map[t], edgecolor="white")
        bottom = [b + v for b, v in zip(bottom, vals)]

    ax.set_xticks(x)
    ax.set_xticklabels(cats, rotation=15, ha="right")
    ax.tick_params(axis="x", labelsize=9)
    ax.set_xlabel("Defasagem (Δ meses)", fontsize=12, labelpad=12)
    ax.set_title("Por vencimento (due_date)", fontsize=13, pad=10)
    totals_due = g_due.sum(axis=1).astype(int).tolist()
    ymax_due = max(1, max(totals_due)) if totals_due else 1
    for xi, tot in enumerate(totals_due):
        if tot > 0:
            ax.annotate(
                _fmt_int_ptbr(tot),
                xy=(xi, tot),
                xytext=(0, 3),
                textcoords="offset points",
                ha="center",
                va="bottom",
                fontsize=10.0,
                color="0.25",
            )
    ax.set_ylim(0, ymax_due * 1.35)

    # Legenda fora (à direita), para evitar sobreposição com títulos/barras
    handles, labels = axes[0].get_legend_handles_labels()
    fig.legend(
        handles,
        labels,
        loc="upper left",
        bbox_to_anchor=(0.80, 0.86),
        frameon=False,
        fontsize=10.5,
        title="Tipo de antecipação",
        title_fontsize=11,
    )

    # Rodapé curto
    try:
        month_start = pd.to_datetime(df["month_start"].max()).date().isoformat()
        month_end = pd.to_datetime(df["month_end"].max()).date().isoformat()
    except Exception:
        month_start, month_end = "", ""
    fig.text(
        0.01,
        0.03,
        " | ".join(
            [
                f"Mês: {month_start} → {month_end} (parcial)",
                f"Universo: Payfac ativa no mês + TAG só fora (n={_fmt_int_ptbr(n)})",
                "Δ meses = DATEDIFF('month', último registro, fim do mês)",
            ]
        ),
        ha="left",
        va="bottom",
        fontsize=10,
        color="0.35",
    )

    out_dir = resolve_out_dir(root=ROOT, out_dir=str(args.out_dir), default_rel="eda/tag_payfac_pos/plots")
    out_dir.mkdir(parents=True, exist_ok=True)
    out_path = out_dir / "02c__tag_only_outside__freshness__last_settlement_vs_last_due.png"
    fig.savefig(out_path, dpi=220, bbox_inches="tight")
    plt.close(fig)

    print(f"Saved: {out_path}")


if __name__ == "__main__":
    main()

