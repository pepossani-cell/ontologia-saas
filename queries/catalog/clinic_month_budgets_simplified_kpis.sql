-- KPIs (clinic_month) — Budgets + Procedures (metadata) + Checkout (metadata.checkouts)
-- Repositório: ontologia-cf
--
-- Objetivo:
-- Produzir uma visão simples e explicável no grão clinic_month (= clinic_id + mês do budget.created_at),
-- cobrindo:
-- - budgets total e segmentado por status
-- - p25/p50/p75 de quantidade de procedimentos por budget (via metadata.procedures)
-- - budgets "aprovados" com e sem checkout no metadata
-- - dentre os com checkout, budgets com >1 payment_method
-- - dentre os com checkout, volumes e % de budgets por payment_method
-- - dentre os com checkout, p50 e média dos valores (R$) para:
--   - total (soma de todos os checkouts do metadata por budget)
--   - down_payment (soma de checkouts do tipo down_payment por budget)
--   - remaining_balance (soma de checkouts do tipo remaining_balance por budget)
--
-- Fonte (Snowflake):
-- - capim_data.DASH_PRODUCTION.budgets
-- - budgets.metadata:procedures (ARRAY)
-- - budgets.metadata:checkouts (ARRAY)
--
-- Convenções:
-- - Amounts do metadata assumidos em centavos (raw) e /100 para reais.
-- - "Aprovado" por padrão = status 'finished' (ajuste no CTE approved_statuses se necessário).
-- - Há ruído/outliers no metadata.checkouts.total_amount; por isso aplicamos clipping por threshold (ajustável em params).

WITH
params AS (
  SELECT
    DATEADD('month', -24, CURRENT_DATE())::DATE AS start_date,
    100000000::NUMBER AS outlier_threshold_raw -- 100.000.000 centavos = R$ 1.000.000
),
approved_statuses AS (
  SELECT column1::VARCHAR AS status
  FROM VALUES ('finished')
),

-- ---------------------------------------------------------------------
-- Base budgets (grão budget_id)
-- ---------------------------------------------------------------------
budgets_base AS (
  SELECT
    b.id AS budget_id,
    b.clinic_id,
    DATE_TRUNC('month', b.created_at)::DATE AS clinic_month,
    b.created_at,
    b.status,
    b.total_amount,
    b.metadata,

    -- Quantidade de procedimentos planejados no budget (via metadata.procedures)
    IFF(IS_ARRAY(b.metadata:procedures), ARRAY_SIZE(b.metadata:procedures), 0) AS procedures_cnt,

    -- Presença de checkout no metadata
    IFF(IS_ARRAY(b.metadata:checkouts) AND ARRAY_SIZE(b.metadata:checkouts) > 0, TRUE, FALSE) AS has_metadata_checkout

  FROM capim_data.DASH_PRODUCTION.budgets b,
       params p
  WHERE b.created_at >= p.start_date
),

-- ---------------------------------------------------------------------
-- Explode metadata.checkouts (grão: budget_id + checkout_idx)
-- ---------------------------------------------------------------------
metadata_checkouts AS (
  SELECT
    b.budget_id,
    b.clinic_id,
    b.clinic_month,
    b.status,
    f.index AS checkout_idx,
    f.value:type::VARCHAR AS checkout_type,
    COALESCE(f.value:payment_method::VARCHAR, '<NULL>') AS payment_method,
    TYPEOF(f.value:total_amount) AS total_amount_type,
    f.value:total_amount::VARCHAR AS total_amount_raw_str,

    -- total_amount_raw: tenta preservar número em centavos quando possível
    CASE
      WHEN TYPEOF(f.value:total_amount) IN ('INTEGER','DECIMAL') THEN f.value:total_amount::NUMBER
      ELSE TRY_TO_NUMBER(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9\\-]', ''))
    END AS total_amount_raw

  FROM budgets_base b,
  LATERAL FLATTEN(input => b.metadata:checkouts) f
),

