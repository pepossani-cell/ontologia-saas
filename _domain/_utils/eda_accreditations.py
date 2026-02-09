
import sys
import os
import pandas as pd

# Adiciona o diretório PAI ao sys.path
sys.path.append(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from _utils.sf_connection_refactor import run_query

def analyze_accreditations():
    print("=== DEEP DIVE: CREDENCIAMENTO FINANCEIRO ===")
    
    # 1. Funil de Conversão e SLA (Tempo)
    print("\n1. Analisando SLA e Funil...")
    query_sla = """
    WITH base AS (
        SELECT 
            ACCREDITATION_ORIGIN,
            IS_ACCREDITATION_APPROVED,
            DATEDIFF('hour', ACCREDITATION_REQUESTED_AT, ACCREDITATION_APPROVED_AT) as HOURS_TO_APPROVE,
            CASE 
                WHEN IS_ACCREDITATION_APPROVED THEN 'Aprovado'
                WHEN IS_ACCREDITATION_REPROVED THEN 'Reprovado'
                ELSE 'Pendente/Incompleto'
            END as STATUS_SIMPLIFICADO
        FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINIC_ACCREDITATIONS
        WHERE IS_MOST_RECENT_ACCREDITATION = TRUE
    )
    SELECT 
        STATUS_SIMPLIFICADO,
        COUNT(*) as CNT,
        ROUND(AVG(HOURS_TO_APPROVE), 1) as AVG_HOURS,
        ROUND(MEDIAN(HOURS_TO_APPROVE), 1) as MEDIAN_HOURS
    FROM base
    GROUP BY 1
    ORDER BY 2 DESC
    """
    df_sla = run_query(query_sla)
    print(df_sla.to_string(index=False))

    # 2. Motivos de Rejeição (Pareto Detalhado)
    print("\n2. Motivos de Rejeição (Top 10)...")
    query_reject = """
    SELECT 
        REJECTION_REASON,
        COUNT(*) as CNT
    FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINIC_ACCREDITATIONS
    WHERE IS_ACCREDITATION_REPROVED = TRUE
      AND IS_MOST_RECENT_ACCREDITATION = TRUE
    GROUP BY 1
    ORDER BY 2 DESC
    LIMIT 10
    """
    df_reject = run_query(query_reject)
    print(df_reject.to_string(index=False))

    # 3. Cruzamento com Perfil da Clínica (CLINIC_DIM_V1)
    print("\n3. Perfil de Aprovação por Tamanho da Clínica...")
    # Assumindo que CLINIC_DIM_V1 tem 'active_professionals' ou similar. 
    # Vou usar uma heurística de 'tamanho' baseada em número de dentistas se disponível, ou estimativa via USERS.
    # Como não tenho certeza das colunas da DIM agora, vou fazer um join simples com USERS count.
    
    query_profile = """
    WITH clinic_size AS (
        SELECT 
            c.ID as CLINIC_ID,
            COUNT(DISTINCT u.ID) as NUM_USERS
        FROM CAPIM_DATA.DASH_PRODUCTION.CLINICS c
        LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.USERS u ON c.ID = u.CLINIC_ID
        GROUP BY 1
    ),
    accreditation AS (
        SELECT 
            CLINIC_ID,
            IS_ACCREDITATION_APPROVED
        FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINIC_ACCREDITATIONS
        WHERE IS_MOST_RECENT_ACCREDITATION = TRUE
    )
    SELECT 
        CASE 
            WHEN cs.NUM_USERS = 1 THEN '1. Solo (1 user)'
            WHEN cs.NUM_USERS BETWEEN 2 AND 5 THEN '2. Pequena (2-5)'
            WHEN cs.NUM_USERS BETWEEN 6 AND 15 THEN '3. Média (6-15)'
            WHEN cs.NUM_USERS > 15 THEN '4. Grande (16+)'
            ELSE '0. Desconhecido'
        END as CLINIC_SIZE,
        COUNT(*) as TOTAL_REQUESTS,
        SUM(CASE WHEN a.IS_ACCREDITATION_APPROVED THEN 1 ELSE 0 END) as APPROVED_CNT,
        ROUND(100.0 * APPROVED_CNT / TOTAL_REQUESTS, 1) as APPROVAL_RATE
    FROM accreditation a
    JOIN clinic_size cs ON a.CLINIC_ID = cs.CLINIC_ID
    GROUP BY 1
    ORDER BY 1
    """
    df_profile = run_query(query_profile)
    print(df_profile.to_string(index=False))

if __name__ == "__main__":
    analyze_accreditations()
