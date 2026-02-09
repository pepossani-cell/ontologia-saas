"""Análise: Agendas criadas após orçamentos não aprovados"""

from pathlib import Path
import sys

import pandas as pd

ROOT = Path(__file__).resolve().parents[4]
BASE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from src.utils.snowflake_connection import run_query

# Query SQL - Primeiro vamos explorar as tabelas disponíveis
SQL_EXPLORE = """
-- Explorar tabelas relacionadas a agendas/appointments
SHOW TABLES LIKE '%APPOINTMENT%' IN SCHEMA CAPIM_DATA.DASH_PRODUCTION;
SHOW TABLES LIKE '%AGENDA%' IN SCHEMA CAPIM_DATA.DASH_PRODUCTION;
SHOW TABLES LIKE '%SCHEDULE%' IN SCHEMA CAPIM_DATA.DASH_PRODUCTION;
"""

# Query principal - assumindo que existe uma tabela de appointments
SQL_QUERY = """
WITH budgets_com_status AS (
  SELECT
    b.id AS budget_id,
    b.patient_id,
    b.status,
    CASE
      WHEN b.status = 'finished' THEN 'aprovado'
      ELSE 'nao_aprovado'
    END AS status_grupo,
    COALESCE(b.metadata:checkouts[0].payment_method::STRING, 'NULL') AS payment_method,
    b.created_at AS budget_created_at,
    DATE_TRUNC('month', b.created_at)::DATE AS budget_month
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  WHERE b.discarded_at IS NULL
    AND b.patient_id IS NOT NULL
    AND b.created_at >= '2024-01-01'::DATE
    AND b.created_at < DATE_TRUNC('month', CURRENT_DATE())::DATE
),

-- Tentar encontrar agendas/appointments (usando SELF_APPOINTMENTS)
-- RECURRING_EVENTS não tem patient_id direto, então focamos em SELF_APPOINTMENTS
appointments_after_budget_base AS (
  SELECT
    b.budget_id,
    b.patient_id,
    b.status_grupo,
    b.payment_method,
    b.budget_created_at,
    COUNT(DISTINCT a.ID) AS appointments_count,
    MIN(a.CREATED_AT) AS first_appointment_after_budget,
    MAX(a.CREATED_AT) AS last_appointment_after_budget,
    DATEDIFF('day', b.budget_created_at, MIN(a.CREATED_AT)) AS days_to_first_appointment
  FROM budgets_com_status b
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.SELF_APPOINTMENTS a
    ON a.PATIENT_ID = b.patient_id
    AND a.CREATED_AT > b.budget_created_at
  GROUP BY 1, 2, 3, 4, 5
),

appointments_after_budget AS (
  SELECT
    b.budget_id,
    b.patient_id,
    b.status_grupo,
    b.payment_method,
    b.budget_created_at,
    COUNT(DISTINCT a.appointment_id) AS appointments_count,
    MIN(a.created_at) AS first_appointment_after_budget,
    MAX(a.created_at) AS last_appointment_after_budget,
    DATEDIFF('day', b.budget_created_at, MIN(a.created_at)) AS days_to_first_appointment
  FROM budgets_com_status b
  LEFT JOIN appointments_union a
    ON a.patient_id = b.patient_id
    AND a.created_at > b.budget_created_at
  GROUP BY 1, 2, 3, 4, 5
)

SELECT
  status_grupo,
  payment_method,
  COUNT(DISTINCT budget_id)::NUMBER AS budgets_count,
  COUNT_IF(appointments_count > 0)::NUMBER AS budgets_com_appointments,
  COUNT_IF(appointments_count = 0)::NUMBER AS budgets_sem_appointments,
  APPROX_PERCENTILE(appointments_count, 0.50) AS p50_appointments,
  APPROX_PERCENTILE(appointments_count, 0.90) AS p90_appointments,
  MAX(appointments_count) AS max_appointments,
  APPROX_PERCENTILE(days_to_first_appointment, 0.50) AS p50_days_to_first,
  APPROX_PERCENTILE(days_to_first_appointment, 0.90) AS p90_days_to_first
FROM appointments_after_budget
GROUP BY 1, 2
ORDER BY status_grupo, payment_method;
"""

# Query alternativa - verificar estrutura de tabelas
SQL_CHECK_TABLES = """
SELECT 
  table_name,
  table_schema
FROM information_schema.tables
WHERE table_schema = 'DASH_PRODUCTION'
  AND (table_name LIKE '%APPOINTMENT%' 
       OR table_name LIKE '%AGENDA%'
       OR table_name LIKE '%SCHEDULE%'
       OR table_name LIKE '%EVENT%')
ORDER BY table_name;
"""


