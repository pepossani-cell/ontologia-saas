-- Scratchpad da EDA: tag_payfac_pos
--
-- Regra de conduta:
-- - Ao atuar nesta EDA, use ESTE scratchpad (e não `queries/audit/scratchpad.sql`).
-- - Este arquivo é transitório. Antes de commitar, migre o que estabilizar para:
--   - `queries/audit/tag_payfac_pos/...` (sanidade, invariantes, drift)
--   - `queries/studies/tag_payfac_pos/...` (análises reexecutáveis)
--   - `docs/reference/...` (semântica/contratos)
--
-- Convenção de blocos (runner):
--   python -m src.cli.run_scratchpad_block --scratchpad eda/tag_payfac_pos/scratchpad.sql --block <NOME>
--
-- Formato:
--   -- BEGIN_<NOME_DO_BLOCO>
--   <SQL>
--   -- END_<NOME_DO_BLOCO>
--
-- Dica: padronize nomes como `EDA_TAG_PAYFAC_POS__<ASSUNTO>_V1`.
--
-- BEGIN_EDA_TAG_PAYFAC_POS__EXEMPLO_V1
select 'example' as SECTION;
-- END_EDA_TAG_PAYFAC_POS__EXEMPLO_V1

-- BEGIN_EDA_TAG_PAYFAC_POS__DLT_TAG__DISCOVER_OPTIN_TABLES_V1
/* Objetivo:
  - Descobrir se existe, no DLT (schema TAG), alguma tabela explicitamente sobre opt-in/anuência/consentimento.
  - Isto ajuda a ancorar o "primeiro opt-in" em uma fonte canônica no DLT (em vez do tabular SOURCE_STAGING).
*/
WITH tables AS (
  SELECT
    table_catalog,
    table_schema,
    table_name,
    table_type,
    created,
    last_altered
  FROM DLT_DATA.INFORMATION_SCHEMA.TABLES
  WHERE table_schema = 'TAG'
)
SELECT
  'optin_tables'::TEXT AS section,
  *
FROM tables
WHERE
  table_name ILIKE '%OPTIN%'
  OR table_name ILIKE '%CONSENT%'
  OR table_name ILIKE '%AUTH%'
  OR table_name ILIKE '%GRANT%'
  OR table_name ILIKE '%REQUEST%'
ORDER BY table_name
;
-- END_EDA_TAG_PAYFAC_POS__DLT_TAG__DISCOVER_OPTIN_TABLES_V1

-- BEGIN_EDA_TAG_PAYFAC_POS__DLT_TAG__DISCOVER_OPTIN_COLUMNS_V1
/* Objetivo:
  - Varrer colunas do schema TAG no DLT para achar campos que representem:
    opt-in, consentimento, autorização, request, client/merchant document.
  - A saída guia qual tabela realmente carrega o evento de opt-in.
*/
WITH cols AS (
  SELECT
    table_catalog,
    table_schema,
    table_name,
    column_name,
    data_type
  FROM DLT_DATA.INFORMATION_SCHEMA.COLUMNS
  WHERE table_schema = 'TAG'
),
hits AS (
  SELECT 'optin'::TEXT AS keyword, * FROM cols WHERE column_name ILIKE '%OPTIN%'
  UNION ALL SELECT 'consent'::TEXT AS keyword, * FROM cols WHERE column_name ILIKE '%CONSENT%'
  UNION ALL SELECT 'auth'::TEXT AS keyword, * FROM cols WHERE column_name ILIKE '%AUTH%'
  UNION ALL SELECT 'grant'::TEXT AS keyword, * FROM cols WHERE column_name ILIKE '%GRANT%'
  UNION ALL SELECT 'request'::TEXT AS keyword, * FROM cols WHERE column_name ILIKE '%REQUEST%'
  UNION ALL SELECT 'merchant'::TEXT AS keyword, * FROM cols WHERE column_name ILIKE '%MERCHANT%'
  UNION ALL SELECT 'document'::TEXT AS keyword, * FROM cols WHERE column_name ILIKE '%DOCUMENT%'
  UNION ALL SELECT 'cpf_cnpj'::TEXT AS keyword, * FROM cols WHERE column_name ILIKE '%CPF%' OR column_name ILIKE '%CNPJ%'
)
SELECT
  'optin_columns'::TEXT AS section,
  *
FROM hits
ORDER BY table_name, keyword, column_name
;
-- END_EDA_TAG_PAYFAC_POS__DLT_TAG__DISCOVER_OPTIN_COLUMNS_V1

