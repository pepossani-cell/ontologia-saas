-- EDA (clinic_month) — Budgets por status + Metadata.checkouts + Shares por método
-- Repositório: ontologia-cf
--
-- Objetivo (por clinic_month = clinic_id + mês de created_at):
-- - contagem de budgets segmentado por status
-- - contagem de budgets com checkout no metadata (budgets.metadata.checkouts)
-- - métricas prontas para perguntas tipo:
--   - "qual o share de pix dentre todos os budgets aprovados?"
--   - "qual o share de credit_card?"
--   - "qual o share por valor (amount share) por método?"
--
-- Fontes:
-- - capim_data.DASH_PRODUCTION.budgets
-- - capim_data.DASH_PRODUCTION.budget_checkouts (para execução operacional; opcional aqui)
-- - (metadata) budgets.metadata:checkouts (array)
--
-- Observações:
-- - Amounts assumidos em centavos (raw) e /100 para reais.
-- - `budgets.status` não possui 'approved' literal; por padrão, consideramos "aprovado" = status 'finished'.
--   Ajuste o bloco APPROVED_STATUSES se sua definição for outra.


-- =====================================================================
-- 0) Parâmetros (ajuste conforme necessidade)
-- =====================================================================
-- IMPORTANTE:
-- - Evitamos `SET` para maximizar compatibilidade em execuções "single statement".
-- - Para ajustar janela/outlier, edite os valores no CTE `params` (abaixo).


-- =====================================================================
-- 1) Definições — o que é "budget aprovado"?
-- =====================================================================
-- Ajuste aqui para refletir a definição de negócio da nova ontologia/UX.
WITH params AS (
  SELECT
    24::INTEGER AS lookback_months,
    DATEADD('month', -24, CURRENT_DATE())::DATE AS start_date,
    100000000::NUMBER AS outlier_threshold_raw -- 100.000.000 centavos = R$ 1.000.000
),
approved_statuses AS (
  SELECT column1::VARCHAR AS status
  FROM VALUES
    ('finished')
),


-- =====================================================================
-- 2) Base Budgets (clinic_month)
-- =====================================================================
budgets_base AS (
  SELECT
    b.id AS budget_id,
    b.clinic_id,
    DATE_TRUNC('month', b.created_at)::DATE AS clinic_month,
    b.created_at,
    b.status,
    b.creation_source,
    b.total_amount,
    b.metadata
  FROM capim_data.DASH_PRODUCTION.budgets b,
       params p
  WHERE b.created_at >= p.start_date
),


-- =====================================================================
-- 3) Metadata.checkouts (planejado) — extração + parse robusto de total_amount
-- =====================================================================
-- Nota: na prática, total_amount costuma vir como INTEGER/DECIMAL (centavos),
-- mas mantemos fallback para string ruidosa.
metadata_checkouts AS (
  SELECT
    b.budget_id,
    b.clinic_id,
    b.clinic_month,
    b.status,
    f.index AS checkout_idx,
    f.value:type::VARCHAR AS checkout_type,
    f.value:payment_method::VARCHAR AS payment_method,
    TYPEOF(f.value:total_amount) AS total_amount_type,
    f.value:total_amount::VARCHAR AS total_amount_raw_str,
    CASE
      WHEN TYPEOF(f.value:total_amount) IN ('INTEGER','DECIMAL') THEN f.value:total_amount::FLOAT
      ELSE TRY_TO_DOUBLE(
        CASE
          -- Normaliza strings tipo "1.234,56" ou "1234,56" para "1234.56"
          WHEN REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') LIKE '%.%,%' THEN REPLACE(REPLACE(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', ''), '.', ''), ',', '.')
          WHEN REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') LIKE '%,%' AND REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') NOT LIKE '%.%' THEN REPLACE(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', ''), ',', '.')
          ELSE REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '')
        END
      )
    END AS total_amount_raw
  FROM budgets_base b,
  LATERAL FLATTEN(input => b.metadata:checkouts) f
),


