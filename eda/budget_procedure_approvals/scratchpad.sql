-- Scratchpad da EDA: budget_procedure_approvals
--
-- Regra de conduta:
-- - Ao atuar nesta EDA, use ESTE scratchpad (e não `queries/audit/scratchpad.sql`).
-- - Este arquivo é transitório. Antes de commitar, migre o que estabilizar para:
--   - `queries/audit/budget_procedure_approvals/...` (sanidade, invariantes, drift)
--   - `queries/studies/budget_procedure_approvals/...` (análises reexecutáveis)
--   - `docs/reference/...` (semântica/contratos)
--
-- Convenção de blocos (runner):
--   python -m src.cli.run_scratchpad_block --scratchpad eda/budget_procedure_approvals/scratchpad.sql --block <NOME>
--
-- Formato:
--   -- BEGIN_<NOME_DO_BLOCO>
--   <SQL>
--   -- END_<NOME_DO_BLOCO>
--
-- Blocos atuais (migrados do scratchpad global histórico):
-- - `BEGIN_EDA_PROC_BUDGET_TO_FINOPS`
-- - `BEGIN_EDA_BUDGETS_TIME_SLOTS_PRE_POST`
-- - `BEGIN_EDA_BUDGETS_TIME_SLOTS_PRE_POST_PLOT`
-- - `BEGIN_EDA_TIME_SLOTS_DAILY_DISTRIBUTION`
-- - `BEGIN_EDA_BUDGETS_PROCEDURES_POST_TIME_SLOTS`

/* ========================================================================== */
/* ===== PROCEDURES + BUDGETS (aprovados/finished) -> FINREGS + FINOPS ======= */
/* ========================================================================== */
-- BEGIN_EDA_PROC_BUDGET_TO_FINOPS
/* Objetivo:
   - explicar "de que modo" procedures e budgets (aprovados) geram FINANCIAL_REGISTRIES e FINANCIAL_OPERATIONS
   - segmentar por método de pagamento (payment_method / pay_mean), data (mês) e kind (revenue/expense)

   Convenções desta EDA:
   - Budget "aprovado": `BUDGETS.status = 'finished'` (ver doc: BUDGETS_METADATA_CHECKOUTS_V1).
   - Data de "produção": mês de `FINANCIAL_REGISTRIES.created_at` (nascimento do evento).
*/

/* 0) Status do budget e conversão operacional (finreg/finop) */
WITH fr_by_budget AS (
  SELECT
    fr.budget_id,
    COUNT(DISTINCT fr.id)::NUMBER AS finreg_cnt,
    COUNT(DISTINCT fo.id)::NUMBER AS finop_cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_OPERATIONS fo
    ON fo.financial_registry_id = fr.id
  WHERE fr.budget_id IS NOT NULL
  GROUP BY 1
)
SELECT
  b.status,
  COUNT(*)::NUMBER AS budgets,
  ROUND(100 * COUNT_IF(COALESCE(f.finreg_cnt, 0) > 0) / NULLIF(COUNT(*),0), 2) AS pct_budgets_with_finreg,
  ROUND(100 * COUNT_IF(COALESCE(f.finop_cnt, 0) > 0) / NULLIF(COUNT(*),0), 2) AS pct_budgets_with_finop,
  APPROX_PERCENTILE(COALESCE(f.finreg_cnt, 0), 0.50) AS p50_finregs_per_budget,
  APPROX_PERCENTILE(COALESCE(f.finreg_cnt, 0), 0.90) AS p90_finregs_per_budget,
  APPROX_PERCENTILE(COALESCE(f.finop_cnt, 0), 0.50) AS p50_finops_per_budget,
  APPROX_PERCENTILE(COALESCE(f.finop_cnt, 0), 0.90) AS p90_finops_per_budget
FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
LEFT JOIN fr_by_budget f
  ON f.budget_id = b.id
WHERE b.discarded_at IS NULL
GROUP BY 1
ORDER BY budgets DESC;