-- BEGIN_EDA_TAG_PAYFAC_POS__DLT_TAG__OPTIN__SCHEMA_AND_SAMPLE_V1
/* Objetivo:
  - Inspecionar o schema e uma amostra de OPTIN_REQUESTS/OPTIN_RESULTS
  - Identificar:
    - timestamp do evento (request/result)
    - chaves (documento da clínica, alvo do opt-in)
    - granularidade (se existe por adquirente/registradora/etc.)
*/
WITH cols AS (
  SELECT
    table_name,
    column_name,
    data_type,
    ordinal_position
  FROM DLT_DATA.INFORMATION_SCHEMA.COLUMNS
  WHERE table_schema = 'TAG'
    AND table_name IN ('OPTIN_REQUESTS', 'OPTIN_RESULTS')
),
schema_out AS (
  SELECT
    'optin_schema'::TEXT AS section,
    table_name,
    column_name,
    data_type,
    ordinal_position,
    NULL::TEXT AS _dlt_load_id,
    NULL::TEXT AS clinic_document,
    NULL::TEXT AS clean_clinic_document,
    NULL::NUMBER AS optin_status,
    NULL::TEXT AS optin_response_shape
  FROM cols
),
requests_sample AS (
  SELECT
    'optin_requests_sample'::TEXT AS section,
    'OPTIN_REQUESTS'::TEXT AS table_name,
    NULL::TEXT AS column_name,
    NULL::TEXT AS data_type,
    NULL::NUMBER AS ordinal_position,
    TO_VARCHAR(r._dlt_load_id) AS _dlt_load_id,
    r.clinic_document,
    r.clean_clinic_document,
    r.optin_status,
    IFF(TYPEOF(r.optin_response) = 'OBJECT', ARRAY_TO_STRING(OBJECT_KEYS(r.optin_response), ','), TYPEOF(r.optin_response)) AS optin_response_shape
  FROM DLT_DATA.TAG.OPTIN_REQUESTS r
  QUALIFY ROW_NUMBER() OVER (ORDER BY r._dlt_load_id DESC) <= 50
),
results_sample AS (
  SELECT
    'optin_results_sample'::TEXT AS section,
    'OPTIN_RESULTS'::TEXT AS table_name,
    NULL::TEXT AS column_name,
    NULL::TEXT AS data_type,
    NULL::NUMBER AS ordinal_position,
    TO_VARCHAR(r._dlt_load_id) AS _dlt_load_id,
    r.clinic_document,
    r.clean_clinic_document,
    r.optin_status,
    IFF(TYPEOF(r.optin_response) = 'OBJECT', ARRAY_TO_STRING(OBJECT_KEYS(r.optin_response), ','), TYPEOF(r.optin_response)) AS optin_response_shape
  FROM DLT_DATA.TAG.OPTIN_RESULTS r
  QUALIFY ROW_NUMBER() OVER (ORDER BY r._dlt_load_id DESC) <= 50
),
out AS (
  SELECT * FROM schema_out
  UNION ALL
  SELECT * FROM requests_sample
  UNION ALL
  SELECT * FROM results_sample
)
SELECT *
FROM out
ORDER BY
  section,
  table_name,
  ordinal_position,
  _dlt_load_id
;
-- END_EDA_TAG_PAYFAC_POS__DLT_TAG__OPTIN__SCHEMA_AND_SAMPLE_V1

-- BEGIN_EDA_TAG_PAYFAC_POS__DLT_TAG__OPTIN__FLATTEN_PROFILE_V1
/* Objetivo:
  - Descobrir o schema do array `optin_response:optIns` (quais chaves existem).
  - Extrair `createdAt` do opt-in e campos candidatos para identificar a credenciadora/alvo.
*/
WITH base AS (
  SELECT
    r.clinic_id,
    r.clean_clinic_document,
    r.optin_status,
    TRY_TO_TIMESTAMP_NTZ(r.optin_response:createdAt::TEXT) AS optin_created_at,
    r.optin_response
  FROM DLT_DATA.TAG.OPTIN_RESULTS r
  WHERE r.optin_response IS NOT NULL
),
flat AS (
  SELECT
    b.clinic_id,
    b.clean_clinic_document,
    b.optin_status,
    b.optin_created_at,
    f.index AS optin_idx,
    f.value AS optin_item
  FROM base b,
  LATERAL FLATTEN(input => b.optin_response:optIns) f
),
out AS (
  SELECT
    'optin_flatten_profile'::TEXT AS section,
    clinic_id,
    clean_clinic_document,
    optin_status,
    optin_created_at,
    optin_idx,
    IFF(TYPEOF(optin_item) = 'OBJECT', ARRAY_TO_STRING(OBJECT_KEYS(optin_item), ','), TYPEOF(optin_item)) AS optin_item_keys,

    /* Campos "tentativos" (podem não existir; servem para descobrir) */
    optin_item:acquirerDocument::TEXT AS acquirer_document,
    optin_item:acquirerName::TEXT AS acquirer_name,
    optin_item:participantDocument::TEXT AS participant_document,
    optin_item:participantName::TEXT AS participant_name,
    optin_item:debtor::TEXT AS debtor,
    optin_item:debtorName::TEXT AS debtor_name,
    optin_item:status::TEXT AS item_status,
    optin_item:optinStatus::TEXT AS item_optin_status,
    optin_item:createdAt::TEXT AS item_created_at_raw
  FROM flat
)
SELECT *
FROM out
QUALIFY ROW_NUMBER() OVER (ORDER BY optin_created_at DESC NULLS LAST, clinic_id, optin_idx) <= 200
;
-- END_EDA_TAG_PAYFAC_POS__DLT_TAG__OPTIN__FLATTEN_PROFILE_V1

-- BEGIN_EDA_TAG_PAYFAC_POS__DLT_TAG__OPTIN_REQUESTS__CREATED_AT_RANGE_V1
/* Objetivo:
  - Medir cobertura temporal de OPTIN_REQUESTS via optin_response:createdAt
  - Verificar quantas linhas têm optIns (array) e qual o tamanho típico.
*/
WITH base AS (
  SELECT
    TRY_TO_TIMESTAMP_NTZ(r.optin_response:createdAt::TEXT) AS optin_created_at,
    IFF(r.optin_response:optIns IS NULL, 0, 1) AS has_optins_array,
    ARRAY_SIZE(r.optin_response:optIns)::NUMBER AS optins_len
  FROM DLT_DATA.TAG.OPTIN_REQUESTS r
  WHERE r.optin_response IS NOT NULL
)
SELECT
  'optin_requests_range'::TEXT AS section,
  COUNT(*)::NUMBER AS rows_cnt,
  COUNT_IF(optin_created_at IS NOT NULL)::NUMBER AS rows_with_created_at,
  MIN(optin_created_at) AS min_optin_created_at,
  MAX(optin_created_at) AS max_optin_created_at,
  COUNT_IF(has_optins_array = 1)::NUMBER AS rows_with_optins_array,
  APPROX_PERCENTILE(optins_len, 0.5) AS p50_optins_len,
  APPROX_PERCENTILE(optins_len, 0.9) AS p90_optins_len,
  MAX(optins_len) AS max_optins_len