-- ---------------------------------------------------------------------
-- Agregações no grão budget_id (facilita percentis e shares por budget)
-- ---------------------------------------------------------------------
budget_checkout_agg AS (
  SELECT
    mc.budget_id,
    mc.clinic_id,
    mc.clinic_month,

    -- Contagem e diversidade de métodos (desconsidera <NULL>)
    COUNT(*) AS checkout_rows,
    COUNT(DISTINCT IFF(mc.payment_method = '<NULL>', NULL, mc.payment_method)) AS distinct_payment_methods_cnt,

    -- Somas por tipo (aplicando clipping para reduzir ruído/outliers)
    SUM(IFF(ABS(mc.total_amount_raw) <= p.outlier_threshold_raw, mc.total_amount_raw, NULL)) AS total_amount_raw_sum_clipped,
    SUM(IFF(mc.checkout_type = 'down_payment' AND ABS(mc.total_amount_raw) <= p.outlier_threshold_raw, mc.total_amount_raw, NULL)) AS down_payment_amount_raw_sum_clipped,
    SUM(IFF(mc.checkout_type = 'remaining_balance' AND ABS(mc.total_amount_raw) <= p.outlier_threshold_raw, mc.total_amount_raw, NULL)) AS remaining_balance_amount_raw_sum_clipped

  FROM metadata_checkouts mc,
       params p
  GROUP BY 1,2,3
),

budget_level AS (
  SELECT
    b.*,
    IFF(a.status IS NOT NULL, TRUE, FALSE) AS is_approved,
    COALESCE(ca.checkout_rows, 0) AS checkout_rows,
    COALESCE(ca.distinct_payment_methods_cnt, 0) AS distinct_payment_methods_cnt,

    -- Valores em centavos (clipped); quando não há checkout, mantém NULL (evita distorcer percentis)
    ca.total_amount_raw_sum_clipped AS total_checkout_amount_raw_clipped,
    ca.down_payment_amount_raw_sum_clipped AS down_payment_amount_raw_clipped,
    ca.remaining_balance_amount_raw_sum_clipped AS remaining_balance_amount_raw_clipped

  FROM budgets_base b
  LEFT JOIN approved_statuses a
    ON a.status = b.status
  LEFT JOIN budget_checkout_agg ca
    ON ca.budget_id = b.budget_id
),

-- ---------------------------------------------------------------------
-- OUTPUT A: KPIs no grão clinic_month (wide)
-- ---------------------------------------------------------------------
clinic_month_kpis AS (
  SELECT
    clinic_id,
    clinic_month,

    -- Budgets (total e por status)
    COUNT(*) AS budgets_total,
    SUM(IFF(status = 'finished', 1, 0)) AS budgets_status_finished,
    SUM(IFF(status = 'pending', 1, 0)) AS budgets_status_pending,
    SUM(IFF(status = 'draft', 1, 0)) AS budgets_status_draft,
    SUM(IFF(status = 'created', 1, 0)) AS budgets_status_created,
    SUM(IFF(status = 'analyzing', 1, 0)) AS budgets_status_analyzing,
    SUM(IFF(status IS NULL, 1, 0)) AS budgets_status_null,

    -- Procedures por budget (distribuição)
    APPROX_PERCENTILE(procedures_cnt, 0.25) AS procedures_cnt_p25,
    APPROX_PERCENTILE(procedures_cnt, 0.50) AS procedures_cnt_p50,
    APPROX_PERCENTILE(procedures_cnt, 0.75) AS procedures_cnt_p75,

    -- Aprovados com/sem checkout no metadata
    SUM(IFF(is_approved, 1, 0)) AS budgets_approved,
    SUM(IFF(is_approved AND has_metadata_checkout, 1, 0)) AS budgets_approved_with_checkout,
    SUM(IFF(is_approved AND NOT has_metadata_checkout, 1, 0)) AS budgets_approved_without_checkout,
    ROUND(SUM(IFF(is_approved AND has_metadata_checkout, 1, 0)) / NULLIF(SUM(IFF(is_approved, 1, 0)), 0), 4) AS pct_approved_with_checkout,

    -- Entre budgets COM checkout: múltiplos métodos
    SUM(IFF(has_metadata_checkout, 1, 0)) AS budgets_with_checkout,
    SUM(IFF(has_metadata_checkout AND distinct_payment_methods_cnt > 1, 1, 0)) AS budgets_with_checkout_multi_payment_method,
    ROUND(SUM(IFF(has_metadata_checkout AND distinct_payment_methods_cnt > 1, 1, 0)) / NULLIF(SUM(IFF(has_metadata_checkout, 1, 0)), 0), 4) AS pct_checkout_multi_payment_method,

    -- Valores (R$) dentre budgets com checkout (usando valores clipped; percentis ignoram NULL)
    APPROX_PERCENTILE(total_checkout_amount_raw_clipped/100, 0.50) AS checkout_total_amount_reais_p50,
    AVG(total_checkout_amount_raw_clipped/100) AS checkout_total_amount_reais_avg,

    -- down_payment: (A) entre budgets com checkout (muitos serão NULL) e (B) apenas budgets que têm down_payment
    APPROX_PERCENTILE(COALESCE(down_payment_amount_raw_clipped, 0)/100, 0.50) AS checkout_down_payment_reais_p50_including_zero,
    AVG(COALESCE(down_payment_amount_raw_clipped, 0)/100) AS checkout_down_payment_reais_avg_including_zero,
    APPROX_PERCENTILE(down_payment_amount_raw_clipped/100, 0.50) AS checkout_down_payment_reais_p50_only_when_present,
    AVG(down_payment_amount_raw_clipped/100) AS checkout_down_payment_reais_avg_only_when_present,

    -- remaining_balance: idem
    APPROX_PERCENTILE(COALESCE(remaining_balance_amount_raw_clipped, 0)/100, 0.50) AS checkout_remaining_balance_reais_p50_including_zero,
    AVG(COALESCE(remaining_balance_amount_raw_clipped, 0)/100) AS checkout_remaining_balance_reais_avg_including_zero,
    APPROX_PERCENTILE(remaining_balance_amount_raw_clipped/100, 0.50) AS checkout_remaining_balance_reais_p50_only_when_present,
    AVG(remaining_balance_amount_raw_clipped/100) AS checkout_remaining_balance_reais_avg_only_when_present

  FROM budget_level
  GROUP BY 1,2
)

