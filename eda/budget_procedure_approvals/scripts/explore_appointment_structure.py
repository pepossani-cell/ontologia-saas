"""Explorar estrutura das tabelas de agendas"""

from pathlib import Path
import sys

import pandas as pd

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT))

from src.utils.snowflake_connection import run_query

# Queries para explorar estrutura
SQL_SELF = """
SELECT * 
FROM CAPIM_DATA.DASH_PRODUCTION.SELF_APPOINTMENTS 
LIMIT 3;
"""

SQL_RECURRING = """
SELECT * 
FROM CAPIM_DATA.DASH_PRODUCTION.RECURRING_EVENTS 
LIMIT 3;
"""

SQL_COLUMNS_SELF = """
SHOW COLUMNS IN TABLE CAPIM_DATA.DASH_PRODUCTION.SELF_APPOINTMENTS;
"""

SQL_COLUMNS_RECURRING = """
SHOW COLUMNS IN TABLE CAPIM_DATA.DASH_PRODUCTION.RECURRING_EVENTS;
"""


def main():
    print("Explorando estrutura das tabelas de agendas...\n")
    
    print("=" * 80)
    print("1. COLUNAS DE SELF_APPOINTMENTS")
    print("=" * 80)
    try:
        df = run_query(SQL_COLUMNS_SELF)
        if df is not None and not df.empty:
            print("\nColunas encontradas:")
            for _, row in df.iterrows():
                print(f"  - {row.get('column_name', 'N/A')}: {row.get('data_type', 'N/A')}")
        else:
            print("Nenhuma coluna encontrada.")
    except Exception as e:
        print(f"Erro: {e}")
    
    print("\n" + "=" * 80)
    print("2. COLUNAS DE RECURRING_EVENTS")
    print("=" * 80)
    try:
        df = run_query(SQL_COLUMNS_RECURRING)
        if df is not None and not df.empty:
            print("\nColunas encontradas:")
            for _, row in df.iterrows():
                print(f"  - {row.get('column_name', 'N/A')}: {row.get('data_type', 'N/A')}")
        else:
            print("Nenhuma coluna encontrada.")
    except Exception as e:
        print(f"Erro: {e}")
    
    print("\n" + "=" * 80)
    print("3. AMOSTRA DE DADOS - SELF_APPOINTMENTS")
    print("=" * 80)
    try:
        df = run_query(SQL_SELF)
        if df is not None and not df.empty:
            print(f"\nColunas: {list(df.columns)}")
            print(f"\nPrimeiras linhas:")
            print(df.head())
        else:
            print("Nenhum dado encontrado.")
    except Exception as e:
        print(f"Erro: {e}")
    
    print("\n" + "=" * 80)
    print("4. AMOSTRA DE DADOS - RECURRING_EVENTS")
    print("=" * 80)
    try:
        df = run_query(SQL_RECURRING)
        if df is not None and not df.empty:
            print(f"\nColunas: {list(df.columns)}")
            print(f"\nPrimeiras linhas:")
            print(df.head())
        else:
            print("Nenhum dado encontrado.")
    except Exception as e:
        print(f"Erro: {e}")


if __name__ == "__main__":
    main()
