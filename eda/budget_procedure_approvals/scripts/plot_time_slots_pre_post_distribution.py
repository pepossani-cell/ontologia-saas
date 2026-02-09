"""Grafico: distribuicao de agendas por clinica-paciente (pre vs post)."""

from pathlib import Path
import re
import sys

import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[4]
BASE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from src.utils.snowflake_connection import run_query


def extract_sql_block(file_path: Path, marker: str) -> str:
    text = file_path.read_text(encoding="utf-8")
    pattern = rf"-- {marker}[\s\S]*?-- END_{marker.split('BEGIN_')[-1]}"
    match = re.search(pattern, text)
    if not match:
        raise ValueError(f"Bloco {marker} nao encontrado em {file_path}")
    block = match.group(0)
    sql = block[block.index("WITH params AS") :]
    sql = re.sub(r"/\*.*?\*/", "", sql, flags=re.S)
    sql = re.sub(r"--.*", "", sql)
    return sql.strip()


def main() -> None:
    scratchpad = BASE / "scratchpad.sql"
    sql = extract_sql_block(
        scratchpad, "BEGIN_EDA_BUDGETS_TIME_SLOTS_PRE_POST_PLOT"
    )

    df = run_query(sql)
    if df is None or df.empty:
        print("Nenhum dado retornado.")
        return

    df["budget_status_group"] = df["BUDGET_STATUS_GROUP"].astype("string")
    df["period_bucket"] = df["PERIOD_BUCKET"].astype("string")
    df["is_imported"] = df["IS_IMPORTED"].astype("bool")
    df["time_slots_cnt"] = pd.to_numeric(df["TIME_SLOTS_CNT"], errors="coerce").fillna(0)

    cohort_order = ["aprovado", "nao_aprovado"]
    period_order = ["pre", "post"]

    df = df[df["is_imported"] == False]
    if df.empty:
        print("Sem dados naturais.")
        return

    data = []
    positions = []
    labels = []
    pos = 0
    for cohort in cohort_order:
        for period in period_order:
            vals = df[
                (df["budget_status_group"] == cohort)
                & (df["period_bucket"] == period)
            ]["time_slots_cnt"].values
            data.append(vals if len(vals) else np.array([0]))
            positions.append(pos)
            labels.append(f"{cohort}-{period}")
            pos += 1
        pos += 1

    fig, ax = plt.subplots(1, 1, figsize=(10, 5))
    ax.boxplot(
        data,
        positions=positions,
        widths=0.6,
        showfliers=False,
        medianprops={"color": "#2c3e50", "linewidth": 1.5},
    )

    # Rótulos: mediana e N por boxplot
    for idx, vals in enumerate(data):
        vals = np.asarray(vals)
        if len(vals) == 0:
            continue
        median = np.median(vals)
        n = len(vals)
        y_pos = np.quantile(vals, 0.95) if len(vals) > 1 else vals[0]
        ax.text(
            positions[idx],
            y_pos,
            f"med {median:.0f}\nN {n}",
            ha="center",
            va="bottom",
            fontsize=8,
            color="#2c3e50",
        )

    ax.set_xticks(positions)
    ax.set_xticklabels(labels, rotation=20, ha="right")
    ax.set_ylabel("Time slots por clinica-paciente (escala log)")
    ax.set_yscale("log")
    ax.grid(axis="y", alpha=0.3, linestyle="--", which="both")
    ax.set_title("Somente naturais (<=25 slots/dia)", fontsize=11, fontweight="bold")

    fig.suptitle(
        "Distribuicao de Agendas por Clinica-Paciente (Naturais)\n"
        "Pre vs Pos Budget (Aprovado vs Nao aprovado)",
        fontsize=12,
        fontweight="bold",
        y=0.98,
    )
    fig.tight_layout(rect=[0, 0.04, 1, 0.92])

    output_file = BASE / "plots" / "time_slots_pre_post_distribution.png"
    plt.savefig(output_file, dpi=300, bbox_inches="tight")
    plt.close()
    print(f"Grafico salvo em: {output_file}")


if __name__ == "__main__":
    main()
