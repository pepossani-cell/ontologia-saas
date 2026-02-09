-- 10) Discovery: existe "approved_at"/"finished_at" para budgets?
--
-- Objetivo: achar colunas TIMESTAMP candidatas a representar data/hora de aprovação
-- (e.g. approved_at, finished_at, status_changed_at) e tabelas que tenham trilha
-- de mudança de status por budget.
--
-- Fonte canônica principal conhecida: CAPIM_DATA.DASH_PRODUCTION.BUDGETS (não tem approved_at).
-- Vamos vasculhar o database CAPIM_DATA inteiro via INFORMATION_SCHEMA.

USE DATABASE CAPIM_DATA;

-- 1) Colunas TIMESTAMP com "approve/finish/status" em tabelas relacionadas a budget
SELECT
    table_schema,
    table_name,
    column_name,
    data_type
FROM CAPIM_DATA.INFORMATION_SCHEMA.COLUMNS
WHERE data_type ILIKE 'TIMESTAMP%'
  AND (
        table_name ILIKE '%BUDGET%'
        OR column_name ILIKE '%BUDGET%'
  )
  AND (
        column_name ILIKE '%APPROV%'
        OR column_name ILIKE '%FINISH%'
        OR column_name ILIKE '%COMPLET%'
        OR column_name ILIKE '%STATUS%'
        OR column_name ILIKE '%STATE%'
        OR column_name ILIKE '%TRANSITION%'
        OR column_name ILIKE '%CHANG%'
  )
ORDER BY table_schema, table_name, column_name;

-- 2) Tabelas com BUDGET_ID + STATUS/STATE e alguma coluna TIMESTAMP (possível histórico)
WITH cols AS (
    SELECT
        table_schema,
        table_name,
        MAX(IFF(column_name = 'BUDGET_ID', 1, 0)) AS has_budget_id,
        MAX(IFF(column_name ILIKE '%STATUS%' OR column_name ILIKE '%STATE%', 1, 0)) AS has_status_or_state,
        SUM(IFF(data_type ILIKE 'TIMESTAMP%', 1, 0)) AS timestamp_cols,
        LISTAGG(IFF(data_type ILIKE 'TIMESTAMP%', column_name, NULL), ', ') WITHIN GROUP (ORDER BY column_name) AS timestamp_col_names
    FROM CAPIM_DATA.INFORMATION_SCHEMA.COLUMNS
    GROUP BY 1, 2
)
SELECT
    table_schema,
    table_name,
    timestamp_cols,
    timestamp_col_names
FROM cols
WHERE has_budget_id = 1
  AND has_status_or_state = 1
  AND timestamp_cols > 0
ORDER BY timestamp_cols DESC, table_schema, table_name;

-- 3) Tabelas "audit trail" (history/event/version/audit/log) com BUDGET_ID e TIMESTAMP
WITH cols AS (
    SELECT
        table_schema,
        table_name,
        MAX(IFF(column_name = 'BUDGET_ID', 1, 0)) AS has_budget_id,
        SUM(IFF(data_type ILIKE 'TIMESTAMP%', 1, 0)) AS timestamp_cols,
        LISTAGG(IFF(data_type ILIKE 'TIMESTAMP%', column_name, NULL), ', ') WITHIN GROUP (ORDER BY column_name) AS timestamp_col_names
    FROM CAPIM_DATA.INFORMATION_SCHEMA.COLUMNS
    GROUP BY 1, 2
)
SELECT
    table_schema,
    table_name,
    timestamp_cols,
    timestamp_col_names
FROM cols
WHERE has_budget_id = 1
  AND timestamp_cols > 0
  AND (
        table_name ILIKE '%HIST%'
        OR table_name ILIKE '%EVENT%'
        OR table_name ILIKE '%AUDIT%'
        OR table_name ILIKE '%LOG%'
        OR table_name ILIKE '%VERSION%'
        OR table_name ILIKE '%ACTIV%'
  )
ORDER BY timestamp_cols DESC, table_schema, table_name;

-- 4) Colunas TIMESTAMP "approved_*" (sem filtrar por budget) — pode existir um log genérico
SELECT
    table_schema,
    table_name,
    column_name,
    data_type
FROM CAPIM_DATA.INFORMATION_SCHEMA.COLUMNS
WHERE data_type ILIKE 'TIMESTAMP%'
  AND (
        column_name ILIKE '%APPROV%'
        OR column_name ILIKE '%APPROVED%'
        OR column_name ILIKE '%APPROVAL%'
  )
  AND table_schema IN ('DASH_PRODUCTION', 'SOURCE_STAGING', 'CAPIM_PRODUCTION', 'RESTRICTED')
ORDER BY table_schema, table_name, column_name;

-- 5) Inventário: quais tabelas/views têm BUDGET_ID? (para inspecionar candidatos)
SELECT
    c.table_schema,
    c.table_name,
    t.table_type
FROM CAPIM_DATA.INFORMATION_SCHEMA.COLUMNS c
JOIN CAPIM_DATA.INFORMATION_SCHEMA.TABLES t
  ON t.table_schema = c.table_schema
 AND t.table_name = c.table_name
WHERE c.column_name = 'BUDGET_ID'
  AND c.table_schema IN ('DASH_PRODUCTION', 'SOURCE_STAGING', 'CAPIM_ANALYTICS', 'INTERMEDIATE')
ORDER BY c.table_schema, c.table_name;

-- 6) Para tabelas com BUDGET_ID: listar colunas TIMESTAMP disponíveis (mesmo sem status)
WITH per_table AS (
    SELECT
        table_schema,
        table_name,
        SUM(IFF(data_type ILIKE 'TIMESTAMP%', 1, 0)) AS timestamp_cols,
        LISTAGG(IFF(data_type ILIKE 'TIMESTAMP%', column_name, NULL), ', ') WITHIN GROUP (ORDER BY column_name) AS timestamp_col_names
    FROM CAPIM_DATA.INFORMATION_SCHEMA.COLUMNS
    WHERE (table_schema, table_name) IN (
        SELECT DISTINCT table_schema, table_name
        FROM CAPIM_DATA.INFORMATION_SCHEMA.COLUMNS
        WHERE column_name = 'BUDGET_ID'
          AND table_schema IN ('DASH_PRODUCTION', 'SOURCE_STAGING', 'CAPIM_ANALYTICS', 'INTERMEDIATE')
    )
    GROUP BY 1, 2
)
SELECT *
FROM per_table
WHERE timestamp_cols > 0
ORDER BY timestamp_cols DESC, table_schema, table_name;

