from __future__ import annotations

"""
Runner “único” para executar blocos de um `scratchpad.sql` no Snowflake.

Por quê existe:
- Evita `python -c` (quoting frágil no PowerShell/Windows).
- Centraliza o “contrato” de execução: extrair bloco BEGIN/END, rodar, imprimir report.
- Torna prints "schema-aware" (não assume colunas que podem variar por SECTION).

Uso:
  # Em EDA (preferencial): aponta para o scratchpad do domínio/estudo
  python -m src.cli.run_scratchpad_block --scratchpad eda/<dominio>/scratchpad.sql --block BEGIN_EDA_FOO_V1

  # Fora de EDA (global): investigações rápidas não associadas a uma EDA
  python -m src.cli.run_scratchpad_block --scratchpad queries/audit/scratchpad.sql --block BEGIN_MISC_FOO_V1

  python -m src.cli.run_scratchpad_block --block ... --out-csv artifacts/out.csv
  python -m src.cli.run_scratchpad_block --block ... --report section_counts,class_map,pos_registry_source_mix
"""

import argparse
from datetime import datetime
from dataclasses import dataclass
from pathlib import Path
import re
import tempfile
from typing import Iterable

import pandas as pd

from src.utils.snowflake_connection import run_query


DEFAULT_SCRATCHPAD = Path("queries/audit/scratchpad.sql")


@dataclass(frozen=True)
class Block:
    begin_marker: str
    end_marker: str
    sql: str


def _extract_block(text: str, *, block: str) -> Block:
    """
    block: o sufixo sem `-- BEGIN_` / `-- END_` ou com, ex.:
      - BEGIN_EDA_FOO_V1
      - EDA_FOO_V1
    """
    name = block.strip()
    if name.startswith("BEGIN_"):
        name = name[len("BEGIN_") :]
    if name.startswith("END_"):
        raise ValueError("Passe o nome do bloco sem END_. Ex.: BEGIN_EDA_FOO_V1 ou EDA_FOO_V1.")

    begin_marker = f"-- BEGIN_{name}"
    end_marker = f"-- END_{name}"

    # multiline + non-greedy: pega apenas o conteúdo entre os marcadores
    pat = re.compile(
        rf"{re.escape(begin_marker)}\s*\n(.*?)\n{re.escape(end_marker)}",
        flags=re.DOTALL,
    )
    m = pat.search(text)
    if not m:
        raise ValueError(f"Bloco não encontrado: {begin_marker} ... {end_marker}")

    sql = m.group(1).strip() + "\n"
    return Block(begin_marker=begin_marker, end_marker=end_marker, sql=sql)


def _resolve_out_csv(out_csv: str, *, block: str) -> Path:
    """
    Resolve destino do CSV.

    Regras:
    - Se out_csv == "@temp": escreve em uma pasta temporária do sistema.
    - Se out_csv começa com "@temp/": escreve em <TEMP>/<path_depois_do_prefixo>.
    - Caso contrário: trata como caminho normal.
    """
    raw = out_csv.strip()
    if raw == "@temp":
        ts = datetime.now().strftime("%Y%m%d_%H%M%S")
        safe_block = block.strip().replace(" ", "_")
        fname = f"{safe_block}__{ts}.csv"
        return Path(tempfile.gettempdir()) / "ontologia-cf" / "outputs" / fname

    prefix = "@temp/"
    if raw.startswith(prefix):
        rel = raw[len(prefix) :]
        return Path(tempfile.gettempdir()) / "ontologia-cf" / rel

    return Path(raw)


def _print_section_counts(df: pd.DataFrame) -> None:
    if "SECTION" not in df.columns:
        print("[warn] coluna SECTION não existe; não dá para sumarizar por seção.")
        return
    counts = df.groupby("SECTION").size().sort_values(ascending=False)
    print("sections:")
    print(counts.to_string())


def _safe_cols(df: pd.DataFrame, cols: Iterable[str]) -> list[str]:
    cols = list(cols)
    present = [c for c in cols if c in df.columns]
    missing = [c for c in cols if c not in df.columns]
    if missing:
        print(f"[warn] colunas ausentes: {missing}")
    return present