-- =====================================================================
-- 4) Agregação por budget_id (para shares em nível budget)
-- =====================================================================
budget_meta_agg AS (
  SELECT
    b.budget_id,
    b.clinic_id,
    b.clinic_month,
    b.status,
    b.creation_source,
    IFF(a.status IS NOT NULL, TRUE, FALSE) AS is_approved,

    -- flags de presença
    IFF(mc.budget_id IS NULL, FALSE, TRUE) AS has_metadata_checkouts,

    -- contagens de checkouts planejados
    COALESCE(mc.metadata_checkouts_cnt, 0) AS metadata_checkouts_cnt,
    COALESCE(mc.remaining_balance_cnt, 0) AS remaining_balance_cnt,
    COALESCE(mc.down_payment_cnt, 0) AS down_payment_cnt,

    -- flags de método (budget-level: "existe ao menos 1 checkout com este método")
    COALESCE(mc.has_pix, 0) = 1 AS has_pix,
    COALESCE(mc.has_credit_card, 0) = 1 AS has_credit_card,
    COALESCE(mc.has_debit_card, 0) = 1 AS has_debit_card,
    COALESCE(mc.has_cash, 0) = 1 AS has_cash,
    COALESCE(mc.has_bank_slip, 0) = 1 AS has_bank_slip,

    -- soma de valores planejados (centavos) — bruto e "clipped" (sem outliers)
    COALESCE(mc.planned_amount_raw_sum, 0) AS planned_amount_raw_sum,
    COALESCE(mc.planned_amount_raw_sum_clipped, 0) AS planned_amount_raw_sum_clipped,
    COALESCE(mc.planned_amount_pix_raw_sum, 0) AS planned_amount_pix_raw_sum,
    COALESCE(mc.planned_amount_pix_raw_sum_clipped, 0) AS planned_amount_pix_raw_sum_clipped

  FROM budgets_base b
  LEFT JOIN approved_statuses a
    ON a.status = b.status
  LEFT JOIN (
    SELECT
      budget_id,
      COUNT(*) AS metadata_checkouts_cnt,
      SUM(IFF(checkout_type = 'remaining_balance', 1, 0)) AS remaining_balance_cnt,
      SUM(IFF(checkout_type = 'down_payment', 1, 0)) AS down_payment_cnt,

      MAX(IFF(payment_method = 'pix', 1, 0)) AS has_pix,
      MAX(IFF(payment_method = 'credit_card', 1, 0)) AS has_credit_card,
      MAX(IFF(payment_method = 'debit_card', 1, 0)) AS has_debit_card,
      MAX(IFF(payment_method = 'cash', 1, 0)) AS has_cash,
      MAX(IFF(payment_method = 'bank_slip', 1, 0)) AS has_bank_slip,

      -- Somatórios (inclui negativos/zeros se existirem no metadata)
      SUM(total_amount_raw) AS planned_amount_raw_sum,
      SUM(IFF(ABS(total_amount_raw) <= p.outlier_threshold_raw, total_amount_raw, NULL)) AS planned_amount_raw_sum_clipped,

      SUM(IFF(payment_method = 'pix', total_amount_raw, NULL)) AS planned_amount_pix_raw_sum,
      SUM(IFF(payment_method = 'pix' AND ABS(total_amount_raw) <= p.outlier_threshold_raw, total_amount_raw, NULL)) AS planned_amount_pix_raw_sum_clipped
    FROM metadata_checkouts,
         params p
    GROUP BY 1
  ) mc
    ON mc.budget_id = b.budget_id
)