/* 1) Budgets finished: "modo" via BUDGET_CHECKOUTS (execução) vs link direto por budget_id */
WITH finished_budgets AS (
  SELECT
    id AS budget_id,
    clinic_id,
    created_at,
    updated_at
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS
  WHERE status = 'finished'
    AND discarded_at IS NULL
),
bc AS (
  SELECT
    budget_id,
    COUNT(*)::NUMBER AS budget_checkouts_cnt,
    COUNT_IF(financial_registry_id IS NOT NULL)::NUMBER AS budget_checkouts_with_finreg_cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS
  GROUP BY 1
),
fr_by_budget AS (
  SELECT
    budget_id,
    COUNT(DISTINCT id)::NUMBER AS finreg_cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES
  WHERE budget_id IS NOT NULL
  GROUP BY 1
)
SELECT
  COUNT(*)::NUMBER AS finished_budgets,
  ROUND(100 * COUNT_IF(COALESCE(bc.budget_checkouts_cnt, 0) > 0) / NULLIF(COUNT(*), 0), 2) AS pct_finished_with_budget_checkouts,
  ROUND(100 * COUNT_IF(COALESCE(bc.budget_checkouts_with_finreg_cnt, 0) > 0) / NULLIF(COUNT(*), 0), 2) AS pct_finished_with_budget_checkouts_linked_to_finreg,
  ROUND(100 * COUNT_IF(COALESCE(fr.finreg_cnt, 0) > 0) / NULLIF(COUNT(*), 0), 2) AS pct_finished_with_finreg_via_budget_id,
  APPROX_PERCENTILE(COALESCE(bc.budget_checkouts_cnt, 0), 0.50) AS p50_budget_checkouts_per_finished_budget,
  APPROX_PERCENTILE(COALESCE(fr.finreg_cnt, 0), 0.50) AS p50_finregs_per_finished_budget
FROM finished_budgets fb
LEFT JOIN bc
  ON bc.budget_id = fb.budget_id
LEFT JOIN fr_by_budget fr
  ON fr.budget_id = fb.budget_id;

/* 2) Budgets finished: segmentação por mês x kind x payment_method x pay_mean (no grão da operação) */
WITH finished_budgets AS (
  SELECT id AS budget_id
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS
  WHERE status = 'finished'
    AND discarded_at IS NULL
),
budget_ops AS (
  SELECT
    fr.id AS finreg_id,
    fr.budget_id,
    fr.kind AS finreg_kind,
    fr.registry_type AS finreg_registry_type,
    fr.source AS finreg_source,
    fr.created_at AS finreg_created_at,
    fo.id AS finop_id,
    fo.payment_method,
    fo.pay_mean,
    fo.status AS finop_status,
    fo.created_at AS finop_created_at
  FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  JOIN finished_budgets fb
    ON fb.budget_id = fr.budget_id
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_OPERATIONS fo
    ON fo.financial_registry_id = fr.id
)
SELECT
  DATE_TRUNC('month', finreg_created_at)::DATE AS month,
  finreg_kind,
  COALESCE(payment_method, '__NULL__') AS payment_method,
  COALESCE(pay_mean, '__NULL__') AS pay_mean,
  COUNT(DISTINCT budget_id)::NUMBER AS budgets,
  COUNT(DISTINCT finreg_id)::NUMBER AS finregs,
  COUNT(finop_id)::NUMBER AS finops
FROM budget_ops
GROUP BY 1, 2, 3, 4
ORDER BY month, finreg_kind, finregs DESC
LIMIT 500;

/* 3) Procedures: "modo" via PROCEDURE_CHECKOUTS (execução) -> finreg/finop */
WITH base AS (
  SELECT
    pc.id AS procedure_checkout_id,
    pc.created_at AS procedure_checkout_created_at,
    pc.point_of_sale_id,
    pc.clinic_id,
    pc.procedure_id,
    pc.financial_registry_id,
    fr.kind AS finreg_kind,
    fr.source AS finreg_source,
    fr.registry_type AS finreg_registry_type,
    fr.created_at AS finreg_created_at,
    fo.id AS finop_id,
    fo.payment_method,
    fo.pay_mean,
    fo.status AS finop_status
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS pc
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
    ON fr.id = pc.financial_registry_id
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_OPERATIONS fo
    ON fo.financial_registry_id = fr.id
)
SELECT
  DATE_TRUNC('month', procedure_checkout_created_at)::DATE AS month,
  COALESCE(finreg_kind, '__NO_FINREG__') AS finreg_kind,
  COALESCE(payment_method, '__NULL__') AS payment_method,
  COALESCE(pay_mean, '__NULL__') AS pay_mean,
  COUNT(*)::NUMBER AS procedure_checkouts,
  COUNT_IF(financial_registry_id IS NOT NULL)::NUMBER AS procedure_checkouts_with_finreg,
  COUNT_IF(finop_id IS NOT NULL)::NUMBER AS procedure_checkouts_with_finop,
  ROUND(100 * COUNT_IF(point_of_sale_id IS NOT NULL) / NULLIF(COUNT(*), 0), 2) AS pct_with_pos
