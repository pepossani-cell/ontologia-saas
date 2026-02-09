-- semantics__obligation_type_v1.sql
-- Categoria: semantics
-- Descrição: Definição empírica de Free vs Committed (obligation_type)
-- Promovido de: scratchpad.sql (BEGIN_EDA_DLT_TAG_OBLIGATION_TYPE_EXPLAIN_V1)
-- Referência: docs/eda/tag_payfac_pos/notes/2026-01-29__DLT_TAG__consolidado.md (TEMA 1)

/* Objetivo:
   - Responder "o que é Free?" com evidência do DLT.
   - Medir se `obligation_type` se alinha com os saldos:
     - `Committed` -> committed_amount > 0 (tipicamente) e uncommitted_amount = 0 (tipicamente)
     - `Free` -> uncommitted_amount > 0 (tipicamente)

   Resultado esperado:
   - Free: pct_uncommitted_amount_gt0 ≈ 15%, pct_committed_amount_gt0 ≈ 0%
   - Committed: pct_committed_amount_gt0 ≈ 3%, pct_uncommitted_amount_gt0 ≈ 0.5%
*/

SELECT
  'summary'::TEXT AS section,
  obligation_type::TEXT AS obligation_type,
  COUNT(*)::NUMBER AS rows_cnt,
  ROUND(100 * COUNT_IF(COALESCE(committed_amount,0) > 0) / NULLIF(COUNT(*),0), 4) AS pct_committed_amount_gt0,
  ROUND(100 * COUNT_IF(COALESCE(uncommitted_amount,0) > 0) / NULLIF(COUNT(*),0), 4) AS pct_uncommitted_amount_gt0,
  ROUND(100 * COUNT_IF(COALESCE(balance_amount,0) > 0) / NULLIF(COUNT(*),0), 4) AS pct_balance_amount_gt0,
  ROUND(100 * COUNT_IF(COALESCE(settled_amount,0) > 0) / NULLIF(COUNT(*),0), 4) AS pct_settled_amount_gt0
FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS
GROUP BY 1,2
ORDER BY rows_cnt DESC
;
