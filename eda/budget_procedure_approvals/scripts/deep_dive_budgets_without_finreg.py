"""Deep dive: Budgets finished sem finreg - Análises consolidadas
Executa as 3 análises de alta prioridade em um único script.
"""

from pathlib import Path
import sys

import pandas as pd

ROOT = Path(__file__).resolve().parents[4]
BASE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from src.utils.snowflake_connection import run_query

# Parâmetros compartilhados
SQL_PARAMS = """
WITH params AS (
  SELECT
    MIN(DATE_TRUNC('month', fr.created_at))::DATE AS start_month,
    'budget' AS budget_source,
    'revenue' AS kind
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS pc
  JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
    ON fr.id = pc.financial_registry_id
  WHERE pc.financial_registry_id IS NOT NULL
    AND fr.created_at IS NOT NULL
    AND fr.source = 'procedure'
    AND fr.kind = 'revenue'
)
"""

# 1) Comparação direta COM vs SEM finreg
SQL_COMPARISON = SQL_PARAMS + """
,
budgets_with_finreg AS (
  SELECT DISTINCT
    b.id AS budget_id,
    b.total_amount / 100.0 AS amount_reais,
    IFF(TYPEOF(b.metadata:procedures) = 'ARRAY', ARRAY_SIZE(b.metadata:procedures), NULL) AS procedures_cnt,
    b.created_at,
    b.updated_at,
    b.clinic_id
  FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
    ON b.id = fr.budget_id
  CROSS JOIN params p
  WHERE fr.budget_id IS NOT NULL
    AND fr.created_at IS NOT NULL
    AND fr.created_at >= p.start_month
    AND fr.source = p.budget_source
    AND fr.kind = p.kind
    AND b.status = 'finished'
    AND b.discarded_at IS NULL
    AND b.created_at >= p.start_month
),

budgets_without_finreg AS (
  SELECT
    b.id AS budget_id,
    b.total_amount / 100.0 AS amount_reais,
    IFF(TYPEOF(b.metadata:procedures) = 'ARRAY', ARRAY_SIZE(b.metadata:procedures), NULL) AS procedures_cnt,
    b.created_at,
    b.updated_at,
    b.clinic_id
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  CROSS JOIN params p
  WHERE b.status = 'finished'
    AND b.discarded_at IS NULL
    AND b.created_at >= p.start_month
    AND NOT EXISTS (
      SELECT 1
      FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
      WHERE fr.budget_id = b.id
        AND fr.created_at >= p.start_month
        AND fr.source = p.budget_source
        AND fr.kind = p.kind
    )
)

SELECT
  'with_finreg' AS cohort,
  COUNT(*)::NUMBER AS total,
  APPROX_PERCENTILE(amount_reais, 0.25) AS p25_amount,
  APPROX_PERCENTILE(amount_reais, 0.50) AS p50_amount,
  APPROX_PERCENTILE(amount_reais, 0.75) AS p75_amount,
  APPROX_PERCENTILE(amount_reais, 0.90) AS p90_amount,
  APPROX_PERCENTILE(procedures_cnt, 0.25) AS p25_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.75) AS p75_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.90) AS p90_procedures,
  COUNT(DISTINCT clinic_id)::NUMBER AS distinct_clinics
FROM budgets_with_finreg

UNION ALL

SELECT
  'without_finreg' AS cohort,
  COUNT(*)::NUMBER AS total,
  APPROX_PERCENTILE(amount_reais, 0.25) AS p25_amount,
  APPROX_PERCENTILE(amount_reais, 0.50) AS p50_amount,
  APPROX_PERCENTILE(amount_reais, 0.75) AS p75_amount,
  APPROX_PERCENTILE(amount_reais, 0.90) AS p90_amount,
  APPROX_PERCENTILE(procedures_cnt, 0.25) AS p25_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.75) AS p75_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.90) AS p90_procedures,
  COUNT(DISTINCT clinic_id)::NUMBER AS distinct_clinics
FROM budgets_without_finreg

ORDER BY cohort;
"""

# 2) Análise de BUDGET_CHECKOUTS
SQL_CHECKOUTS = SQL_PARAMS + """
,
budgets_with_finreg AS (
  SELECT DISTINCT b.id AS budget_id
  FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
    ON b.id = fr.budget_id
  CROSS JOIN params p
  WHERE fr.budget_id IS NOT NULL
    AND fr.created_at IS NOT NULL
    AND fr.created_at >= p.start_month
    AND fr.source = p.budget_source
    AND fr.kind = p.kind
    AND b.status = 'finished'
    AND b.discarded_at IS NULL
    AND b.created_at >= p.start_month
),

budgets_without_finreg AS (
  SELECT b.id AS budget_id
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  CROSS JOIN params p
  WHERE b.status = 'finished'
    AND b.discarded_at IS NULL
    AND b.created_at >= p.start_month
    AND NOT EXISTS (
      SELECT 1
      FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
      WHERE fr.budget_id = b.id
        AND fr.created_at >= p.start_month
        AND fr.source = p.budget_source
        AND fr.kind = p.kind
    )
)

SELECT
  'with_finreg' AS cohort,
  COUNT(DISTINCT b.budget_id)::NUMBER AS total_budgets,
  COUNT(DISTINCT bc.budget_id)::NUMBER AS budgets_with_checkout,
  COUNT_IF(bc.financial_registry_id IS NOT NULL)::NUMBER AS checkouts_with_finreg_id,
  COUNT_IF(bc.financial_registry_id IS NULL AND bc.budget_id IS NOT NULL)::NUMBER AS checkouts_without_finreg_id
FROM budgets_with_finreg b
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
  ON bc.budget_id = b.budget_id

UNION ALL

SELECT
  'without_finreg' AS cohort,
  COUNT(DISTINCT b.budget_id)::NUMBER AS total_budgets,
  COUNT(DISTINCT bc.budget_id)::NUMBER AS budgets_with_checkout,
  COUNT_IF(bc.financial_registry_id IS NOT NULL)::NUMBER AS checkouts_with_finreg_id,
  COUNT_IF(bc.financial_registry_id IS NULL AND bc.budget_id IS NOT NULL)::NUMBER AS checkouts_without_finreg_id
FROM budgets_without_finreg b
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
  ON bc.budget_id = b.budget_id

ORDER BY cohort;
"""

# 3) Verificar se budgets sem finreg têm finops
SQL_FINOPS_CHECK = SQL_PARAMS + """
,
budgets_without_finreg AS (
  SELECT b.id AS budget_id
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  CROSS JOIN params p
  WHERE b.status = 'finished'
    AND b.discarded_at IS NULL
    AND b.created_at >= p.start_month
    AND NOT EXISTS (
      SELECT 1
      FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
      WHERE fr.budget_id = b.id
        AND fr.created_at >= p.start_month
        AND fr.source = p.budget_source
        AND fr.kind = p.kind
    )
)

SELECT
  COUNT(DISTINCT b.budget_id)::NUMBER AS total_budgets_without_finreg,
  COUNT(DISTINCT fr.id)::NUMBER AS finregs_linked_to_these_budgets,
  COUNT(DISTINCT fo.id)::NUMBER AS finops_linked_to_these_budgets,
  COUNT(DISTINCT CASE WHEN fr.id IS NOT NULL THEN b.budget_id END)::NUMBER AS budgets_with_finreg_via_other_source,
  COUNT(DISTINCT CASE WHEN fo.id IS NOT NULL AND fr.id IS NULL THEN b.budget_id END)::NUMBER AS budgets_with_finops_but_no_finreg
FROM budgets_without_finreg b
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  ON fr.budget_id = b.budget_id
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_OPERATIONS fo
  ON fo.financial_registry_id = fr.id;
"""

SQL_FINOPS_SOURCE_KIND = SQL_PARAMS + """
,
budgets_without_finreg AS (
  SELECT b.id AS budget_id
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  CROSS JOIN params p
  WHERE b.status = 'finished'
    AND b.discarded_at IS NULL
    AND b.created_at >= p.start_month
    AND NOT EXISTS (
      SELECT 1
      FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
      WHERE fr.budget_id = b.id
        AND fr.created_at >= p.start_month
        AND fr.source = p.budget_source
        AND fr.kind = p.kind
    )
)

SELECT
  fr.source,
  fr.kind,
  COUNT(DISTINCT b.budget_id)::NUMBER AS budgets_count,
  COUNT(DISTINCT fr.id)::NUMBER AS finregs_count
FROM budgets_without_finreg b
JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  ON fr.budget_id = b.budget_id
GROUP BY 1, 2
ORDER BY budgets_count DESC;
"""