-- =====================================================================
-- 5) OUTPUT A — Sumário por clinic_month (wide)
-- =====================================================================
SELECT
  clinic_id,
  clinic_month,

  -- budgets totais
  COUNT(*) AS budgets_total,

  -- budgets por status (adicione/remova conforme necessário)
  SUM(IFF(status = 'finished', 1, 0)) AS budgets_status_finished,
  SUM(IFF(status = 'pending', 1, 0)) AS budgets_status_pending,
  SUM(IFF(status = 'draft', 1, 0)) AS budgets_status_draft,
  SUM(IFF(status = 'created', 1, 0)) AS budgets_status_created,
  SUM(IFF(status = 'analyzing', 1, 0)) AS budgets_status_analyzing,
  SUM(IFF(status IS NULL, 1, 0)) AS budgets_status_null,

  -- "aprovados" (conforme bloco approved_statuses)
  SUM(IFF(is_approved, 1, 0)) AS budgets_approved,

  -- cobertura de checkout planejado (metadata)
  SUM(IFF(has_metadata_checkouts, 1, 0)) AS budgets_with_metadata_checkouts,
  ROUND(SUM(IFF(has_metadata_checkouts, 1, 0)) / NULLIF(COUNT(*),0), 4) AS pct_budgets_with_metadata_checkouts,

  -- coverage de checkout planejado dentro dos aprovados
  SUM(IFF(is_approved AND has_metadata_checkouts, 1, 0)) AS budgets_approved_with_metadata_checkouts,
  ROUND(SUM(IFF(is_approved AND has_metadata_checkouts, 1, 0)) / NULLIF(SUM(IFF(is_approved, 1, 0)),0), 4) AS pct_approved_with_metadata_checkouts,

  -- share de método (budget-share)
  -- - among_all_approved: denominator = todos os budgets aprovados (budgets sem metadata contam como "não pix", etc.)
  -- - among_approved_with_metadata: denominator = apenas aprovados que têm metadata.checkouts
  ROUND(SUM(IFF(is_approved AND has_pix, 1, 0)) / NULLIF(SUM(IFF(is_approved, 1, 0)),0), 4) AS share_pix_budgets_among_all_approved,
  ROUND(SUM(IFF(is_approved AND has_credit_card, 1, 0)) / NULLIF(SUM(IFF(is_approved, 1, 0)),0), 4) AS share_credit_card_budgets_among_all_approved,
  ROUND(SUM(IFF(is_approved AND has_cash, 1, 0)) / NULLIF(SUM(IFF(is_approved, 1, 0)),0), 4) AS share_cash_budgets_among_all_approved,
  ROUND(SUM(IFF(is_approved AND has_bank_slip, 1, 0)) / NULLIF(SUM(IFF(is_approved, 1, 0)),0), 4) AS share_bank_slip_budgets_among_all_approved,

  ROUND(SUM(IFF(is_approved AND has_metadata_checkouts AND has_pix, 1, 0)) / NULLIF(SUM(IFF(is_approved AND has_metadata_checkouts, 1, 0)),0), 4) AS share_pix_budgets_among_approved_with_metadata,
  ROUND(SUM(IFF(is_approved AND has_metadata_checkouts AND has_credit_card, 1, 0)) / NULLIF(SUM(IFF(is_approved AND has_metadata_checkouts, 1, 0)),0), 4) AS share_credit_card_budgets_among_approved_with_metadata,
  ROUND(SUM(IFF(is_approved AND has_metadata_checkouts AND has_cash, 1, 0)) / NULLIF(SUM(IFF(is_approved AND has_metadata_checkouts, 1, 0)),0), 4) AS share_cash_budgets_among_approved_with_metadata,
  ROUND(SUM(IFF(is_approved AND has_metadata_checkouts AND has_bank_slip, 1, 0)) / NULLIF(SUM(IFF(is_approved AND has_metadata_checkouts, 1, 0)),0), 4) AS share_bank_slip_budgets_among_approved_with_metadata,

  -- share de método por valor (amount-share) dentre aprovados
  -- Observação: usa a soma de total_amount do metadata (pode ter ruído; use a versão clipped).
  SUM(IFF(is_approved, planned_amount_raw_sum, 0)) / 100 AS approved_planned_amount_reais,
  SUM(IFF(is_approved, planned_amount_pix_raw_sum, 0)) / 100 AS approved_planned_pix_amount_reais,
  ROUND(
    SUM(IFF(is_approved, planned_amount_pix_raw_sum, 0)) / NULLIF(SUM(IFF(is_approved, planned_amount_raw_sum, 0)), 0),
    4
  ) AS share_pix_amount_among_approved_raw,

  -- versão clipped (recomendado)
  SUM(IFF(is_approved, planned_amount_raw_sum_clipped, 0)) / 100 AS approved_planned_amount_reais_clipped,
  SUM(IFF(is_approved, planned_amount_pix_raw_sum_clipped, 0)) / 100 AS approved_planned_pix_amount_reais_clipped,
  ROUND(
    SUM(IFF(is_approved, planned_amount_pix_raw_sum_clipped, 0)) / NULLIF(SUM(IFF(is_approved, planned_amount_raw_sum_clipped, 0)), 0),
    4
  ) AS share_pix_amount_among_approved_clipped,

  -- sinais do tipo de checkout planejado
  SUM(IFF(is_approved AND has_metadata_checkouts AND remaining_balance_cnt > 0, 1, 0)) AS budgets_approved_with_remaining_balance_planned,
  SUM(IFF(is_approved AND has_metadata_checkouts AND down_payment_cnt > 0, 1, 0)) AS budgets_approved_with_down_payment_planned