FROM base
GROUP BY 1, 2, 3, 4
ORDER BY month, finreg_kind, procedure_checkouts DESC
LIMIT 500;

/* 4) Procedures: distribuição do tipo de finreg gerado (source/registry_type/kind) */
WITH base AS (
  SELECT
    pc.id AS procedure_checkout_id,
    pc.created_at AS procedure_checkout_created_at,
    fr.id AS finreg_id,
    fr.source,
    fr.registry_type,
    fr.kind
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS pc
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
    ON fr.id = pc.financial_registry_id
)
SELECT
  DATE_TRUNC('month', procedure_checkout_created_at)::DATE AS month,
  COALESCE(source, '__NO_FINREG__') AS finreg_source,
  COALESCE(registry_type, '__NO_FINREG__') AS finreg_registry_type,
  COALESCE(kind, '__NO_FINREG__') AS finreg_kind,
  COUNT(*)::NUMBER AS procedure_checkouts
FROM base
GROUP BY 1, 2, 3, 4
ORDER BY month, procedure_checkouts DESC
LIMIT 500;

/* 5) Budgets finished: distribuição do tipo de finreg gerado (source/registry_type/kind) */
WITH finished_budgets AS (
  SELECT id AS budget_id
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS
  WHERE status = 'finished'
    AND discarded_at IS NULL
)
SELECT
  DATE_TRUNC('month', fr.created_at)::DATE AS month,
  fr.source,
  fr.registry_type,
  fr.kind,
  COUNT(DISTINCT fr.budget_id)::NUMBER AS budgets,
  COUNT(DISTINCT fr.id)::NUMBER AS finregs
FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
JOIN finished_budgets fb
  ON fb.budget_id = fr.budget_id
GROUP BY 1, 2, 3, 4
ORDER BY month, finregs DESC
LIMIT 500;

/* 6) Resumo: budgets finished — distribuição global por kind x payment_method x pay_mean (finops) */
WITH finished_budgets AS (
  SELECT id AS budget_id
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS
  WHERE status = 'finished'
    AND discarded_at IS NULL
),
budget_ops AS (
  SELECT
    fr.id AS finreg_id,
    fr.budget_id,
    fr.kind AS finreg_kind,
    fo.id AS finop_id,
    fo.payment_method,
    fo.pay_mean
  FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  JOIN finished_budgets fb
    ON fb.budget_id = fr.budget_id
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_OPERATIONS fo
    ON fo.financial_registry_id = fr.id
)
SELECT
  finreg_kind,
  COALESCE(payment_method, '__NULL__') AS payment_method,
  COALESCE(pay_mean, '__NULL__') AS pay_mean,
  COUNT(DISTINCT budget_id)::NUMBER AS budgets,
  COUNT(DISTINCT finreg_id)::NUMBER AS finregs,
  COUNT(finop_id)::NUMBER AS finops
FROM budget_ops
GROUP BY 1, 2, 3
ORDER BY finops DESC
LIMIT 50;

/* 7) Resumo: procedures — distribuição global por kind x payment_method x pay_mean (apenas com finreg) */
WITH base AS (
  SELECT
    pc.id AS procedure_checkout_id,
    pc.created_at AS procedure_checkout_created_at,
    pc.financial_registry_id,
    fr.kind AS finreg_kind,
    fo.id AS finop_id,
    fo.payment_method,
    fo.pay_mean
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS pc
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
    ON fr.id = pc.financial_registry_id
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_OPERATIONS fo
    ON fo.financial_registry_id = fr.id
)
SELECT
  COALESCE(finreg_kind, '__NO_FINREG__') AS finreg_kind,
  COALESCE(payment_method, '__NULL__') AS payment_method,
  COALESCE(pay_mean, '__NULL__') AS pay_mean,
  COUNT(*)::NUMBER AS procedure_checkouts,
  COUNT_IF(financial_registry_id IS NOT NULL)::NUMBER AS procedure_checkouts_with_finreg,
  COUNT_IF(finop_id IS NOT NULL)::NUMBER AS procedure_checkouts_with_finop
FROM base
WHERE financial_registry_id IS NOT NULL
GROUP BY 1, 2, 3
ORDER BY procedure_checkouts DESC
LIMIT 50;

-- END_EDA_PROC_BUDGET_TO_FINOPS

