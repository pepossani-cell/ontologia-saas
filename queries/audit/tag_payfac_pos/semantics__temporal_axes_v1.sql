-- semantics__temporal_axes_v1.sql
-- Categoria: semantics
-- Descrição: Validação empírica dos eixos temporais (due_date, expected, settlement)
-- Promovido de: scratchpad.sql (BEGIN_EDA_DLT_TAG_TEMPORAL_AXES_VALIDATION_V1)
-- Referência: docs/eda/tag_payfac_pos/notes/2026-01-29__DLT_TAG__consolidado.md (TEMA 1)

/* Objetivo:
   - "Passo atrás": validar empiricamente via DLT_DATA.TAG (modelo canônico) qualquer hipótese sobre:
     - `due_date` (vencimento original, nível obrigação)
     - `expected_settlement_date` (previsto, header e/ou obrigação)
     - `settlement_date` (efetivo, nível liquidação)
   - Produzir evidência para suportar (ou refutar) interpretações feitas no dataset tabular.

   Principais métricas:
   - pct_settlement_before_due: antecipação (settlement_date < due_date)
   - pct_obligation_expected_ne_due: expected_settlement_date ≠ due_date no nível obrigação
   - pct_header_expected_ne_due: expected_settlement_date ≠ due_date no nível header
*/

WITH
params AS (
  SELECT 12::NUMBER AS last_k_loads
),

agenda_load_ids AS (
  SELECT DISTINCT _dlt_load_id AS load_id
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA
  WHERE _dlt_load_id IS NOT NULL
),
loads_agenda AS (
  SELECT
    l.load_id,
    l.inserted_at
  FROM DLT_DATA.TAG._DLT_LOADS l
  JOIN agenda_load_ids a
    ON a.load_id = l.load_id
),
load_window AS (
  SELECT *
  FROM loads_agenda
  QUALIFY ROW_NUMBER() OVER (ORDER BY inserted_at DESC) <= (SELECT last_k_loads FROM params)
),

agenda AS (
  SELECT
    a._dlt_load_id,
    a._dlt_id AS agenda_dlt_id,
    a.unique_id,
    a.clinic_id,
    a.payment_scheme,
    a.debtor,
    a.expected_settlement_date AS header_expected_settlement_date
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA a
  JOIN load_window w
    ON w.load_id = a._dlt_load_id
  WHERE a._dlt_id IS NOT NULL
),

obligations AS (
  SELECT
    o._dlt_id AS obligation_dlt_id,
    o._dlt_parent_id AS agenda_dlt_id,
    o.due_date,
    o.expected_settlement_date AS obligation_expected_settlement_date,
    o.obligation_type
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS o
  /* NOTA: tabelas filhas não possuem _DLT_LOAD_ID; filtramos via agenda (parent). */
  JOIN agenda a
    ON a.agenda_dlt_id = o._dlt_parent_id
),

settlements AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    s.settlement_date,
    s.is_rejected,
    s.amount
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  /* NOTA: filtramos via obligations (parent), que já está filtrada via agenda. */
  JOIN obligations o
    ON o.obligation_dlt_id = s._dlt_parent_id
),

joined AS (
  SELECT
    a._dlt_load_id,
    a.unique_id,
    a.clinic_id,
    a.payment_scheme,
    a.debtor,
    a.header_expected_settlement_date,
    o.due_date,
    o.obligation_expected_settlement_date,
    o.obligation_type,
    st.settlement_date,
    st.is_rejected,
    st.amount
  FROM agenda a
  LEFT JOIN obligations o
    ON o.agenda_dlt_id = a.agenda_dlt_id
  LEFT JOIN settlements st
    ON st.obligation_dlt_id = o.obligation_dlt_id
),