FROM budget_meta_agg
GROUP BY 1, 2
ORDER BY clinic_month, clinic_id;


-- =====================================================================
-- 6) OUTPUT B — Breakdown longo por payment_method (approved budgets)
-- =====================================================================
-- Útil para BI/visualização e para responder "share de X" sem precisar de colunas fixas.
WITH params AS (
  SELECT
    24::INTEGER AS lookback_months,
    DATEADD('month', -24, CURRENT_DATE())::DATE AS start_date,
    100000000::NUMBER AS outlier_threshold_raw -- 100.000.000 centavos = R$ 1.000.000
),
approved_statuses AS (
  SELECT column1::VARCHAR AS status
  FROM VALUES ('finished')
),
budgets_base AS (
  SELECT
    b.id AS budget_id,
    b.clinic_id,
    DATE_TRUNC('month', b.created_at)::DATE AS clinic_month,
    b.status,
    b.metadata
  FROM capim_data.DASH_PRODUCTION.budgets b,
       params p
  WHERE b.created_at >= p.start_date
),
metadata_checkouts AS (
  SELECT
    b.budget_id,
    b.clinic_id,
    b.clinic_month,
    b.status,
    f.value:type::VARCHAR AS checkout_type,
    COALESCE(f.value:payment_method::VARCHAR, '<NULL>') AS payment_method,
    CASE
      WHEN TYPEOF(f.value:total_amount) IN ('INTEGER','DECIMAL') THEN f.value:total_amount::FLOAT
      ELSE TRY_TO_DOUBLE(
        CASE
          WHEN REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') LIKE '%.%,%' THEN REPLACE(REPLACE(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', ''), '.', ''), ',', '.')
          WHEN REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') LIKE '%,%' AND REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') NOT LIKE '%.%' THEN REPLACE(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', ''), ',', '.')
          ELSE REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '')
        END
      )
    END AS total_amount_raw
  FROM budgets_base b,
  LATERAL FLATTEN(input => b.metadata:checkouts) f
),
approved_meta AS (
  SELECT mc.*
  FROM metadata_checkouts mc
  JOIN approved_statuses a
    ON a.status = mc.status
  -- Opcional: restringir apenas a remaining_balance planejada
  -- WHERE mc.checkout_type = 'remaining_balance'
),
denoms AS (
  SELECT
    clinic_id,
    clinic_month,
    COUNT(DISTINCT budget_id) AS approved_budgets_with_any_method,
    SUM(IFF(ABS(total_amount_raw) <= p.outlier_threshold_raw, total_amount_raw, NULL)) AS approved_amount_raw_clipped
  FROM approved_meta,
       params p
  GROUP BY 1, 2
),
method_agg AS (
  SELECT
    clinic_id,
    clinic_month,
    payment_method,
    COUNT(DISTINCT budget_id) AS budgets_with_method,
    COUNT(*) AS checkouts_rows,
    SUM(total_amount_raw) AS planned_amount_raw,
    SUM(IFF(ABS(total_amount_raw) <= p.outlier_threshold_raw, total_amount_raw, NULL)) AS planned_amount_raw_clipped
  FROM approved_meta,
       params p
  GROUP BY 1, 2, 3
)
SELECT
  m.clinic_id,
  m.clinic_month,
  m.payment_method,
  m.budgets_with_method,
  m.checkouts_rows,
  m.planned_amount_raw / 100 AS planned_amount_reais_raw,
  m.planned_amount_raw_clipped / 100 AS planned_amount_reais_clipped,
  ROUND(m.budgets_with_method / NULLIF(d.approved_budgets_with_any_method, 0), 4) AS share_budgets_with_method_among_approved_with_any_method,
  ROUND(m.planned_amount_raw_clipped / NULLIF(d.approved_amount_raw_clipped, 0), 4) AS share_amount_method_among_approved_clipped
FROM method_agg m
JOIN denoms d
  ON d.clinic_id = m.clinic_id
 AND d.clinic_month = m.clinic_month
ORDER BY m.clinic_month, m.clinic_id, m.budgets_with_method DESC;

