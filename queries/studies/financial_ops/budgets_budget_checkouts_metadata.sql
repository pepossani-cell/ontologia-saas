-- EDA — Budgets + Budget Checkouts + Budgets.Metadata (Snowflake)
-- Repositório: ontologia-cf
--
-- Objetivo:
-- - Dar uma visão "Snowflake-first" e replicável sobre:
--   (1) Budgets (projeção/intenção)
--   (2) Budget Checkouts (execução operacional)
--   (3) Budgets.Metadata.checkouts (checkout planejado: método, tipo, valor)
--   (4) Diagnóstico do comportamento de `remaining_balance` (planejado vs executado)
--
-- Como usar:
-- - Rode no Snowflake Worksheet.
-- - Execute bloco a bloco.
-- - Todos os amounts aqui assumem o padrão do projeto: valores em centavos (raw) e /100 para reais.
--
-- Tabelas-fonte:
-- - capim_data.DASH_PRODUCTION.budgets
-- - capim_data.DASH_PRODUCTION.budget_checkouts
-- - capim_data.DASH_PRODUCTION.financial_registries (para reconciliar amount do checkout executado quando existir link)
-- - capim_data.DASH_PRODUCTION.points_of_sale (para source do POS, quando houver)
-- - capim_data.DASH_PRODUCTION.financial_operations (opcional; útil quando existir financial_registry_id)
--
-- Notas importantes (achados recorrentes):
-- - budgets.financial_registry_id tende a estar 100% nulo (não usar como link).
-- - budget_checkouts.point_of_sale_id e card_brand têm alta nulidade.
-- - metadata.checkouts.total_amount costuma ser numérico (DECIMAL/INTEGER), mas há ruído/outliers; por isso há blocos de inspeção.


-- =====================================================================
-- 0) Parâmetros (ajuste conforme necessidade)
-- =====================================================================
SET LOOKBACK_MONTHS = 12;
SET START_DATE = DATEADD('month', -$LOOKBACK_MONTHS, CURRENT_DATE());


-- =====================================================================
-- 1) BUDGETS — visão geral
-- =====================================================================

-- 1.1) Volume e janela temporal
SELECT
  COUNT(*) AS row_count,
  MIN(created_at) AS min_created_at,
  MAX(created_at) AS max_created_at,
  MIN(updated_at) AS min_updated_at,
  MAX(updated_at) AS max_updated_at,
  MIN(valid_until) AS min_valid_until,
  MAX(valid_until) AS max_valid_until
FROM capim_data.DASH_PRODUCTION.budgets;

-- 1.2) Status
SELECT status, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.budgets
GROUP BY 1
ORDER BY cnt DESC;

-- 1.3) Creation source
SELECT COALESCE(creation_source, '<NULL>') AS creation_source, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.budgets
GROUP BY 1
ORDER BY cnt DESC;

-- 1.4) Nulos (colunas-chave)
SELECT
  COUNT(*) AS row_count,
  SUM(IFF(clinic_id IS NULL, 1, 0)) AS null_clinic_id,
  SUM(IFF(patient_id IS NULL, 1, 0)) AS null_patient_id,
  SUM(IFF(status IS NULL, 1, 0)) AS null_status,
  SUM(IFF(total_amount IS NULL, 1, 0)) AS null_total_amount,
  SUM(IFF(discount_amount IS NULL, 1, 0)) AS null_discount_amount,
  SUM(IFF(commission_format IS NULL, 1, 0)) AS null_commission_format,
  SUM(IFF(discount_type IS NULL, 1, 0)) AS null_discount_type,
  SUM(IFF(creation_source IS NULL, 1, 0)) AS null_creation_source,
  SUM(IFF(valid_until IS NULL, 1, 0)) AS null_valid_until,
  SUM(IFF(outstanding_balance IS NULL, 1, 0)) AS null_outstanding_balance,
  SUM(IFF(financial_registry_id IS NULL, 1, 0)) AS null_financial_registry_id,
  SUM(IFF(metadata IS NULL, 1, 0)) AS null_metadata
FROM capim_data.DASH_PRODUCTION.budgets;