FROM base
;
-- END_EDA_TAG_PAYFAC_POS__DLT_TAG__OPTIN_REQUESTS__CREATED_AT_RANGE_V1

-- BEGIN_EDA_TAG_PAYFAC_POS__DLT_TAG__OPTIN_REQUESTS__FLATTEN_PROFILE_V1
/* Objetivo:
  - Descobrir o schema do array `optin_response:optIns` em OPTIN_REQUESTS
  - Extrair campos aninhados que identifiquem a credenciadora alvo (para mapear em `debtor`)
*/
WITH base AS (
  SELECT
    r.clinic_id,
    r.clean_clinic_document,
    r.optin_status,
    TRY_TO_TIMESTAMP_NTZ(r.optin_response:createdAt::TEXT) AS optin_created_at,
    r.optin_response
  FROM DLT_DATA.TAG.OPTIN_REQUESTS r
  WHERE r.optin_response IS NOT NULL
),
flat AS (
  SELECT
    b.clinic_id,
    b.clean_clinic_document,
    b.optin_status,
    b.optin_created_at,
    f.index AS optin_idx,
    f.value AS optin_item
  FROM base b,
  LATERAL FLATTEN(input => b.optin_response:optIns) f
)
SELECT
  'optin_requests_flatten'::TEXT AS section,
  clinic_id,
  clean_clinic_document,
  optin_status,
  optin_created_at,
  optin_idx,
  IFF(TYPEOF(optin_item) = 'OBJECT', ARRAY_TO_STRING(OBJECT_KEYS(optin_item), ','), TYPEOF(optin_item)) AS optin_item_keys,

  /* Chaves dos objetos aninhados (para descobrir caminhos) */
  IFF(TYPEOF(optin_item:acquirer) = 'OBJECT', ARRAY_TO_STRING(OBJECT_KEYS(optin_item:acquirer), ','), TYPEOF(optin_item:acquirer)) AS acquirer_keys,
  IFF(TYPEOF(optin_item:origin) = 'OBJECT', ARRAY_TO_STRING(OBJECT_KEYS(optin_item:origin), ','), TYPEOF(optin_item:origin)) AS origin_keys,
  IFF(TYPEOF(optin_item:requester) = 'OBJECT', ARRAY_TO_STRING(OBJECT_KEYS(optin_item:requester), ','), TYPEOF(optin_item:requester)) AS requester_keys,

  /* Valores raw (quando o campo é string/escala, não objeto) */
  optin_item:acquirer::TEXT AS acquirer_raw,
  optin_item:origin::TEXT AS origin_raw,
  optin_item:requester::TEXT AS requester_raw,
  optin_item:originKey::TEXT AS origin_key,
  optin_item:key::TEXT AS item_key,
  optin_item:processKey::TEXT AS item_process_key,

  /* Tentativas de campos comuns em APIs (podem ser NULL) */
  optin_item:acquirer:document::TEXT AS acquirer_document,
  optin_item:acquirer:documentNumber::TEXT AS acquirer_document_number,
  optin_item:acquirer:cnpj::TEXT AS acquirer_cnpj,
  optin_item:acquirer:name::TEXT AS acquirer_name,

  optin_item:origin:document::TEXT AS origin_document,
  optin_item:origin:documentNumber::TEXT AS origin_document_number,
  optin_item:origin:cnpj::TEXT AS origin_cnpj,
  optin_item:origin:name::TEXT AS origin_name,

  optin_item:status::TEXT AS item_status,
  optin_item:consentType::TEXT AS consent_type,
  optin_item:paymentScheme::TEXT AS payment_scheme,
  optin_item:createdAt::TEXT AS item_created_at_raw,
  optin_item:startDate::TEXT AS item_start_date_raw,
  optin_item:endDate::TEXT AS item_end_date_raw
FROM flat
QUALIFY ROW_NUMBER() OVER (ORDER BY optin_created_at DESC NULLS LAST, clinic_id, optin_idx) <= 200
;
-- END_EDA_TAG_PAYFAC_POS__DLT_TAG__OPTIN_REQUESTS__FLATTEN_PROFILE_V1

-- BEGIN_EDA_TAG_PAYFAC_POS__DLT_TAG__OPTIN_REQUESTS__OPTIN_ITEM_JSON_SAMPLE_V1
/* Objetivo:
  - Inspecionar rapidamente o JSON bruto de um optin_item (flatten do optIns)
  - Descobrir como o "alvo" do consentimento é representado (acquirer/origin/originKey/etc.)
*/
WITH base AS (
  SELECT
    r.clinic_id,
    r.clean_clinic_document,
    TRY_TO_TIMESTAMP_NTZ(r.optin_response:createdAt::TEXT) AS optin_created_at,
    r.optin_response
  FROM DLT_DATA.TAG.OPTIN_REQUESTS r
  WHERE r.optin_response IS NOT NULL
),
flat AS (
  SELECT
    b.clinic_id,
    b.clean_clinic_document,
    b.optin_created_at,
    f.value AS optin_item
  FROM base b,
  LATERAL FLATTEN(input => b.optin_response:optIns) f
)
SELECT
  'optin_item_json_sample'::TEXT AS section,
  clinic_id,
  clean_clinic_document,
  optin_created_at,
  optin_item:consentType::TEXT AS consent_type,
  optin_item:status::TEXT AS item_status,
  optin_item:origin::TEXT AS origin_raw,
  optin_item:requester::TEXT AS requester_raw,
  optin_item:acquirer::TEXT AS acquirer_raw,
  optin_item:originKey::TEXT AS origin_key,
  optin_item:key::TEXT AS item_key,
  LEFT(TO_VARCHAR(optin_item), 2000) AS optin_item_json_snippet
