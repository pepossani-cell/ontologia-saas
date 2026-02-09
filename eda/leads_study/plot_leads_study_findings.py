from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import re
import sys

import matplotlib.dates as mdates
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd


ROOT = Path(__file__).resolve().parents[2]  # repo root (ontologia-cf)
BASE = Path(__file__).resolve().parent       # eda/leads_study
PLOTS_DIR = BASE / "plots"
SCRATCHPAD = BASE / "scratchpad.sql"

sys.path.insert(0, str(ROOT))
from src.utils.snowflake_connection import run_query


@dataclass(frozen=True)
class PlotPaths:
    v1: Path = PLOTS_DIR / "01__leads_v1_monthly.png"
    v2: Path = PLOTS_DIR / "02__patients_to_appointment_v2.png"
    v2b: Path = PLOTS_DIR / "03__patients_to_appointment_by_channel_v2b.png"
    v3: Path = PLOTS_DIR / "04__organic_only_v3.png"


def _extract_sql_block(begin_marker: str) -> str:
    text = SCRATCHPAD.read_text(encoding="utf-8")
    end_marker = "-- END_" + begin_marker.split("BEGIN_")[-1]
    pattern = rf"-- {re.escape(begin_marker)}[\s\S]*?{re.escape(end_marker)}"
    m = re.search(pattern, text)
    if not m:
        raise ValueError(f"Bloco {begin_marker} não encontrado em {SCRATCHPAD}")
    block = m.group(0)
    start = block.index("WITH params AS")
    sql = block[start : block.rindex(end_marker)].strip()
    return sql


def _run(begin_marker: str) -> pd.DataFrame:
    df = run_query(_extract_sql_block(begin_marker))
    if df is None or df.empty:
        raise RuntimeError(f"Query {begin_marker} retornou vazio.")
    df.columns = [str(c).strip().lower() for c in df.columns]
    return df


def _format_month_axis(ax) -> None:
    ax.xaxis.set_major_locator(mdates.MonthLocator(interval=3))
    ax.xaxis.set_major_formatter(mdates.DateFormatter("%Y-%m"))
    ax.tick_params(axis="x", rotation=45, labelsize=8)


def _to_month(series: pd.Series) -> pd.Series:
    return pd.to_datetime(series).dt.to_period("M").dt.to_timestamp()


def plot_v1(paths: PlotPaths) -> None:
    df = _run("BEGIN_EDA_LEADS_STUDY_V1")
    df = df[df["section"] == "monthly"].copy()
    df["lead_month"] = _to_month(df["lead_month"])
    df = df.sort_values("lead_month")

    for c in [
        "leads",
        "clinics",
        "pct_patient_created_via_agenda",
        "pct_proc_conv_30d",
        "pct_proc_conv_90d",
        "pct_budget_conv_30d",
        "pct_budget_conv_90d",
        "pct_finished_budget_conv_30d",
        "pct_finished_budget_conv_90d",
    ]:
        df[c] = pd.to_numeric(df[c], errors="coerce")

    fig, axes = plt.subplots(2, 1, figsize=(12, 7), sharex=True, constrained_layout=True)

    ax = axes[0]
    ax.bar(df["lead_month"], df["leads"] / 1000.0, color="#4C78A8", alpha=0.35, label="Leads (mil)")
    ax.set_ylabel("Leads (mil)")
    ax2 = ax.twinx()
    ax2.plot(df["lead_month"], df["clinics"], color="#54A24B", linewidth=2.0, label="Clínicas")
    ax2.set_ylabel("Clínicas")
    ax.set_title("v1 — Lead = 1º appointment natural (não importado) por clínica-paciente", fontsize=11, fontweight="bold")
    ax.grid(axis="y", alpha=0.25, linestyle="--")

    ax = axes[1]
    ax.plot(df["lead_month"], df["pct_proc_conv_30d"], color="#F58518", linewidth=2.0, label="Procedure 30d")
    ax.plot(df["lead_month"], df["pct_proc_conv_90d"], color="#F58518", linewidth=1.5, linestyle="--", label="Procedure 90d")
    ax.plot(df["lead_month"], df["pct_budget_conv_30d"], color="#B279A2", linewidth=2.0, label="Budget criado 30d")
    ax.plot(df["lead_month"], df["pct_budget_conv_90d"], color="#B279A2", linewidth=1.5, linestyle="--", label="Budget criado 90d")
    ax.plot(df["lead_month"], df["pct_finished_budget_conv_30d"], color="#E45756", linewidth=2.0, label="Budget finished 30d (proxy)")
    ax.plot(df["lead_month"], df["pct_finished_budget_conv_90d"], color="#E45756", linewidth=1.5, linestyle="--", label="Budget finished 90d (proxy)")
    ax.set_ylabel("Conversão (%)")
    ax.set_ylim(0, max(35, float(np.nanmax(df[["pct_proc_conv_90d"]].values)) + 2))
    ax.grid(axis="y", alpha=0.25, linestyle="--")
    ax.legend(ncol=3, fontsize=8, loc="upper left")
    _format_month_axis(ax)

    fig.suptitle(
        "Leads (v1): volume e conversão para tratamento/negociação\n"
        "Observação: meses recentes sofrem right-censoring (janelas longas ainda incompletas)",
        fontsize=12,
        y=1.02,
    )

    PLOTS_DIR.mkdir(parents=True, exist_ok=True)
    fig.savefig(paths.v1, dpi=160)
    plt.close(fig)


