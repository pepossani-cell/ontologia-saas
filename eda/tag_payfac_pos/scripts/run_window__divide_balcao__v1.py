from __future__ import annotations

from pathlib import Path
import sys

import pandas as pd


ROOT = Path(__file__).resolve().parents[3]  # repo root (ontologia-cf)
sys.path.insert(0, str(ROOT))

from src.utils.snowflake_connection import run_query  # noqa: E402
from eda.tag_payfac_pos.scripts.out_paths import resolve_out_dir  # noqa: E402


def _read_sql(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8").strip()


def _lower_cols(df: pd.DataFrame) -> pd.DataFrame:
    df = df.copy()
    df.columns = [str(c).lower() for c in df.columns]
    return df


def _print_counts_by_window(df: pd.DataFrame, col: str) -> None:
    if "window_days" not in df.columns or col not in df.columns:
        return
    s = df.groupby("window_days")[col].sum()
    print(f"\n{col} (sum) por window_days:")
    print(s.to_string())


def main() -> None:
    import argparse

    ap = argparse.ArgumentParser(description="Run janela móvel (7d/15d/30d) para divide_balcao (wide + long mixes).")
    ap.add_argument(
        "--saas-min-tx-per-source",
        type=int,
        default=3,
        help="K: mínimo de remote_transactions approved por POS source para contar a source como ativa (default: 3). Use 1 para 'sem threshold'.",
    )
    ap.add_argument(
        "--out-dir",
        type=str,
        default="@temp",
        help=(
            "Diretório para escrever CSVs. "
            "Use \"@temp\" (default) para pasta temporária do sistema, "
            "ou um caminho (relativo ao repo ou absoluto)."
        ),
    )
    args = ap.parse_args()

    k = int(args.saas_min_tx_per_source)

    # 1) Wide summary
    sql_wide = _read_sql("eda/tag_payfac_pos/sql/window__divide_balcao__wide_summary__v1.sql").replace(
        "<<SAAS_MIN_TX_PER_SOURCE>>", str(k)
    )
    dfw = run_query(sql_wide)
    if dfw is None:
        raise SystemExit("run_query returned None (wide summary failed).")
    if dfw.empty:
        raise SystemExit("Wide summary returned empty result.")

    dfw = _lower_cols(dfw)

    out_dir = resolve_out_dir(root=ROOT, out_dir=str(args.out_dir), default_rel="eda/tag_payfac_pos/outputs")
    out_dir.mkdir(parents=True, exist_ok=True)

    suffix = f"_k{k}"
    out_wide = out_dir / f"window__divide_balcao__wide_summary__v1{suffix}.csv"
    dfw.to_csv(out_wide, index=False, encoding="utf-8")

    print("=== wide_summary ===")
    print(f"rows: {len(dfw):,}")
    if "window_days" in dfw.columns:
        print("rows por window_days:")
        print(dfw["window_days"].value_counts(dropna=False).sort_index().to_string())

    # Sanity: contagens por janela
    for col in [
        "payfac_active_window",
        "tag_has_settled_in_window",
        "saas_has_multi_source_window",
        "saas_alive_window",
    ]:
        if col in dfw.columns:
            # boolean pode vir como 0/1 dependendo do connector
            dfw[col] = dfw[col].astype(bool)
            _print_counts_by_window(dfw, col)

    # Totais de intensidade (SaaS operacional)
    for col in [
        "saas_time_slots_appointments_cnt_window",
        "saas_patients_created_cnt_window",
        "saas_patients_created_import_cnt_window",
    ]:
        _print_counts_by_window(dfw, col)

    # POS registry (cadastro) — capacidade instalada
    for col in [
        "pos_registry_has_multi_source_active",
        "pos_registry_has_non_capim_active",
    ]:
        if col in dfw.columns:
            dfw[col] = dfw[col].astype(bool)
            _print_counts_by_window(dfw, col)

    for col in [
        "pos_registry_active_cnt",
        "pos_registry_active_cnt_non_capim",
        "pos_created_cnt_window",
        "pos_created_cnt_window_non_capim",
    ]:
        _print_counts_by_window(dfw, col)

    # Segmentação vínculo vs atividade
    if {"has_capim_pos_snapshot", "payfac_active_window", "window_days"}.issubset(dfw.columns):
        seg = (
            dfw.groupby(["window_days", "has_capim_pos_snapshot", "payfac_active_window"])["clinic_id"]
            .nunique()
            .rename("n_clinics")
            .reset_index()
            .sort_values(["window_days", "has_capim_pos_snapshot", "payfac_active_window"], ascending=[True, False, False])
        )
        print("\nclinics (distinct) por window_days × has_capim_pos_snapshot × payfac_active_window:")
        print(seg.to_string(index=False))

    # Top exemplos de "como divide" (TAG)
    cols_show = [
        "clinic_id",
        "window_days",
        "has_capim_pos_snapshot",
        "payfac_active_window",
        "tag_has_settled_in_window",
        "tag_settled_pct_other",
        "tag_settled_n_other_debtors",
        "tag_top_other_debtor_1_name",
        "tag_top_other_debtor_1_pct_within_other",
        "saas_has_multi_source_window",
        "saas_distinct_pos_sources_window",
        "saas_top_source_1",
        "saas_top_source_1_pct_tx",
    ]
    cols_show = [c for c in cols_show if c in dfw.columns]

    if "tag_settled_pct_other" in dfw.columns and "window_days" in dfw.columns:
        dfw["tag_settled_pct_other"] = pd.to_numeric(dfw["tag_settled_pct_other"], errors="coerce")
        top = (
            dfw[dfw["tag_settled_pct_other"].notna()]
            .sort_values(["window_days", "tag_settled_pct_other"], ascending=[True, False])
            .groupby("window_days")
            .head(10)
        )
        print("\nTop 10 por window_days (tag_settled_pct_other):")
        print(top[cols_show].to_string(index=False))

    print(f"\nSaved: {out_wide}")

    # 2) TAG debtor mix (long)
    sql_tag_mix = _read_sql("eda/tag_payfac_pos/sql/window__tag_debtor_mix__v1.sql")
    dft = run_query(sql_tag_mix)
    if dft is None:
        raise SystemExit("run_query returned None (tag_debtor_mix failed).")
    dft = _lower_cols(dft)
    out_tag = out_dir / f"window__tag_debtor_mix__v1{suffix}.csv"
    dft.to_csv(out_tag, index=False, encoding="utf-8")
    print("\n=== tag_debtor_mix ===")
    print(f"rows: {len(dft):,}")
    if "window_days" in dft.columns:
        print("rows por window_days:")
        print(dft["window_days"].value_counts(dropna=False).sort_index().to_string())
    print(f"Saved: {out_tag}")

    # 3) SaaS pos source mix (long)
    sql_saas_mix = _read_sql("eda/tag_payfac_pos/sql/window__saas_pos_source_mix__v1.sql").replace(
        "<<SAAS_MIN_TX_PER_SOURCE>>", str(k)
    )
    dfs = run_query(sql_saas_mix)
    if dfs is None:
        raise SystemExit("run_query returned None (saas_pos_source_mix failed).")
    dfs = _lower_cols(dfs)
    out_saas = out_dir / f"window__saas_pos_source_mix__v1{suffix}.csv"
    dfs.to_csv(out_saas, index=False, encoding="utf-8")
    print("\n=== saas_pos_source_mix ===")
    print(f"rows: {len(dfs):,}")
    if "window_days" in dfs.columns:
        print("rows por window_days:")
        print(dfs["window_days"].value_counts(dropna=False).sort_index().to_string())
    print(f"Saved: {out_saas}")


if __name__ == "__main__":
    main()

