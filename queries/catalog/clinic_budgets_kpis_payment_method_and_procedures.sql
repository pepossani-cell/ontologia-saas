-- KPIs (grão clinic) — Budgets por status + meios de pagamento (metadata.checkouts) + procedimentos (metadata.procedures)
-- Repositório: ontologia-cf
--
-- Objetivo (grão = clinic_id):
-- - total de budgets, segmentado por status
-- - share de cada meio de pagamento (budget-share; baseado em metadata.checkouts)
-- - valor médio e mediano (p50), excluindo zeros, para cada meio de pagamento (R$)
-- - share de budgets com mais de um método de pagamento
-- - p50 da quantidade de procedimentos associados ao budget (via metadata.procedures)
--
-- Observações importantes:
-- - Esta query usa APENAS `budgets.metadata` (intenção/planejado). Não mistura com `budget_checkouts` (execução).
-- - Amounts do metadata assumidos em centavos e convertidos para reais via /100.
-- - Há ruído/outliers em metadata.checkouts.total_amount; usamos clipping por threshold (ajustável em `params`).
-- - Para maximizar compatibilidade, evitamos `SET` e usamos um CTE `params`.
--
-- Ajustes fáceis:
-- - Janela temporal: edite `params.start_date`.
-- - Outlier threshold: edite `params.outlier_threshold_raw` (em centavos).

WITH
params AS (
  SELECT
    DATEADD('month', -24, CURRENT_DATE())::DATE AS start_date,
    100000000::NUMBER AS outlier_threshold_raw -- 100.000.000 centavos = R$ 1.000.000
),

-- ---------------------------------------------------------------------
-- 1) Base budgets (grão budget)
-- ---------------------------------------------------------------------
budgets_base AS (
  SELECT
    b.id AS budget_id,
    b.clinic_id,
    b.status,
    b.created_at,
    b.metadata,

    -- Quantidade de procedimentos planejados no budget
    IFF(IS_ARRAY(b.metadata:procedures), ARRAY_SIZE(b.metadata:procedures), 0) AS procedures_cnt,

    -- Presença de checkouts no metadata
    IFF(IS_ARRAY(b.metadata:checkouts) AND ARRAY_SIZE(b.metadata:checkouts) > 0, TRUE, FALSE) AS has_metadata_checkout

  FROM capim_data.DASH_PRODUCTION.budgets b,
       params p
  WHERE b.created_at >= p.start_date
),

-- ---------------------------------------------------------------------
-- 2) Explode dos checkouts do metadata (grão budget_id + checkout_idx)
-- ---------------------------------------------------------------------
metadata_checkouts AS (
  SELECT
    b.budget_id,
    b.clinic_id,
    f.index AS checkout_idx,
    f.value:type::VARCHAR AS checkout_type,
    COALESCE(f.value:payment_method::VARCHAR, '<NULL>') AS payment_method,
    TYPEOF(f.value:total_amount) AS total_amount_type,
    f.value:total_amount::VARCHAR AS total_amount_raw_str,
    CASE
      WHEN TYPEOF(f.value:total_amount) IN ('INTEGER','DECIMAL') THEN f.value:total_amount::NUMBER
      ELSE TRY_TO_NUMBER(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9\\-]', ''))
    END AS total_amount_raw
  FROM budgets_base b,
  LATERAL FLATTEN(input => b.metadata:checkouts) f
),

-- ---------------------------------------------------------------------
-- 3) Agregação por budget_id: quantos métodos distintos? (para multi-método)
-- ---------------------------------------------------------------------
budget_payment_method_counts AS (
  SELECT
    mc.clinic_id,
    mc.budget_id,
    COUNT(DISTINCT IFF(mc.payment_method = '<NULL>', NULL, mc.payment_method)) AS distinct_payment_methods_cnt
  FROM metadata_checkouts mc
  GROUP BY 1, 2
),

-- ---------------------------------------------------------------------
-- 4) Agregação por budget_id + payment_method: soma de valores do método por budget
--    (evita duplicar orçamento que tem múltiplos checkouts do mesmo método)
-- ---------------------------------------------------------------------
budget_method_amounts AS (
  SELECT
    mc.clinic_id,
    mc.budget_id,
    mc.payment_method,
    SUM(IFF(ABS(mc.total_amount_raw) <= p.outlier_threshold_raw, mc.total_amount_raw, NULL)) AS amount_raw_sum_clipped
  FROM metadata_checkouts mc,
       params p
  GROUP BY 1, 2, 3
),

-- ---------------------------------------------------------------------
-- 5) KPIs no grão budget (para agregação final)
-- ---------------------------------------------------------------------
budget_level AS (
  SELECT
    b.*,
    COALESCE(pm.distinct_payment_methods_cnt, 0) AS distinct_payment_methods_cnt
  FROM budgets_base b
  LEFT JOIN budget_payment_method_counts pm
    ON pm.clinic_id = b.clinic_id
   AND pm.budget_id = b.budget_id
),