FROM flat
QUALIFY ROW_NUMBER() OVER (ORDER BY optin_created_at DESC NULLS LAST, clinic_id) <= 30
;
-- END_EDA_TAG_PAYFAC_POS__DLT_TAG__OPTIN_REQUESTS__OPTIN_ITEM_JSON_SAMPLE_V1

-- BEGIN_EDA_TAG_PAYFAC_POS__DLT_TAG__MYOPIA_TEMPORAL__OPTIN_VS_DATES_V1
/* Objetivo:
  Testar a hipótese "miopia temporal":
  - Para debtors Stone/PagarMe, a TAG (DLT) mostraria recebíveis com datas bem anteriores ao 1º opt-in.
  - Para outros debtors, a TAG tenderia a mostrar apenas recebíveis "a partir do opt-in".

  Estratégia:
  - Âncora "primeiro opt-in" por clínica: MIN(optin_response:createdAt) em OPTIN_REQUESTS.
  - Recorte TAG: latest load da view DLT enriquecida (para refletir a "posição" mais recente).
  - Proxy temporal do "histórico observado":
    - min_due_date (nível obrigação; vencimento original)
    - min_settlement_date_non_rejected (nível liquidação; efetivo)
*/
WITH optin AS (
  SELECT
    clinic_id,
    MIN(TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT)) AS first_optin_at,
    MAX(TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT)) AS last_optin_at,
    COUNT(*)::NUMBER AS optin_rows_cnt
  FROM DLT_DATA.TAG.OPTIN_REQUESTS
  WHERE optin_response IS NOT NULL
    AND TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT) IS NOT NULL
  GROUP BY 1
),
dlt_latest AS (
  SELECT
    clinic_id,
    debtor,
    debtor_name,
    MIN(due_date) AS min_due_date,
    MIN(min_settlement_date_non_rejected) AS min_settlement_date_non_rejected,
    COUNT(DISTINCT unique_id)::NUMBER AS unique_ids_cnt,
    COUNT(*)::NUMBER AS rows_cnt
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE is_latest_load = TRUE
  GROUP BY 1,2,3
),
joined AS (
  SELECT
    d.*,
    o.first_optin_at,
    CAST(o.first_optin_at AS DATE) AS first_optin_date,
    o.last_optin_at,
    o.optin_rows_cnt,
    IFF(
      d.debtor IN ('16501555000157', '18727053000174')
      OR LOWER(COALESCE(d.debtor_name,'')) LIKE '%stone%'
      OR LOWER(COALESCE(d.debtor_name,'')) LIKE '%pagar.me%'
      OR LOWER(COALESCE(d.debtor_name,'')) LIKE '%pagarme%',
      'stone_pagarme',
      'other'
    ) AS debtor_group,
    IFF(o.first_optin_at IS NOT NULL, TRUE, FALSE) AS has_optin,
    IFF(o.first_optin_at IS NOT NULL AND d.min_due_date < CAST(o.first_optin_at AS DATE), TRUE, FALSE) AS has_due_before_optin,
    IFF(o.first_optin_at IS NOT NULL AND d.min_settlement_date_non_rejected < CAST(o.first_optin_at AS DATE), TRUE, FALSE) AS has_settlement_before_optin,
    DATEDIFF('day', CAST(o.first_optin_at AS DATE), d.min_due_date) AS delta_days_due_minus_optin,
    DATEDIFF('day', CAST(o.first_optin_at AS DATE), d.min_settlement_date_non_rejected) AS delta_days_settlement_minus_optin
  FROM dlt_latest d
  LEFT JOIN optin o
    ON o.clinic_id = d.clinic_id
),
by_group AS (
  SELECT
    'by_group'::TEXT AS section,
    debtor_group,
    NULL::TEXT AS debtor,
    NULL::TEXT AS debtor_name,
    COUNT(*)::NUMBER AS clinic_debtor_pairs_cnt,
    COUNT(DISTINCT clinic_id)::NUMBER AS clinics_cnt,
    COUNT_IF(has_optin)::NUMBER AS pairs_with_optin_cnt,
    COUNT_IF(NOT has_optin)::NUMBER AS pairs_without_optin_cnt,
    COUNT_IF(has_due_before_optin)::NUMBER AS pairs_due_before_optin_cnt,
    COUNT_IF(has_settlement_before_optin)::NUMBER AS pairs_settlement_before_optin_cnt,
    (COUNT_IF(has_due_before_optin) / NULLIF(COUNT_IF(has_optin), 0))::FLOAT AS pct_due_before_optin,
    (COUNT_IF(has_settlement_before_optin) / NULLIF(COUNT_IF(has_optin), 0))::FLOAT AS pct_settlement_before_optin,
    APPROX_PERCENTILE(delta_days_due_minus_optin, 0.5) AS p50_delta_days_due_minus_optin,
    APPROX_PERCENTILE(delta_days_settlement_minus_optin, 0.5) AS p50_delta_days_settlement_minus_optin
  FROM joined
  GROUP BY 1,2,3,4
),
by_debtor AS (
  SELECT
    'by_debtor'::TEXT AS section,
    debtor_group,
    debtor,
    debtor_name,
    COUNT(*)::NUMBER AS clinic_debtor_pairs_cnt,
    COUNT(DISTINCT clinic_id)::NUMBER AS clinics_cnt,
    COUNT_IF(has_optin)::NUMBER AS pairs_with_optin_cnt,
    COUNT_IF(NOT has_optin)::NUMBER AS pairs_without_optin_cnt,
    COUNT_IF(has_due_before_optin)::NUMBER AS pairs_due_before_optin_cnt,
    COUNT_IF(has_settlement_before_optin)::NUMBER AS pairs_settlement_before_optin_cnt,
    (COUNT_IF(has_due_before_optin) / NULLIF(COUNT_IF(has_optin), 0))::FLOAT AS pct_due_before_optin,
    (COUNT_IF(has_settlement_before_optin) / NULLIF(COUNT_IF(has_optin), 0))::FLOAT AS pct_settlement_before_optin,
    APPROX_PERCENTILE(delta_days_due_minus_optin, 0.5) AS p50_delta_days_due_minus_optin,
    APPROX_PERCENTILE(delta_days_settlement_minus_optin, 0.5) AS p50_delta_days_settlement_minus_optin
  FROM joined
  GROUP BY 1,2,3,4
)
SELECT * FROM by_group
UNION ALL
SELECT * FROM by_debtor
ORDER BY
  section,
  debtor_group,
  clinic_debtor_pairs_cnt DESC