# 4) Payment methods dos budgets sem finreg (comparado com budgets com finreg)
SQL_PAYMENT_METHODS = SQL_PARAMS + """
,
budgets_with_finreg AS (
  SELECT DISTINCT b.id AS budget_id
  FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
    ON b.id = fr.budget_id
  CROSS JOIN params p
  WHERE fr.budget_id IS NOT NULL
    AND fr.created_at IS NOT NULL
    AND fr.created_at >= p.start_month
    AND fr.source = p.budget_source
    AND fr.kind = p.kind
    AND b.status = 'finished'
    AND b.discarded_at IS NULL
    AND b.created_at >= p.start_month
),

budgets_without_finreg AS (
  SELECT b.id AS budget_id
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  CROSS JOIN params p
  WHERE b.status = 'finished'
    AND b.discarded_at IS NULL
    AND b.created_at >= p.start_month
    AND NOT EXISTS (
      SELECT 1
      FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
      WHERE fr.budget_id = b.id
        AND fr.created_at >= p.start_month
        AND fr.source = p.budget_source
        AND fr.kind = p.kind
    )
)

-- Payment types via BUDGET_CHECKOUTS (comparação)
SELECT
  'with_finreg' AS cohort,
  bc.payment_type::STRING AS payment_type,
  COUNT(DISTINCT b.budget_id)::NUMBER AS budgets_count
FROM budgets_with_finreg b
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
  ON bc.budget_id = b.budget_id
GROUP BY 1, 2

UNION ALL

SELECT
  'without_finreg' AS cohort,
  bc.payment_type::STRING AS payment_type,
  COUNT(DISTINCT b.budget_id)::NUMBER AS budgets_count
FROM budgets_without_finreg b
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
  ON bc.budget_id = b.budget_id
GROUP BY 1, 2

ORDER BY cohort, budgets_count DESC;
"""

# 5) Análise histórica: remaining_balance antes vs depois de set/2025
SQL_REMAINING_BALANCE_HISTORICAL = """
WITH cutoff_date AS (
  SELECT '2025-09-01'::DATE AS cutoff
),

budgets_remaining_balance AS (
  SELECT
    b.id AS budget_id,
    DATE_TRUNC('month', b.updated_at)::DATE AS finished_month,
    CASE
      WHEN DATE_TRUNC('month', b.updated_at)::DATE < (SELECT cutoff FROM cutoff_date) THEN 'antes_set_2025'
      ELSE 'depois_set_2025'
    END AS periodo,
    CASE
      WHEN EXISTS (
        SELECT 1
        FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
        WHERE fr.budget_id = b.id
          AND fr.source = 'budget'
          AND fr.kind = 'revenue'
      ) THEN 'com_finreg'
      ELSE 'sem_finreg'
    END AS tem_finreg
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
    ON bc.budget_id = b.id
  WHERE b.status = 'finished'
    AND b.discarded_at IS NULL
    AND bc.payment_type = 'remaining_balance'
    AND b.updated_at >= '2024-01-01'::DATE
)

SELECT
  periodo,
  tem_finreg,
  COUNT(DISTINCT budget_id)::NUMBER AS budgets_count
FROM budgets_remaining_balance
GROUP BY 1, 2
ORDER BY periodo, tem_finreg;
"""

# 6) Comparação payment_method: remaining_balance COM vs SEM finreg (após set/2025)
SQL_PAYMENT_METHOD_REMAINING_BALANCE = """
WITH cutoff_date AS (
  SELECT '2025-09-01'::DATE AS cutoff
),

budgets_remaining_balance AS (
  SELECT
    b.id AS budget_id,
    b.metadata:checkouts[0].payment_method::STRING AS payment_method,
    CASE
      WHEN EXISTS (
        SELECT 1
        FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
        WHERE fr.budget_id = b.id
          AND fr.source = 'budget'
          AND fr.kind = 'revenue'
          AND fr.created_at >= (SELECT cutoff FROM cutoff_date)
      ) THEN 'com_finreg'
      ELSE 'sem_finreg'
    END AS tem_finreg
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
    ON bc.budget_id = b.id
  WHERE b.status = 'finished'
    AND b.discarded_at IS NULL
    AND bc.payment_type = 'remaining_balance'
    AND b.updated_at >= (SELECT cutoff FROM cutoff_date)
)

SELECT
  tem_finreg,
  COALESCE(payment_method, 'NULL') AS payment_method,
  COUNT(DISTINCT budget_id)::NUMBER AS budgets_count
FROM budgets_remaining_balance
GROUP BY 1, 2
ORDER BY tem_finreg, budgets_count DESC;
"""

# 7) Análise: remaining_balance com payment_method NULL - checkouts e pagamentos
SQL_REMAINING_BALANCE_NULL_PAYMENT_METHOD = """
WITH cutoff_date AS (
  SELECT '2025-09-01'::DATE AS cutoff
),

budgets_remaining_balance_null AS (
  SELECT
    b.id AS budget_id,
    b.metadata:checkouts[0].payment_method::STRING AS payment_method,
    CASE
      WHEN EXISTS (
        SELECT 1
        FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
        WHERE fr.budget_id = b.id
          AND fr.source = 'budget'
          AND fr.kind = 'revenue'
          AND fr.created_at >= (SELECT cutoff FROM cutoff_date)
      ) THEN 'com_finreg'
      ELSE 'sem_finreg'
    END AS tem_finreg,
    -- Verificar se tem checkout registrado
    CASE
      WHEN EXISTS (
        SELECT 1
        FROM CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
        WHERE bc.budget_id = b.id
      ) THEN 'tem_checkout'
      ELSE 'sem_checkout'
    END AS tem_checkout,
    -- Contar checkouts
    (SELECT COUNT(*)
     FROM CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
     WHERE bc.budget_id = b.id) AS qtd_checkouts,
    -- Verificar se checkout tem financial_registry_id (pagamento já registrado)
    CASE
      WHEN EXISTS (
        SELECT 1
        FROM CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
        WHERE bc.budget_id = b.id
          AND bc.financial_registry_id IS NOT NULL
      ) THEN 'checkout_com_finreg'
      WHEN EXISTS (
        SELECT 1
        FROM CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
        WHERE bc.budget_id = b.id
      ) THEN 'checkout_sem_finreg'
      ELSE 'sem_checkout'
    END AS status_checkout
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
    ON bc.budget_id = b.id
  WHERE b.status = 'finished'
    AND b.discarded_at IS NULL
    AND bc.payment_type = 'remaining_balance'
    AND b.updated_at >= (SELECT cutoff FROM cutoff_date)
    AND (b.metadata:checkouts[0].payment_method::STRING IS NULL 
         OR b.metadata:checkouts[0].payment_method::STRING = '')
)

SELECT
  tem_finreg,
  status_checkout,
  COUNT(DISTINCT budget_id)::NUMBER AS budgets_count,
  APPROX_PERCENTILE(qtd_checkouts, 0.50) AS p50_checkouts,
  APPROX_PERCENTILE(qtd_checkouts, 0.90) AS p90_checkouts
FROM budgets_remaining_balance_null
GROUP BY 1, 2
ORDER BY tem_finreg, budgets_count DESC;
"""

