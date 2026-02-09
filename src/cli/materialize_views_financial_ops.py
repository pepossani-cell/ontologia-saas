import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.append(str(ROOT))

from src.utils.snowflake_connection import get_snowflake_connection


VIEWS_DIR = Path("queries/views/financial_ops")
DEFAULT_FILES = [
    "create_view_budgets_metadata_procedures_v1.sql",
    "create_view_budgets_metadata_procedure_commissions_v1.sql",
    "create_view_budgets_metadata_checkouts_v1.sql",
    "create_view_budgets_metadata_summary_v1.sql",
    "create_view_outstanding_balance_quality_v1.sql",
    "create_view_amounts_canonical_financial_operations_v1.sql",
    "create_view_amounts_canonical_financial_registries_v1.sql",
    "create_view_amounts_canonical_budgets_v1.sql",
    "create_view_amounts_canonical_procedures_v1.sql",
    "create_view_amounts_canonical_union_v1.sql",
]


def normalize_target_schema(sql: str, schema: str) -> str:
    sql = re.sub(
        r"SET\s+TARGET_SCHEMA\s*=\s*'[^']*'\s*;",
        "",
        sql,
        flags=re.IGNORECASE,
    )
    sql = re.sub(
        r"IDENTIFIER\(\s*\$TARGET_SCHEMA\s*\|\|\s*'([^']+)'\s*\)",
        f"{schema}\\1",
        sql,
        flags=re.IGNORECASE,
    )
    return sql


def split_statements(sql: str) -> list[str]:
    return [stmt.strip() for stmt in sql.split(";") if stmt.strip()]


def exec_statements(cur, sql: str) -> None:
    for stmt in split_statements(sql):
        cur.execute(stmt)


def load_sql_files(filenames: list[str], schema: str) -> list[tuple[str, str]]:
    loaded = []
    for name in filenames:
        path = VIEWS_DIR / name
        sql = path.read_text(encoding="utf-8")
        sql = normalize_target_schema(sql, schema)
        loaded.append((name, sql))
    return loaded


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument(
        "--schema",
        default="CAPIM_DATA_DEV.POSSANI_SANDBOX",
        help="Schema destino (db.schema), ex: CAPIM_DATA_DEV.POSSANI_SANDBOX",
    )
    ap.add_argument(
        "--views",
        default="",
        help="Lista separada por virgula com nomes dos arquivos .sql. Se vazio, roda todos.",
    )
    args = ap.parse_args()

    if args.views.strip():
        files = [name.strip() for name in args.views.split(",") if name.strip()]
    else:
        files = DEFAULT_FILES

    conn = get_snowflake_connection()
    if conn is None:
        raise SystemExit("Falha ao conectar no Snowflake.")

    cur = conn.cursor()
    for name, sql in load_sql_files(files, args.schema):
        print(f"\n=== {name} ===")
        try:
            exec_statements(cur, sql)
            print("OK")
        except Exception as exc:
            print("Falhou:", exc)
            break

    conn.close()


if __name__ == "__main__":
    main()