def plot_v2(paths: PlotPaths) -> None:
    df = _run("BEGIN_EDA_LEADS_STUDY_V2_PATIENT_CREATED_TO_APPOINTMENT")
    df["month"] = _to_month(df["month"])
    df = df.sort_values("month")

    for c in [
        "patients_created",
        "clinics",
        "pct_patient_to_appt_7d",
        "pct_patient_to_appt_14d",
        "pct_patient_to_appt_30d",
        "p50_days_to_first_appt",
        "p90_days_to_first_appt",
        "pct_patient_created_via_agenda",
    ]:
        df[c] = pd.to_numeric(df[c], errors="coerce")

    fig, ax = plt.subplots(1, 1, figsize=(12, 5), constrained_layout=True)
    ax.bar(df["month"], df["patients_created"] / 1000.0, color="#4C78A8", alpha=0.25, label="Pacientes criados (mil)")
    ax.set_ylabel("Pacientes criados (mil)")
    ax2 = ax.twinx()
    ax2.plot(df["month"], df["pct_patient_to_appt_7d"], color="#F58518", linewidth=1.8, label="Conv 7d")
    ax2.plot(df["month"], df["pct_patient_to_appt_14d"], color="#B279A2", linewidth=1.8, label="Conv 14d")
    ax2.plot(df["month"], df["pct_patient_to_appt_30d"], color="#E45756", linewidth=2.2, label="Conv 30d")
    ax2.set_ylabel("Conversão para 1º appointment natural (%)")
    ax2.set_ylim(0, 100)
    ax.grid(axis="y", alpha=0.25, linestyle="--")
    _format_month_axis(ax)
    ax.set_title(
        "v2 — Captação: paciente criado → 1º appointment natural (não importado)\n"
        "Leitura: mede “cadastros/propostas” que viram agenda em 7/14/30 dias",
        fontsize=11,
        fontweight="bold",
    )
    lines, labels = [], []
    for a in (ax, ax2):
        l, lab = a.get_legend_handles_labels()
        lines += l
        labels += lab
    ax2.legend(lines, labels, ncol=4, fontsize=8, loc="upper left")

    PLOTS_DIR.mkdir(parents=True, exist_ok=True)
    fig.savefig(paths.v2, dpi=160)
    plt.close(fig)


def plot_v2b(paths: PlotPaths) -> None:
    df = _run("BEGIN_EDA_LEADS_STUDY_V2_BREAKDOWN_BY_CREATION_CHANNEL")
    df["month"] = _to_month(df["month"])
    df = df.sort_values(["month", "patients_created"], ascending=[True, False])

    for c in ["patients_created", "clinics", "pct_patient_to_appt_30d"]:
        df[c] = pd.to_numeric(df[c], errors="coerce")

    # focus channels
    keep = {"agenda", "patients_module", "import"}
    df["channel_bucket"] = df["patient_creation_channel"].where(
        df["patient_creation_channel"].isin(keep), "other"
    )

    pivot_vol = (
        df.pivot_table(index="month", columns="channel_bucket", values="patients_created", aggfunc="sum")
        .fillna(0)
        .sort_index()
    )
    pivot_conv30 = (
        df[df["channel_bucket"].isin(keep)]
        .pivot_table(index="month", columns="channel_bucket", values="pct_patient_to_appt_30d", aggfunc="mean")
        .sort_index()
    )

    fig, axes = plt.subplots(2, 1, figsize=(12, 7), sharex=True, constrained_layout=True)

    ax = axes[0]
    bottoms = np.zeros(len(pivot_vol))
    colors = {"import": "#9D755D", "agenda": "#54A24B", "patients_module": "#4C78A8", "other": "#BAB0AC"}
    for ch in ["import", "patients_module", "agenda", "other"]:
        if ch not in pivot_vol.columns:
            continue
        ax.bar(
            pivot_vol.index,
            pivot_vol[ch] / 1000.0,
            bottom=bottoms / 1000.0,
            color=colors.get(ch, "#999999"),
            alpha=0.6,
            label=f"{ch} (mil)",
        )
        bottoms += pivot_vol[ch].to_numpy()
    ax.set_ylabel("Pacientes criados (mil)")
    ax.grid(axis="y", alpha=0.25, linestyle="--")
    ax.set_title(
        "v2b — Canal de criação do paciente muda completamente a leitura de “captação→agenda”",
        fontsize=11,
        fontweight="bold",
    )
    ax.legend(ncol=4, fontsize=8, loc="upper left")

    ax = axes[1]
    for ch in ["agenda", "patients_module", "import"]:
        if ch in pivot_conv30.columns:
            ax.plot(pivot_conv30.index, pivot_conv30[ch], linewidth=2.2, label=f"{ch} (conv 30d)")
    ax.set_ylabel("Conv 30d (%)")
    ax.set_ylim(0, 100)
    ax.grid(axis="y", alpha=0.25, linestyle="--")
    ax.legend(ncol=3, fontsize=8, loc="upper left")
    _format_month_axis(ax)

    fig.suptitle(
        "Pacientes criados → 1º appointment natural (30d), por canal\n"
        "Mensagem: `import` (csv) não representa captação orgânica; reporte `agenda` vs `patients_module` separado",
        fontsize=12,
        y=1.02,
    )

    PLOTS_DIR.mkdir(parents=True, exist_ok=True)
    fig.savefig(paths.v2b, dpi=160)
    plt.close(fig)