# 8) Análise: Timing - quando finreg é criado vs checkout (remaining_balance + payment_method NULL)
SQL_TIMING_FINREG_VS_CHECKOUT = """
WITH cutoff_date AS (
  SELECT '2025-09-01'::DATE AS cutoff
),

budgets_remaining_balance_null AS (
  SELECT
    b.id AS budget_id,
    b.updated_at AS budget_finished_at,
    CASE
      WHEN EXISTS (
        SELECT 1
        FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
        WHERE fr.budget_id = b.id
          AND fr.source = 'budget'
          AND fr.kind = 'revenue'
          AND fr.created_at >= (SELECT cutoff FROM cutoff_date)
      ) THEN 'com_finreg'
      ELSE 'sem_finreg'
    END AS tem_finreg,
    -- Primeiro checkout
    (SELECT MIN(bc.created_at)
     FROM CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
     WHERE bc.budget_id = b.id) AS primeiro_checkout_at,
    -- Primeiro finreg
    (SELECT MIN(fr.created_at)
     FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
     WHERE fr.budget_id = b.id
       AND fr.source = 'budget'
       AND fr.kind = 'revenue'
       AND fr.created_at >= (SELECT cutoff FROM cutoff_date)) AS primeiro_finreg_at
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
    ON bc.budget_id = b.id
  WHERE b.status = 'finished'
    AND b.discarded_at IS NULL
    AND bc.payment_type = 'remaining_balance'
    AND b.updated_at >= (SELECT cutoff FROM cutoff_date)
    AND (b.metadata:checkouts[0].payment_method::STRING IS NULL 
         OR b.metadata:checkouts[0].payment_method::STRING = '')
    AND EXISTS (
      SELECT 1
      FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
      WHERE fr.budget_id = b.id
        AND fr.source = 'budget'
        AND fr.kind = 'revenue'
        AND fr.created_at >= (SELECT cutoff FROM cutoff_date)
    )
)

SELECT
  CASE
    WHEN primeiro_finreg_at < primeiro_checkout_at THEN 'finreg_antes_checkout'
    WHEN primeiro_finreg_at > primeiro_checkout_at THEN 'finreg_depois_checkout'
    WHEN primeiro_finreg_at = primeiro_checkout_at THEN 'finreg_mesmo_momento'
    ELSE 'sem_checkout'
  END AS timing,
  COUNT(DISTINCT budget_id)::NUMBER AS budgets_count,
  APPROX_PERCENTILE(DATEDIFF('hour', primeiro_checkout_at, primeiro_finreg_at), 0.50) AS p50_horas_diferenca,
  APPROX_PERCENTILE(DATEDIFF('hour', primeiro_checkout_at, primeiro_finreg_at), 0.90) AS p90_horas_diferenca
FROM budgets_remaining_balance_null
WHERE primeiro_checkout_at IS NOT NULL
  AND primeiro_finreg_at IS NOT NULL
GROUP BY 1
ORDER BY budgets_count DESC;
"""

# 9) Análise: Comparação antes vs depois set/2025 - payment_method NULL
SQL_NULL_PAYMENT_METHOD_HISTORICAL = """
WITH cutoff_date AS (
  SELECT '2025-09-01'::DATE AS cutoff
),

budgets_remaining_balance_null AS (
  SELECT
    b.id AS budget_id,
    DATE_TRUNC('month', b.updated_at)::DATE AS finished_month,
    CASE
      WHEN DATE_TRUNC('month', b.updated_at)::DATE < (SELECT cutoff FROM cutoff_date) THEN 'antes_set_2025'
      ELSE 'depois_set_2025'
    END AS periodo,
    CASE
      WHEN EXISTS (
        SELECT 1
        FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
        WHERE fr.budget_id = b.id
          AND fr.source = 'budget'
          AND fr.kind = 'revenue'
      ) THEN 'com_finreg'
      ELSE 'sem_finreg'
    END AS tem_finreg
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
    ON bc.budget_id = b.id
  WHERE b.status = 'finished'
    AND b.discarded_at IS NULL
    AND bc.payment_type = 'remaining_balance'
    AND (b.metadata:checkouts[0].payment_method::STRING IS NULL 
         OR b.metadata:checkouts[0].payment_method::STRING = '')
    AND b.updated_at >= '2024-01-01'::DATE
)

SELECT
  periodo,
  tem_finreg,
  COUNT(DISTINCT budget_id)::NUMBER AS budgets_count
FROM budgets_remaining_balance_null
GROUP BY 1, 2
ORDER BY periodo, tem_finreg;
"""

# 10) Comparação detalhada: payment_method NULL COM vs SEM finreg (após set/2025)
SQL_NULL_PAYMENT_METHOD_COMPARISON = """
WITH cutoff_date AS (
  SELECT '2025-09-01'::DATE AS cutoff
),

budgets_null_payment_method AS (
  SELECT
    b.id AS budget_id,
    b.total_amount / 100.0 AS amount_reais,
    IFF(TYPEOF(b.metadata:procedures) = 'ARRAY', ARRAY_SIZE(b.metadata:procedures), NULL) AS procedures_cnt,
    b.created_at,
    b.updated_at,
    b.clinic_id,
    CASE
      WHEN EXISTS (
        SELECT 1
        FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
        WHERE fr.budget_id = b.id
          AND fr.source = 'budget'
          AND fr.kind = 'revenue'
          AND fr.created_at >= (SELECT cutoff FROM cutoff_date)
      ) THEN 'com_finreg'
      ELSE 'sem_finreg'
    END AS tem_finreg,
    -- Características do checkout
    (SELECT COUNT(*)
     FROM CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
     WHERE bc.budget_id = b.id) AS qtd_checkouts,
    (SELECT COUNT(*)
     FROM CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
     WHERE bc.budget_id = b.id
       AND bc.financial_registry_id IS NOT NULL) AS checkouts_com_finreg_id,
    -- Verificar se tem payment_method em outros checkouts (não apenas o primeiro)
    (SELECT COUNT(DISTINCT bc2.payment_type)
     FROM CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc2
     WHERE bc2.budget_id = b.id) AS distinct_payment_types,
    -- Verificar se tem point_of_sale
    CASE
      WHEN EXISTS (
        SELECT 1
        FROM CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc3
        WHERE bc3.budget_id = b.id
          AND bc3.point_of_sale_id IS NOT NULL
      ) THEN 'tem_pos'
      ELSE 'sem_pos'
    END AS tem_point_of_sale
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
    ON bc.budget_id = b.id
  WHERE b.status = 'finished'
    AND b.discarded_at IS NULL
    AND bc.payment_type = 'remaining_balance'
    AND b.updated_at >= (SELECT cutoff FROM cutoff_date)
    AND (b.metadata:checkouts[0].payment_method::STRING IS NULL 
         OR b.metadata:checkouts[0].payment_method::STRING = '')
)

SELECT
  tem_finreg,
  COUNT(DISTINCT budget_id)::NUMBER AS total_budgets,
  APPROX_PERCENTILE(amount_reais, 0.25) AS p25_amount,
  APPROX_PERCENTILE(amount_reais, 0.50) AS p50_amount,
  APPROX_PERCENTILE(amount_reais, 0.75) AS p75_amount,
  APPROX_PERCENTILE(amount_reais, 0.90) AS p90_amount,
  APPROX_PERCENTILE(procedures_cnt, 0.25) AS p25_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.75) AS p75_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.90) AS p90_procedures,
  APPROX_PERCENTILE(qtd_checkouts, 0.50) AS p50_checkouts,
  APPROX_PERCENTILE(qtd_checkouts, 0.90) AS p90_checkouts,
  APPROX_PERCENTILE(checkouts_com_finreg_id, 0.50) AS p50_checkouts_com_finreg,
  COUNT_IF(tem_point_of_sale = 'tem_pos')::NUMBER AS budgets_com_pos,
  COUNT_IF(tem_point_of_sale = 'sem_pos')::NUMBER AS budgets_sem_pos
FROM budgets_null_payment_method
GROUP BY 1
ORDER BY tem_finreg;
"""

# 11) Verificar padrões de validação: payment_method em outros checkouts
SQL_PAYMENT_METHOD_IN_OTHER_CHECKOUTS = """
WITH cutoff_date AS (
  SELECT '2025-09-01'::DATE AS cutoff
),

budgets_base AS (
  SELECT DISTINCT
    b.id AS budget_id,
    CASE
      WHEN EXISTS (
        SELECT 1
        FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
        WHERE fr.budget_id = b.id
          AND fr.source = 'budget'
          AND fr.kind = 'revenue'
          AND fr.created_at >= (SELECT cutoff FROM cutoff_date)
      ) THEN 'com_finreg'
      ELSE 'sem_finreg'
    END AS tem_finreg
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
    ON bc.budget_id = b.id
  WHERE b.status = 'finished'
    AND b.discarded_at IS NULL
    AND bc.payment_type = 'remaining_balance'
    AND b.updated_at >= (SELECT cutoff FROM cutoff_date)
    AND (b.metadata:checkouts[0].payment_method::STRING IS NULL 
         OR b.metadata:checkouts[0].payment_method::STRING = '')
),

checkouts_expandidos AS (
  SELECT
    bb.budget_id,
    bb.tem_finreg,
    c.value:payment_method::STRING AS payment_method_checkout,
    c.index AS checkout_index
  FROM budgets_base bb
  JOIN CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
    ON b.id = bb.budget_id
  LEFT JOIN TABLE(FLATTEN(INPUT => b.metadata:checkouts)) c
  WHERE b.metadata:checkouts IS NOT NULL
),

payment_methods_por_budget AS (
  SELECT
    budget_id,
    tem_finreg,
    COUNT_IF(payment_method_checkout IS NOT NULL AND payment_method_checkout != '')::NUMBER AS qtd_checkouts_com_payment_method,
    COUNT_IF(payment_method_checkout IS NULL OR payment_method_checkout = '')::NUMBER AS qtd_checkouts_sem_payment_method
  FROM checkouts_expandidos
  GROUP BY 1, 2
)

SELECT
  tem_finreg,
  COUNT_IF(qtd_checkouts_com_payment_method > 0)::NUMBER AS budgets_com_payment_method_em_algum_checkout,
  COUNT_IF(qtd_checkouts_com_payment_method = 0)::NUMBER AS budgets_sem_payment_method_em_nenhum_checkout,
  COUNT(DISTINCT budget_id)::NUMBER AS total_budgets
FROM payment_methods_por_budget
GROUP BY 1
ORDER BY tem_finreg;
"""