def _print_class_map(df: pd.DataFrame, *, top_n: int) -> None:
    if "SECTION" not in df.columns:
        return
    view = df[df["SECTION"] == "class_map"].copy()
    if view.empty:
        print("[info] SECTION=class_map não retornou linhas.")
        return

    desired = [
        "AXIS",
        "BUCKET",
        "CLINICS",
        "PCT_OF_PAYFAC_ACTIVE",
        "PCT_SAAS_ALIVE",
        "PCT_HAS_FINREG_POS",
        "PCT_HAS_POS_REGISTRY_NON_CAPIM_ACTIVE",
        "PCT_HAS_POS_REGISTRY_NON_CAPIM_ACTIVE_GE2",
        "PCT_HAS_POS_REGISTRY_NON_CAPIM_MULTI_SOURCE_ACTIVE",
        "PCT_POS_REGISTRY_NON_CAPIM_ACTIVE_FIRST_CREATED_RECENT_0_2M",
        "P50_AGE_MONTHS_SINCE_POS_REGISTRY_NON_CAPIM_ACTIVE_FIRST_CREATED",
        "P90_AGE_MONTHS_SINCE_POS_REGISTRY_NON_CAPIM_ACTIVE_FIRST_CREATED",
    ]
    cols = _safe_cols(view, desired)
    if not cols:
        return
    view = view[cols].sort_values(["AXIS", "CLINICS"], ascending=[True, False]).head(top_n)
    print("class_map (top):")
    print(view.to_string(index=False))


def _print_pos_registry_source_mix(df: pd.DataFrame, *, top_n: int) -> None:
    """
    Nota: por alinhamento de schema no UNION ALL, o campo “% dentro da classe”
    está em PCT_SAAS_ALIVE (e não em uma coluna própria).
    """
    if "SECTION" not in df.columns:
        return
    view = df[df["SECTION"] == "pos_registry_source_mix"].copy()
    if view.empty:
        print("[info] SECTION=pos_registry_source_mix não retornou linhas.")
        return

    desired = ["AXIS", "BUCKET", "COHORT_KIND", "CLINICS", "PCT_SAAS_ALIVE"]
    cols = _safe_cols(view, desired)
    if not cols:
        return
    view = view[cols].sort_values(["AXIS", "CLINICS"], ascending=[True, False]).head(top_n)
    view = view.rename(columns={"PCT_SAAS_ALIVE": "PCT_WITHIN_CLASS"})
    print("pos_registry_source_mix (top):")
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
        elif it == "pos_registry_source_mix":
            _print_pos_registry_source_mix(df, top_n=top_n)
            print("")
        else:
            print(f"[warn] item de report desconhecido: {it}")


def main() -> None:
    ap = argparse.ArgumentParser(description="Executa um bloco BEGIN/END do scratchpad no Snowflake.")
    ap.add_argument(
        "--scratchpad",
        default=str(DEFAULT_SCRATCHPAD),
        help=(
            "Caminho do scratchpad. "
            "Em EDA, use: eda/<dominio>/scratchpad.sql. "
            "Default: queries/audit/scratchpad.sql."
        ),
    )
    ap.add_argument(
        "--block",
        required=True,
        help="Nome do bloco (ex.: BEGIN_EDA_FOO_V1 ou EDA_FOO_V1).",
    )
    ap.add_argument(
        "--out-csv",
        default=None,
        help=(
            "Se definido, escreve o resultset em CSV neste caminho. "
            "Atalhos: '@temp' (pasta temporária do sistema) ou '@temp/<path>'."
        ),
    )
    ap.add_argument(
        "--report",
        default="section_counts,class_map,pos_registry_source_mix",
        help="Itens do report separados por vírgula.",
    )
    ap.add_argument("--top-n", type=int, default=20, help="Top N linhas para tabelas do report.")
    args = ap.parse_args()

    scratchpad_path = Path(args.scratchpad)
    text = scratchpad_path.read_text(encoding="utf-8")
    blk = _extract_block(text, block=args.block)

    df = run_query(blk.sql)
    if df is None:
        raise SystemExit("Falha ao executar query (run_query retornou None).")

    # Metadados rápidos para debug
    print(f"rows={len(df)} cols={len(df.columns)}")
    print("")

    _print_report(df, report=args.report, top_n=args.top_n)

    if args.out_csv:
        out_path = _resolve_out_csv(args.out_csv, block=args.block)
        out_path.parent.mkdir(parents=True, exist_ok=True)
        df.to_csv(out_path, index=False, encoding="utf-8")
        print(f"[ok] wrote CSV: {out_path}")


if __name__ == "__main__":
    main()