-- 1.5) Escala de total_amount (raw vs /100)
SELECT
  COUNT(*) AS row_count,
  SUM(IFF(total_amount IS NULL, 1, 0)) AS null_count,
  SUM(IFF(total_amount IS NOT NULL AND total_amount != TRUNC(total_amount), 1, 0)) AS cnt_fractional,
  SUM(IFF(total_amount IS NOT NULL AND MOD(total_amount, 100) = 0, 1, 0)) AS cnt_divisible_100,
  MIN(total_amount) AS min_raw,
  APPROX_PERCENTILE(total_amount, 0.50) AS p50_raw,
  APPROX_PERCENTILE(total_amount, 0.90) AS p90_raw,
  APPROX_PERCENTILE(total_amount, 0.99) AS p99_raw,
  MAX(total_amount) AS max_raw,
  MIN(total_amount/100) AS min_reais,
  APPROX_PERCENTILE(total_amount/100, 0.50) AS p50_reais,
  APPROX_PERCENTILE(total_amount/100, 0.90) AS p90_reais,
  APPROX_PERCENTILE(total_amount/100, 0.99) AS p99_reais,
  MAX(total_amount/100) AS max_reais
FROM capim_data.DASH_PRODUCTION.budgets;

-- 1.6) Drift mensal de budgets (volume)
SELECT DATE_TRUNC('month', created_at) AS month, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.budgets
GROUP BY 1
ORDER BY 1;


-- =====================================================================
-- 2) BUDGET_CHECKOUTS — visão operacional (execução)
-- =====================================================================

-- 2.1) Volume e janela temporal
SELECT
  COUNT(*) AS row_count,
  MIN(created_at) AS min_created_at,
  MAX(created_at) AS max_created_at,
  MIN(updated_at) AS min_updated_at,
  MAX(updated_at) AS max_updated_at
FROM capim_data.DASH_PRODUCTION.budget_checkouts;

-- 2.2) Distribuição de payment_type (executado)
SELECT COALESCE(payment_type, '<NULL>') AS payment_type, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.budget_checkouts
GROUP BY 1
ORDER BY cnt DESC;

-- 2.3) Nulos (colunas-chave)
SELECT
  COUNT(*) AS row_count,
  SUM(IFF(budget_id IS NULL, 1, 0)) AS null_budget_id,
  SUM(IFF(point_of_sale_id IS NULL, 1, 0)) AS null_point_of_sale_id,
  SUM(IFF(card_brand IS NULL, 1, 0)) AS null_card_brand,
  SUM(IFF(automatic_split IS NULL, 1, 0)) AS null_automatic_split,
  SUM(IFF(financial_registry_id IS NULL, 1, 0)) AS null_financial_registry_id,
  SUM(IFF(payment_type IS NULL, 1, 0)) AS null_payment_type
FROM capim_data.DASH_PRODUCTION.budget_checkouts;

-- 2.4) Drift mensal (volume)
SELECT DATE_TRUNC('month', created_at) AS month, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.budget_checkouts
GROUP BY 1
ORDER BY 1;

-- 2.5) POS source (quando houver point_of_sale_id)
SELECT p.source AS pos_source, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.budget_checkouts bc
JOIN capim_data.DASH_PRODUCTION.points_of_sale p
  ON p.id = bc.point_of_sale_id
GROUP BY 1
ORDER BY cnt DESC;

-- 2.6) Cobertura de financial_registry_id e POS por payment_type (últimos N meses)
SELECT
  DATE_TRUNC('month', created_at) AS month,
  COALESCE(payment_type, '<NULL>') AS payment_type,
  COUNT(*) AS cnt,
  ROUND(SUM(IFF(financial_registry_id IS NULL, 1, 0)) / NULLIF(COUNT(*),0) * 100, 2) AS pct_null_registry,
  ROUND(SUM(IFF(point_of_sale_id IS NULL, 1, 0)) / NULLIF(COUNT(*),0) * 100, 2) AS pct_null_pos
FROM capim_data.DASH_PRODUCTION.budget_checkouts
WHERE created_at >= $START_DATE
GROUP BY 1, 2
ORDER BY 1, 3 DESC;

-- 2.7) Quantos checkouts executados por budget (0/1/2+)
WITH bc AS (
  SELECT budget_id, COUNT(*) AS checkout_cnt
  FROM capim_data.DASH_PRODUCTION.budget_checkouts
  GROUP BY 1
)
SELECT
  IFF(bc.checkout_cnt IS NULL, '0', IFF(bc.checkout_cnt = 1, '1', '2+')) AS bucket,
  COUNT(*) AS budgets
FROM capim_data.DASH_PRODUCTION.budgets b
LEFT JOIN bc ON bc.budget_id = b.id
GROUP BY 1
ORDER BY 1;


-- =====================================================================
-- 3) METADATA.checkouts — extração e EDA (checkout planejado)
-- =====================================================================