# 12) Comparação mensal: valores por payment_method - finished vs não finished
SQL_MONTHLY_VALUES_BY_PAYMENT_METHOD = """
WITH budgets_com_payment_method AS (
  SELECT
    b.id AS budget_id,
    DATE_TRUNC('month', b.created_at)::DATE AS month,
    b.status,
    CASE
      WHEN b.status = 'finished' THEN 'aprovado'
      ELSE 'nao_aprovado'
    END AS status_grupo,
    COALESCE(b.metadata:checkouts[0].payment_method::STRING, 'NULL') AS payment_method,
    b.total_amount / 100.0 AS amount_reais,
    b.created_at
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  WHERE b.discarded_at IS NULL
    AND b.created_at >= '2024-01-01'::DATE
    AND b.created_at < DATE_TRUNC('month', CURRENT_DATE())::DATE
)

SELECT
  month,
  status_grupo,
  payment_method,
  COUNT(DISTINCT budget_id)::NUMBER AS budgets_count,
  SUM(amount_reais)::NUMBER AS total_amount,
  APPROX_PERCENTILE(amount_reais, 0.25) AS p25_amount,
  APPROX_PERCENTILE(amount_reais, 0.50) AS p50_amount,
  APPROX_PERCENTILE(amount_reais, 0.75) AS p75_amount,
  APPROX_PERCENTILE(amount_reais, 0.90) AS p90_amount
FROM budgets_com_payment_method
GROUP BY 1, 2, 3
ORDER BY month DESC, status_grupo, payment_method;
"""

# 13) Análise temporal detalhada (dia-a-dia em set/2025)
SQL_TEMPORAL_DAILY = """
WITH params AS (
  SELECT '2025-09-01'::DATE AS analysis_start,
         '2025-10-15'::DATE AS analysis_end
),

budgets_finished AS (
  SELECT
    DATE(b.updated_at) AS finished_date,
    b.id AS budget_id,
    CASE
      WHEN EXISTS (
        SELECT 1
        FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
        WHERE fr.budget_id = b.id
          AND fr.source = 'budget'
          AND fr.kind = 'revenue'
          AND fr.created_at >= p.analysis_start
      ) THEN 'with_finreg'
      ELSE 'without_finreg'
    END AS cohort
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  CROSS JOIN params p
  WHERE b.status = 'finished'
    AND b.discarded_at IS NULL
    AND b.updated_at IS NOT NULL
    AND DATE(b.updated_at) >= p.analysis_start
    AND DATE(b.updated_at) <= p.analysis_end
)

SELECT
  finished_date,
  COUNT_IF(cohort = 'with_finreg')::NUMBER AS with_finreg,
  COUNT_IF(cohort = 'without_finreg')::NUMBER AS without_finreg,
  COUNT(*)::NUMBER AS total,
  COUNT_IF(cohort = 'without_finreg')::FLOAT / COUNT(*) * 100.0 AS pct_without_finreg
FROM budgets_finished
GROUP BY 1
ORDER BY finished_date;
"""


def print_section(title):
    print("\n" + "=" * 80)
    print(title)
    print("=" * 80)


def print_comparison(df):
    """Imprime comparação lado a lado"""
    if df is None or df.empty or len(df) < 2:
        print("  Dados insuficientes para comparação.")
        return
    
    with_f = df[df["COHORT"] == "with_finreg"].iloc[0]
    without_f = df[df["COHORT"] == "without_finreg"].iloc[0]
    
    print(f"\n  {'Metrica':<25} | {'COM finreg':>15} | {'SEM finreg':>15} | {'Diff %':>10}")
    print(f"  {'-' * 75}")
    
    metrics = [
        ("Total budgets", "TOTAL", None),
        ("Clinicas distintas", "DISTINCT_CLINICS", None),
        ("Valor p50 (R$)", "P50_AMOUNT", "amount"),
        ("Valor p90 (R$)", "P90_AMOUNT", "amount"),
        ("Procedures p50", "P50_PROCEDURES", "count"),
        ("Procedures p90", "P90_PROCEDURES", "count"),
    ]
    
    for label, col, fmt in metrics:
        val_w = with_f[col]
        val_wo = without_f[col]
        
        if pd.isna(val_w) or pd.isna(val_wo):
            diff_pct = "N/A"
        elif val_w == 0:
            diff_pct = "N/A"
        else:
            diff = ((val_wo - val_w) / val_w) * 100
            diff_pct = f"{diff:+.1f}%"
        
        if fmt == "amount":
            val_w_str = f"{val_w:,.2f}" if not pd.isna(val_w) else "N/A"
            val_wo_str = f"{val_wo:,.2f}" if not pd.isna(val_wo) else "N/A"
        elif fmt == "count":
            val_w_str = f"{val_w:.0f}" if not pd.isna(val_w) else "N/A"
            val_wo_str = f"{val_wo:.0f}" if not pd.isna(val_wo) else "N/A"
        else:
            val_w_str = f"{val_w:,.0f}" if not pd.isna(val_w) else "N/A"
            val_wo_str = f"{val_wo:,.0f}" if not pd.isna(val_wo) else "N/A"
        
        print(f"  {label:<25} | {val_w_str:>15} | {val_wo_str:>15} | {diff_pct:>10}")


