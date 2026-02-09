from __future__ import annotations

"""
Runner para executar um arquivo .sql no Snowflake e (opcionalmente) salvar CSV.

Motivação:
- Evitar `python -c` no PowerShell/Windows.
- Facilitar rodar queries BI-safe em `queries/studies/` e `queries/audit/`.

Uso:
  python -m src.cli.run_sql_file --sql-file queries/studies/foo.sql
  python -m src.cli.run_sql_file --sql-file ... --out-csv "@temp"
  python -m src.cli.run_sql_file --sql-file ... --report section_counts,class_map
"""

import argparse
from datetime import datetime
from pathlib import Path
import tempfile
from typing import Iterable

import pandas as pd

from src.utils.snowflake_connection import run_query


def _resolve_out_csv(out_csv: str, *, tag: str) -> Path:
    raw = out_csv.strip()
    if raw == "@temp":
        ts = datetime.now().strftime("%Y%m%d_%H%M%S")
        fname = f"{tag}__{ts}.csv"
        return Path(tempfile.gettempdir()) / "ontologia-cf" / "outputs" / fname

    prefix = "@temp/"
    if raw.startswith(prefix):
        rel = raw[len(prefix) :]
        return Path(tempfile.gettempdir()) / "ontologia-cf" / rel

    return Path(raw)


def _pick_single_statement(sql: str) -> str:
    """
    O connector usado em `run_query` espera 1 statement.
    Algumas queries no repo podem ter sido coladas múltiplas vezes (vários ';').
    Estratégia preferida: se houver múltiplos blocos `WITH params AS`, executar o último bloco.
    (Evita quebrar em ';' que pode aparecer dentro de comentários/strings.)
    """
    raw = sql.lstrip("\ufeff\ufffd \t\r\n")
    low = raw.lower()
    needle = "with params as"
    if low.count(needle) >= 2:
        idx = low.rfind(needle)
        raw = raw[idx:]
    return raw.strip() + "\n"


def _col(df: pd.DataFrame, *candidates: str) -> str | None:
    cols = {c.lower(): c for c in df.columns}
    for cand in candidates:
        if cand.lower() in cols:
            return cols[cand.lower()]
    return None


def _safe_cols(df: pd.DataFrame, cols: Iterable[str]) -> list[str]:
    present: list[str] = []
    for c in cols:
        real = _col(df, c)
        if real:
            present.append(real)
    return present


def _print_section_counts(df: pd.DataFrame) -> None:
    section_col = _col(df, "SECTION", "section")
    if not section_col:
        print("[info] sem coluna section; não dá para sumarizar por seção.")
        return
    counts = df.groupby(section_col).size().sort_values(ascending=False)
    print("sections:")
    print(counts.to_string())


def _print_class_map(df: pd.DataFrame, *, top_n: int) -> None:
    section_col = _col(df, "SECTION", "section")
    if not section_col:
        return

    view = df[df[section_col] == "class_map"].copy()
    if view.empty:
        print("[info] section=class_map não retornou linhas.")
        return

    desired = [
        "section",
        "anchor_month",
        "axis",
        "bucket",
        "clinics",
        "pct_of_payfac_active",
        "pct_saas_alive",
        "pct_has_finreg_pos",
        "pct_has_pos_registry_non_capim_active",
        "pct_has_pos_registry_non_capim_active_ge2",
        "pct_has_pos_registry_non_capim_multi_source_active",
    ]
    cols = _safe_cols(view, desired)
    if not cols:
        return

    axis_col = _col(view, "axis")
    clinics_col = _col(view, "clinics")
    if axis_col and clinics_col:
        view = view.sort_values([axis_col, clinics_col], ascending=[True, False])
    view = view[cols].head(top_n)

    print("class_map (top):")
    print(view.to_string(index=False))


def _print_report(df: pd.DataFrame, *, report: str, top_n: int) -> None:
    items = [x.strip() for x in report.split(",") if x.strip()]
    for it in items:
        if it == "section_counts":
            _print_section_counts(df)
            print("")
        elif it == "class_map":
            _print_class_map(df, top_n=top_n)
            print("")
        else:
            print(f"[warn] item de report desconhecido: {it}")


def main() -> None:
    ap = argparse.ArgumentParser(description="Executa um arquivo .sql no Snowflake (opcionalmente salva CSV).")
    ap.add_argument("--sql-file", required=True, help="Caminho do arquivo .sql (relativo ou absoluto).")
    ap.add_argument(
        "--out-csv",
        default=None,
        help=(
            "Se definido, escreve o resultset em CSV neste caminho. "
            "Atalhos: '@temp' (pasta temporária do sistema) ou '@temp/<path>'."
        ),
    )
    ap.add_argument("--report", default="section_counts,class_map", help="Itens do report separados por vírgula.")
    ap.add_argument("--top-n", type=int, default=30, help="Top N linhas para tabelas do report.")
    args = ap.parse_args()

    sql_path = Path(args.sql_file)
    if not sql_path.is_absolute():
        sql_path = Path.cwd() / sql_path
    raw_sql = sql_path.read_text(encoding="utf-8").strip() + "\n"
    sql = _pick_single_statement(raw_sql)

    df = run_query(sql)
    if df is None:
        raise SystemExit("Falha ao executar query (run_query retornou None).")

    print(f"rows={len(df)} cols={len(df.columns)}")
    print("")
    _print_report(df, report=args.report, top_n=args.top_n)

    if args.out_csv:
        tag = sql_path.stem
        out_path = _resolve_out_csv(args.out_csv, tag=tag)
        out_path.parent.mkdir(parents=True, exist_ok=True)
        df.to_csv(out_path, index=False, encoding="utf-8")
        print(f"[ok] wrote CSV: {out_path}")


if __name__ == "__main__":
    main()