-- ---------------------------------------------------------------------
-- 6) Denominadores por clinic
-- ---------------------------------------------------------------------
clinic_denoms AS (
  SELECT
    clinic_id,

    -- budgets total e por status
    COUNT(*) AS budgets_total,
    SUM(IFF(status = 'finished', 1, 0)) AS budgets_status_finished,
    SUM(IFF(status = 'pending', 1, 0)) AS budgets_status_pending,
    SUM(IFF(status = 'draft', 1, 0)) AS budgets_status_draft,
    SUM(IFF(status = 'created', 1, 0)) AS budgets_status_created,
    SUM(IFF(status = 'analyzing', 1, 0)) AS budgets_status_analyzing,
    SUM(IFF(status IS NULL, 1, 0)) AS budgets_status_null,

    -- meses distintos com >=1 budget criado (na janela filtrada em params.start_date)
    COUNT(DISTINCT DATE_TRUNC('month', created_at)) AS active_budget_months,

    -- p50 de procedimentos por budget
    APPROX_PERCENTILE(procedures_cnt, 0.50) AS procedures_cnt_p50,

    -- budgets com checkout no metadata
    SUM(IFF(has_metadata_checkout, 1, 0)) AS budgets_with_checkout,

    -- share multi-método (sobre budgets com checkout)
    SUM(IFF(has_metadata_checkout AND distinct_payment_methods_cnt > 1, 1, 0)) AS budgets_with_checkout_multi_method
  FROM budget_level
  GROUP BY 1
),

-- ---------------------------------------------------------------------
-- 7) Métricas por método no grão clinic (budget-share + avg/p50 excluindo zeros)
-- ---------------------------------------------------------------------
clinic_method_metrics AS (
  SELECT
    clinic_id,
    payment_method,

    COUNT(DISTINCT budget_id) AS budgets_with_method,

    -- Estatísticas de valor por budget e método (R$), excluindo zeros (e NULLs)
    AVG(IFF(amount_raw_sum_clipped IS NULL OR amount_raw_sum_clipped = 0, NULL, amount_raw_sum_clipped/100)) AS amount_reais_avg_excl_zero,
    APPROX_PERCENTILE(IFF(amount_raw_sum_clipped IS NULL OR amount_raw_sum_clipped = 0, NULL, amount_raw_sum_clipped/100), 0.50) AS amount_reais_p50_excl_zero
  FROM budget_method_amounts
  GROUP BY 1, 2
)