-- 3.1) Helper: parse robusto de total_amount.
-- - A maioria é DECIMAL/INTEGER (centavos).
-- - Se vier string com vírgula/ponto, tenta normalizar.
WITH metadata_checkouts AS (
  SELECT
    b.id AS budget_id,
    b.status AS budget_status,
    b.creation_source,
    f.index AS checkout_idx,
    f.value:type::VARCHAR AS checkout_type,
    f.value:payment_method::VARCHAR AS payment_method,
    TYPEOF(f.value:total_amount) AS total_amount_type,
    f.value:total_amount::VARCHAR AS total_amount_raw_str,
    CASE
      WHEN TYPEOF(f.value:total_amount) IN ('INTEGER','DECIMAL') THEN f.value:total_amount::FLOAT
      ELSE TRY_TO_DOUBLE(
        CASE
          WHEN REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') LIKE '%.%,%' THEN REPLACE(REPLACE(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', ''), '.', ''), ',', '.')
          WHEN REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') LIKE '%,%' AND REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') NOT LIKE '%.%' THEN REPLACE(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', ''), ',', '.')
          ELSE REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '')
        END
      )
    END AS total_amount_num,
    f.value:financial_operations_quantity::INTEGER AS financial_operations_quantity,
    f.value:base_due_date::VARCHAR AS base_due_date
  FROM capim_data.DASH_PRODUCTION.budgets b,
  LATERAL FLATTEN(input => b.metadata:checkouts) f
)
SELECT
  COUNT(*) AS rows,
  COUNT(DISTINCT budget_id) AS budgets,
  SUM(IFF(total_amount_num IS NULL, 1, 0)) AS null_total_amount_num,
  SUM(IFF(payment_method IS NULL, 1, 0)) AS null_payment_method,
  SUM(IFF(base_due_date IS NULL, 1, 0)) AS null_base_due_date
FROM metadata_checkouts;

-- 3.2) Domínios (checkout_type e payment_method)
WITH metadata_checkouts AS (
  SELECT
    f.value:type::VARCHAR AS checkout_type,
    COALESCE(f.value:payment_method::VARCHAR, '<NULL>') AS payment_method
  FROM capim_data.DASH_PRODUCTION.budgets b,
  LATERAL FLATTEN(input => b.metadata:checkouts) f
)
SELECT 'checkout_type' AS dim, checkout_type AS value, COUNT(*) AS cnt
FROM metadata_checkouts
GROUP BY 1,2
UNION ALL
SELECT 'payment_method' AS dim, payment_method AS value, COUNT(*) AS cnt
FROM metadata_checkouts
GROUP BY 1,2
ORDER BY dim, cnt DESC;

-- 3.3) Crosstab: checkout_type x payment_method (top 50)
SELECT
  f.value:type::VARCHAR AS checkout_type,
  COALESCE(f.value:payment_method::VARCHAR, '<NULL>') AS payment_method,
  COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.budgets b,
LATERAL FLATTEN(input => b.metadata:checkouts) f
GROUP BY 1,2
ORDER BY cnt DESC
LIMIT 50;

-- 3.4) payment_method vs total_amount (estatísticas em R$) + flags de outlier
-- Regra de outlier simples (ajustável): |total_amount_raw| > 100.000.000 centavos (= R$ 1.000.000)
WITH metadata_checkouts AS (
  SELECT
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
    END AS total_amount_num
  FROM capim_data.DASH_PRODUCTION.budgets b,
  LATERAL FLATTEN(input => b.metadata:checkouts) f
  WHERE f.value:total_amount IS NOT NULL
),
stats AS (
  SELECT
    payment_method,
    COUNT(*) AS cnt,
    SUM(IFF(total_amount_num < 0, 1, 0)) AS cnt_negative,
    SUM(IFF(total_amount_num = 0, 1, 0)) AS cnt_zero,
    SUM(IFF(ABS(total_amount_num) > 100000000, 1, 0)) AS cnt_outlier_gt_1m_reais,
    MIN(total_amount_num/100) AS min_reais,
    APPROX_PERCENTILE(total_amount_num/100, 0.50) AS p50_reais,
    APPROX_PERCENTILE(total_amount_num/100, 0.90) AS p90_reais,
    APPROX_PERCENTILE(total_amount_num/100, 0.99) AS p99_reais,
    MAX(total_amount_num/100) AS max_reais
  FROM metadata_checkouts
  GROUP BY 1
)
SELECT *
FROM stats
ORDER BY cnt DESC;