SELECT *
FROM clinic_month_kpis
ORDER BY clinic_month, clinic_id;

-- ---------------------------------------------------------------------
-- OUTPUT B: Breakdown por payment_method (clinic_month + payment_method)
-- ---------------------------------------------------------------------
-- Observação: budgets podem aparecer em mais de 1 payment_method (se tiverem múltiplos checkouts/métodos).
-- Assim, a soma de budgets_by_method pode exceder budgets_with_checkout.
WITH
params AS (
  SELECT
    DATEADD('month', -24, CURRENT_DATE())::DATE AS start_date,
    100000000::NUMBER AS outlier_threshold_raw
),
budgets_base AS (
  SELECT
    b.id AS budget_id,
    b.clinic_id,
    DATE_TRUNC('month', b.created_at)::DATE AS clinic_month,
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
    COALESCE(f.value:payment_method::VARCHAR, '<NULL>') AS payment_method,
    CASE
      WHEN TYPEOF(f.value:total_amount) IN ('INTEGER','DECIMAL') THEN f.value:total_amount::NUMBER
      ELSE TRY_TO_NUMBER(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9\\-]', ''))
    END AS total_amount_raw
  FROM budgets_base b,
  LATERAL FLATTEN(input => b.metadata:checkouts) f
),
budgets_with_checkout_denoms AS (
  SELECT
    clinic_id,
    clinic_month,
    COUNT(DISTINCT budget_id) AS budgets_with_checkout
  FROM metadata_checkouts
  GROUP BY 1,2
),
method_agg AS (
  SELECT
    mc.clinic_id,
    mc.clinic_month,
    mc.payment_method,
    COUNT(DISTINCT mc.budget_id) AS budgets_with_method,
    COUNT(*) AS checkout_rows,
    SUM(IFF(ABS(mc.total_amount_raw) <= p.outlier_threshold_raw, mc.total_amount_raw, NULL)) AS amount_raw_sum_clipped
  FROM metadata_checkouts mc,
       params p
  GROUP BY 1,2,3
)
SELECT
  m.clinic_id,
  m.clinic_month,
  m.payment_method,
  d.budgets_with_checkout,
  m.budgets_with_method,
  ROUND(m.budgets_with_method / NULLIF(d.budgets_with_checkout, 0), 4) AS pct_budgets_with_method_among_checkout,
  m.checkout_rows,
  m.amount_raw_sum_clipped / 100 AS amount_reais_sum_clipped
FROM method_agg m
JOIN budgets_with_checkout_denoms d
  ON d.clinic_id = m.clinic_id
 AND d.clinic_month = m.clinic_month
ORDER BY m.clinic_month, m.clinic_id, m.budgets_with_method DESC;