-- ---------------------------------------------------------------------
-- 8) Output final (grão clinic) — wide (colunas por método)
-- ---------------------------------------------------------------------
SELECT
  d.clinic_id,

  -- budgets total e por status
  d.budgets_total,
  d.budgets_status_finished,
  d.budgets_status_pending,
  d.budgets_status_draft,
  d.budgets_status_created,
  d.budgets_status_analyzing,
  d.budgets_status_null,

  -- meses ativos (>=1 budget/mês)
  d.active_budget_months,

  -- p50 procedimentos
  d.procedures_cnt_p50,

  -- checkout coverage e multi-método
  d.budgets_with_checkout,
  d.budgets_with_checkout_multi_method,
  ROUND(d.budgets_with_checkout_multi_method / NULLIF(d.budgets_with_checkout, 0), 4) AS share_multi_payment_method_among_checkout_budgets,

  -- ----------------------------
  -- Shares por método (budget-share)
  -- Denominador: budgets_with_checkout (para que shares somem >1 em multi-método, o que é esperado)
  -- ----------------------------
  SUM(IFF(m.payment_method = 'pix', m.budgets_with_method, 0)) AS budgets_with_pix,
  ROUND(SUM(IFF(m.payment_method = 'pix', m.budgets_with_method, 0)) / NULLIF(d.budgets_with_checkout, 0), 4) AS share_pix_among_checkout_budgets,

  SUM(IFF(m.payment_method = 'credit_card', m.budgets_with_method, 0)) AS budgets_with_credit_card,
  ROUND(SUM(IFF(m.payment_method = 'credit_card', m.budgets_with_method, 0)) / NULLIF(d.budgets_with_checkout, 0), 4) AS share_credit_card_among_checkout_budgets,

  SUM(IFF(m.payment_method = 'debit_card', m.budgets_with_method, 0)) AS budgets_with_debit_card,
  ROUND(SUM(IFF(m.payment_method = 'debit_card', m.budgets_with_method, 0)) / NULLIF(d.budgets_with_checkout, 0), 4) AS share_debit_card_among_checkout_budgets,

  SUM(IFF(m.payment_method = 'cash', m.budgets_with_method, 0)) AS budgets_with_cash,
  ROUND(SUM(IFF(m.payment_method = 'cash', m.budgets_with_method, 0)) / NULLIF(d.budgets_with_checkout, 0), 4) AS share_cash_among_checkout_budgets,

  SUM(IFF(m.payment_method = 'bank_slip', m.budgets_with_method, 0)) AS budgets_with_bank_slip,
  ROUND(SUM(IFF(m.payment_method = 'bank_slip', m.budgets_with_method, 0)) / NULLIF(d.budgets_with_checkout, 0), 4) AS share_bank_slip_among_checkout_budgets,

  SUM(IFF(m.payment_method = 'wire_transfer', m.budgets_with_method, 0)) AS budgets_with_wire_transfer,
  ROUND(SUM(IFF(m.payment_method = 'wire_transfer', m.budgets_with_method, 0)) / NULLIF(d.budgets_with_checkout, 0), 4) AS share_wire_transfer_among_checkout_budgets,

  SUM(IFF(m.payment_method = 'check', m.budgets_with_method, 0)) AS budgets_with_check,
  ROUND(SUM(IFF(m.payment_method = 'check', m.budgets_with_method, 0)) / NULLIF(d.budgets_with_checkout, 0), 4) AS share_check_among_checkout_budgets,

  SUM(IFF(m.payment_method = 'others', m.budgets_with_method, 0)) AS budgets_with_others,
  ROUND(SUM(IFF(m.payment_method = 'others', m.budgets_with_method, 0)) / NULLIF(d.budgets_with_checkout, 0), 4) AS share_others_among_checkout_budgets,

  SUM(IFF(m.payment_method = '<NULL>', m.budgets_with_method, 0)) AS budgets_with_payment_method_null,
  ROUND(SUM(IFF(m.payment_method = '<NULL>', m.budgets_with_method, 0)) / NULLIF(d.budgets_with_checkout, 0), 4) AS share_payment_method_null_among_checkout_budgets,

  -- ----------------------------
  -- Valor médio e mediano (p50) por método (R$), excluindo zeros
  -- ----------------------------
  MAX(IFF(m.payment_method = 'pix', m.amount_reais_avg_excl_zero, NULL)) AS pix_amount_avg_reais_excl_zero,
  MAX(IFF(m.payment_method = 'pix', m.amount_reais_p50_excl_zero, NULL)) AS pix_amount_p50_reais_excl_zero,

  MAX(IFF(m.payment_method = 'credit_card', m.amount_reais_avg_excl_zero, NULL)) AS credit_card_amount_avg_reais_excl_zero,
  MAX(IFF(m.payment_method = 'credit_card', m.amount_reais_p50_excl_zero, NULL)) AS credit_card_amount_p50_reais_excl_zero,

  MAX(IFF(m.payment_method = 'debit_card', m.amount_reais_avg_excl_zero, NULL)) AS debit_card_amount_avg_reais_excl_zero,
  MAX(IFF(m.payment_method = 'debit_card', m.amount_reais_p50_excl_zero, NULL)) AS debit_card_amount_p50_reais_excl_zero,

  MAX(IFF(m.payment_method = 'cash', m.amount_reais_avg_excl_zero, NULL)) AS cash_amount_avg_reais_excl_zero,
  MAX(IFF(m.payment_method = 'cash', m.amount_reais_p50_excl_zero, NULL)) AS cash_amount_p50_reais_excl_zero,

  MAX(IFF(m.payment_method = 'bank_slip', m.amount_reais_avg_excl_zero, NULL)) AS bank_slip_amount_avg_reais_excl_zero,
  MAX(IFF(m.payment_method = 'bank_slip', m.amount_reais_p50_excl_zero, NULL)) AS bank_slip_amount_p50_reais_excl_zero,

  MAX(IFF(m.payment_method = 'wire_transfer', m.amount_reais_avg_excl_zero, NULL)) AS wire_transfer_amount_avg_reais_excl_zero,
  MAX(IFF(m.payment_method = 'wire_transfer', m.amount_reais_p50_excl_zero, NULL)) AS wire_transfer_amount_p50_reais_excl_zero,

  MAX(IFF(m.payment_method = 'check', m.amount_reais_avg_excl_zero, NULL)) AS check_amount_avg_reais_excl_zero,
  MAX(IFF(m.payment_method = 'check', m.amount_reais_p50_excl_zero, NULL)) AS check_amount_p50_reais_excl_zero,

  MAX(IFF(m.payment_method = 'others', m.amount_reais_avg_excl_zero, NULL)) AS others_amount_avg_reais_excl_zero,
  MAX(IFF(m.payment_method = 'others', m.amount_reais_p50_excl_zero, NULL)) AS others_amount_p50_reais_excl_zero,

  MAX(IFF(m.payment_method = '<NULL>', m.amount_reais_avg_excl_zero, NULL)) AS payment_method_null_amount_avg_reais_excl_zero,
  MAX(IFF(m.payment_method = '<NULL>', m.amount_reais_p50_excl_zero, NULL)) AS payment_method_null_amount_p50_reais_excl_zero

FROM clinic_denoms d
LEFT JOIN clinic_method_metrics m
  ON m.clinic_id = d.clinic_id
GROUP BY
  d.clinic_id,
  d.budgets_total,
  d.budgets_status_finished,
  d.budgets_status_pending,
  d.budgets_status_draft,
  d.budgets_status_created,
  d.budgets_status_analyzing,
  d.budgets_status_null,
  d.active_budget_months,
  d.procedures_cnt_p50,
  d.budgets_with_checkout,
  d.budgets_with_checkout_multi_method
ORDER BY d.budgets_total DESC;

