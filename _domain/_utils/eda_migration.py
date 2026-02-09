
import sys
import os
import pandas as pd

# Adiciona o diretório PAI ao sys.path para importar o utilitário
sys.path.append(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from _utils.sf_connection_refactor import run_query

def analyze_migration():
    print("=== DEEP DIVE: MIGRAÇÃO DE DADOS ===")
    
    # 1. Análise de Market Share e Conversão (Solicitations)
    print("\n1. Baixando dados de SOLICITAÇÕES (Origem e Status)...")
    query_solicitations = """
    SELECT 
        PREVIOUS_SOFTWARE,
        STEP,
        COUNT(*) as CNT,
        COUNT(CASE WHEN STEP = 'finished' THEN 1 END) as SUCCESS_CNT
    FROM CAPIM_DATA.DASH_PRODUCTION.MIGRATION_SOLICITATIONS
    GROUP BY 1, 2
    """
    df_sol = run_query(query_solicitations)
    
    # Agregando por Software
    if df_sol is not None and not df_sol.empty:
        df_sw = df_sol.groupby('PREVIOUS_SOFTWARE')[['CNT', 'SUCCESS_CNT']].sum().reset_index()
        df_sw['CONVERSION_RATE'] = (df_sw['SUCCESS_CNT'] / df_sw['CNT'] * 100).round(1)
        df_sw = df_sw.sort_values('CNT', ascending=False)
        
        print("\n--- Top 15 Softwares de Origem & Taxa de Sucesso ---")
        print(df_sw.head(15).to_string(index=False))
        
        print("\n--- Distribuição Global de Steps ---")
        print(df_sol.groupby('STEP')['CNT'].sum().sort_values(ascending=False))

    # 2. Análise de Arquivos e Categorias
    print("\n2. Analisando ARQUIVOS (Categorias e Erros)...")
    query_files = """
    SELECT 
        CATEGORY,
        STATUS,
        PROBLEM_TYPE,
        COUNT(*) as CNT
    FROM CAPIM_DATA.DASH_PRODUCTION.MIGRATION_SOLICITATION_FILES
    WHERE DISCARDED_AT IS NULL
    GROUP BY 1, 2, 3
    """
    df_files = run_query(query_files)
    
    if df_files is not None and not df_files.empty:
        # Pivot table de Categoria x Status
        pivot_status = df_files.pivot_table(index='CATEGORY', columns='STATUS', values='CNT', aggfunc='sum', fill_value=0)
        # Adiciona total e taxa de erro
        pivot_status['TOTAL'] = pivot_status.sum(axis=1)
        if 'problem_detected' in pivot_status.columns:
            pivot_status['ERROR_RATE'] = (pivot_status['problem_detected'] / pivot_status['TOTAL'] * 100).round(1)
        else:
            pivot_status['ERROR_RATE'] = 0.0
            
        print("\n--- Volumetria por Categoria de Dados ---")
        print(pivot_status.sort_values('TOTAL', ascending=False)[['TOTAL', 'finished', 'analyzing', 'ERROR_RATE']])

        # Top Problemas
        df_probs = df_files[df_files['PROBLEM_TYPE'].notnull()].groupby('PROBLEM_TYPE')['CNT'].sum().sort_values(ascending=False)
        print("\n--- Top Tipos de Problema Encontrados ---")
        print(df_probs.head(10))

if __name__ == "__main__":
    analyze_migration()
