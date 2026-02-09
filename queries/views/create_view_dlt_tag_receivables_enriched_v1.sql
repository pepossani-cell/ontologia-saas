-- create_view_dlt_tag_receivables_enriched_v1.sql
-- 
-- View enriquecida do DLT TAG para análise Payfac × TAG
-- Grão: unique_id × obligation (obrigação expandida)
-- Filtro: apenas loads "confiáveis" (nov/2025+, Jaccard estável)
--
-- Referência: docs/reference/TAG_RECEIVABLES_AGENDAS.md
-- Documentação: eda/tag_payfac_pos/notes/2026-01-29__DLT_TAG__consolidado.md

CREATE OR REPLACE VIEW CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 AS

WITH
/* ========================================================================== */
/* Parâmetros: janela confiável (nov/2025+)                                   */
/* ========================================================================== */
params AS (
  SELECT 
    '2025-11-01'::TIMESTAMP_NTZ AS min_reliable_load_date,
    12::NUMBER AS last_k_loads
),

/* ========================================================================== */
/* Loads disponíveis no DLT                                                   */
/* ========================================================================== */
agenda_load_ids AS (
  SELECT DISTINCT _dlt_load_id AS load_id
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA
  WHERE _dlt_load_id IS NOT NULL
),

loads_metadata AS (
  SELECT 
    l.load_id,
    l.inserted_at,
    l.status
  FROM DLT_DATA.TAG._DLT_LOADS l
  JOIN agenda_load_ids a
    ON a.load_id = l.load_id
),

/* Janela: últimos K loads OU loads após min_reliable_load_date */
reliable_loads AS (
  SELECT 
    load_id,
    inserted_at,
    status,
    ROW_NUMBER() OVER (ORDER BY inserted_at DESC) AS load_rank_desc
  FROM loads_metadata
  WHERE inserted_at >= (SELECT min_reliable_load_date FROM params)
),

latest_load AS (
  SELECT 
    load_id AS latest_load_id,
    inserted_at AS latest_inserted_at
  FROM reliable_loads
  WHERE load_rank_desc = 1
),

/* ========================================================================== */
/* Header (posição/ativo)                                                     */
/* ========================================================================== */
agenda AS (
  SELECT
    a._dlt_load_id AS load_id,
    a._dlt_id AS agenda_dlt_id,
    a.unique_id,
    a.key AS header_key,
    a.clinic_id,
    a.payment_scheme,
    a.debtor,
    a.asset_holder,
    a.expected_settlement_date AS header_expected_settlement_date,
    a.total_amount AS header_total_amount,
    a.balance_amount AS header_balance_amount,
    a.committed_amount AS header_committed_amount,
    a.uncommitted_amount AS header_uncommitted_amount,
    a.settled_amount AS header_settled_amount,
    a.last_updated AS header_last_updated
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA a
  JOIN reliable_loads rl
    ON rl.load_id = a._dlt_load_id
  WHERE a._dlt_id IS NOT NULL
    AND a.unique_id IS NOT NULL
    AND a.clinic_id IS NOT NULL
),

/* ========================================================================== */
/* Obrigações (expandidas)                                                    */
/* ========================================================================== */
obligations AS (
  SELECT
    o._dlt_id AS obligation_dlt_id,
    o._dlt_parent_id AS agenda_dlt_id,
    o.key AS obligation_key,
    o.due_date,
    o.expected_settlement_date AS obligation_expected_settlement_date,
    o.obligation_type,
    o.total_amount AS obligation_total_amount,
    o.balance_amount AS obligation_balance_amount,
    o.committed_amount AS obligation_committed_amount,
    o.uncommitted_amount AS obligation_uncommitted_amount,
    o.settled_amount AS obligation_settled_amount
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS o
  WHERE o._dlt_parent_id IS NOT NULL
),

/* ========================================================================== */
/* Liquidações (agregadas por obrigação)                                      */
/* - Evita repetir joins em todas as análises                                 */
/* - Mantém grão (unique_id × obrigação) sem explodir por settlement row       */
/* ========================================================================== */
settlements_agg AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    COUNT(*)::NUMBER AS settlements_rows_cnt,
    COUNT_IF(COALESCE(s.is_rejected, FALSE))::NUMBER AS settlements_rejected_rows_cnt,
    COUNT_IF(NOT COALESCE(s.is_rejected, FALSE))::NUMBER AS settlements_non_rejected_rows_cnt,
    MIN(IFF(NOT COALESCE(s.is_rejected, FALSE), s.settlement_date, NULL))::DATE AS min_settlement_date_non_rejected,
    MAX(IFF(NOT COALESCE(s.is_rejected, FALSE), s.settlement_date, NULL))::DATE AS max_settlement_date_non_rejected,
    SUM(IFF(NOT COALESCE(s.is_rejected, FALSE), s.amount, 0))::NUMBER AS settlement_amount_sum_non_rejected
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  WHERE s._dlt_parent_id IS NOT NULL
  GROUP BY 1
),

/* ========================================================================== */
/* Join header × obrigações                                                   */
/* ========================================================================== */
joined AS (
  SELECT
    a.load_id,
    rl.inserted_at AS load_inserted_at,
    IFF(a.load_id = (SELECT latest_load_id FROM latest_load), TRUE, FALSE) AS is_latest_load,
    rl.load_rank_desc,
    
    -- Header
    a.agenda_dlt_id,
    a.unique_id,
    a.header_key,
    a.clinic_id,
    a.payment_scheme,
    a.debtor,
    a.asset_holder,
    a.header_expected_settlement_date,
    a.header_total_amount,
    a.header_balance_amount,
    a.header_committed_amount,
    a.header_uncommitted_amount,
    a.header_settled_amount,
    a.header_last_updated,
    
    -- Obrigação
    o.obligation_dlt_id,
    o.obligation_key,
    o.due_date,
    o.obligation_expected_settlement_date,
    o.obligation_type,
    o.obligation_total_amount,
    o.obligation_balance_amount,
    o.obligation_committed_amount,
    o.obligation_uncommitted_amount,
    o.obligation_settled_amount,

    -- Liquidações agregadas (nível obrigação)
    sa.settlements_rows_cnt,
    sa.settlements_rejected_rows_cnt,
    sa.settlements_non_rejected_rows_cnt,
    sa.min_settlement_date_non_rejected,
    sa.max_settlement_date_non_rejected,
    sa.settlement_amount_sum_non_rejected
    
  FROM agenda a
  JOIN reliable_loads rl
    ON rl.load_id = a.load_id
  LEFT JOIN obligations o
    ON o.agenda_dlt_id = a.agenda_dlt_id
  LEFT JOIN settlements_agg sa
    ON sa.obligation_dlt_id = o.obligation_dlt_id
),

/* ========================================================================== */
/* Enriquecimento: debtor_name                                                */
/* ========================================================================== */
debtor_dict AS (
  SELECT
    cnpj::TEXT AS debtor,
    debtor_name
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS
),

enriched AS (
  SELECT
    j.*,
    COALESCE(
      d.debtor_name,
      CASE 
        WHEN j.debtor = '40634135000123' THEN 'CAPIM TECNOLOGIA E SERVICOS LTDA'
        ELSE NULL
      END
    ) AS debtor_name
  FROM joined j
  LEFT JOIN debtor_dict d
    ON d.debtor = j.debtor
)

SELECT * FROM enriched
;