def main():
    print_section("DEEP DIVE: Budgets finished sem finreg - Analises consolidadas")
    
    # 1) Comparação direta
    print_section("1. COMPARACAO DIRETA: Budgets COM vs SEM finreg")
    df_comp = run_query(SQL_COMPARISON)
    if df_comp is not None and not df_comp.empty:
        print_comparison(df_comp)
    
    # 2) Análise de BUDGET_CHECKOUTS
    print_section("2. ANALISE DE BUDGET_CHECKOUTS")
    df_chk = run_query(SQL_CHECKOUTS)
    if df_chk is not None and not df_chk.empty:
        with_f = df_chk[df_chk["COHORT"] == "with_finreg"].iloc[0]
        without_f = df_chk[df_chk["COHORT"] == "without_finreg"].iloc[0]
        
        print(f"\n  Budgets COM finreg:")
        print(f"    Total: {with_f['TOTAL_BUDGETS']:,.0f}")
        print(f"    Com checkout: {with_f['BUDGETS_WITH_CHECKOUT']:,.0f} ({with_f['BUDGETS_WITH_CHECKOUT']/with_f['TOTAL_BUDGETS']*100:.2f}%)")
        print(f"    Checkouts com finreg_id: {with_f['CHECKOUTS_WITH_FINREG_ID']:,.0f}")
        print(f"    Checkouts sem finreg_id: {with_f['CHECKOUTS_WITHOUT_FINREG_ID']:,.0f}")
        
        print(f"\n  Budgets SEM finreg:")
        print(f"    Total: {without_f['TOTAL_BUDGETS']:,.0f}")
        print(f"    Com checkout: {without_f['BUDGETS_WITH_CHECKOUT']:,.0f} ({without_f['BUDGETS_WITH_CHECKOUT']/without_f['TOTAL_BUDGETS']*100:.2f}%)")
        print(f"    Checkouts com finreg_id: {without_f['CHECKOUTS_WITH_FINREG_ID']:,.0f}")
        print(f"    Checkouts sem finreg_id: {without_f['CHECKOUTS_WITHOUT_FINREG_ID']:,.0f}")
        
        # Insight
        pct_with_chk_w = with_f['BUDGETS_WITH_CHECKOUT'] / with_f['TOTAL_BUDGETS'] * 100
        pct_with_chk_wo = without_f['BUDGETS_WITH_CHECKOUT'] / without_f['TOTAL_BUDGETS'] * 100
        print(f"\n  [INSIGHT] % com checkout: COM={pct_with_chk_w:.1f}% vs SEM={pct_with_chk_wo:.1f}%")
    
    # 3) Verificar finops
    print_section("3. VERIFICACAO: Budgets sem finreg possuem finops?")
    df_finops = run_query(SQL_FINOPS_CHECK)
    if df_finops is not None and not df_finops.empty:
        # Primeira query: resumo geral
        row = df_finops.iloc[0]
        total = row['TOTAL_BUDGETS_WITHOUT_FINREG']
        finregs = row['FINREGS_LINKED_TO_THESE_BUDGETS']
        finops = row['FINOPS_LINKED_TO_THESE_BUDGETS']
        budgets_with_finreg_other = row['BUDGETS_WITH_FINREG_VIA_OTHER_SOURCE']
        budgets_with_finops_no_finreg = row['BUDGETS_WITH_FINOPS_BUT_NO_FINREG']
        
        print(f"\n  Total budgets sem finreg (source='budget', kind='revenue'): {total:,.0f}")
        print(f"\n  Finregs linkados a esses budgets:")
        print(f"    Total finregs encontrados: {finregs:,.0f}")
        print(f"    Budgets com finreg (outro source/kind): {budgets_with_finreg_other:,.0f}")
        
        print(f"\n  Finops linkados a esses budgets:")
        print(f"    Total finops encontrados: {finops:,.0f}")
        print(f"    Budgets com finops mas sem finreg: {budgets_with_finops_no_finreg:,.0f}")
        
        if finops == 0:
            print(f"\n  [CONFIRMADO] Budgets sem finreg NAO possuem finops.")
            print(f"    Isso e esperado, pois finops sao criados a partir de finregs.")
        elif budgets_with_finops_no_finreg > 0:
            print(f"\n  [ATENCAO] {budgets_with_finops_no_finreg:,.0f} budgets sem finreg possuem finops!")
            print(f"    Isso e anormal - finops deveriam existir apenas via finregs.")
        else:
            print(f"\n  [OBSERVACAO] Finops existem apenas para budgets que tem finreg (outro source/kind).")
        
        # Segunda query: distribuição por source/kind
        df_source_kind = run_query(SQL_FINOPS_SOURCE_KIND)
        if df_source_kind is not None and not df_source_kind.empty:
            print(f"\n  Distribuicao dos finregs encontrados (por source/kind):")
            print(f"    {'Source':<20} | {'Kind':<15} | {'Budgets':>10} | {'Finregs':>10}")
            print(f"    {'-' * 65}")
            for _, r in df_source_kind.iterrows():
                source = r.get('SOURCE', 'N/A')
                kind = r.get('KIND', 'N/A')
                budgets_cnt = r.get('BUDGETS_COUNT', 0)
                finregs_cnt = r.get('FINREGS_COUNT', 0)
                print(f"    {str(source):<20} | {str(kind):<15} | {budgets_cnt:>10.0f} | {finregs_cnt:>10.0f}")
    
    # 4) Payment methods
    print_section("4. PAYMENT TYPES: Comparacao COM vs SEM finreg (via BUDGET_CHECKOUTS)")
    df_payment = run_query(SQL_PAYMENT_METHODS)
    if df_payment is not None and not df_payment.empty:
        df_payment = df_payment.copy()
        df_payment["cohort"] = df_payment["COHORT"].astype("string")
        df_payment["payment_type"] = df_payment["PAYMENT_TYPE"].astype("string").fillna("NULL")
        df_payment["budgets_count"] = pd.to_numeric(df_payment["BUDGETS_COUNT"], errors="coerce").fillna(0)
        
        with_f = df_payment[df_payment["cohort"] == "with_finreg"]
        without_f = df_payment[df_payment["cohort"] == "without_finreg"]
        
        total_with = with_f["budgets_count"].sum()
        total_without = without_f["budgets_count"].sum()
        
        print(f"\n  {'Payment Type':<25} | {'COM finreg':>12} | {'%':>8} | {'SEM finreg':>12} | {'%':>8}")
        print(f"  {'-' * 75}")
        
        # Combinar todos os payment_types
        all_types = set(with_f["payment_type"].tolist()) | set(without_f["payment_type"].tolist())
        
        for ptype in sorted(all_types):
            w_count = with_f[with_f["payment_type"] == ptype]["budgets_count"].sum()
            wo_count = without_f[without_f["payment_type"] == ptype]["budgets_count"].sum()
            w_pct = (w_count / total_with * 100) if total_with > 0 else 0
            wo_pct = (wo_count / total_without * 100) if total_without > 0 else 0
            
            print(f"  {ptype:<25} | {w_count:>12.0f} | {w_pct:>7.2f}% | {wo_count:>12.0f} | {wo_pct:>7.2f}%")
        
        # Insight sobre remaining_balance
        rem_bal_with = with_f[with_f["payment_type"] == "remaining_balance"]["budgets_count"].sum()
        rem_bal_without = without_f[without_f["payment_type"] == "remaining_balance"]["budgets_count"].sum()
        
        if rem_bal_without > 0:
            pct_rem_bal_with = (rem_bal_with / total_with * 100) if total_with > 0 else 0
            pct_rem_bal_without = (rem_bal_without / total_without * 100) if total_without > 0 else 0
            print(f"\n  [INSIGHT] 'remaining_balance': COM={pct_rem_bal_with:.1f}% vs SEM={pct_rem_bal_without:.1f}%")
            if pct_rem_bal_without > pct_rem_bal_with * 1.5:
                print(f"    [ATENCAO] Budgets sem finreg tem concentracao muito maior em 'remaining_balance'!")
    
    # 5) Análise histórica: remaining_balance antes vs depois de set/2025
    print_section("5. ANALISE HISTORICA: remaining_balance antes vs depois de set/2025")
    df_historical = run_query(SQL_REMAINING_BALANCE_HISTORICAL)
    if df_historical is not None and not df_historical.empty:
        df_historical = df_historical.copy()
        df_historical["periodo"] = df_historical["PERIODO"].astype("string")
        df_historical["tem_finreg"] = df_historical["TEM_FINREG"].astype("string")
        df_historical["budgets_count"] = pd.to_numeric(df_historical["BUDGETS_COUNT"], errors="coerce").fillna(0)
        
        # Calcular totais e percentuais por período
        antes = df_historical[df_historical["periodo"] == "antes_set_2025"]
        depois = df_historical[df_historical["periodo"] == "depois_set_2025"]
        
        antes_total = antes["budgets_count"].sum()
        depois_total = depois["budgets_count"].sum()
        
        antes_com = antes[antes["tem_finreg"] == "com_finreg"]["budgets_count"].sum()
        antes_sem = antes[antes["tem_finreg"] == "sem_finreg"]["budgets_count"].sum()
        
        depois_com = depois[depois["tem_finreg"] == "com_finreg"]["budgets_count"].sum()
        depois_sem = depois[depois["tem_finreg"] == "sem_finreg"]["budgets_count"].sum()
        
        print(f"\n  Periodo              | COM finreg | SEM finreg | Total | % SEM finreg")
        print(f"  {'-' * 70}")
        
        if antes_total > 0:
            pct_antes_sem = (antes_sem / antes_total * 100) if antes_total > 0 else 0
            print(f"  Antes de set/2025     | {antes_com:>10.0f} | {antes_sem:>10.0f} | {antes_total:>5.0f} | {pct_antes_sem:>13.2f}%")
        
        if depois_total > 0:
            pct_depois_sem = (depois_sem / depois_total * 100) if depois_total > 0 else 0
            print(f"  Depois de set/2025    | {depois_com:>10.0f} | {depois_sem:>10.0f} | {depois_total:>5.0f} | {pct_depois_sem:>13.2f}%")
        
        # Insight
        if antes_total > 0 and depois_total > 0:
            pct_antes_sem = (antes_sem / antes_total * 100) if antes_total > 0 else 0
            pct_depois_sem = (depois_sem / depois_total * 100) if depois_total > 0 else 0
            
            if pct_antes_sem < 5 and pct_depois_sem > 10:
                print(f"\n  [INSIGHT] Mudanca significativa: antes={pct_antes_sem:.2f}% sem finreg vs depois={pct_depois_sem:.2f}% sem finreg")
                print(f"    Isso sugere que o problema com remaining_balance e NOVO (a partir de set/2025).")
            elif pct_antes_sem > 5:
                print(f"\n  [INSIGHT] Problema ja existia antes: {pct_antes_sem:.2f}% sem finreg antes de set/2025")
                print(f"    Mas se intensificou: {pct_depois_sem:.2f}% sem finreg depois de set/2025")
    
    # 6) Comparação payment_method: remaining_balance COM vs SEM finreg
    print_section("6. PAYMENT_METHOD: remaining_balance COM vs SEM finreg (apos set/2025)")
    df_payment_method = run_query(SQL_PAYMENT_METHOD_REMAINING_BALANCE)
    if df_payment_method is not None and not df_payment_method.empty:
        df_payment_method = df_payment_method.copy()
        df_payment_method["tem_finreg"] = df_payment_method["TEM_FINREG"].astype("string")
        df_payment_method["payment_method"] = df_payment_method["PAYMENT_METHOD"].astype("string").fillna("NULL")
        df_payment_method["budgets_count"] = pd.to_numeric(df_payment_method["BUDGETS_COUNT"], errors="coerce").fillna(0)
        
        com_finreg = df_payment_method[df_payment_method["tem_finreg"] == "com_finreg"]
        sem_finreg = df_payment_method[df_payment_method["tem_finreg"] == "sem_finreg"]
        
        total_com = com_finreg["budgets_count"].sum()
        total_sem = sem_finreg["budgets_count"].sum()
        
        print(f"\n  {'Payment Method':<25} | {'COM finreg':>12} | {'%':>8} | {'SEM finreg':>12} | {'%':>8}")
        print(f"  {'-' * 75}")
        
        # Combinar todos os payment_methods
        all_methods = set(com_finreg["payment_method"].tolist()) | set(sem_finreg["payment_method"].tolist())
        
        for method in sorted(all_methods):
            c_count = com_finreg[com_finreg["payment_method"] == method]["budgets_count"].sum()
            s_count = sem_finreg[sem_finreg["payment_method"] == method]["budgets_count"].sum()
            c_pct = (c_count / total_com * 100) if total_com > 0 else 0
            s_pct = (s_count / total_sem * 100) if total_sem > 0 else 0
            
            print(f"  {method:<25} | {c_count:>12.0f} | {c_pct:>7.2f}% | {s_count:>12.0f} | {s_pct:>7.2f}%")
        
        # Calcular taxa de falha por payment_method
        print(f"\n  {'Payment Method':<25} | {'Total':>12} | {'Taxa falha':>12}")
        print(f"  {'-' * 50}")
        
        for method in sorted(all_methods):
            c_count = com_finreg[com_finreg["payment_method"] == method]["budgets_count"].sum()
            s_count = sem_finreg[sem_finreg["payment_method"] == method]["budgets_count"].sum()
            total_method = c_count + s_count
            
            if total_method > 0:
                taxa_falha = (s_count / total_method * 100)
                print(f"  {method:<25} | {total_method:>12.0f} | {taxa_falha:>11.2f}%")
        
        # Insight sobre métodos com maior taxa de falha
        if len(all_methods) > 0:
            falhas = []
            for method in all_methods:
                c_count = com_finreg[com_finreg["payment_method"] == method]["budgets_count"].sum()
                s_count = sem_finreg[sem_finreg["payment_method"] == method]["budgets_count"].sum()
                total_method = c_count + s_count
                if total_method > 0:
                    taxa_falha = (s_count / total_method * 100)
                    falhas.append((method, taxa_falha, total_method))
            
            falhas.sort(key=lambda x: x[1], reverse=True)
            if falhas and falhas[0][1] > 0:
                print(f"\n  [INSIGHT] Payment methods com maior taxa de falha:")
                for method, taxa, total in falhas[:5]:
                    if taxa > 0:
                        print(f"    {method}: {taxa:.2f}% ({total:.0f} budgets)")
    
    # 7) Análise: remaining_balance com payment_method NULL - checkouts e pagamentos
    print_section("7. REMAINING_BALANCE + payment_method NULL: Status de checkouts e pagamentos")
    df_null_checkout = run_query(SQL_REMAINING_BALANCE_NULL_PAYMENT_METHOD)
    if df_null_checkout is not None and not df_null_checkout.empty:
        df_null_checkout = df_null_checkout.copy()
        df_null_checkout["tem_finreg"] = df_null_checkout["TEM_FINREG"].astype("string")
        df_null_checkout["status_checkout"] = df_null_checkout["STATUS_CHECKOUT"].astype("string")
        df_null_checkout["budgets_count"] = pd.to_numeric(df_null_checkout["BUDGETS_COUNT"], errors="coerce").fillna(0)
        df_null_checkout["p50_checkouts"] = pd.to_numeric(df_null_checkout["P50_CHECKOUTS"], errors="coerce").fillna(0)
        df_null_checkout["p90_checkouts"] = pd.to_numeric(df_null_checkout["P90_CHECKOUTS"], errors="coerce").fillna(0)
        
        print(f"\n  {'Status':<25} | {'COM finreg':>12} | {'SEM finreg':>12}")
        print(f"  {'-' * 55}")
        
        # Agrupar por status_checkout
        statuses = sorted(df_null_checkout["status_checkout"].unique())
        
        for status in statuses:
            com = df_null_checkout[(df_null_checkout["status_checkout"] == status) & 
                                   (df_null_checkout["tem_finreg"] == "com_finreg")]["budgets_count"].sum()
            sem = df_null_checkout[(df_null_checkout["status_checkout"] == status) & 
                                   (df_null_checkout["tem_finreg"] == "sem_finreg")]["budgets_count"].sum()
            
            if com > 0 or sem > 0:
                p50_com = df_null_checkout[(df_null_checkout["status_checkout"] == status) & 
                                           (df_null_checkout["tem_finreg"] == "com_finreg")]["p50_checkouts"].iloc[0] if len(df_null_checkout[(df_null_checkout["status_checkout"] == status) & (df_null_checkout["tem_finreg"] == "com_finreg")]) > 0 else 0
                p50_sem = df_null_checkout[(df_null_checkout["status_checkout"] == status) & 
                                           (df_null_checkout["tem_finreg"] == "sem_finreg")]["p50_checkouts"].iloc[0] if len(df_null_checkout[(df_null_checkout["status_checkout"] == status) & (df_null_checkout["tem_finreg"] == "sem_finreg")]) > 0 else 0
                
                print(f"  {status:<25} | {com:>12.0f} | {sem:>12.0f}")
                if com > 0 or sem > 0:
                    print(f"    (p50 checkouts: COM={p50_com:.0f}, SEM={p50_sem:.0f})")
        
        # Insight
        total_com = df_null_checkout[df_null_checkout["tem_finreg"] == "com_finreg"]["budgets_count"].sum()
        total_sem = df_null_checkout[df_null_checkout["tem_finreg"] == "sem_finreg"]["budgets_count"].sum()
        
        checkout_sem_finreg_com = df_null_checkout[(df_null_checkout["status_checkout"] == "checkout_sem_finreg") & 
                                                    (df_null_checkout["tem_finreg"] == "com_finreg")]["budgets_count"].sum()
        checkout_sem_finreg_sem = df_null_checkout[(df_null_checkout["status_checkout"] == "checkout_sem_finreg") & 
                                                    (df_null_checkout["tem_finreg"] == "sem_finreg")]["budgets_count"].sum()
        
        if total_com > 0 and total_sem > 0:
            print(f"\n  [INSIGHT] Budgets com checkout mas sem finreg_id:")
            print(f"    COM finreg: {checkout_sem_finreg_com:,.0f} ({checkout_sem_finreg_com/total_com*100:.2f}%)")
            print(f"    SEM finreg: {checkout_sem_finreg_sem:,.0f} ({checkout_sem_finreg_sem/total_sem*100:.2f}%)")
            
            if checkout_sem_finreg_sem > checkout_sem_finreg_com * 2:
                print(f"    [ATENCAO] Budgets SEM finreg tem muito mais checkouts sem finreg_id!")
                print(f"      Isso sugere que o problema pode estar na criacao de finreg a partir do checkout.")
    
    # 8) Análise: Timing - quando finreg é criado vs checkout
    print_section("8. TIMING: Quando finreg e criado vs checkout (remaining_balance + payment_method NULL)")
    df_timing = run_query(SQL_TIMING_FINREG_VS_CHECKOUT)
    if df_timing is not None and not df_timing.empty:
        df_timing = df_timing.copy()
        df_timing["timing"] = df_timing["TIMING"].astype("string")
        df_timing["budgets_count"] = pd.to_numeric(df_timing["BUDGETS_COUNT"], errors="coerce").fillna(0)
        df_timing["p50_horas_diferenca"] = pd.to_numeric(df_timing["P50_HORAS_DIFERENCA"], errors="coerce")
        df_timing["p90_horas_diferenca"] = pd.to_numeric(df_timing["P90_HORAS_DIFERENCA"], errors="coerce")
        
        total = df_timing["budgets_count"].sum()
        
        print(f"\n  {'Timing':<30} | {'Budgets':>12} | {'%':>8} | {'p50 horas':>12} | {'p90 horas':>12}")
        print(f"  {'-' * 80}")
        
        for _, row in df_timing.iterrows():
            pct = (row["budgets_count"] / total * 100) if total > 0 else 0
            p50_str = f"{row['p50_horas_diferenca']:.1f}" if not pd.isna(row['p50_horas_diferenca']) else "N/A"
            p90_str = f"{row['p90_horas_diferenca']:.1f}" if not pd.isna(row['p90_horas_diferenca']) else "N/A"
            print(f"  {row['timing']:<30} | {row['budgets_count']:>12.0f} | {pct:>7.2f}% | {p50_str:>12} | {p90_str:>12}")
        
        # Insight
        finreg_depois = df_timing[df_timing["timing"] == "finreg_depois_checkout"]["budgets_count"].sum()
        finreg_antes = df_timing[df_timing["timing"] == "finreg_antes_checkout"]["budgets_count"].sum()
        
        if finreg_depois > 0:
            pct_depois = (finreg_depois / total * 100) if total > 0 else 0
            print(f"\n  [INSIGHT] {pct_depois:.1f}% dos budgets tem finreg criado DEPOIS do checkout")
            print(f"    Isso sugere que finreg e criado quando pagamento e confirmado, nao no momento do checkout.")
        
        if finreg_antes > 0:
            pct_antes = (finreg_antes / total * 100) if total > 0 else 0
            print(f"  [INSIGHT] {pct_antes:.1f}% dos budgets tem finreg criado ANTES do checkout")
            print(f"    Isso pode indicar criacao antecipada ou diferentes fluxos.")
    
    # 9) Análise histórica: payment_method NULL antes vs depois set/2025
    print_section("9. HISTORICO: payment_method NULL antes vs depois de set/2025")
    df_null_historical = run_query(SQL_NULL_PAYMENT_METHOD_HISTORICAL)
    if df_null_historical is not None and not df_null_historical.empty:
        df_null_historical = df_null_historical.copy()
        df_null_historical["periodo"] = df_null_historical["PERIODO"].astype("string")
        df_null_historical["tem_finreg"] = df_null_historical["TEM_FINREG"].astype("string")
        df_null_historical["budgets_count"] = pd.to_numeric(df_null_historical["BUDGETS_COUNT"], errors="coerce").fillna(0)
        
        antes = df_null_historical[df_null_historical["periodo"] == "antes_set_2025"]
        depois = df_null_historical[df_null_historical["periodo"] == "depois_set_2025"]
        
        antes_com = antes[antes["tem_finreg"] == "com_finreg"]["budgets_count"].sum()
        antes_sem = antes[antes["tem_finreg"] == "sem_finreg"]["budgets_count"].sum()
        antes_total = antes_com + antes_sem
        
        depois_com = depois[depois["tem_finreg"] == "com_finreg"]["budgets_count"].sum()
        depois_sem = depois[depois["tem_finreg"] == "sem_finreg"]["budgets_count"].sum()
        depois_total = depois_com + depois_sem
        
        print(f"\n  Periodo              | COM finreg | SEM finreg | Total | % SEM finreg")
        print(f"  {'-' * 70}")
        
        if antes_total > 0:
            pct_antes_sem = (antes_sem / antes_total * 100) if antes_total > 0 else 0
            print(f"  Antes de set/2025     | {antes_com:>10.0f} | {antes_sem:>10.0f} | {antes_total:>5.0f} | {pct_antes_sem:>13.2f}%")
        
        if depois_total > 0:
            pct_depois_sem = (depois_sem / depois_total * 100) if depois_total > 0 else 0
            print(f"  Depois de set/2025    | {depois_com:>10.0f} | {depois_sem:>10.0f} | {depois_total:>5.0f} | {pct_depois_sem:>13.2f}%")
        
        # Insight
        if antes_total > 0 and depois_total > 0:
            pct_antes_sem = (antes_sem / antes_total * 100) if antes_total > 0 else 0
            pct_depois_sem = (depois_sem / depois_total * 100) if depois_total > 0 else 0
            
            if pct_antes_sem < 1 and pct_depois_sem > 10:
                print(f"\n  [INSIGHT] Mudanca dramatica para payment_method NULL:")
                print(f"    Antes: {pct_antes_sem:.2f}% sem finreg")
                print(f"    Depois: {pct_depois_sem:.2f}% sem finreg")
                print(f"    Isso confirma que a mudanca em set/2025 afetou especificamente budgets com payment_method NULL.")
    
    # 10) Comparação detalhada: payment_method NULL COM vs SEM finreg
    print_section("10. COMPARACAO DETALHADA: payment_method NULL COM vs SEM finreg (apos set/2025)")
    df_comparison = run_query(SQL_NULL_PAYMENT_METHOD_COMPARISON)
    if df_comparison is not None and not df_comparison.empty:
        df_comparison = df_comparison.copy()
        df_comparison["tem_finreg"] = df_comparison["TEM_FINREG"].astype("string")
        
        if len(df_comparison) >= 2:
            com_f = df_comparison[df_comparison["tem_finreg"] == "com_finreg"].iloc[0]
            sem_f = df_comparison[df_comparison["tem_finreg"] == "sem_finreg"].iloc[0]
            
            print(f"\n  {'Metrica':<30} | {'COM finreg':>15} | {'SEM finreg':>15} | {'Diff %':>10}")
            print(f"  {'-' * 75}")
            
            metrics = [
                ("Total budgets", "TOTAL_BUDGETS", None),
                ("Valor p50 (R$)", "P50_AMOUNT", "amount"),
                ("Valor p90 (R$)", "P90_AMOUNT", "amount"),
                ("Procedures p50", "P50_PROCEDURES", "count"),
                ("Procedures p90", "P90_PROCEDURES", "count"),
                ("Checkouts p50", "P50_CHECKOUTS", "count"),
                ("Checkouts p90", "P90_CHECKOUTS", "count"),
                ("Checkouts com finreg_id p50", "P50_CHECKOUTS_COM_FINREG", "count"),
            ]
            
            for label, col, fmt in metrics:
                val_w = com_f[col] if col in com_f else 0
                val_wo = sem_f[col] if col in sem_f else 0
                
                if pd.isna(val_w) or pd.isna(val_wo):
                    diff_pct = "N/A"
                elif val_w == 0:
                    diff_pct = "N/A"
                else:
                    diff = ((val_wo - val_w) / val_w) * 100
                    diff_pct = f"{diff:+.1f}%"
                
                if fmt == "amount":
                    val_w_str = f"{val_w:,.2f}" if not pd.isna(val_w) else "N/A"
                    val_wo_str = f"{val_wo:,.2f}" if not pd.isna(val_wo) else "N/A"
                elif fmt == "count":
                    val_w_str = f"{val_w:.0f}" if not pd.isna(val_w) else "N/A"
                    val_wo_str = f"{val_wo:.0f}" if not pd.isna(val_wo) else "N/A"
                else:
                    val_w_str = f"{val_w:,.0f}" if not pd.isna(val_w) else "N/A"
                    val_wo_str = f"{val_wo:,.0f}" if not pd.isna(val_wo) else "N/A"
                
                print(f"  {label:<30} | {val_w_str:>15} | {val_wo_str:>15} | {diff_pct:>10}")
            
            # Point of Sale
            com_pos = com_f.get("BUDGETS_COM_POS", 0)
            sem_pos = sem_f.get("BUDGETS_COM_POS", 0)
            com_total = com_f.get("TOTAL_BUDGETS", 1)
            sem_total = sem_f.get("TOTAL_BUDGETS", 1)
            
            if com_total > 0 and sem_total > 0:
                pct_com_pos = (com_pos / com_total * 100) if com_total > 0 else 0
                pct_sem_pos = (sem_pos / sem_total * 100) if sem_total > 0 else 0
                print(f"\n  {'Budgets com POS':<30} | {com_pos:>15.0f} ({pct_com_pos:>5.2f}%) | {sem_pos:>15.0f} ({pct_sem_pos:>5.2f}%)")
                
                if abs(pct_com_pos - pct_sem_pos) > 10:
                    print(f"  [INSIGHT] Diferenca significativa na presenca de POS entre os grupos!")
    
    # 11) Verificar padrões de validação: payment_method em outros checkouts
    print_section("11. VALIDACAO: payment_method em outros checkouts (metadata)")
    df_validation = run_query(SQL_PAYMENT_METHOD_IN_OTHER_CHECKOUTS)
    if df_validation is not None and not df_validation.empty:
        df_validation = df_validation.copy()
        df_validation["tem_finreg"] = df_validation["TEM_FINREG"].astype("string")
        df_validation["budgets_com_payment_method"] = pd.to_numeric(df_validation["BUDGETS_COM_PAYMENT_METHOD_EM_ALGUM_CHECKOUT"], errors="coerce").fillna(0)
        df_validation["budgets_sem_payment_method"] = pd.to_numeric(df_validation["BUDGETS_SEM_PAYMENT_METHOD_EM_NENHUM_CHECKOUT"], errors="coerce").fillna(0)
        df_validation["total_budgets"] = pd.to_numeric(df_validation["TOTAL_BUDGETS"], errors="coerce").fillna(0)
        
        print(f"\n  {'Status':<50} | {'COM finreg':>12} | {'SEM finreg':>12}")
        print(f"  {'-' * 80}")
        
        com_row = df_validation[df_validation["tem_finreg"] == "com_finreg"]
        sem_row = df_validation[df_validation["tem_finreg"] == "sem_finreg"]
        
        if not com_row.empty:
            com_com = com_row["budgets_com_payment_method"].iloc[0]
            com_sem = com_row["budgets_sem_payment_method"].iloc[0]
            com_total = com_row["total_budgets"].iloc[0]
            print(f"  Com payment_method em algum checkout (metadata) | {com_com:>12.0f} | ", end="")
            if not sem_row.empty:
                sem_com = sem_row["budgets_com_payment_method"].iloc[0]
                print(f"{sem_com:>12.0f}")
            else:
                print(f"{0:>12.0f}")
            
            print(f"  Sem payment_method em nenhum checkout          | {com_sem:>12.0f} | ", end="")
            if not sem_row.empty:
                sem_sem = sem_row["budgets_sem_payment_method"].iloc[0]
                print(f"{sem_sem:>12.0f}")
            else:
                print(f"{0:>12.0f}")
        
        # Insight
        if not com_row.empty and not sem_row.empty:
            com_com = com_row["budgets_com_payment_method"].iloc[0]
            sem_com = sem_row["budgets_com_payment_method"].iloc[0]
            com_total = com_row["total_budgets"].iloc[0]
            sem_total = sem_row["total_budgets"].iloc[0]
            
            if com_total > 0 and sem_total > 0:
                pct_com_metadata = (com_com / com_total * 100) if com_total > 0 else 0
                pct_sem_metadata = (sem_com / sem_total * 100) if sem_total > 0 else 0
                
                print(f"\n  [INSIGHT] Budgets com payment_method em algum checkout (metadata):")
                print(f"    COM finreg: {com_com:,.0f} ({pct_com_metadata:.2f}%)")
                print(f"    SEM finreg: {sem_com:,.0f} ({pct_sem_metadata:.2f}%)")
                
                if abs(pct_com_metadata - pct_sem_metadata) > 5:
                    print(f"    [ATENCAO] Diferenca significativa! Isso pode indicar validacao baseada em payment_method no metadata.")
                else:
                    print(f"    [OBSERVACAO] Nao ha diferenca significativa - payment_method no metadata nao parece ser o fator determinante.")
    
    # 12) Comparação mensal: valores por payment_method - finished vs não finished
    print_section("12. COMPARACAO MENSAL: Valores por payment_method - Aprovados vs Nao Aprovados")
    df_monthly = run_query(SQL_MONTHLY_VALUES_BY_PAYMENT_METHOD)
    if df_monthly is not None and not df_monthly.empty:
        df_monthly = df_monthly.copy()
        df_monthly["month"] = pd.to_datetime(df_monthly["MONTH"])
        df_monthly["status_grupo"] = df_monthly["STATUS_GRUPO"].astype("string")
        df_monthly["payment_method"] = df_monthly["PAYMENT_METHOD"].astype("string")
        df_monthly["budgets_count"] = pd.to_numeric(df_monthly["BUDGETS_COUNT"], errors="coerce").fillna(0)
        df_monthly["total_amount"] = pd.to_numeric(df_monthly["TOTAL_AMOUNT"], errors="coerce").fillna(0)
        df_monthly["p50_amount"] = pd.to_numeric(df_monthly["P50_AMOUNT"], errors="coerce").fillna(0)
        df_monthly["p90_amount"] = pd.to_numeric(df_monthly["P90_AMOUNT"], errors="coerce").fillna(0)
        
        # Resumo por payment_method
        print(f"\n  Resumo geral (ultimos 6 meses):")
        print(f"  {'Payment Method':<20} | {'Aprovados':>15} | {'Nao Aprovados':>15} | {'Total':>15}")
        print(f"  {'-' * 70}")
        
        # Últimos 6 meses
        last_6_months = df_monthly["month"].max() - pd.DateOffset(months=5)
        df_recent = df_monthly[df_monthly["month"] >= last_6_months]
        
        payment_methods = sorted(df_recent["payment_method"].unique())
        
        for method in payment_methods:
            aprovados = df_recent[(df_recent["payment_method"] == method) & 
                                  (df_recent["status_grupo"] == "aprovado")]["budgets_count"].sum()
            nao_aprovados = df_recent[(df_recent["payment_method"] == method) & 
                                       (df_recent["status_grupo"] == "nao_aprovado")]["budgets_count"].sum()
            total = aprovados + nao_aprovados
            
            if total > 0:
                print(f"  {method:<20} | {aprovados:>15.0f} | {nao_aprovados:>15.0f} | {total:>15.0f}")
        
        # Valores totais
        print(f"\n  Valores totais (ultimos 6 meses, em R$):")
        print(f"  {'Payment Method':<20} | {'Aprovados (R$)':>18} | {'Nao Aprovados (R$)':>20}")
        print(f"  {'-' * 65}")
        
        for method in payment_methods:
            aprovados_val = df_recent[(df_recent["payment_method"] == method) & 
                                      (df_recent["status_grupo"] == "aprovado")]["total_amount"].sum()
            nao_aprovados_val = df_recent[(df_recent["payment_method"] == method) & 
                                          (df_recent["status_grupo"] == "nao_aprovado")]["total_amount"].sum()
            
            if aprovados_val > 0 or nao_aprovados_val > 0:
                print(f"  {method:<20} | {aprovados_val:>18,.2f} | {nao_aprovados_val:>20,.2f}")
        
        # Salvar dados para plotagem
        output_file = BASE / "data" / "monthly_values_by_payment_method.csv"
        df_monthly.to_csv(output_file, index=False)
        print(f"\n  [INFO] Dados salvos em: {output_file}")
        print(f"  [INFO] Execute o script de plotagem para visualizar graficamente.")
    
    # 13) Análise temporal diária (set/2025)
    print_section("13. ANALISE TEMPORAL DETALHADA (set/2025 - dia a dia)")
    df_daily = run_query(SQL_TEMPORAL_DAILY)
    if df_daily is not None and not df_daily.empty:
        df_daily = df_daily.copy()
        df_daily["finished_date"] = pd.to_datetime(df_daily["FINISHED_DATE"])
        df_daily["with_finreg"] = pd.to_numeric(df_daily["WITH_FINREG"], errors="coerce").fillna(0)
        df_daily["without_finreg"] = pd.to_numeric(df_daily["WITHOUT_FINREG"], errors="coerce").fillna(0)
        df_daily["total"] = pd.to_numeric(df_daily["TOTAL"], errors="coerce").fillna(0)
        df_daily["pct_without_finreg"] = pd.to_numeric(df_daily["PCT_WITHOUT_FINREG"], errors="coerce").fillna(0)
        
        print(f"\n  Data       | COM finreg | SEM finreg | Total | % SEM")
        print(f"  {'-' * 60}")
        for _, row in df_daily.iterrows():
            date_str = row["finished_date"].strftime("%Y-%m-%d")
            print(f"  {date_str} | {row['with_finreg']:>10.0f} | {row['without_finreg']:>10.0f} | {row['total']:>5.0f} | {row['pct_without_finreg']:>5.2f}%")
        
        # Identificar dia do "break"
        if len(df_daily) > 0:
            max_pct_day = df_daily.loc[df_daily["pct_without_finreg"].idxmax()]
            print(f"\n  [INSIGHT] Dia com maior % sem finreg: {max_pct_day['finished_date'].strftime('%Y-%m-%d')} ({max_pct_day['pct_without_finreg']:.2f}%)")
            
            # Verificar se há tendência crescente
            first_half = df_daily.head(len(df_daily)//2)["pct_without_finreg"].mean()
            second_half = df_daily.tail(len(df_daily)//2)["pct_without_finreg"].mean()
            if second_half > first_half * 1.5:
                print(f"  [INSIGHT] Tendencia crescente: primeira metade={first_half:.2f}%, segunda metade={second_half:.2f}%")
    
    print("\n" + "=" * 80)
    print("Analises concluidas.")


if __name__ == "__main__":
    main()
