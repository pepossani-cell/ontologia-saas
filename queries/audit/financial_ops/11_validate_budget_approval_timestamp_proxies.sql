-- 11) Budgets: existe timestamp explícito de aprovação? (validação de candidatos/proxies)
--
-- Como `BUDGETS` não tem approved_at/finished_at, testamos:
-- - `budget_checkouts.created_at` (primeiro checkout operacional)
-- - `financial_registries.created_at` / `financial_registries.finished_at` (quando linkado via checkout)
-- - `budgets.metadata:approved_at` (se existir)

USE DATABASE CAPIM_DATA;
USE SCHEMA DASH_PRODUCTION;

SET START_DATE = '2022-08-05';

CREATE OR REPLACE TEMP TABLE tmp_budget_approval_ts AS
WITH finished_budgets AS (
    SELECT
        b.id AS budget_id,
        b.created_at AS budget_created_at,
        b.updated_at AS budget_updated_at,
        b.metadata AS budget_metadata
    FROM budgets b
    WHERE b.status = 'finished'
      AND b.created_at IS NOT NULL
      AND b.created_at >= TO_TIMESTAMP_NTZ($START_DATE)
),
first_checkout AS (
    SELECT
        bc.budget_id,
        MIN(bc.created_at) AS first_budget_checkout_created_at,
        MIN_BY(bc.financial_registry_id, bc.created_at) AS first_financial_registry_id
    FROM budget_checkouts bc
    GROUP BY 1
)
SELECT
    fb.budget_id,
    fb.budget_created_at,
    fb.budget_updated_at,
    fc.first_budget_checkout_created_at,
    fc.first_financial_registry_id,
    fr.created_at AS financial_registry_created_at,
    fr.finished_at AS financial_registry_finished_at,
    TRY_TO_TIMESTAMP_NTZ(fb.budget_metadata:"approved_at"::VARCHAR) AS metadata_approved_at,
    TRY_TO_TIMESTAMP_NTZ(fb.budget_metadata:"finished_at"::VARCHAR) AS metadata_finished_at
FROM finished_budgets fb
LEFT JOIN first_checkout fc
    ON fc.budget_id = fb.budget_id
LEFT JOIN financial_registries fr
    ON fr.id = fc.first_financial_registry_id
;

-- 1) Cobertura: quantos budgets finished têm cada timestamp candidato preenchido?
SELECT
    COUNT(*) AS finished_budgets,
    SUM(IFF(first_budget_checkout_created_at IS NOT NULL, 1, 0)) AS with_checkout_created_at,
    SUM(IFF(financial_registry_created_at IS NOT NULL, 1, 0)) AS with_registry_created_at,
    SUM(IFF(financial_registry_finished_at IS NOT NULL, 1, 0)) AS with_registry_finished_at,
    SUM(IFF(metadata_approved_at IS NOT NULL, 1, 0)) AS with_metadata_approved_at,
    SUM(IFF(metadata_finished_at IS NOT NULL, 1, 0)) AS with_metadata_finished_at
FROM tmp_budget_approval_ts;

-- 2) Deltas vs budget_created_at (para entender o que pode ser "aprovação")
SELECT
    'checkout_created_at' AS candidate,
    APPROX_PERCENTILE(DATEDIFF('second', budget_created_at, first_budget_checkout_created_at), 0.50) AS p50_seconds,
    APPROX_PERCENTILE(DATEDIFF('second', budget_created_at, first_budget_checkout_created_at), 0.75) AS p75_seconds,
    APPROX_PERCENTILE(DATEDIFF('second', budget_created_at, first_budget_checkout_created_at), 0.90) AS p90_seconds
FROM tmp_budget_approval_ts
WHERE first_budget_checkout_created_at IS NOT NULL
  AND first_budget_checkout_created_at >= budget_created_at
UNION ALL
SELECT
    'registry_created_at' AS candidate,
    APPROX_PERCENTILE(DATEDIFF('second', budget_created_at, financial_registry_created_at), 0.50) AS p50_seconds,
    APPROX_PERCENTILE(DATEDIFF('second', budget_created_at, financial_registry_created_at), 0.75) AS p75_seconds,
    APPROX_PERCENTILE(DATEDIFF('second', budget_created_at, financial_registry_created_at), 0.90) AS p90_seconds
FROM tmp_budget_approval_ts
WHERE financial_registry_created_at IS NOT NULL
  AND financial_registry_created_at >= budget_created_at
UNION ALL
SELECT
    'registry_finished_at' AS candidate,
    APPROX_PERCENTILE(DATEDIFF('second', budget_created_at, financial_registry_finished_at), 0.50) AS p50_seconds,
    APPROX_PERCENTILE(DATEDIFF('second', budget_created_at, financial_registry_finished_at), 0.75) AS p75_seconds,
    APPROX_PERCENTILE(DATEDIFF('second', budget_created_at, financial_registry_finished_at), 0.90) AS p90_seconds
FROM tmp_budget_approval_ts
WHERE financial_registry_finished_at IS NOT NULL
  AND financial_registry_finished_at >= budget_created_at
UNION ALL
SELECT
    'metadata_approved_at' AS candidate,
    APPROX_PERCENTILE(DATEDIFF('second', budget_created_at, metadata_approved_at), 0.50) AS p50_seconds,
    APPROX_PERCENTILE(DATEDIFF('second', budget_created_at, metadata_approved_at), 0.75) AS p75_seconds,
    APPROX_PERCENTILE(DATEDIFF('second', budget_created_at, metadata_approved_at), 0.90) AS p90_seconds
FROM tmp_budget_approval_ts
WHERE metadata_approved_at IS NOT NULL
  AND metadata_approved_at >= budget_created_at
UNION ALL
SELECT
    'budget_updated_at' AS candidate,
    APPROX_PERCENTILE(DATEDIFF('second', budget_created_at, budget_updated_at), 0.50) AS p50_seconds,
    APPROX_PERCENTILE(DATEDIFF('second', budget_created_at, budget_updated_at), 0.75) AS p75_seconds,
    APPROX_PERCENTILE(DATEDIFF('second', budget_created_at, budget_updated_at), 0.90) AS p90_seconds
FROM tmp_budget_approval_ts
WHERE budget_updated_at IS NOT NULL
  AND budget_updated_at >= budget_created_at
;

-- 3) Quão próximo budget_updated_at está do primeiro checkout? (quando existe checkout)
SELECT
    APPROX_PERCENTILE(ABS(DATEDIFF('second', budget_updated_at, first_budget_checkout_created_at)), 0.50) AS p50_abs_seconds_diff,
    APPROX_PERCENTILE(ABS(DATEDIFF('second', budget_updated_at, first_budget_checkout_created_at)), 0.75) AS p75_abs_seconds_diff,
    APPROX_PERCENTILE(ABS(DATEDIFF('second', budget_updated_at, first_budget_checkout_created_at)), 0.90) AS p90_abs_seconds_diff
FROM tmp_budget_approval_ts
WHERE first_budget_checkout_created_at IS NOT NULL
  AND budget_updated_at IS NOT NULL;