;
-- END_EDA_TAG_PAYFAC_POS__DLT_TAG__MYOPIA_TEMPORAL__OPTIN_VS_DATES_V1

-- BEGIN_EDA_TAG_PAYFAC_POS__DLT_TAG__MYOPIA_TEMPORAL__BY_OPTIN_COHORT_V1
/* Objetivo:
  Refinar o teste por coorte do 1º opt-in:
  - Se a miopia for "temporal", em coortes recentes de opt-in devemos ver:
    - Stone/PagarMe ainda com evidência pré-optin
    - Outros debtors com evidência pré-optin bem menor (idealmente ~0 se houver truncamento duro)

  Recorte:
  - Apenas pares clínica×debtor com opt-in conhecido.
  - Latest load da view enriquecida.
*/
WITH optin AS (
  SELECT
    clinic_id,
    MIN(TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT)) AS first_optin_at
  FROM DLT_DATA.TAG.OPTIN_REQUESTS
  WHERE optin_response IS NOT NULL
    AND TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT) IS NOT NULL
  GROUP BY 1
),
dlt_latest AS (
  SELECT
    clinic_id,
    debtor,
    debtor_name,
    MIN(due_date) AS min_due_date,
    MIN(min_settlement_date_non_rejected) AS min_settlement_date_non_rejected
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE is_latest_load = TRUE
  GROUP BY 1,2,3
),
joined AS (
  SELECT
    d.clinic_id,
    d.debtor,
    d.debtor_name,
    d.min_due_date,
    d.min_settlement_date_non_rejected,
    o.first_optin_at,
    DATE_TRUNC('month', o.first_optin_at)::DATE AS first_optin_month,
    CAST(o.first_optin_at AS DATE) AS first_optin_date,
    IFF(
      d.debtor IN ('16501555000157', '18727053000174')
      OR LOWER(COALESCE(d.debtor_name,'')) LIKE '%stone%'
      OR LOWER(COALESCE(d.debtor_name,'')) LIKE '%pagar.me%'
      OR LOWER(COALESCE(d.debtor_name,'')) LIKE '%pagarme%',
      'stone_pagarme',
      'other'
    ) AS debtor_group,
    IFF(d.debtor = '40634135000123', TRUE, FALSE) AS is_capim_debtor,
    IFF(d.min_due_date < CAST(o.first_optin_at AS DATE), TRUE, FALSE) AS has_due_before_optin,
    IFF(d.min_settlement_date_non_rejected < CAST(o.first_optin_at AS DATE), TRUE, FALSE) AS has_settlement_before_optin
  FROM dlt_latest d
  JOIN optin o
    ON o.clinic_id = d.clinic_id
),
by_group_cohort AS (
  SELECT
    'by_group_cohort'::TEXT AS section,
    first_optin_month,
    debtor_group,
    IFF(is_capim_debtor, 'capim', 'non_capim') AS debtor_is_capim_bucket,
    COUNT(*)::NUMBER AS clinic_debtor_pairs_cnt,
    COUNT(DISTINCT clinic_id)::NUMBER AS clinics_cnt,
    COUNT_IF(has_due_before_optin)::NUMBER AS pairs_due_before_optin_cnt,
    COUNT_IF(has_settlement_before_optin)::NUMBER AS pairs_settlement_before_optin_cnt,
    (COUNT_IF(has_due_before_optin) / NULLIF(COUNT(*), 0))::FLOAT AS pct_due_before_optin,
    (COUNT_IF(has_settlement_before_optin) / NULLIF(COUNT(*), 0))::FLOAT AS pct_settlement_before_optin
  FROM joined
  GROUP BY 1,2,3,4
),
by_group_cohort_recent AS (
  SELECT * FROM by_group_cohort
  WHERE first_optin_month >= '2025-11-01'::DATE
)
SELECT *
FROM by_group_cohort_recent
ORDER BY first_optin_month, debtor_group, debtor_is_capim_bucket
;
-- END_EDA_TAG_PAYFAC_POS__DLT_TAG__MYOPIA_TEMPORAL__BY_OPTIN_COHORT_V1