/* ========================================================================== */
/* ===== EDA: TIME_SLOTS pre/post budget (approved vs not) ================== */
/* ========================================================================== */
-- BEGIN_EDA_BUDGETS_TIME_SLOTS_PRE_POST
/* Objetivo:
   - Usar TIME_SLOTS como entidade principal (event_kind='appointment')
   - Segmentar por status/attended
   - Comparar pacientes de budgets aprovados vs nao aprovados
   - Comparar pre vs post criacao do budget
   - Flag importado: >25 slots/dia por clinica
*/

WITH params AS (
  SELECT
    DATEADD('month', -12, DATE_TRUNC('month', CURRENT_DATE()))::DATE AS start_month
),
time_slots_flagged AS (
  SELECT
    t.id AS time_slot_id,
    t.clinic_id,
    t.patient_id,
    t.created_at,
    t.status,
    t.attended,
    IFF(
      COUNT(*) OVER (PARTITION BY t.clinic_id, DATE_TRUNC('day', t.created_at)::DATE) > 25,
      TRUE,
      FALSE
    ) AS is_imported
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  CROSS JOIN params p
  WHERE t.created_at IS NOT NULL
    AND t.event_kind = 'appointment'
    AND t.created_at >= p.start_month
    AND t.clinic_id IS NOT NULL
    AND t.patient_id IS NOT NULL
),
budgets_base AS (
  SELECT
    b.id AS budget_id,
    b.clinic_id,
    b.patient_id,
    b.created_at AS budget_created_at,
    IFF(b.status = 'finished', 'aprovado', 'nao_aprovado') AS budget_status_group
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  CROSS JOIN params p
  WHERE b.discarded_at IS NULL
    AND b.patient_id IS NOT NULL
    AND b.clinic_id IS NOT NULL
    AND b.created_at IS NOT NULL
    AND b.created_at >= p.start_month
),
slots_joined AS (
  SELECT
    b.budget_id,
    b.budget_status_group,
    b.budget_created_at,
    t.is_imported,
    t.status AS time_slot_status,
    CASE
      WHEN t.attended = TRUE THEN 'attended_true'
      WHEN t.attended = FALSE THEN 'attended_false'
      ELSE 'attended_null'
    END AS attended_group,
    CASE
      WHEN t.created_at < b.budget_created_at THEN 'pre'
      ELSE 'post'
    END AS period_bucket
  FROM budgets_base b
  JOIN time_slots_flagged t
    ON t.patient_id = b.patient_id
   AND t.clinic_id = b.clinic_id
),
slots_per_budget AS (
  SELECT
    budget_id,
    budget_status_group,
    period_bucket,
    is_imported,
    time_slot_status,
    attended_group,
    COUNT(*)::NUMBER AS time_slots_cnt
  FROM slots_joined
  GROUP BY 1,2,3,4,5,6
)
SELECT
  budget_status_group,
  period_bucket,
  is_imported,
  time_slot_status,
  attended_group,
  COUNT(DISTINCT budget_id)::NUMBER AS budgets,
  SUM(time_slots_cnt)::NUMBER AS time_slots,
  ROUND(SUM(time_slots_cnt) / NULLIF(COUNT(DISTINCT budget_id),0), 2) AS avg_slots_per_budget,
  APPROX_PERCENTILE(time_slots_cnt, 0.50) AS p50_slots_per_budget,
  APPROX_PERCENTILE(time_slots_cnt, 0.90) AS p90_slots_per_budget
FROM slots_per_budget
GROUP BY 1,2,3,4,5
ORDER BY budget_status_group, period_bucket, is_imported, time_slots DESC;

-- END_EDA_BUDGETS_TIME_SLOTS_PRE_POST

/* ========================================================================== */
/* ===== EDA: TIME_SLOTS pre/post budget (plot - distribuição) ============== */
/* ========================================================================== */
-- BEGIN_EDA_BUDGETS_TIME_SLOTS_PRE_POST_PLOT
/* Saída: distribuição de time_slots por clinic_id + patient_id,
   segmentada por budget_status_group, pre/post e importado (>25/dia).
*/