summary AS (
  SELECT
    'summary'::TEXT AS section,
    COUNT(*)::NUMBER AS rows_cnt,
    COUNT_IF(settlement_date IS NOT NULL AND is_rejected = FALSE)::NUMBER AS settlements_non_rejected_cnt,
    ROUND(100 * COUNT_IF(settlement_date IS NOT NULL AND is_rejected = FALSE AND due_date IS NOT NULL AND settlement_date < due_date)
      / NULLIF(COUNT_IF(settlement_date IS NOT NULL AND is_rejected = FALSE AND due_date IS NOT NULL),0), 4) AS pct_settlement_before_due,
    ROUND(100 * COUNT_IF(obligation_expected_settlement_date IS NOT NULL AND due_date IS NOT NULL AND obligation_expected_settlement_date <> due_date)
      / NULLIF(COUNT_IF(obligation_expected_settlement_date IS NOT NULL AND due_date IS NOT NULL),0), 4) AS pct_obligation_expected_ne_due,
    ROUND(100 * COUNT_IF(header_expected_settlement_date IS NOT NULL AND due_date IS NOT NULL AND header_expected_settlement_date <> due_date)
      / NULLIF(COUNT_IF(header_expected_settlement_date IS NOT NULL AND due_date IS NOT NULL),0), 4) AS pct_header_expected_ne_due
    ,NULL::TEXT AS obligation_type
    ,NULL::VARIANT AS details
  FROM joined
),

by_obligation_type AS (
  SELECT
    'by_obligation_type'::TEXT AS section,
    COUNT(*)::NUMBER AS rows_cnt,
    COUNT_IF(settlement_date IS NOT NULL AND is_rejected = FALSE)::NUMBER AS settlements_non_rejected_cnt,
    ROUND(100 * COUNT_IF(settlement_date IS NOT NULL AND is_rejected = FALSE AND due_date IS NOT NULL AND settlement_date < due_date)
      / NULLIF(COUNT_IF(settlement_date IS NOT NULL AND is_rejected = FALSE AND due_date IS NOT NULL),0), 4) AS pct_settlement_before_due,
    ROUND(100 * COUNT_IF(obligation_expected_settlement_date IS NOT NULL AND due_date IS NOT NULL AND obligation_expected_settlement_date <> due_date)
      / NULLIF(COUNT_IF(obligation_expected_settlement_date IS NOT NULL AND due_date IS NOT NULL),0), 4) AS pct_obligation_expected_ne_due,
    ROUND(100 * COUNT_IF(header_expected_settlement_date IS NOT NULL AND due_date IS NOT NULL AND header_expected_settlement_date <> due_date)
      / NULLIF(COUNT_IF(header_expected_settlement_date IS NOT NULL AND due_date IS NOT NULL),0), 4) AS pct_header_expected_ne_due,
    obligation_type::TEXT AS obligation_type,
    NULL::VARIANT AS details
  FROM joined
  GROUP BY 1, obligation_type
),

examples_anticipation_like AS (
  SELECT
    'examples_settlement_before_due'::TEXT AS section,
    NULL::NUMBER AS rows_cnt,
    NULL::NUMBER AS settlements_non_rejected_cnt,
    NULL::FLOAT AS pct_settlement_before_due,
    NULL::FLOAT AS pct_obligation_expected_ne_due,
    NULL::FLOAT AS pct_header_expected_ne_due,
    obligation_type::TEXT AS obligation_type,
    OBJECT_CONSTRUCT(
      'unique_id', unique_id,
      'clinic_id', clinic_id,
      'payment_scheme', payment_scheme,
      'debtor', debtor,
      'due_date', due_date,
      'obligation_expected_settlement_date', obligation_expected_settlement_date,
      'header_expected_settlement_date', header_expected_settlement_date,
      'settlement_date', settlement_date,
      'amount', amount
    ) AS details
  FROM joined
  WHERE settlement_date IS NOT NULL
    AND is_rejected = FALSE
    AND due_date IS NOT NULL
    AND settlement_date < due_date
  QUALIFY ROW_NUMBER() OVER (ORDER BY DATEDIFF('day', settlement_date, due_date) DESC, amount DESC NULLS LAST) <= 100
),

out AS (
  SELECT * FROM summary
  UNION ALL
  SELECT * FROM by_obligation_type
  UNION ALL
  SELECT * FROM examples_anticipation_like
)

SELECT *
FROM out
ORDER BY
  section,
  rows_cnt DESC NULLS LAST
;