-- BEGIN_EDA_TAG_PAYFAC_POS__PLOT__TAG_OPTIN_TEMPORAL_MYOPIA_DATA_V1
/* Objetivo:
  Gerar um dataset (CSV) para plotar a “miopia temporal e assimétrica”:
  - Painel A: por coorte do 1º opt-in, % de pares clínica×debtor com settlement < optin (confirmado).
  - Painel B: distribuição de delta_days = (min_settlement_date_non_rejected - first_optin_date).

  Fonte do opt-in:
  - DLT_DATA.TAG.OPTIN_REQUESTS (first_optin_at = MIN(optin_response:createdAt) por clínica)
  Observação: o opt-in modelado é um “Grant” do lojista para a Capim (beneficiary/requester=40634135000123).

  Fonte TAG (DLT):
  - CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 (latest load; liquidações não rejeitadas agregadas).

  Guardrails:
  - Foco em debtors NÃO-Capim (para não confundir o “optin Capim” com a análise de cobertura de terceiros).
  - Usar settlement (confirmado) como eixo primário (o que “já aconteceu”).
  - Coortes recentes (>= 2025-11) para reduzir ruído de períodos pré-estabilização.
*/
WITH optin AS (
  SELECT
    clinic_id,
    MIN(TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT)) AS first_optin_at
  FROM DLT_DATA.TAG.OPTIN_REQUESTS
  WHERE optin_response IS NOT NULL
    AND TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT) IS NOT NULL
  GROUP BY 1
),
dlt_latest_pairs AS (
  SELECT
    d.clinic_id,
    d.debtor,
    d.debtor_name,
    MIN(d.min_settlement_date_non_rejected) AS min_settlement_date_non_rejected
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 d
  WHERE d.is_latest_load = TRUE
    AND d.debtor IS NOT NULL
    AND d.debtor <> '40634135000123'
  GROUP BY 1,2,3
),
pairs AS (
  SELECT
    p.clinic_id,
    p.debtor,
    p.debtor_name,
    o.first_optin_at,
    CAST(o.first_optin_at AS DATE) AS first_optin_date,
    DATE_TRUNC('month', o.first_optin_at)::DATE AS first_optin_month,
    p.min_settlement_date_non_rejected,
    DATEDIFF('day', CAST(o.first_optin_at AS DATE), p.min_settlement_date_non_rejected) AS delta_days_settlement_minus_optin,
    IFF(
      p.debtor IN ('16501555000157', '18727053000174')
      OR LOWER(COALESCE(p.debtor_name,'')) LIKE '%stone%'
      OR LOWER(COALESCE(p.debtor_name,'')) LIKE '%pagar.me%'
      OR LOWER(COALESCE(p.debtor_name,'')) LIKE '%pagarme%',
      'stone_pagarme',
      'other'
    ) AS debtor_group
  FROM dlt_latest_pairs p
  JOIN optin o
    ON o.clinic_id = p.clinic_id
  WHERE o.first_optin_at IS NOT NULL
    AND p.min_settlement_date_non_rejected IS NOT NULL
    AND DATE_TRUNC('month', o.first_optin_at)::DATE >= '2025-11-01'::DATE
),
cohort AS (
  SELECT
    first_optin_month,
    debtor_group,
    COUNT(*)::NUMBER AS pairs_cnt,
    COUNT_IF(min_settlement_date_non_rejected < first_optin_date)::NUMBER AS pairs_before_cnt,
    (COUNT_IF(min_settlement_date_non_rejected < first_optin_date) / NULLIF(COUNT(*), 0))::FLOAT AS pct_before,
    APPROX_PERCENTILE(delta_days_settlement_minus_optin, 0.5) AS p50_delta_days,
    APPROX_PERCENTILE(delta_days_settlement_minus_optin, 0.9) AS p90_delta_days
  FROM pairs
  GROUP BY 1,2
),
out_cohort AS (
  SELECT
    'cohort'::TEXT AS section,
    first_optin_month,
    debtor_group,
    NULL::NUMBER AS clinic_id,
    NULL::TEXT AS debtor,
    NULL::TEXT AS debtor_name,
    NULL::DATE AS first_optin_date,
    NULL::DATE AS min_settlement_date_non_rejected,
    NULL::NUMBER AS delta_days_settlement_minus_optin,
    pairs_cnt,
    pairs_before_cnt,
    pct_before,
    p50_delta_days,
    p90_delta_days
  FROM cohort
),
out_pairs AS (
  SELECT
    'pairs'::TEXT AS section,
    first_optin_month,
    debtor_group,
    clinic_id,
    debtor,
    debtor_name,
    first_optin_date,
    min_settlement_date_non_rejected,
    delta_days_settlement_minus_optin,
    NULL::NUMBER AS pairs_cnt,
    NULL::NUMBER AS pairs_before_cnt,
    NULL::FLOAT AS pct_before,
    NULL::NUMBER AS p50_delta_days,
    NULL::NUMBER AS p90_delta_days
  FROM pairs
)
SELECT * FROM out_cohort
UNION ALL
SELECT * FROM out_pairs
ORDER BY section, first_optin_month, debtor_group
;
-- END_EDA_TAG_PAYFAC_POS__PLOT__TAG_OPTIN_TEMPORAL_MYOPIA_DATA_V1

