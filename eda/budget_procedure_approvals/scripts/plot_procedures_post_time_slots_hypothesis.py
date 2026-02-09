"""Grafico: procedures aprovados vs agendas pos (hipotese)."""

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
        scratchpad, "BEGIN_EDA_BUDGETS_PROCEDURES_POST_TIME_SLOTS"
    )

    df = run_query(sql)
    if df is None or df.empty:
        print("Nenhum dado retornado.")
        return

    df["budget_status_group"] = df["BUDGET_STATUS_GROUP"].astype("string")
    df["procedures_bin"] = df["PROCEDURES_BIN"].astype("string")
    df["clinic_patients"] = pd.to_numeric(df["CLINIC_PATIENTS"], errors="coerce").fillna(0)
    df["p50_post_time_slots"] = pd.to_numeric(df["P50_POST_TIME_SLOTS"], errors="coerce").fillna(0)
    df["p90_post_time_slots"] = pd.to_numeric(df["P90_POST_TIME_SLOTS"], errors="coerce").fillna(0)

    bin_order = ["1", "2", "3", "4+"]
    df = df[df["procedures_bin"].isin(bin_order)]
    df["procedures_bin"] = pd.Categorical(df["procedures_bin"], bin_order, ordered=True)
    df = df.sort_values(["budget_status_group", "procedures_bin"])

    fig, axes = plt.subplots(1, 2, figsize=(12, 5), sharey=False)
    metrics = [("p50_post_time_slots", "p50"), ("p90_post_time_slots", "p90")]
    colors = {"aprovado": "#2ecc71", "nao_aprovado": "#e67e22"}

    for ax, (metric, label) in zip(axes, metrics):
        for status in ["aprovado", "nao_aprovado"]:
            sub = df[df["budget_status_group"] == status]
            ax.plot(
                sub["procedures_bin"].astype(str),
                sub[metric],
                marker="o",
                linewidth=2,
                label=status,
                color=colors[status],
            )

            if metric == "p50_post_time_slots":
                for _, row in sub.iterrows():
                    ax.text(
                        row["procedures_bin"],
                        row[metric],
                        f"N {int(row['clinic_patients'])}",
                        fontsize=8,
                        ha="center",
                        va="bottom",
                        color=colors[status],
                    )

        ax.set_title(f"{label} de agendas pós", fontsize=11, fontweight="bold")
        ax.set_xlabel("Procedures aprovados (bins)")
        ax.set_ylabel("Time slots pós (por clinica-paciente)")
        ax.grid(axis="y", alpha=0.3, linestyle="--")

    fig.suptitle(
        "Hipotese: mais procedures aprovados -> mais agendas pos\n"
        "Comparacao aprovado vs nao aprovado (somente naturais)",
        fontsize=12,
        fontweight="bold",
        y=0.98,
    )
    fig.legend(loc="lower center", ncol=2, frameon=False, bbox_to_anchor=(0.5, -0.02))
    fig.tight_layout(rect=[0, 0.06, 1, 0.92])

    output_file = BASE / "plots" / "procedures_post_time_slots_hypothesis.png"
    plt.savefig(output_file, dpi=300, bbox_inches="tight")
    plt.close()
    print(f"Grafico salvo em: {output_file}")


if __name__ == "__main__":
    main()