def plot_v3(paths: PlotPaths) -> None:
    df = _run("BEGIN_EDA_LEADS_STUDY_V3_ORGANIC_ONLY_PATIENTS_TO_APPOINTMENT")
    df["month"] = _to_month(df["month"])
    df = df.sort_values(["month", "patients_created"], ascending=[True, False])

    for c in [
        "patients_created",
        "patients_created_organic",
        "pct_non_organic_filtered_out",
        "pct_org_patient_to_appt_30d",
    ]:
        df[c] = pd.to_numeric(df[c], errors="coerce")

    # overall (weighted by organic patients) per month
    g = df.groupby("month", as_index=False).agg(
        patients_created=("patients_created", "sum"),
        patients_created_organic=("patients_created_organic", "sum"),
    )
    # weighted avg conv
    conv = (
        df.assign(w=df["patients_created_organic"].clip(lower=0))
        .groupby("month", as_index=False)
        .apply(
            lambda x: pd.Series(
                {
                    "pct_org_patient_to_appt_30d": float((x["pct_org_patient_to_appt_30d"] * x["w"]).sum() / x["w"].sum())
                    if float(x["w"].sum()) > 0
                    else np.nan,
                    "pct_non_organic_filtered_out": float(
                        100
                        * (x["patients_created"].sum() - x["patients_created_organic"].sum())
                        / x["patients_created"].sum()
                    )
                    if float(x["patients_created"].sum()) > 0
                    else np.nan,
                }
            )
        )
        .reset_index(drop=True)
    )
    overall = g.merge(conv, on="month", how="left").sort_values("month")

    fig, axes = plt.subplots(2, 1, figsize=(12, 7), sharex=True, constrained_layout=True)

    ax = axes[0]
    ax.bar(
        overall["month"],
        overall["patients_created"] / 1000.0,
        color="#BAB0AC",
        alpha=0.35,
        label="Pacientes criados (mil) — bruto",
    )
    ax.bar(
        overall["month"],
        overall["patients_created_organic"] / 1000.0,
        color="#4C78A8",
        alpha=0.55,
        label="Pacientes criados (mil) — orgânico",
    )
    ax.set_ylabel("Pacientes (mil)")
    ax.grid(axis="y", alpha=0.25, linestyle="--")
    ax.set_title(
        "v3 — Orgânico-only: exclui import/migração (canal + spikes + janela de migração)",
        fontsize=11,
        fontweight="bold",
    )
    ax.legend(ncol=2, fontsize=8, loc="upper left")

    ax = axes[1]
    ax.plot(
        overall["month"],
        overall["pct_org_patient_to_appt_30d"],
        color="#F58518",
        linewidth=2.2,
        label="Conversão orgânica 30d (paciente → appointment)",
    )
    ax.set_ylabel("Conv orgânica 30d (%)")
    ax.set_ylim(0, 100)
    ax2 = ax.twinx()
    ax2.plot(
        overall["month"],
        overall["pct_non_organic_filtered_out"],
        color="#E45756",
        linewidth=1.8,
        linestyle="--",
        label="% filtrado (não-orgânico)",
    )
    ax2.set_ylabel("% filtrado")
    ax2.set_ylim(0, 100)
    ax.grid(axis="y", alpha=0.25, linestyle="--")

    lines, labels = [], []
    for a in (ax, ax2):
        l, lab = a.get_legend_handles_labels()
        lines += l
        labels += lab
    ax2.legend(lines, labels, ncol=2, fontsize=8, loc="upper left")
    _format_month_axis(ax)

    fig.suptitle(
        "Captação orgânica: separar criação via agenda vs cadastro e remover migração\n"
        "Atenção: a fração filtrada varia por mês e impacta leituras de taxa de conversão",
        fontsize=12,
        y=1.02,
    )

    PLOTS_DIR.mkdir(parents=True, exist_ok=True)
    fig.savefig(paths.v3, dpi=160)
    plt.close(fig)


def main() -> None:
    PLOTS_DIR.mkdir(parents=True, exist_ok=True)
    paths = PlotPaths()
    plot_v1(paths)
    plot_v2(paths)
    plot_v2b(paths)
    plot_v3(paths)
    print("Saved plots:")
    for p in (paths.v1, paths.v2, paths.v2b, paths.v3):
        print(f"- {p}")


if __name__ == "__main__":
    main()