-- BEGIN_EDA_TAG_PAYFAC_POS__PLOT__TAG_OPTIN_TEMPORAL_MYOPIA_COHORT_OFFSET_DATA_V1
/* Objetivo (versão "executiva" / mais legível):
  Coortar por mês do 1º opt-in (M = first_optin_month) e, para offsets M-X..M+X,
  mostrar a composição (%) de URs/obrigações liquidadas (settlement) por grupo:
    - Capim
    - Stone/PagarMe
    - Outros

  Definições:
  - Coorte (M): MIN(optin_response:createdAt) por clínica em DLT_DATA.TAG.OPTIN_REQUESTS.
  - Mês do fenômeno: settlement_month = DATE_TRUNC('month', min_settlement_date_non_rejected).
  - Unidade contada: obrigação (unique_id × obligation_key) com settlement não rejeitado.
    (No DLT, settlement é naturalmente nível obrigação; isto é o melhor proxy operacional de UR "liquidada".)

  Guardrails:
  - Deduplicar obrigação entre loads (tomar MIN da settlement_date ao longo dos loads confiáveis).
  - Focar em coortes recentes (>= 2025-11) para reduzir ruído de pipeline pré-estável.
*/
WITH params AS (
  SELECT 6::NUMBER AS x_months
),
optin AS (
  SELECT
    clinic_id,
    MIN(TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT)) AS first_optin_at
  FROM DLT_DATA.TAG.OPTIN_REQUESTS
  WHERE optin_response IS NOT NULL
    AND TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT) IS NOT NULL
  GROUP BY 1
),
obligations_settled AS (
  SELECT
    d.clinic_id,
    d.debtor,
    d.debtor_name,
    d.unique_id,
    d.obligation_key,
    MIN(d.min_settlement_date_non_rejected) AS settlement_date
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 d
  WHERE d.min_settlement_date_non_rejected IS NOT NULL
  GROUP BY 1,2,3,4,5
),
joined AS (
  SELECT
    o.clinic_id,
    o.debtor,
    o.debtor_name,
    o.unique_id,
    o.obligation_key,
    o.settlement_date,
    DATE_TRUNC('month', o.settlement_date)::DATE AS settlement_month,
    op.first_optin_at,
    DATE_TRUNC('month', op.first_optin_at)::DATE AS first_optin_month,
    DATEDIFF('month', DATE_TRUNC('month', op.first_optin_at)::DATE, DATE_TRUNC('month', o.settlement_date)::DATE) AS month_offset,
    CASE
      WHEN o.debtor = '40634135000123' THEN 'capim'
      WHEN o.debtor IN ('16501555000157', '18727053000174') THEN 'stone_pagarme'
      ELSE 'other'
    END AS debtor_group
  FROM obligations_settled o
  JOIN optin op
    ON op.clinic_id = o.clinic_id
  WHERE DATE_TRUNC('month', op.first_optin_at)::DATE >= '2025-11-01'::DATE
    AND op.first_optin_at IS NOT NULL
),
windowed AS (
  SELECT *
  FROM joined
  WHERE month_offset BETWEEN -(SELECT x_months FROM params) AND (SELECT x_months FROM params)
),
agg AS (
  SELECT
    first_optin_month,
    month_offset,
    debtor_group,
    COUNT(*)::NUMBER AS urs_cnt
  FROM windowed
  GROUP BY 1,2,3
),
tot AS (
  SELECT
    first_optin_month,
    month_offset,
    SUM(urs_cnt)::NUMBER AS urs_total_cnt
  FROM agg
  GROUP BY 1,2
),
out AS (
  SELECT
    'cohort_offset'::TEXT AS section,
    a.first_optin_month,
    a.month_offset,
    a.debtor_group,
    a.urs_cnt,
    t.urs_total_cnt,
    (a.urs_cnt / NULLIF(t.urs_total_cnt, 0))::FLOAT AS urs_share
  FROM agg a
  JOIN tot t
    ON t.first_optin_month = a.first_optin_month
   AND t.month_offset = a.month_offset
)
SELECT *
FROM out
ORDER BY first_optin_month, month_offset, debtor_group
;
-- END_EDA_TAG_PAYFAC_POS__PLOT__TAG_OPTIN_TEMPORAL_MYOPIA_COHORT_OFFSET_DATA_V1

