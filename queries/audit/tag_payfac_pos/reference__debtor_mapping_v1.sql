-- reference__debtor_mapping_v1.sql
-- Categoria: reference
-- Descrição: Mapeamento de debtors (credenciadoras) em todos os loads
-- Promovido de: scratchpad.sql (BEGIN_EDA_DLT_TAG_DEBTOR_MAPPING_ALL_LOADS_V1)
-- Referência: docs/eda/tag_payfac_pos/notes/2026-01-29__DLT_TAG__consolidado.md (TEMA 4)

/* Objetivo:
   - Mapeamento completo de debtors (CNPJs) em toda a RECEIVABLES_AGENDA.
   - Medir:
     - quantos `debtor` distintos existem
     - quais dominam por volume
     - cobertura do dicionário interno (`SOURCE_RECEIVABLE_DEBTORS`)
     - lista dos principais debtors sem nome (para enriquecer fallback)

   Fallback recomendado:
   - 40634135000123 → CAPIM TECNOLOGIA E SERVICOS LTDA
*/

WITH
base AS (
  SELECT
    debtor::TEXT AS debtor,
    COUNT(*)::NUMBER AS rows_cnt,
    COUNT(DISTINCT clinic_id)::NUMBER AS clinics_cnt,
    COUNT(DISTINCT unique_id)::NUMBER AS unique_ids_cnt
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA
  WHERE debtor IS NOT NULL
  GROUP BY 1
),
dict AS (
  SELECT
    cnpj::TEXT AS debtor,
    debtor_name
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS
),
enriched AS (
  SELECT
    b.*,
    d.debtor_name
  FROM base b
  LEFT JOIN dict d
    ON d.debtor = b.debtor
),
summary AS (
  SELECT
    'summary'::TEXT AS section,
    COUNT(*)::NUMBER AS distinct_debtors_cnt,
    SUM(rows_cnt)::NUMBER AS rows_cnt,
    SUM(unique_ids_cnt)::NUMBER AS unique_ids_cnt,
    SUM(clinics_cnt)::NUMBER AS clinics_cnt,
    ROUND(100 * SUM(IFF(debtor_name IS NOT NULL, rows_cnt, 0)) / NULLIF(SUM(rows_cnt),0), 4) AS pct_rows_with_name,
    ROUND(100 * SUM(IFF(debtor_name IS NOT NULL, unique_ids_cnt, 0)) / NULLIF(SUM(unique_ids_cnt),0), 4) AS pct_unique_ids_with_name,
    NULL::VARIANT AS details
  FROM enriched
),
top_debtors AS (
  SELECT
    'top_debtors'::TEXT AS section,
    NULL::NUMBER AS distinct_debtors_cnt,
    rows_cnt,
    unique_ids_cnt,
    clinics_cnt,
    NULL::FLOAT AS pct_rows_with_name,
    NULL::FLOAT AS pct_unique_ids_with_name,
    OBJECT_CONSTRUCT(
      'debtor', debtor,
      'debtor_name', debtor_name,
      'rows_cnt', rows_cnt,
      'unique_ids_cnt', unique_ids_cnt,
      'clinics_cnt', clinics_cnt,
      'has_name', IFF(debtor_name IS NOT NULL, TRUE, FALSE)
    ) AS details
  FROM enriched
  QUALIFY ROW_NUMBER() OVER (ORDER BY rows_cnt DESC) <= 30
),
top_missing_names AS (
  SELECT
    'top_missing_names'::TEXT AS section,
    NULL::NUMBER AS distinct_debtors_cnt,
    rows_cnt,
    unique_ids_cnt,
    clinics_cnt,
    NULL::FLOAT AS pct_rows_with_name,
    NULL::FLOAT AS pct_unique_ids_with_name,
    OBJECT_CONSTRUCT(
      'debtor', debtor,
      'rows_cnt', rows_cnt,
      'unique_ids_cnt', unique_ids_cnt,
      'clinics_cnt', clinics_cnt
    ) AS details
  FROM enriched
  WHERE debtor_name IS NULL
  QUALIFY ROW_NUMBER() OVER (ORDER BY rows_cnt DESC) <= 30
),
out AS (
  SELECT * FROM summary
  UNION ALL
  SELECT * FROM top_debtors
  UNION ALL
  SELECT * FROM top_missing_names
)
SELECT *
FROM out
ORDER BY section, rows_cnt DESC NULLS LAST
;
