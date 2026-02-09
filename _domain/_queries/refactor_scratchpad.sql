-- =====================================================================
-- REFACTOR_SCRATCHPAD.SQL
-- Scratchpad dedicado à refatoração espelhada do ontologia-cf
-- =====================================================================
-- 
-- PROPÓSITO:
--   EDA e validações durante a refatoração da arquitetura de memória/contexto.
--   NÃO CONFUNDIR com o scratchpad.sql original do projeto.
--
-- REGRAS:
--   1. Usar APENAS para investigações da refatoração
--   2. Limpar seções concluídas após consolidar insights
--   3. Documentar achados relevantes em docs/ da refatoração
--
-- =====================================================================

-- === SEÇÃO ATIVA: Validação de janelas temporais ===
-- Objetivo: Confirmar janelas temporais das entidades principais
-- antes de refatorar docs com frontmatter
-- Executado em: 2026-01-29

-- =====================================================================
-- QUERY 1: Janelas temporais das entidades principais
-- =====================================================================
SELECT 
    'BUDGETS' AS entity,
    MIN(created_at) AS first_record,
    MAX(created_at) AS last_record,
    COUNT(*) AS total_records
FROM CAPIM_DATA.CAPIM_PRODUCTION.BUDGETS

UNION ALL

SELECT 
    'PATIENTS' AS entity,
    MIN(created_at) AS first_record,
    MAX(created_at) AS last_record,
    COUNT(*) AS total_records
FROM CAPIM_DATA.CAPIM_PRODUCTION.PATIENTS

UNION ALL

SELECT 
    'FINANCIAL_OPERATIONS' AS entity,
    MIN(created_at) AS first_record,
    MAX(created_at) AS last_record,
    COUNT(*) AS total_records
FROM CAPIM_DATA.CAPIM_PRODUCTION.FINANCIAL_OPERATIONS

UNION ALL

SELECT 
    'CLINICS' AS entity,
    MIN(created_at) AS first_record,
    MAX(created_at) AS last_record,
    COUNT(*) AS total_records
FROM CAPIM_DATA.CAPIM_PRODUCTION.CLINICS

ORDER BY entity;