def main():
    print("=" * 80)
    print("ANALISE: Agendas criadas apos orcamentos nao aprovados")
    print("=" * 80)
    
    # Primeiro, verificar quais tabelas existem
    print("\n[1] Verificando tabelas disponiveis...")
    try:
        df_tables = run_query(SQL_CHECK_TABLES)
        if df_tables is not None and not df_tables.empty:
            print("\n  Tabelas encontradas:")
            for _, row in df_tables.iterrows():
                print(f"    - {row['TABLE_SCHEMA']}.{row['TABLE_NAME']}")
        else:
            print("  Nenhuma tabela encontrada com os termos buscados.")
    except Exception as e:
        print(f"  Erro ao buscar tabelas: {e}")
        print("  Tentando query direta...")
    
    # Tentar query principal
    print("\n[2] Analisando agendas apos criacao de orcamentos...")
    try:
        df = run_query(SQL_QUERY)
        
        if df is None or df.empty:
            print("  Nenhum dado retornado.")
            return
        
        # Preparar dados
        df["status_grupo"] = df["STATUS_GRUPO"].astype("string")
        df["payment_method"] = df["PAYMENT_METHOD"].astype("string")
        df["budgets_count"] = pd.to_numeric(df["BUDGETS_COUNT"], errors="coerce").fillna(0)
        df["budgets_com_appointments"] = pd.to_numeric(df["BUDGETS_COM_APPOINTMENTS"], errors="coerce").fillna(0)
        df["budgets_sem_appointments"] = pd.to_numeric(df["BUDGETS_SEM_APPOINTMENTS"], errors="coerce").fillna(0)
        df["p50_appointments"] = pd.to_numeric(df["P50_APPOINTMENTS"], errors="coerce").fillna(0)
        df["p90_appointments"] = pd.to_numeric(df["P90_APPOINTMENTS"], errors="coerce").fillna(0)
        df["max_appointments"] = pd.to_numeric(df["MAX_APPOINTMENTS"], errors="coerce").fillna(0)
        df["p50_days_to_first"] = pd.to_numeric(df["P50_DAYS_TO_FIRST"], errors="coerce").fillna(0)
        df["p90_days_to_first"] = pd.to_numeric(df["P90_DAYS_TO_FIRST"], errors="coerce").fillna(0)
        
        # Separar dados
        aprovados = df[df["status_grupo"] == "aprovado"]
        nao_aprovados = df[df["status_grupo"] == "nao_aprovado"]
        
        print("\n" + "=" * 80)
        print("1. TAXA DE ORCAMENTOS COM AGENDAS APOS CRIACAO")
        print("=" * 80)
        
        print(f"\n  {'Payment Method':<20} | {'Status':<15} | {'Com Agendas':>12} | {'Sem Agendas':>12} | {'Taxa':>10}")
        print(f"  {'-' * 85}")
        
        all_methods = sorted(set(aprovados["payment_method"].unique()) | set(nao_aprovados["payment_method"].unique()))
        
        for method in all_methods:
            aprov = aprovados[aprovados["payment_method"] == method]
            nao_aprov = nao_aprovados[nao_aprovados["payment_method"] == method]
            
            if not aprov.empty:
                row = aprov.iloc[0]
                total = row["budgets_count"]
                com_agendas = row["budgets_com_appointments"]
                sem_agendas = row["budgets_sem_appointments"]
                taxa = (com_agendas / total * 100) if total > 0 else 0
                print(f"  {method:<20} | {'Aprovado':<15} | {com_agendas:>11.0f} | {sem_agendas:>11.0f} | {taxa:>9.2f}%")
            
            if not nao_aprov.empty:
                row = nao_aprov.iloc[0]
                total = row["budgets_count"]
                com_agendas = row["budgets_com_appointments"]
                sem_agendas = row["budgets_sem_appointments"]
                taxa = (com_agendas / total * 100) if total > 0 else 0
                print(f"  {method:<20} | {'Nao Aprovado':<15} | {com_agendas:>11.0f} | {sem_agendas:>11.0f} | {taxa:>9.2f}%")
        
        print("\n" + "=" * 80)
        print("2. QUANTIDADE DE AGENDAS POR ORCAMENTO")
        print("=" * 80)
        
        print(f"\n  {'Payment Method':<20} | {'Status':<15} | {'p50':>8} | {'p90':>8} | {'Max':>8}")
        print(f"  {'-' * 70}")
        
        for method in all_methods:
            aprov = aprovados[aprovados["payment_method"] == method]
            nao_aprov = nao_aprovados[nao_aprovados["payment_method"] == method]
            
            if not aprov.empty:
                row = aprov.iloc[0]
                print(f"  {method:<20} | {'Aprovado':<15} | {row['p50_appointments']:>7.0f} | "
                      f"{row['p90_appointments']:>7.0f} | {row['max_appointments']:>7.0f}")
            
            if not nao_aprov.empty:
                row = nao_aprov.iloc[0]
                print(f"  {method:<20} | {'Nao Aprovado':<15} | {row['p50_appointments']:>7.0f} | "
                      f"{row['p90_appointments']:>7.0f} | {row['max_appointments']:>7.0f}")
        
        print("\n" + "=" * 80)
        print("3. TEMPO ATE PRIMEIRA AGENDA (dias)")
        print("=" * 80)
        
        print(f"\n  {'Payment Method':<20} | {'Status':<15} | {'p50 (dias)':>12} | {'p90 (dias)':>12}")
        print(f"  {'-' * 70}")
        
        for method in all_methods:
            aprov = aprovados[aprovados["payment_method"] == method]
            nao_aprov = nao_aprovados[nao_aprovados["payment_method"] == method]
            
            if not aprov.empty:
                row = aprov.iloc[0]
                print(f"  {method:<20} | {'Aprovado':<15} | {row['p50_days_to_first']:>11.0f} | "
                      f"{row['p90_days_to_first']:>11.0f}")
            
            if not nao_aprov.empty:
                row = nao_aprov.iloc[0]
                print(f"  {method:<20} | {'Nao Aprovado':<15} | {row['p50_days_to_first']:>11.0f} | "
                      f"{row['p90_days_to_first']:>11.0f}")
        
        print("\n" + "=" * 80)
        print("4. INSIGHTS: Payment Method NULL (Ofertas/Propostas)")
        print("=" * 80)
        
        null_aprovados = aprovados[aprovados["payment_method"] == "NULL"]
        null_nao_aprovados = nao_aprovados[nao_aprovados["payment_method"] == "NULL"]
        
        if not null_aprovados.empty and not null_nao_aprovados.empty:
            aprov_row = null_aprovados.iloc[0]
            nao_aprov_row = null_nao_aprovados.iloc[0]
            
            taxa_aprov = (aprov_row['budgets_com_appointments'] / aprov_row['budgets_count'] * 100) if aprov_row['budgets_count'] > 0 else 0
            taxa_nao_aprov = (nao_aprov_row['budgets_com_appointments'] / nao_aprov_row['budgets_count'] * 100) if nao_aprov_row['budgets_count'] > 0 else 0
            
            print(f"\n  Aprovados (NULL):")
            print(f"    Taxa com agendas: {taxa_aprov:.2f}%")
            print(f"    p50 agendas: {aprov_row['p50_appointments']:.0f}")
            print(f"    p50 dias ate primeira: {aprov_row['p50_days_to_first']:.0f} dias")
            
            print(f"\n  Nao Aprovados (NULL):")
            print(f"    Taxa com agendas: {taxa_nao_aprov:.2f}%")
            print(f"    p50 agendas: {nao_aprov_row['p50_appointments']:.0f}")
            print(f"    p50 dias ate primeira: {nao_aprov_row['p50_days_to_first']:.0f} dias")
            
            if taxa_nao_aprov < taxa_aprov:
                print(f"\n  [INSIGHT] Orcamentos nao aprovados (NULL) tem menor taxa de agendas:")
                print(f"    {taxa_nao_aprov:.2f}% vs {taxa_aprov:.2f}% (aprovados)")
                print(f"    Isso pode indicar menor engajamento/continuidade para ofertas nao fechadas.")
        
        # Salvar resultados
        output_file = BASE / "data" / "appointments_after_budget_analysis.csv"
        df.to_csv(output_file, index=False)
        print(f"\n  [INFO] Resultados detalhados salvos em: {output_file}")
        
    except Exception as e:
        print(f"\n  Erro ao executar query: {e}")
        print("\n  Tentando query alternativa para identificar estrutura de dados...")
        
        # Query alternativa mais simples
        SQL_ALTERNATIVE = """
        SELECT 
          b.id AS budget_id,
          b.patient_id,
          b.status,
          b.created_at AS budget_created_at
        FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
        WHERE b.discarded_at IS NULL
          AND b.patient_id IS NOT NULL
          AND b.created_at >= '2024-01-01'::DATE
        LIMIT 10;
        """
        try:
            test_df = run_query(SQL_ALTERNATIVE)
            if test_df is not None:
                print("\n  Estrutura de BUDGETS confirmada. Verificando tabelas de agendas...")
                print("  Por favor, verifique o nome correto da tabela de agendas/appointments no Snowflake.")
        except Exception as e2:
            print(f"  Erro: {e2}")


if __name__ == "__main__":
    main()