-- BEGIN_EDA_TAG_PAYFAC_POS__PLOT__TAG_OPTIN_TEMPORAL_MYOPIA_COHORT_OFFSET_DATA_V2
/* V2:
  - Aumenta janela para M±18 (mais “histórico” à esquerda)
  - Inclui todas as coortes disponíveis no OPTIN_REQUESTS (desde 2025-09)
  - Inclui N de clínicas por coorte (para plot)
*/
WITH params AS (
  SELECT 18::NUMBER AS x_months
),
optin AS (
  SELECT
    clinic_id,
    MIN(TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT)) AS first_optin_at
  FROM DLT_DATA.TAG.OPTIN_REQUESTS
  WHERE optin_response IS NOT NULL
    AND TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT) IS NOT NULL
  GROUP BY 1
),
cohort_sizes AS (
  SELECT
    DATE_TRUNC('month', first_optin_at)::DATE AS first_optin_month,
    COUNT(DISTINCT clinic_id)::NUMBER AS cohort_clinics_cnt
  FROM optin
  WHERE first_optin_at IS NOT NULL
    AND DATE_TRUNC('month', first_optin_at)::DATE >= '2025-09-01'::DATE
  GROUP BY 1
),
obligations_settled AS (
  SELECT
    d.clinic_id,
    d.debtor,
    d.debtor_name,
    d.unique_id,
    d.obligation_key,
    MIN(d.min_settlement_date_non_rejected) AS settlement_date
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 d
  WHERE d.min_settlement_date_non_rejected IS NOT NULL
  GROUP BY 1,2,3,4,5
),
joined AS (
  SELECT
    o.clinic_id,
    o.debtor,
    o.debtor_name,
    o.unique_id,
    o.obligation_key,
    o.settlement_date,
    DATE_TRUNC('month', o.settlement_date)::DATE AS settlement_month,
    op.first_optin_at,
    DATE_TRUNC('month', op.first_optin_at)::DATE AS first_optin_month,
    DATEDIFF('month', DATE_TRUNC('month', op.first_optin_at)::DATE, DATE_TRUNC('month', o.settlement_date)::DATE) AS month_offset,
    CASE
      WHEN o.debtor = '40634135000123' THEN 'capim'
      WHEN o.debtor IN ('16501555000157', '18727053000174') THEN 'stone_pagarme'
      ELSE 'other'
    END AS debtor_group
  FROM obligations_settled o
  JOIN optin op
    ON op.clinic_id = o.clinic_id
  WHERE op.first_optin_at IS NOT NULL
    AND DATE_TRUNC('month', op.first_optin_at)::DATE >= '2025-09-01'::DATE
),
windowed AS (
  SELECT *
  FROM joined
  WHERE month_offset BETWEEN -(SELECT x_months FROM params) AND (SELECT x_months FROM params)
),
agg AS (
  SELECT
    first_optin_month,
    month_offset,
    debtor_group,
    COUNT(*)::NUMBER AS urs_cnt
  FROM windowed
  GROUP BY 1,2,3
),
tot AS (
  SELECT
    first_optin_month,
    month_offset,
    SUM(urs_cnt)::NUMBER AS urs_total_cnt
  FROM agg
  GROUP BY 1,2
),
out AS (
  SELECT
    'cohort_offset'::TEXT AS section,
    a.first_optin_month,
    a.month_offset,
    a.debtor_group,
    a.urs_cnt,
    t.urs_total_cnt,
    (a.urs_cnt / NULLIF(t.urs_total_cnt, 0))::FLOAT AS urs_share,
    cs.cohort_clinics_cnt
  FROM agg a
  JOIN tot t
    ON t.first_optin_month = a.first_optin_month
   AND t.month_offset = a.month_offset
  LEFT JOIN cohort_sizes cs
    ON cs.first_optin_month = a.first_optin_month
)
SELECT *
FROM out
ORDER BY first_optin_month, month_offset, debtor_group
;
-- END_EDA_TAG_PAYFAC_POS__PLOT__TAG_OPTIN_TEMPORAL_MYOPIA_COHORT_OFFSET_DATA_V2

-- BEGIN_EDA_TAG_PAYFAC_POS__DLT_TAG__TEMPORAL_COVERAGE_SUMMARY_V1
/* Objetivo:
  Responder "temos dados mais antigos?" com evidência:
  - janela de opt-ins (OPTIN_REQUESTS.createdAt)
  - janela de settlement (DLT_TAG_RECEIVABLES_ENRICHED_V1 / min_settlement_date_non_rejected)
  - janela de loads (DLT_DATA.TAG._DLT_LOADS)

  Nota:
  - A view DLT_TAG_RECEIVABLES_ENRICHED_V1 aplica filtro de "loads confiáveis" (>= 2025-11),
    então ela pode omitir alguns loads antigos (mesmo que existam no raw).
*/
WITH optin AS (
  SELECT
    MIN(TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT)) AS min_first_optin_at,
    MAX(TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT)) AS max_first_optin_at,
    COUNT(*)::NUMBER AS optin_rows_cnt,
    COUNT(DISTINCT clinic_id)::NUMBER AS optin_clinics_cnt
  FROM DLT_DATA.TAG.OPTIN_REQUESTS
  WHERE optin_response IS NOT NULL
    AND TRY_TO_TIMESTAMP_NTZ(optin_response:createdAt::TEXT) IS NOT NULL
),
settlement_all AS (
  SELECT
    MIN(min_settlement_date_non_rejected)::DATE AS min_settlement_date,
    MAX(min_settlement_date_non_rejected)::DATE AS max_settlement_date,
    COUNT(*)::NUMBER AS rows_cnt,
    COUNT(DISTINCT clinic_id)::NUMBER AS clinics_cnt
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE min_settlement_date_non_rejected IS NOT NULL
),
loads AS (
  SELECT
    MIN(CAST(inserted_at AS DATE)) AS min_load_date,
    MAX(CAST(inserted_at AS DATE)) AS max_load_date,
    COUNT(DISTINCT load_id)::NUMBER AS loads_cnt
  FROM DLT_DATA.TAG._DLT_LOADS
),
out AS (
  SELECT
    'optin_requests'::TEXT AS section,
    min_first_optin_at AS min_dt,
    max_first_optin_at AS max_dt,
    optin_rows_cnt AS rows_cnt,
    optin_clinics_cnt AS entities_cnt,
    NULL::DATE AS min_load_date,
    NULL::DATE AS max_load_date,
    NULL::NUMBER AS loads_cnt
  FROM optin
  UNION ALL
  SELECT
    'dlt_tag_settlement_view'::TEXT AS section,
    min_settlement_date::TIMESTAMP_NTZ AS min_dt,
    max_settlement_date::TIMESTAMP_NTZ AS max_dt,
    rows_cnt,
    clinics_cnt AS entities_cnt,
    NULL::DATE AS min_load_date,
    NULL::DATE AS max_load_date,
    NULL::NUMBER AS loads_cnt
  FROM settlement_all
  UNION ALL
  SELECT
    'dlt_tag_loads_raw'::TEXT AS section,
    NULL::TIMESTAMP_NTZ AS min_dt,
    NULL::TIMESTAMP_NTZ AS max_dt,
    NULL::NUMBER AS rows_cnt,
    NULL::NUMBER AS entities_cnt,
    min_load_date,
    max_load_date,
    loads_cnt
  FROM loads
)
SELECT *
FROM out
;
-- END_EDA_TAG_PAYFAC_POS__DLT_TAG__TEMPORAL_COVERAGE_SUMMARY_V1