-- 3.5) Top outliers para inspeção (ajuste LIMIT conforme necessidade)
WITH metadata_checkouts AS (
  SELECT
    b.id AS budget_id,
    b.status AS budget_status,
    f.value:type::VARCHAR AS checkout_type,
    f.value:payment_method::VARCHAR AS payment_method,
    TYPEOF(f.value:total_amount) AS total_amount_type,
    f.value:total_amount::VARCHAR AS total_amount_raw_str,
    CASE
      WHEN TYPEOF(f.value:total_amount) IN ('INTEGER','DECIMAL') THEN f.value:total_amount::FLOAT
      ELSE TRY_TO_DOUBLE(
        CASE
          WHEN REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') LIKE '%.%,%' THEN REPLACE(REPLACE(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', ''), '.', ''), ',', '.')
          WHEN REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') LIKE '%,%' AND REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') NOT LIKE '%.%' THEN REPLACE(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', ''), ',', '.')
          ELSE REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '')
        END
      )
    END AS total_amount_num
  FROM capim_data.DASH_PRODUCTION.budgets b,
  LATERAL FLATTEN(input => b.metadata:checkouts) f
  WHERE f.value:total_amount IS NOT NULL
)
SELECT
  budget_id,
  budget_status,
  checkout_type,
  payment_method,
  total_amount_type,
  total_amount_raw_str,
  total_amount_num AS total_amount_raw,
  total_amount_num/100 AS total_amount_reais
FROM metadata_checkouts
ORDER BY total_amount_num DESC
LIMIT 50;


-- =====================================================================
-- 4) remaining_balance — comportamento atual (planejado vs executado)
-- =====================================================================

-- 4.1) remaining_balance no metadata: payment_method x total_amount x fin_ops_qty
WITH rb AS (
  SELECT
    COALESCE(f.value:payment_method::VARCHAR, '<NULL>') AS payment_method,
    f.value:financial_operations_quantity::INTEGER AS fin_ops_qty,
    CASE
      WHEN TYPEOF(f.value:total_amount) IN ('INTEGER','DECIMAL') THEN f.value:total_amount::FLOAT
      ELSE TRY_TO_DOUBLE(
        CASE
          WHEN REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') LIKE '%.%,%' THEN REPLACE(REPLACE(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', ''), '.', ''), ',', '.')
          WHEN REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') LIKE '%,%' AND REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') NOT LIKE '%.%' THEN REPLACE(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', ''), ',', '.')
          ELSE REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '')
        END
      )
    END AS total_amount_num
  FROM capim_data.DASH_PRODUCTION.budgets b,
  LATERAL FLATTEN(input => b.metadata:checkouts) f
  WHERE f.value:type::VARCHAR = 'remaining_balance'
    AND f.value:total_amount IS NOT NULL
)
SELECT
  payment_method,
  COUNT(*) AS cnt,
  APPROX_PERCENTILE(total_amount_num/100, 0.50) AS p50_reais,
  APPROX_PERCENTILE(total_amount_num/100, 0.90) AS p90_reais,
  APPROX_PERCENTILE(total_amount_num/100, 0.99) AS p99_reais,
  APPROX_PERCENTILE(fin_ops_qty, 0.50) AS fin_ops_p50,
  APPROX_PERCENTILE(fin_ops_qty, 0.90) AS fin_ops_p90
FROM rb
GROUP BY 1
ORDER BY cnt DESC;

-- 4.2) remaining_balance executado na tabela: cobertura de registry e POS + amount (quando houver registry)
WITH rb AS (
  SELECT
    bc.*,
    fr.amount AS registry_amount
  FROM capim_data.DASH_PRODUCTION.budget_checkouts bc
  LEFT JOIN capim_data.DASH_PRODUCTION.financial_registries fr
    ON fr.id = bc.financial_registry_id
  WHERE bc.payment_type = 'remaining_balance'
)
SELECT
  COUNT(*) AS checkouts,
  COUNT(DISTINCT budget_id) AS budgets,
  SUM(IFF(financial_registry_id IS NULL, 1, 0)) AS null_financial_registry_id,
  ROUND(SUM(IFF(financial_registry_id IS NULL, 1, 0)) / NULLIF(COUNT(*),0) * 100, 2) AS pct_null_registry,
  SUM(IFF(point_of_sale_id IS NULL, 1, 0)) AS null_point_of_sale_id,
  ROUND(SUM(IFF(point_of_sale_id IS NULL, 1, 0)) / NULLIF(COUNT(*),0) * 100, 2) AS pct_null_pos,
  APPROX_PERCENTILE(registry_amount/100, 0.50) AS registry_amount_p50_reais,
  APPROX_PERCENTILE(registry_amount/100, 0.90) AS registry_amount_p90_reais,
  APPROX_PERCENTILE(registry_amount/100, 0.99) AS registry_amount_p99_reais
FROM rb;