WITH params AS (
  SELECT
    DATEADD('month', -12, DATE_TRUNC('month', CURRENT_DATE()))::DATE AS start_month
),
time_slots_flagged AS (
  SELECT
    t.id AS time_slot_id,
    t.clinic_id,
    t.patient_id,
    t.created_at,
    t.status,
    t.attended,
    IFF(
      COUNT(*) OVER (PARTITION BY t.clinic_id, DATE_TRUNC('day', t.created_at)::DATE) > 25,
      TRUE,
      FALSE
    ) AS is_imported
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  CROSS JOIN params p
  WHERE t.created_at IS NOT NULL
    AND t.event_kind = 'appointment'
    AND t.created_at >= p.start_month
    AND t.clinic_id IS NOT NULL
    AND t.patient_id IS NOT NULL
),
budgets_base AS (
  SELECT
    b.clinic_id,
    b.patient_id,
    IFF(b.status = 'finished', 'aprovado', 'nao_aprovado') AS budget_status_group,
    MIN(b.created_at) AS budget_created_at
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  CROSS JOIN params p
  WHERE b.discarded_at IS NULL
    AND b.patient_id IS NOT NULL
    AND b.clinic_id IS NOT NULL
    AND b.created_at IS NOT NULL
    AND b.created_at >= p.start_month
  GROUP BY 1,2,3
),
slots_joined AS (
  SELECT
    b.clinic_id,
    b.patient_id,
    b.budget_status_group,
    b.budget_created_at,
    t.is_imported,
    CASE
      WHEN t.created_at < b.budget_created_at THEN 'pre'
      ELSE 'post'
    END AS period_bucket
  FROM budgets_base b
  JOIN time_slots_flagged t
    ON t.patient_id = b.patient_id
   AND t.clinic_id = b.clinic_id
),
slots_per_patient AS (
  SELECT
    clinic_id,
    patient_id,
    budget_status_group,
    is_imported,
    period_bucket,
    COUNT(*)::NUMBER AS time_slots_cnt
  FROM slots_joined
  GROUP BY 1,2,3,4,5
)
SELECT
  budget_status_group,
  period_bucket,
  is_imported,
  clinic_id,
  patient_id,
  time_slots_cnt
FROM slots_per_patient;

-- END_EDA_BUDGETS_TIME_SLOTS_PRE_POST_PLOT

/* ========================================================================== */
/* ===== EDA: distribuição de time_slots/dia por clínica ===================== */
/* ========================================================================== */
-- BEGIN_EDA_TIME_SLOTS_DAILY_DISTRIBUTION
/* Objetivo:
   - Estudar a distribuição de agendas criadas por dia por clínica
   - Identificar pontos de corte menos arbitrários (percentis, cauda)
*/

WITH params AS (
  SELECT
    DATEADD('month', -12, DATE_TRUNC('month', CURRENT_DATE()))::DATE AS start_month
),
daily AS (
  SELECT
    clinic_id,
    DATE_TRUNC('day', created_at)::DATE AS created_day,
    COUNT(*)::NUMBER AS slots_cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS
  CROSS JOIN params p
  WHERE created_at IS NOT NULL
    AND clinic_id IS NOT NULL
    AND event_kind = 'appointment'
    AND created_at >= p.start_month
  GROUP BY 1, 2
),
summary AS (
  SELECT
    COUNT(*)::NUMBER AS clinic_days,
    APPROX_PERCENTILE(slots_cnt, 0.50) AS p50,
    APPROX_PERCENTILE(slots_cnt, 0.75) AS p75,
    APPROX_PERCENTILE(slots_cnt, 0.90) AS p90,
    APPROX_PERCENTILE(slots_cnt, 0.95) AS p95,
    APPROX_PERCENTILE(slots_cnt, 0.99) AS p99,
    APPROX_PERCENTILE(slots_cnt, 0.995) AS p995,
    APPROX_PERCENTILE(slots_cnt, 0.999) AS p999,
    MAX(slots_cnt) AS max_cnt
  FROM daily
),
bins AS (
  SELECT
    CASE
      WHEN slots_cnt <= 5 THEN '01_<=5'
      WHEN slots_cnt <= 10 THEN '02_6-10'
      WHEN slots_cnt <= 20 THEN '03_11-20'
      WHEN slots_cnt <= 30 THEN '04_21-30'
      WHEN slots_cnt <= 40 THEN '05_31-40'
      WHEN slots_cnt <= 50 THEN '06_41-50'
      WHEN slots_cnt <= 75 THEN '07_51-75'
      WHEN slots_cnt <= 100 THEN '08_76-100'
      WHEN slots_cnt <= 150 THEN '09_101-150'
      WHEN slots_cnt <= 200 THEN '10_151-200'
      WHEN slots_cnt <= 300 THEN '11_201-300'
      ELSE '12_>300'
    END AS bucket,
    COUNT(*)::NUMBER AS clinic_days
  FROM daily
  GROUP BY 1
)
SELECT
  'summary' AS section,
  NULL::TEXT AS bucket,
  clinic_days,
  p50, p75, p90, p95, p99, p995, p999, max_cnt
