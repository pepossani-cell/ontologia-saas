-- Audit — TAG: depurar premissa “data de liquidação” vs status — v1
--
-- Objetivo:
-- - Verificar, com evidência, a premissa operacional:
--   - a data de liquidação aparece quase sempre no modo “liquidado”
--   - e tende a ser nula no modo “agenda/posição”.
--
-- Saídas:
-- 1) Contagens por status + taxa de nulos
-- 2) Exceções (status incompatível com nulidade da data)
--
-- Referências (repo):
-- - `docs/reference/TAG_RECEIVABLES_AGENDAS.md`

WITH sources AS (
  SELECT
    'restricted'::TEXT AS src,
    t.status,
    t.due_date,
    t.settlement_date
  FROM CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS t

  UNION ALL

  SELECT
    'source_staging'::TEXT AS src,
    t.status,
    t.due_date,
    t.settlement_date
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS t
),

by_status AS (
  SELECT
    'by_status'::TEXT AS section,
    src,
    status,
    COUNT(*)::NUMBER AS rows_cnt,
    COUNT_IF(settlement_date IS NULL)::NUMBER AS settlement_date_null_cnt,
    ROUND(100 * COUNT_IF(settlement_date IS NULL) / NULLIF(COUNT(*),0), 2) AS settlement_date_null_pct,
    COUNT_IF(due_date IS NULL)::NUMBER AS due_date_null_cnt,
    ROUND(100 * COUNT_IF(due_date IS NULL) / NULLIF(COUNT(*),0), 2) AS due_date_null_pct,
    NULL::DATE AS settlement_date,
    NULL::DATE AS due_date
  FROM sources
  GROUP BY 1,2,3
),

exceptions AS (
  SELECT
    'exceptions'::TEXT AS section,
    src,
    status,
    COUNT(*)::NUMBER AS rows_cnt,
    NULL::NUMBER AS settlement_date_null_cnt,
    NULL::FLOAT AS settlement_date_null_pct,
    NULL::NUMBER AS due_date_null_cnt,
    NULL::FLOAT AS due_date_null_pct,
    settlement_date,
    due_date
  FROM sources
  WHERE (status <> 'settled' AND settlement_date IS NOT NULL)
     OR (status = 'settled' AND settlement_date IS NULL)
  GROUP BY 1,2,3,9,10
),

out AS (
  SELECT * FROM by_status
  UNION ALL
  SELECT * FROM exceptions
)

SELECT *
FROM out
ORDER BY
  section,
  src,
  status,
  rows_cnt DESC,
  settlement_date DESC NULLS LAST
;