-- 4.3) remaining_balance executado: drift mensal + cobertura registry/POS (últimos N meses)
SELECT
  DATE_TRUNC('month', created_at) AS month,
  COUNT(*) AS cnt,
  SUM(IFF(financial_registry_id IS NULL, 1, 0)) AS null_registry,
  ROUND(SUM(IFF(financial_registry_id IS NULL, 1, 0)) / NULLIF(COUNT(*),0) * 100, 2) AS pct_null_registry,
  SUM(IFF(point_of_sale_id IS NULL, 1, 0)) AS null_pos,
  ROUND(SUM(IFF(point_of_sale_id IS NULL, 1, 0)) / NULLIF(COUNT(*),0) * 100, 2) AS pct_null_pos
FROM capim_data.DASH_PRODUCTION.budget_checkouts
WHERE payment_type = 'remaining_balance'
  AND created_at >= $START_DATE
GROUP BY 1
ORDER BY 1;

-- 4.4) (Opcional) Se quiser tentar inferir payment_method real do remaining_balance executado:
-- - Só funciona quando financial_registry_id estiver presente.
-- - Se a cobertura estiver baixa/zero em períodos recentes, este bloco vai retornar vazio.
WITH rb AS (
  SELECT DISTINCT financial_registry_id
  FROM capim_data.DASH_PRODUCTION.budget_checkouts
  WHERE payment_type = 'remaining_balance'
    AND financial_registry_id IS NOT NULL
    AND created_at >= $START_DATE
)
SELECT
  COALESCE(fo.payment_method, '<NULL>') AS payment_method,
  COUNT(*) AS fin_ops
FROM capim_data.DASH_PRODUCTION.financial_operations fo
JOIN rb ON rb.financial_registry_id = fo.financial_registry_id
GROUP BY 1
ORDER BY fin_ops DESC;


-- =====================================================================
-- 5) Planejado vs Executado (budget-level) por status
-- =====================================================================
-- Ideia:
-- - Planejado: soma do metadata.checkouts.total_amount por budget_id
-- - Executado: soma do financial_registries.amount via budget_checkouts.financial_registry_id (quando existir)
-- Observação:
-- - O join é por budget_id; ambos os lados podem ter N linhas por budget.
WITH planned AS (
  SELECT
    b.id AS budget_id,
    COUNT(*) AS planned_checkouts_cnt,
    SUM(
      CASE
        WHEN TYPEOF(f.value:total_amount) IN ('INTEGER','DECIMAL') THEN f.value:total_amount::FLOAT
        ELSE TRY_TO_DOUBLE(
          CASE
            WHEN REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') LIKE '%.%,%' THEN REPLACE(REPLACE(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', ''), '.', ''), ',', '.')
            WHEN REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') LIKE '%,%' AND REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '') NOT LIKE '%.%' THEN REPLACE(REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', ''), ',', '.')
            ELSE REGEXP_REPLACE(f.value:total_amount::VARCHAR, '[^0-9,.-]', '')
          END
        )
      END
    ) AS planned_total_amount_raw
  FROM capim_data.DASH_PRODUCTION.budgets b,
  LATERAL FLATTEN(input => b.metadata:checkouts) f
  GROUP BY 1
),
executed AS (
  SELECT
    bc.budget_id,
    COUNT(*) AS executed_checkouts_cnt,
    SUM(fr.amount) AS executed_amount_raw
  FROM capim_data.DASH_PRODUCTION.budget_checkouts bc
  LEFT JOIN capim_data.DASH_PRODUCTION.financial_registries fr
    ON fr.id = bc.financial_registry_id
  GROUP BY 1
)
SELECT
  b.status,
  COUNT(*) AS budgets,
  SUM(IFF(planned.planned_checkouts_cnt IS NOT NULL, 1, 0)) AS budgets_with_planned_checkouts_metadata,
  SUM(IFF(executed.executed_checkouts_cnt IS NOT NULL, 1, 0)) AS budgets_with_executed_checkouts,
  SUM(planned.planned_checkouts_cnt) AS planned_checkouts_cnt_sum,
  SUM(executed.executed_checkouts_cnt) AS executed_checkouts_cnt_sum,
  SUM(planned.planned_total_amount_raw) AS planned_amount_sum_raw,
  SUM(planned.planned_total_amount_raw)/100 AS planned_amount_sum_reais,
  SUM(executed.executed_amount_raw) AS executed_amount_sum_raw,
  SUM(executed.executed_amount_raw)/100 AS executed_amount_sum_reais
FROM capim_data.DASH_PRODUCTION.budgets b
LEFT JOIN planned ON planned.budget_id = b.id
LEFT JOIN executed ON executed.budget_id = b.id
GROUP BY 1
ORDER BY budgets DESC;