FROM summary
UNION ALL
SELECT
  'distribution' AS section,
  bucket,
  clinic_days,
  NULL::FLOAT AS p50,
  NULL::FLOAT AS p75,
  NULL::FLOAT AS p90,
  NULL::FLOAT AS p95,
  NULL::FLOAT AS p99,
  NULL::FLOAT AS p995,
  NULL::FLOAT AS p999,
  NULL::NUMBER AS max_cnt
FROM bins
ORDER BY section, bucket;

-- END_EDA_TIME_SLOTS_DAILY_DISTRIBUTION

/* ========================================================================== */
/* ===== Hipótese: mais procedures aprovados -> mais agendas pós ============ */
/* ========================================================================== */
-- BEGIN_EDA_BUDGETS_PROCEDURES_POST_TIME_SLOTS
/* Objetivo:
   - Verificar se budgets com mais procedures (aprovados) têm mais agendas pós
   - Grão: clinic_id + patient_id
   - Apenas time_slots naturais (<=25/dia)
*/

WITH params AS (
  SELECT
    DATEADD('month', -12, DATE_TRUNC('month', CURRENT_DATE()))::DATE AS start_month
),
time_slots_flagged AS (
  SELECT
    t.id AS time_slot_id,
    t.clinic_id,
    t.patient_id,
    t.created_at,
    IFF(
      COUNT(*) OVER (PARTITION BY t.clinic_id, DATE_TRUNC('day', t.created_at)::DATE) > 25,
      TRUE,
      FALSE
    ) AS is_imported
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  CROSS JOIN params p
  WHERE t.created_at IS NOT NULL
    AND t.event_kind = 'appointment'
    AND t.created_at >= p.start_month
    AND t.clinic_id IS NOT NULL
    AND t.patient_id IS NOT NULL
),
budgets_base AS (
  SELECT
    b.clinic_id,
    b.patient_id,
    IFF(b.status = 'finished', 'aprovado', 'nao_aprovado') AS budget_status_group,
    MIN(b.created_at) AS budget_created_at,
    IFF(TYPEOF(b.metadata:procedures) = 'ARRAY', ARRAY_SIZE(b.metadata:procedures), NULL) AS procedures_cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  CROSS JOIN params p
  WHERE b.discarded_at IS NULL
    AND b.patient_id IS NOT NULL
    AND b.clinic_id IS NOT NULL
    AND b.created_at IS NOT NULL
    AND b.created_at >= p.start_month
  GROUP BY 1,2,3,5
),
slots_post AS (
  SELECT
    b.clinic_id,
    b.patient_id,
    b.budget_status_group,
    b.procedures_cnt,
    COUNT(*)::NUMBER AS post_time_slots_cnt
  FROM budgets_base b
  JOIN time_slots_flagged t
    ON t.patient_id = b.patient_id
   AND t.clinic_id = b.clinic_id
   AND t.is_imported = FALSE
   AND t.created_at > b.budget_created_at
  GROUP BY 1,2,3,4
),
procedures_binned AS (
  SELECT
    budget_status_group,
    CASE
      WHEN procedures_cnt IS NULL THEN '0_null'
      WHEN procedures_cnt = 0 THEN '0'
      WHEN procedures_cnt = 1 THEN '1'
      WHEN procedures_cnt = 2 THEN '2'
      WHEN procedures_cnt = 3 THEN '3'
      WHEN procedures_cnt >= 4 THEN '4+'
    END AS procedures_bin,
    post_time_slots_cnt
  FROM slots_post
)
SELECT
  budget_status_group,
  procedures_bin,
  COUNT(*)::NUMBER AS clinic_patients,
  AVG(post_time_slots_cnt) AS avg_post_time_slots,
  APPROX_PERCENTILE(post_time_slots_cnt, 0.50) AS p50_post_time_slots,
  APPROX_PERCENTILE(post_time_slots_cnt, 0.90) AS p90_post_time_slots
FROM procedures_binned
GROUP BY 1,2
ORDER BY budget_status_group, procedures_bin;

-- END_EDA_BUDGETS_PROCEDURES_POST_TIME_SLOTS

