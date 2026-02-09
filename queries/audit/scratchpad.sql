-- Scratchpad (EDA centralizado) — ontologia-cf
--
-- ATIVO: curva de uso de agenda CONDICIONADA a "mês pagante"
-- (para separar queda por churn vs queda por hábito)
--
-- Definições
-- - Spell pagante: linhas de CAPIM_DATA.SOURCE_STAGING.SOURCE_DASH_SUBSCRIPTIONS com WAS_VALID_SUBSCRIPTION = TRUE
-- - Mês pagante: expansão mês-a-mês do intervalo [CAPIM_SUBSCRIPTION_START_DATE .. CAPIM_SUBSCRIPTION_END_DATE]
--   (se END_DATE é NULL, usamos asof_month)
-- - Ativo de agenda no mês: clinic-month pagante com >=1 TIME_SLOT appointment criado no mês (created_at -3h)
-- - Decomposição: interest_category (signup) via CLINIC_DIM_V1 (snapshot)

WITH
params AS (
  SELECT
    DATE_TRUNC('month', CURRENT_DATE())::DATE AS asof_month,
    120 AS max_months_per_spell
),

clinics_dim AS (
  SELECT
    clinic_id,
    COALESCE(clinic_interest_category, '__NULL__') AS interest_category
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_DIM_V1
  WHERE clinic_id IS NOT NULL
),

subscriptions AS (
  SELECT
    dash_subscription_id,
    clinic_id,
    was_valid_subscription,
    capim_subscription_start_date::DATE AS start_date,
    capim_subscription_end_date::DATE AS end_date,
    capim_subscription_status,
    is_active_subscription,
    is_canceled_subscription
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_DASH_SUBSCRIPTIONS
  WHERE clinic_id IS NOT NULL
    AND was_valid_subscription = TRUE
    AND capim_subscription_start_date IS NOT NULL
),

spells AS (
  SELECT
    s.dash_subscription_id,
    s.clinic_id,
    DATE_TRUNC('month', s.start_date)::DATE AS start_month,
    DATE_TRUNC('month', COALESCE(s.end_date, p.asof_month))::DATE AS end_month,
    s.start_date,
    s.end_date,
    s.capim_subscription_status,
    s.is_active_subscription,
    s.is_canceled_subscription,
    /* duração em meses (inclui mês final) */
    DATEDIFF('month', DATE_TRUNC('month', s.start_date), DATE_TRUNC('month', COALESCE(s.end_date, p.asof_month))) AS months_diff_inclusive
  FROM subscriptions s
  CROSS JOIN params p
  WHERE DATE_TRUNC('month', s.start_date)::DATE <= p.asof_month
),

spell_months AS (
  SELECT
    sp.dash_subscription_id,
    sp.clinic_id,
    DATEADD('month', g.seq::NUMBER, sp.start_month)::DATE AS paid_month,
    g.seq::NUMBER AS age_month_since_spell_start
  FROM spells sp
  JOIN (
    SELECT SEQ4() AS seq
    FROM TABLE(GENERATOR(ROWCOUNT => 120))
  ) g
  CROSS JOIN params p
  WHERE g.seq <= sp.months_diff_inclusive
    AND g.seq < p.max_months_per_spell
    AND DATEADD('month', g.seq::NUMBER, sp.start_month) <= p.asof_month
),

paid_clinic_month AS (
  /* dedupe caso haja sobreposição entre subscriptions do mesmo clinic_id */
  SELECT
    clinic_id,
    paid_month,
    MIN(age_month_since_spell_start) AS age_month_since_spell_start_min
  FROM spell_months
  GROUP BY 1, 2
),

appointments_monthly AS (
  SELECT
    t.clinic_id,
    DATE_TRUNC('month', DATEADD('hour', -3, t.created_at))::DATE AS created_month,
    COUNT(*) AS appointments_created_cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  WHERE t.event_kind = 'appointment'
    AND t.created_at IS NOT NULL
  GROUP BY 1, 2
),

panel AS (
  SELECT
    pcm.clinic_id,
    pcm.paid_month,
    pcm.age_month_since_spell_start_min AS age_month,
    d.interest_category,
    COALESCE(a.appointments_created_cnt, 0) AS appointments_created_cnt,
    IFF(COALESCE(a.appointments_created_cnt, 0) > 0, 1, 0) AS is_active_appointments
  FROM paid_clinic_month pcm
  LEFT JOIN clinics_dim d
    ON d.clinic_id = pcm.clinic_id
  LEFT JOIN appointments_monthly a
    ON a.clinic_id = pcm.clinic_id
   AND a.created_month = pcm.paid_month
),

age_summary_paid_only AS (
  SELECT
    'age_summary_paid_only' AS section,
    interest_category,
    age_month,
    COUNT(*) AS n_paid_clinic_months,
    COUNT(DISTINCT clinic_id) AS n_clinics,
    AVG(is_active_appointments) AS pct_paid_month_active_appointments,
    AVG(appointments_created_cnt) AS avg_appointments_created_all_paid_months,
    APPROX_PERCENTILE(appointments_created_cnt, 0.50) AS p50_appointments_created_all_paid_months,
    AVG(IFF(appointments_created_cnt > 0, appointments_created_cnt, NULL)) AS avg_appointments_created_if_active_paid_months,
    APPROX_PERCENTILE(IFF(appointments_created_cnt > 0, appointments_created_cnt, NULL), 0.50) AS p50_appointments_created_if_active_paid_months
  FROM panel
  GROUP BY 1, 2, 3
),

interest_counts AS (
  SELECT
    'interest_counts' AS section,
    interest_category,
    NULL::NUMBER AS age_month,
    COUNT(*) AS n_paid_clinic_months,
    COUNT(DISTINCT clinic_id) AS n_clinics,
    NULL::FLOAT AS pct_paid_month_active_appointments,
    NULL::FLOAT AS avg_appointments_created_all_paid_months,
    NULL::FLOAT AS p50_appointments_created_all_paid_months,
    NULL::FLOAT AS avg_appointments_created_if_active_paid_months,
    NULL::FLOAT AS p50_appointments_created_if_active_paid_months
  FROM panel
  GROUP BY 1, 2, 3
)

SELECT * FROM age_summary_paid_only
UNION ALL
SELECT * FROM interest_counts
ORDER BY section, interest_category, age_month;


/* ===== PROCEDURE_CHECKOUTS vs POS regras (taxas/parcelamento) — investigação ===== */

/* 1) Schema relevante (pos/fees/financial) */
SELECT column_name, data_type, is_nullable, ordinal_position
FROM CAPIM_DATA.INFORMATION_SCHEMA.COLUMNS
WHERE table_schema = 'DASH_PRODUCTION'
  AND table_name IN (
    'PROCEDURE_CHECKOUTS',
    'POINTS_OF_SALE',
    'CARD_BRAND_FEES',
    'FINANCIAL_REGISTRIES',
    'FINANCIAL_OPERATIONS',
    'PAYMENT_MEANS',
    'PAYMENT_STATEMENTS',
    'TRANSACTIONS',
    'REGISTRIES'
  )
ORDER BY table_name, ordinal_position;

/* 2) Checkouts com POS -> join financeiro (registries/operations) */
SELECT
  COUNT(*)::NUMBER AS checkouts_with_pos,
  COUNT_IF(fr.id IS NOT NULL)::NUMBER AS with_finreg,
  COUNT_IF(fo.id IS NOT NULL)::NUMBER AS with_finop,
  ROUND(100 * COUNT_IF(fo.id IS NOT NULL) / NULLIF(COUNT(*),0), 2) AS pct_with_finop
FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS pc
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  ON pc.financial_registry_id = fr.id
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_OPERATIONS fo
  ON fr.id = fo.financial_registry_id
WHERE pc.point_of_sale_id IS NOT NULL;

/* 3) Parcelamento: operações por registry */
SELECT
  APPROX_PERCENTILE(op_cnt, 0.50) AS p50_ops_per_registry,
  APPROX_PERCENTILE(op_cnt, 0.90) AS p90_ops_per_registry,
  MAX(op_cnt) AS max_ops_per_registry
FROM (
  SELECT fr.id, COUNT(*) AS op_cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_OPERATIONS fo
    ON fo.financial_registry_id = fr.id
  GROUP BY 1
);

/* 4) POS + card_brand -> fees catalog match */
SELECT
  COUNT(*)::NUMBER AS checkouts_with_pos_and_brand,
  COUNT_IF(cb.id IS NOT NULL)::NUMBER AS matched_card_brand_fee,
  ROUND(100 * COUNT_IF(cb.id IS NOT NULL) / NULLIF(COUNT(*),0), 2) AS pct_match_fee
FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS pc
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.CARD_BRAND_FEES cb
  ON cb.point_of_sale_id = pc.point_of_sale_id
 AND LOWER(cb.card_brand) = LOWER(pc.card_brand)
WHERE pc.point_of_sale_id IS NOT NULL
  AND pc.card_brand IS NOT NULL;

/* 5) Operações por POS/brand (distribuição de parcelas/fees, se existir) */
SELECT
  pc.point_of_sale_id,
  pc.card_brand,
  COUNT(*)::NUMBER AS n_checkouts,
  COUNT_IF(fo.id IS NOT NULL)::NUMBER AS n_finops,
  APPROX_PERCENTILE(fo.installments_qty, 0.50) AS p50_installments_qty,
  APPROX_PERCENTILE(fo.installments_qty, 0.90) AS p90_installments_qty
FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS pc
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  ON pc.financial_registry_id = fr.id
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_OPERATIONS fo
  ON fr.id = fo.financial_registry_id
WHERE pc.point_of_sale_id IS NOT NULL
GROUP BY 1,2
ORDER BY n_checkouts DESC
LIMIT 50;

/* 6) Existe metadata em PROCEDURE_CHECKOUTS? */
SELECT column_name, data_type
FROM CAPIM_DATA.INFORMATION_SCHEMA.COLUMNS
WHERE table_schema = 'DASH_PRODUCTION'
  AND table_name = 'PROCEDURE_CHECKOUTS'
  AND LOWER(column_name) LIKE '%meta%';

/* 7) "Output" de um checkout: entidades criadas (coverage geral) */
SELECT
  COUNT(*)::NUMBER AS checkouts,
  COUNT_IF(fr.id IS NOT NULL)::NUMBER AS with_finreg,
  COUNT_IF(fo.id IS NOT NULL)::NUMBER AS with_finop,
  COUNT_IF(pm.id IS NOT NULL)::NUMBER AS with_payment_mean,
  COUNT_IF(ps.id IS NOT NULL)::NUMBER AS with_payment_statement,
  COUNT_IF(tx.id IS NOT NULL)::NUMBER AS with_transaction,
  COUNT_IF(rg.id IS NOT NULL)::NUMBER AS with_registry
FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS pc
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
  ON pc.financial_registry_id = fr.id
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_OPERATIONS fo
  ON fr.id = fo.financial_registry_id
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.PAYMENT_MEANS pm
  ON fo.id = pm.financial_operation_id
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.PAYMENT_STATEMENTS ps
  ON fo.id = ps.financial_operation_id
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.TRANSACTIONS tx
  ON fo.id = tx.financial_operation_id
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.REGISTRIES rg
  ON tx.id = rg.transaction_id;

/* 8) Output historico (mensal) */
WITH base AS (
  SELECT
    DATE_TRUNC('month', pc.created_at) AS month,
    pc.id AS checkout_id,
    fr.id AS finreg_id,
    fo.id AS finop_id,
    pm.id AS pm_id,
    ps.id AS ps_id,
    tx.id AS tx_id,
    rg.id AS rg_id
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS pc
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
    ON pc.financial_registry_id = fr.id
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_OPERATIONS fo
    ON fr.id = fo.financial_registry_id
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.PAYMENT_MEANS pm
    ON fo.id = pm.financial_operation_id
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.PAYMENT_STATEMENTS ps
    ON fo.id = ps.financial_operation_id
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.TRANSACTIONS tx
    ON fo.id = tx.financial_operation_id
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.REGISTRIES rg
    ON tx.id = rg.transaction_id
)
SELECT
  month,
  COUNT(*)::NUMBER AS checkouts,
  ROUND(100 * COUNT_IF(finreg_id IS NOT NULL) / NULLIF(COUNT(*),0), 2) AS pct_finreg,
  ROUND(100 * COUNT_IF(finop_id IS NOT NULL) / NULLIF(COUNT(*),0), 2) AS pct_finop,
  ROUND(100 * COUNT_IF(pm_id IS NOT NULL) / NULLIF(COUNT(*),0), 2) AS pct_payment_mean,
  ROUND(100 * COUNT_IF(ps_id IS NOT NULL) / NULLIF(COUNT(*),0), 2) AS pct_payment_statement,
  ROUND(100 * COUNT_IF(tx_id IS NOT NULL) / NULLIF(COUNT(*),0), 2) AS pct_transaction,
  ROUND(100 * COUNT_IF(rg_id IS NOT NULL) / NULLIF(COUNT(*),0), 2) AS pct_registry
FROM base
GROUP BY 1
ORDER BY 1;

/* 9) CARD_BRAND_FEES.per_installment (flatten JSON) */
WITH base AS (
  SELECT
    cb.id,
    cb.point_of_sale_id,
    cb.brand,
    cb.per_installment
  FROM CAPIM_DATA.DASH_PRODUCTION.CARD_BRAND_FEES cb
  WHERE cb.per_installment IS NOT NULL
),
flat AS (
  SELECT
    b.id,
    b.point_of_sale_id,
    b.brand,
    f.key::NUMBER AS installment_number,
    f.value:fee_percentage::FLOAT AS fee_percentage
  FROM base b,
  LATERAL FLATTEN(input => b.per_installment) f
)
SELECT
  COUNT(*)::NUMBER AS rows_flat,
  COUNT(DISTINCT id) AS fee_rows,
  MIN(installment_number) AS min_installment,
  MAX(installment_number) AS max_installment,
  APPROX_PERCENTILE(fee_percentage, 0.50) AS p50_fee,
  APPROX_PERCENTILE(fee_percentage, 0.90) AS p90_fee,
  APPROX_PERCENTILE(fee_percentage, 0.99) AS p99_fee
FROM flat;

/* 10) Distribuicao de parcelas por POS/brand (amostra) */
WITH flat AS (
  SELECT
    cb.point_of_sale_id,
    cb.brand,
    f.key::NUMBER AS installment_number,
    f.value:fee_percentage::FLOAT AS fee_percentage
  FROM CAPIM_DATA.DASH_PRODUCTION.CARD_BRAND_FEES cb,
  LATERAL FLATTEN(input => cb.per_installment) f
  WHERE cb.per_installment IS NOT NULL
)
SELECT
  point_of_sale_id,
  brand,
  MAX(installment_number) AS max_installment,
  APPROX_PERCENTILE(fee_percentage, 0.50) AS p50_fee,
  APPROX_PERCENTILE(fee_percentage, 0.90) AS p90_fee
FROM flat
GROUP BY 1,2
ORDER BY max_installment DESC, point_of_sale_id
LIMIT 50;

/* 11) POS: preenchimento de automatic_anticipation / anticipation_fee */
SELECT
  COUNT(*)::NUMBER AS pos_total,
  COUNT_IF(automatic_anticipation IS NOT NULL)::NUMBER AS auto_ant_not_null,
  COUNT_IF(automatic_anticipation = TRUE)::NUMBER AS auto_ant_true,
  COUNT_IF(anticipation_fee IS NOT NULL)::NUMBER AS ant_fee_not_null,
  ROUND(100 * COUNT_IF(automatic_anticipation IS NOT NULL) / NULLIF(COUNT(*),0), 2) AS pct_auto_ant_not_null,
  ROUND(100 * COUNT_IF(automatic_anticipation = TRUE) / NULLIF(COUNT(*),0), 2) AS pct_auto_ant_true,
  ROUND(100 * COUNT_IF(anticipation_fee IS NOT NULL) / NULLIF(COUNT(*),0), 2) AS pct_ant_fee_not_null
FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE;

/* 12) POS: preenchimento por source */
SELECT
  source,
  COUNT(*)::NUMBER AS pos_total,
  ROUND(100 * COUNT_IF(automatic_anticipation IS NOT NULL) / NULLIF(COUNT(*),0), 2) AS pct_auto_ant_not_null,
  ROUND(100 * COUNT_IF(automatic_anticipation = TRUE) / NULLIF(COUNT(*),0), 2) AS pct_auto_ant_true,
  ROUND(100 * COUNT_IF(anticipation_fee IS NOT NULL) / NULLIF(COUNT(*),0), 2) AS pct_ant_fee_not_null
FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE
GROUP BY 1
ORDER BY pos_total DESC;

/* ===== Canonical candidates: accreditations (restricted vs non-restricted) ===== */

/* SOURCE_RESTRICTED_ACCREDITATIONS vs CLINIC_ACCREDITATIONS */
SELECT
  COUNT(*)::NUMBER AS rows,
  COUNT(DISTINCT clinic_id)::NUMBER AS clinics,
  MIN(clinic_accreditation_created_at) AS min_created_at,
  MAX(clinic_accreditation_created_at) AS max_created_at
FROM CAPIM_DATA.RESTRICTED.SOURCE_RESTRICTED_ACCREDITATIONS;

SELECT
  COUNT(*)::NUMBER AS rows,
  COUNT(DISTINCT clinic_id)::NUMBER AS clinics,
  MIN(clinic_accreditation_created_at) AS min_created_at,
  MAX(clinic_accreditation_created_at) AS max_created_at
FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINIC_ACCREDITATIONS;

/* Divergencia de registros (chave candidata: clinic_id + created_at) */
WITH r AS (
  SELECT clinic_id, clinic_accreditation_created_at
  FROM CAPIM_DATA.RESTRICTED.SOURCE_RESTRICTED_ACCREDITATIONS
),
a AS (
  SELECT clinic_id, clinic_accreditation_created_at
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINIC_ACCREDITATIONS
)
SELECT
  (SELECT COUNT(*) FROM r) AS restricted_rows,
  (SELECT COUNT(*) FROM a) AS analytics_rows,
  (SELECT COUNT(*) FROM r LEFT JOIN a USING (clinic_id, clinic_accreditation_created_at) WHERE a.clinic_id IS NULL) AS only_in_restricted,
  (SELECT COUNT(*) FROM a LEFT JOIN r USING (clinic_id, clinic_accreditation_created_at) WHERE r.clinic_id IS NULL) AS only_in_analytics;

/* SOURCE_RESTRICTED_FINANCE_ACCREDITATIONS vs SOURCE_FINANCE_ACCREDITATIONS vs FINANCE_ACCREDITATIONS */
SELECT
  COUNT(*)::NUMBER AS rows,
  COUNT(DISTINCT clinic_id)::NUMBER AS clinics,
  MIN(finance_accreditation_created_at) AS min_created_at,
  MAX(finance_accreditation_created_at) AS max_created_at
FROM CAPIM_DATA.RESTRICTED.SOURCE_RESTRICTED_FINANCE_ACCREDITATIONS;

SELECT
  COUNT(*)::NUMBER AS rows,
  COUNT(DISTINCT clinic_id)::NUMBER AS clinics,
  MIN(finance_accreditation_created_at) AS min_created_at,
  MAX(finance_accreditation_created_at) AS max_created_at
FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_FINANCE_ACCREDITATIONS;

SELECT
  COUNT(*)::NUMBER AS rows,
  COUNT(DISTINCT clinic_id)::NUMBER AS clinics,
  MIN(finance_accreditation_created_at) AS min_created_at,
  MAX(finance_accreditation_created_at) AS max_created_at
FROM CAPIM_DATA.CAPIM_ANALYTICS.FINANCE_ACCREDITATIONS;

/* Divergencia entre restricted e source_staging (chave candidata: clinic_id + created_at) */
WITH r AS (
  SELECT clinic_id, finance_accreditation_created_at
  FROM CAPIM_DATA.RESTRICTED.SOURCE_RESTRICTED_FINANCE_ACCREDITATIONS
),
s AS (
  SELECT clinic_id, finance_accreditation_created_at
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_FINANCE_ACCREDITATIONS
)
SELECT
  (SELECT COUNT(*) FROM r) AS restricted_rows,
  (SELECT COUNT(*) FROM s) AS source_rows,
  (SELECT COUNT(*) FROM r LEFT JOIN s USING (clinic_id, finance_accreditation_created_at) WHERE s.clinic_id IS NULL) AS only_in_restricted,
  (SELECT COUNT(*) FROM s LEFT JOIN r USING (clinic_id, finance_accreditation_created_at) WHERE r.clinic_id IS NULL) AS only_in_source;

/* Divergencia entre restricted e analytics (chave candidata: clinic_id + created_at) */
WITH r AS (
  SELECT clinic_id, finance_accreditation_created_at
  FROM CAPIM_DATA.RESTRICTED.SOURCE_RESTRICTED_FINANCE_ACCREDITATIONS
),
a AS (
  SELECT clinic_id, finance_accreditation_created_at
  FROM CAPIM_DATA.CAPIM_ANALYTICS.FINANCE_ACCREDITATIONS
)
SELECT
  (SELECT COUNT(*) FROM r) AS restricted_rows,
  (SELECT COUNT(*) FROM a) AS analytics_rows,
  (SELECT COUNT(*) FROM r LEFT JOIN a USING (clinic_id, finance_accreditation_created_at) WHERE a.clinic_id IS NULL) AS only_in_restricted,
  (SELECT COUNT(*) FROM a LEFT JOIN r USING (clinic_id, finance_accreditation_created_at) WHERE r.clinic_id IS NULL) AS only_in_analytics;

/* ===== OPERATORS_LIST (estrutura) ===== */

/* Tipos e tamanho do array */
SELECT
  COUNT(*)::NUMBER AS rows,
  COUNT_IF(operators_list IS NULL)::NUMBER AS nulls,
  COUNT_IF(operators_list IS NOT NULL)::NUMBER AS not_null,
  APPROX_PERCENTILE(ARRAY_SIZE(operators_list), 0.50) AS p50_len,
  APPROX_PERCENTILE(ARRAY_SIZE(operators_list), 0.90) AS p90_len,
  MAX(ARRAY_SIZE(operators_list)) AS max_len
FROM CAPIM_DATA.RESTRICTED.SOURCE_RESTRICTED_ACCREDITATIONS;

/* chaves internas mais frequentes */
WITH flat AS (
  SELECT
    f.value AS operator
  FROM CAPIM_DATA.RESTRICTED.SOURCE_RESTRICTED_ACCREDITATIONS,
  LATERAL FLATTEN(input => operators_list) f
),
keys AS (
  SELECT
    k.key::STRING AS key
  FROM flat,
  LATERAL FLATTEN(input => object_keys(operator)) k
)
SELECT key, COUNT(*)::NUMBER AS cnt
FROM keys
GROUP BY 1
ORDER BY cnt DESC
LIMIT 50;

/* amostra de operadores */
SELECT
  clinic_id,
  clinic_accreditation_created_at,
  operators_list
FROM CAPIM_DATA.RESTRICTED.SOURCE_RESTRICTED_ACCREDITATIONS
WHERE operators_list IS NOT NULL
LIMIT 20;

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
/* ===== INVESTIGAÇÃO: point_of_sale_id (histórico e por clínica) ========== */
/* ========================================================================== */
-- BEGIN_EDA_POINT_OF_SALE_ID

/* Objetivo:
   - Determinar grão e cardinalidade (1:1 vs 1:N) de point_of_sale_id
   - Mapear origem e efeitos (o que cria e o que é criado)
   - Identificar drift histórico (mudanças de fluxo/pipeline)
   - Produzir evidência numérica por períodos amostrais
   - Separar claramente hipóteses vs confirmado
*/

/* 1) GRÃO E CARDINALIDADE: POS por clínica (1:1 vs 1:N) */
WITH pos_by_clinic AS (
  SELECT
    clinic_id,
    COUNT(*) AS pos_count,
    COUNT(DISTINCT source) AS distinct_sources,
    MIN(created_at) AS first_pos_created_at,
    MAX(created_at) AS last_pos_created_at,
    COUNT_IF(discarded_at IS NULL) AS active_pos_count
  FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
)
SELECT
  'pos_by_clinic' AS section,
  COUNT(*)::NUMBER AS clinics_with_pos,
  APPROX_PERCENTILE(pos_count, 0.50) AS p50_pos_per_clinic,
  APPROX_PERCENTILE(pos_count, 0.90) AS p90_pos_per_clinic,
  APPROX_PERCENTILE(pos_count, 0.99) AS p99_pos_per_clinic,
  MAX(pos_count) AS max_pos_per_clinic,
  COUNT_IF(pos_count = 1)::NUMBER AS clinics_with_1_pos,
  COUNT_IF(pos_count > 1)::NUMBER AS clinics_with_multiple_pos,
  COUNT_IF(distinct_sources > 1)::NUMBER AS clinics_with_multiple_sources,
  APPROX_PERCENTILE(active_pos_count, 0.50) AS p50_active_pos_per_clinic,
  APPROX_PERCENTILE(active_pos_count, 0.90) AS p90_active_pos_per_clinic
FROM pos_by_clinic;

/* 1.1) Distribuição detalhada de POS por clínica */
WITH pos_by_clinic AS (
  SELECT
    clinic_id,
    COUNT(*) AS pos_count
  FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
)
SELECT
  'pos_distribution' AS section,
  pos_count,
  COUNT(*)::NUMBER AS clinics,
  ROUND(100 * COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (), 0), 2) AS pct_clinics
FROM pos_by_clinic
GROUP BY 1
ORDER BY pos_count;

/* 2) ORIGEM: Onde point_of_sale_id é criado/referenciado */
/* 2.1) Tabelas que referenciam point_of_sale_id */
SELECT
  'tables_with_pos_ref' AS section,
  'PROCEDURE_CHECKOUTS' AS table_name,
  COUNT(*)::NUMBER AS total_rows,
  COUNT_IF(point_of_sale_id IS NOT NULL)::NUMBER AS rows_with_pos,
  ROUND(100 * COUNT_IF(point_of_sale_id IS NOT NULL) / NULLIF(COUNT(*), 0), 2) AS pct_with_pos,
  COUNT(DISTINCT point_of_sale_id)::NUMBER AS distinct_pos_ids,
  COUNT(DISTINCT clinic_id)::NUMBER AS distinct_clinics,
  MIN(created_at) AS min_created_at,
  MAX(created_at) AS max_created_at
FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS
WHERE discarded_at IS NULL

UNION ALL

SELECT
  'tables_with_pos_ref' AS section,
  'BUDGET_CHECKOUTS' AS table_name,
  COUNT(*)::NUMBER AS total_rows,
  COUNT_IF(point_of_sale_id IS NOT NULL)::NUMBER AS rows_with_pos,
  ROUND(100 * COUNT_IF(point_of_sale_id IS NOT NULL) / NULLIF(COUNT(*), 0), 2) AS pct_with_pos,
  COUNT(DISTINCT point_of_sale_id)::NUMBER AS distinct_pos_ids,
  COUNT(DISTINCT clinic_id)::NUMBER AS distinct_clinics,
  MIN(created_at) AS min_created_at,
  MAX(created_at) AS max_created_at
FROM CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS

UNION ALL

SELECT
  'tables_with_pos_ref' AS section,
  'REMOTE_TRANSACTIONS' AS table_name,
  COUNT(*)::NUMBER AS total_rows,
  COUNT_IF(point_of_sale_id IS NOT NULL)::NUMBER AS rows_with_pos,
  ROUND(100 * COUNT_IF(point_of_sale_id IS NOT NULL) / NULLIF(COUNT(*), 0), 2) AS pct_with_pos,
  COUNT(DISTINCT point_of_sale_id)::NUMBER AS distinct_pos_ids,
  COUNT(DISTINCT clinic_id)::NUMBER AS distinct_clinics,
  MIN(created_at) AS min_created_at,
  MAX(created_at) AS max_created_at
FROM CAPIM_DATA.DASH_PRODUCTION.REMOTE_TRANSACTIONS

UNION ALL

SELECT
  'tables_with_pos_ref' AS section,
  'CARD_BRAND_FEES' AS table_name,
  COUNT(*)::NUMBER AS total_rows,
  COUNT_IF(point_of_sale_id IS NOT NULL)::NUMBER AS rows_with_pos,
  ROUND(100 * COUNT_IF(point_of_sale_id IS NOT NULL) / NULLIF(COUNT(*), 0), 2) AS pct_with_pos,
  COUNT(DISTINCT point_of_sale_id)::NUMBER AS distinct_pos_ids,
  COUNT(DISTINCT clinic_id)::NUMBER AS distinct_clinics,
  MIN(created_at) AS min_created_at,
  MAX(created_at) AS max_created_at
FROM CAPIM_DATA.DASH_PRODUCTION.CARD_BRAND_FEES
WHERE discarded_at IS NULL;

/* 3) DRIFT HISTÓRICO: Uso de POS ao longo do tempo (mensal) */
/* 3.1) PROCEDURE_CHECKOUTS: drift de preenchimento de point_of_sale_id */
WITH monthly AS (
  SELECT
    DATE_TRUNC('month', created_at)::DATE AS month,
    COUNT(*)::NUMBER AS total_checkouts,
    COUNT_IF(point_of_sale_id IS NOT NULL)::NUMBER AS checkouts_with_pos,
    COUNT(DISTINCT point_of_sale_id)::NUMBER AS distinct_pos_used,
    COUNT(DISTINCT clinic_id)::NUMBER AS distinct_clinics
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS
  WHERE discarded_at IS NULL
  GROUP BY 1
)
SELECT
  'procedure_checkouts_drift' AS section,
  month,
  total_checkouts,
  checkouts_with_pos,
  ROUND(100 * checkouts_with_pos / NULLIF(total_checkouts, 0), 2) AS pct_with_pos,
  distinct_pos_used,
  distinct_clinics
FROM monthly
ORDER BY month;

/* 3.2) BUDGET_CHECKOUTS: drift de preenchimento de point_of_sale_id */
WITH monthly AS (
  SELECT
    DATE_TRUNC('month', created_at)::DATE AS month,
    COUNT(*)::NUMBER AS total_checkouts,
    COUNT_IF(point_of_sale_id IS NOT NULL)::NUMBER AS checkouts_with_pos,
    COUNT(DISTINCT point_of_sale_id)::NUMBER AS distinct_pos_used,
    COUNT(DISTINCT clinic_id)::NUMBER AS distinct_clinics
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS
  GROUP BY 1
)
SELECT
  'budget_checkouts_drift' AS section,
  month,
  total_checkouts,
  checkouts_with_pos,
  ROUND(100 * checkouts_with_pos / NULLIF(total_checkouts, 0), 2) AS pct_with_pos,
  distinct_pos_used,
  distinct_clinics
FROM monthly
ORDER BY month;

/* 3.3) REMOTE_TRANSACTIONS: drift (sempre tem POS, mas verificar uso) */
WITH monthly AS (
  SELECT
    DATE_TRUNC('month', created_at)::DATE AS month,
    COUNT(*)::NUMBER AS total_transactions,
    COUNT_IF(point_of_sale_id IS NOT NULL)::NUMBER AS transactions_with_pos,
    COUNT(DISTINCT point_of_sale_id)::NUMBER AS distinct_pos_used,
    COUNT(DISTINCT clinic_id)::NUMBER AS distinct_clinics
  FROM CAPIM_DATA.DASH_PRODUCTION.REMOTE_TRANSACTIONS
  GROUP BY 1
)
SELECT
  'remote_transactions_drift' AS section,
  month,
  total_transactions,
  transactions_with_pos,
  ROUND(100 * transactions_with_pos / NULLIF(total_transactions, 0), 2) AS pct_with_pos,
  distinct_pos_used,
  distinct_clinics
FROM monthly
ORDER BY month;

/* 4) EFETOS: O que é criado a partir de point_of_sale_id */
/* 4.1) PROCEDURE_CHECKOUTS com POS -> FINANCIAL_REGISTRIES/FINANCIAL_OPERATIONS */
WITH base AS (
  SELECT
    pc.id AS checkout_id,
    pc.point_of_sale_id,
    pc.clinic_id,
    pc.created_at AS checkout_created_at,
    fr.id AS finreg_id,
    fo.id AS finop_id
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS pc
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
    ON pc.financial_registry_id = fr.id
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_OPERATIONS fo
    ON fr.id = fo.financial_registry_id
  WHERE pc.point_of_sale_id IS NOT NULL
    AND pc.discarded_at IS NULL
)
SELECT
  'procedure_checkouts_pos_effects' AS section,
  COUNT(*)::NUMBER AS checkouts_with_pos,
  COUNT_IF(finreg_id IS NOT NULL)::NUMBER AS with_finreg,
  COUNT_IF(finop_id IS NOT NULL)::NUMBER AS with_finop,
  ROUND(100 * COUNT_IF(finreg_id IS NOT NULL) / NULLIF(COUNT(*), 0), 2) AS pct_with_finreg,
  ROUND(100 * COUNT_IF(finop_id IS NOT NULL) / NULLIF(COUNT(*), 0), 2) AS pct_with_finop
FROM base;

/* 4.2) BUDGET_CHECKOUTS com POS -> FINANCIAL_REGISTRIES/FINANCIAL_OPERATIONS */
WITH base AS (
  SELECT
    bc.id AS checkout_id,
    bc.point_of_sale_id,
    bc.clinic_id,
    bc.created_at AS checkout_created_at,
    fr.id AS finreg_id,
    fo.id AS finop_id
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
    ON bc.financial_registry_id = fr.id
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_OPERATIONS fo
    ON fr.id = fo.financial_registry_id
  WHERE bc.point_of_sale_id IS NOT NULL
)
SELECT
  'budget_checkouts_pos_effects' AS section,
  COUNT(*)::NUMBER AS checkouts_with_pos,
  COUNT_IF(finreg_id IS NOT NULL)::NUMBER AS with_finreg,
  COUNT_IF(finop_id IS NOT NULL)::NUMBER AS with_finop,
  ROUND(100 * COUNT_IF(finreg_id IS NOT NULL) / NULLIF(COUNT(*), 0), 2) AS pct_with_finreg,
  ROUND(100 * COUNT_IF(finop_id IS NOT NULL) / NULLIF(COUNT(*), 0), 2) AS pct_with_finop
FROM base;

/* 5) ANÁLISE POR CLÍNICA: Uso de POS por clínica (top N) */
/* 5.1) Clínicas com mais uso de POS em PROCEDURE_CHECKOUTS */
WITH clinic_pos_usage AS (
  SELECT
    pc.clinic_id,
    COUNT(*)::NUMBER AS total_checkouts,
    COUNT_IF(pc.point_of_sale_id IS NOT NULL)::NUMBER AS checkouts_with_pos,
    COUNT(DISTINCT pc.point_of_sale_id)::NUMBER AS distinct_pos_used,
    MIN(pc.created_at) AS first_checkout_at,
    MAX(pc.created_at) AS last_checkout_at
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS pc
  WHERE pc.discarded_at IS NULL
  GROUP BY 1
)
SELECT
  'clinic_pos_usage_procedure_checkouts' AS section,
  clinic_id,
  total_checkouts,
  checkouts_with_pos,
  ROUND(100 * checkouts_with_pos / NULLIF(total_checkouts, 0), 2) AS pct_with_pos,
  distinct_pos_used,
  first_checkout_at,
  last_checkout_at
FROM clinic_pos_usage
WHERE checkouts_with_pos > 0
ORDER BY checkouts_with_pos DESC
LIMIT 50;

/* 5.2) Clínicas com mais uso de POS em BUDGET_CHECKOUTS */
WITH clinic_pos_usage AS (
  SELECT
    bc.clinic_id,
    COUNT(*)::NUMBER AS total_checkouts,
    COUNT_IF(bc.point_of_sale_id IS NOT NULL)::NUMBER AS checkouts_with_pos,
    COUNT(DISTINCT bc.point_of_sale_id)::NUMBER AS distinct_pos_used,
    MIN(bc.created_at) AS first_checkout_at,
    MAX(bc.created_at) AS last_checkout_at
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
  GROUP BY 1
)
SELECT
  'clinic_pos_usage_budget_checkouts' AS section,
  clinic_id,
  total_checkouts,
  checkouts_with_pos,
  ROUND(100 * checkouts_with_pos / NULLIF(total_checkouts, 0), 2) AS pct_with_pos,
  distinct_pos_used,
  first_checkout_at,
  last_checkout_at
FROM clinic_pos_usage
WHERE checkouts_with_pos > 0
ORDER BY checkouts_with_pos DESC
LIMIT 50;

/* 6) DRIFT POR CLÍNICA: Mudança de uso de POS ao longo do tempo (amostra) */
/* 6.1) Clínicas que pararam de usar POS em PROCEDURE_CHECKOUTS */
WITH clinic_monthly AS (
  SELECT
    pc.clinic_id,
    DATE_TRUNC('month', pc.created_at)::DATE AS month,
    COUNT(*)::NUMBER AS total_checkouts,
    COUNT_IF(pc.point_of_sale_id IS NOT NULL)::NUMBER AS checkouts_with_pos
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS pc
  WHERE pc.discarded_at IS NULL
  GROUP BY 1, 2
),
clinic_trends AS (
  SELECT
    clinic_id,
    MIN(month) AS first_month,
    MAX(month) AS last_month,
    MIN(IFF(checkouts_with_pos > 0, month, NULL)) AS first_pos_month,
    MAX(IFF(checkouts_with_pos > 0, month, NULL)) AS last_pos_month,
    SUM(total_checkouts)::NUMBER AS total_checkouts_all_time,
    SUM(checkouts_with_pos)::NUMBER AS total_checkouts_with_pos_all_time
  FROM clinic_monthly
  GROUP BY 1
)
SELECT
  'clinic_pos_drift_procedure_checkouts' AS section,
  clinic_id,
  first_month,
  last_month,
  first_pos_month,
  last_pos_month,
  total_checkouts_all_time,
  total_checkouts_with_pos_all_time,
  ROUND(100 * total_checkouts_with_pos_all_time / NULLIF(total_checkouts_all_time, 0), 2) AS pct_with_pos_all_time,
  CASE
    WHEN last_pos_month IS NOT NULL AND last_pos_month < last_month THEN 'stopped_using_pos'
    WHEN first_pos_month IS NULL THEN 'never_used_pos'
    WHEN first_pos_month = first_month AND last_pos_month = last_month THEN 'always_used_pos'
    ELSE 'mixed_usage'
  END AS usage_pattern
FROM clinic_trends
WHERE total_checkouts_all_time >= 10  -- Filtrar clínicas com volume mínimo
ORDER BY total_checkouts_all_time DESC
LIMIT 100;

/* 7) SOURCE: Distribuição de POS por source (origem do POS) */
SELECT
  'pos_by_source' AS section,
  pos.source,
  COUNT(*)::NUMBER AS pos_count,
  COUNT(DISTINCT pos.clinic_id)::NUMBER AS distinct_clinics,
  COUNT_IF(pos.discarded_at IS NULL)::NUMBER AS active_pos,
  MIN(pos.created_at) AS first_pos_created_at,
  MAX(pos.created_at) AS last_pos_created_at
FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
GROUP BY 1
ORDER BY pos_count DESC;

/* 8) MATCH QUALITY: Verificar integridade referencial */
/* 8.1) PROCEDURE_CHECKOUTS: POS que não existem em POINTS_OF_SALE */
WITH orphaned AS (
  SELECT
    pc.point_of_sale_id,
    COUNT(*)::NUMBER AS usage_count
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS pc
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
    ON pos.id = pc.point_of_sale_id
  WHERE pc.point_of_sale_id IS NOT NULL
    AND pos.id IS NULL
  GROUP BY 1
)
SELECT
  'orphaned_pos_procedure_checkouts' AS section,
  COUNT(*)::NUMBER AS orphaned_pos_ids,
  SUM(usage_count)::NUMBER AS total_orphaned_references
FROM orphaned;

/* 8.2) BUDGET_CHECKOUTS: POS que não existem em POINTS_OF_SALE */
WITH orphaned AS (
  SELECT
    bc.point_of_sale_id,
    COUNT(*)::NUMBER AS usage_count
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS bc
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
    ON pos.id = bc.point_of_sale_id
  WHERE bc.point_of_sale_id IS NOT NULL
    AND pos.id IS NULL
  GROUP BY 1
)
SELECT
  'orphaned_pos_budget_checkouts' AS section,
  COUNT(*)::NUMBER AS orphaned_pos_ids,
  SUM(usage_count)::NUMBER AS total_orphaned_references
FROM orphaned;

/* 9) PERÍODOS AMOSTRAIS: Comparação de uso de POS em períodos específicos */
/* 9.1) Comparação Q4 2024 vs Q4 2025 */
WITH periods AS (
  SELECT
    CASE
      WHEN DATE_TRUNC('quarter', pc.created_at)::DATE = '2024-10-01' THEN 'Q4_2024'
      WHEN DATE_TRUNC('quarter', pc.created_at)::DATE = '2025-10-01' THEN 'Q4_2025'
      ELSE NULL
    END AS period,
    COUNT(*)::NUMBER AS total_checkouts,
    COUNT_IF(pc.point_of_sale_id IS NOT NULL)::NUMBER AS checkouts_with_pos,
    COUNT(DISTINCT pc.clinic_id)::NUMBER AS distinct_clinics,
    COUNT(DISTINCT pc.point_of_sale_id)::NUMBER AS distinct_pos_used
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS pc
  WHERE pc.discarded_at IS NULL
    AND DATE_TRUNC('quarter', pc.created_at)::DATE IN ('2024-10-01', '2025-10-01')
  GROUP BY 1
)
SELECT
  'period_comparison_procedure_checkouts' AS section,
  period,
  total_checkouts,
  checkouts_with_pos,
  ROUND(100 * checkouts_with_pos / NULLIF(total_checkouts, 0), 2) AS pct_with_pos,
  distinct_clinics,
  distinct_pos_used
FROM periods
WHERE period IS NOT NULL
ORDER BY period;

/* 10) RESUMO EXECUTIVO: Estatísticas consolidadas */
SELECT
  'executive_summary' AS section,
  'total_pos' AS metric,
  COUNT(*)::NUMBER AS value
FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE

UNION ALL

SELECT
  'executive_summary' AS section,
  'active_pos' AS metric,
  COUNT_IF(discarded_at IS NULL)::NUMBER AS value
FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE

UNION ALL

SELECT
  'executive_summary' AS section,
  'clinics_with_pos' AS metric,
  COUNT(DISTINCT clinic_id)::NUMBER AS value
FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE
WHERE clinic_id IS NOT NULL

UNION ALL

SELECT
  'executive_summary' AS section,
  'procedure_checkouts_with_pos' AS metric,
  COUNT_IF(point_of_sale_id IS NOT NULL)::NUMBER AS value
FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURE_CHECKOUTS
WHERE discarded_at IS NULL

UNION ALL

SELECT
  'executive_summary' AS section,
  'budget_checkouts_with_pos' AS metric,
  COUNT_IF(point_of_sale_id IS NOT NULL)::NUMBER AS value
FROM CAPIM_DATA.DASH_PRODUCTION.BUDGET_CHECKOUTS

UNION ALL

SELECT
  'executive_summary' AS section,
  'remote_transactions_with_pos' AS metric,
  COUNT_IF(point_of_sale_id IS NOT NULL)::NUMBER AS value
FROM CAPIM_DATA.DASH_PRODUCTION.REMOTE_TRANSACTIONS;

-- END_EDA_POINT_OF_SALE_ID

-- BEGIN_EDA_BUDGET_PROCEDURES_DISTRIBUTION_COMPARISON
-- Comparação: distribuição de procedures por budget
-- (1) Budgets finished COM finreg (atual)
-- (2) Budgets finished SEM finreg
-- (3) Todos budgets finished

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
),

-- (1) Budgets finished COM finreg
budgets_with_finreg AS (
  SELECT DISTINCT
    fr.budget_id,
    IFF(TYPEOF(b.metadata:procedures) = 'ARRAY', ARRAY_SIZE(b.metadata:procedures), NULL) AS procedures_cnt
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
),

-- (2) Budgets finished SEM finreg (no período)
budgets_without_finreg AS (
  SELECT
    b.id AS budget_id,
    IFF(TYPEOF(b.metadata:procedures) = 'ARRAY', ARRAY_SIZE(b.metadata:procedures), NULL) AS procedures_cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  CROSS JOIN params p
  WHERE b.status = 'finished'
    AND b.discarded_at IS NULL
    AND NOT EXISTS (
      SELECT 1
      FROM CAPIM_DATA.DASH_PRODUCTION.FINANCIAL_REGISTRIES fr
      WHERE fr.budget_id = b.id
        AND fr.created_at >= p.start_month
        AND fr.source = p.budget_source
        AND fr.kind = p.kind
    )
),

-- (3) Todos budgets finished
all_finished_budgets AS (
  SELECT
    b.id AS budget_id,
    IFF(TYPEOF(b.metadata:procedures) = 'ARRAY', ARRAY_SIZE(b.metadata:procedures), NULL) AS procedures_cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  CROSS JOIN params p
  WHERE b.status = 'finished'
    AND b.discarded_at IS NULL
    AND b.created_at >= p.start_month  -- Budget criado no período
)

SELECT
  'with_finreg' AS cohort,
  procedures_cnt,
  COUNT(*)::NUMBER AS budgets,
  APPROX_PERCENTILE(procedures_cnt, 0.25) AS p25,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50,
  APPROX_PERCENTILE(procedures_cnt, 0.75) AS p75,
  APPROX_PERCENTILE(procedures_cnt, 0.90) AS p90
FROM budgets_with_finreg
GROUP BY 1, 2

UNION ALL

SELECT
  'without_finreg' AS cohort,
  procedures_cnt,
  COUNT(*)::NUMBER AS budgets,
  APPROX_PERCENTILE(procedures_cnt, 0.25) AS p25,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50,
  APPROX_PERCENTILE(procedures_cnt, 0.75) AS p75,
  APPROX_PERCENTILE(procedures_cnt, 0.90) AS p90
FROM budgets_without_finreg
GROUP BY 1, 2

UNION ALL

SELECT
  'all_finished' AS cohort,
  procedures_cnt,
  COUNT(*)::NUMBER AS budgets,
  APPROX_PERCENTILE(procedures_cnt, 0.25) AS p25,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50,
  APPROX_PERCENTILE(procedures_cnt, 0.75) AS p75,
  APPROX_PERCENTILE(procedures_cnt, 0.90) AS p90
FROM all_finished_budgets
GROUP BY 1, 2

ORDER BY cohort, procedures_cnt;

-- Resumo agregado por cohort
SELECT
  'with_finreg' AS cohort,
  COUNT(*)::NUMBER AS total_budgets,
  COUNT_IF(procedures_cnt IS NOT NULL)::NUMBER AS budgets_with_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.25) AS p25,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50,
  APPROX_PERCENTILE(procedures_cnt, 0.75) AS p75,
  APPROX_PERCENTILE(procedures_cnt, 0.90) AS p90
FROM budgets_with_finreg

UNION ALL

SELECT
  'without_finreg' AS cohort,
  COUNT(*)::NUMBER AS total_budgets,
  COUNT_IF(procedures_cnt IS NOT NULL)::NUMBER AS budgets_with_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.25) AS p25,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50,
  APPROX_PERCENTILE(procedures_cnt, 0.75) AS p75,
  APPROX_PERCENTILE(procedures_cnt, 0.90) AS p90
FROM budgets_without_finreg

UNION ALL

SELECT
  'all_finished' AS cohort,
  COUNT(*)::NUMBER AS total_budgets,
  COUNT_IF(procedures_cnt IS NOT NULL)::NUMBER AS budgets_with_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.25) AS p25,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50,
  APPROX_PERCENTILE(procedures_cnt, 0.75) AS p75,
  APPROX_PERCENTILE(procedures_cnt, 0.90) AS p90
FROM all_finished_budgets

ORDER BY cohort;

-- END_EDA_BUDGET_PROCEDURES_DISTRIBUTION_COMPARISON

-- BEGIN_EDA_BUDGETS_FINISHED_WITHOUT_FINREG_PATTERNS
-- Investigação: padrões históricos de budgets finished sem finreg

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
),

-- Budgets finished SEM finreg no período
budgets_without_finreg AS (
  SELECT
    b.id AS budget_id,
    DATE_TRUNC('month', b.created_at)::DATE AS created_month,
    DATE_TRUNC('month', b.finished_at)::DATE AS finished_month,
    b.total_amount,
    b.clinic_id,
    IFF(TYPEOF(b.metadata:procedures) = 'ARRAY', ARRAY_SIZE(b.metadata:procedures), NULL) AS procedures_cnt,
    b.discarded_at IS NOT NULL AS is_discarded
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

-- 1) Distribuição temporal (por mês de criação e finalização)
SELECT
  'temporal_created' AS analysis_type,
  created_month AS month,
  COUNT(*)::NUMBER AS budgets_count,
  COUNT(DISTINCT clinic_id)::NUMBER AS distinct_clinics,
  APPROX_PERCENTILE(total_amount / 100.0, 0.50) AS p50_amount_reais,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50_procedures
FROM budgets_without_finreg
WHERE created_month IS NOT NULL
GROUP BY 1, 2
ORDER BY month

UNION ALL

SELECT
  'temporal_finished' AS analysis_type,
  finished_month AS month,
  COUNT(*)::NUMBER AS budgets_count,
  COUNT(DISTINCT clinic_id)::NUMBER AS distinct_clinics,
  APPROX_PERCENTILE(total_amount / 100.0, 0.50) AS p50_amount_reais,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50_procedures
FROM budgets_without_finreg
WHERE finished_month IS NOT NULL
GROUP BY 1, 2
ORDER BY month;

-- 2) Comparação: budgets sem finreg vs com finreg (por mês de criação)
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
),

budgets_with_finreg_monthly AS (
  SELECT
    DATE_TRUNC('month', b.created_at)::DATE AS created_month,
    COUNT(*)::NUMBER AS budgets_count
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
  GROUP BY 1
),

budgets_without_finreg_monthly AS (
  SELECT
    DATE_TRUNC('month', b.created_at)::DATE AS created_month,
    COUNT(*)::NUMBER AS budgets_count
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
  GROUP BY 1
)

SELECT
  COALESCE(w.month, wo.month) AS created_month,
  COALESCE(w.budgets_count, 0) AS with_finreg,
  COALESCE(wo.budgets_count, 0) AS without_finreg,
  COALESCE(wo.budgets_count, 0)::FLOAT / NULLIF(COALESCE(w.budgets_count, 0) + COALESCE(wo.budgets_count, 0), 0) * 100.0 AS pct_without_finreg
FROM (
  SELECT created_month AS month, budgets_count
  FROM budgets_with_finreg_monthly
) w
FULL OUTER JOIN (
  SELECT created_month AS month, budgets_count
  FROM budgets_without_finreg_monthly
) wo
  ON w.month = wo.month
ORDER BY created_month;

-- 3) Características dos budgets sem finreg (total_amount, procedures, clinic)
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
),

budgets_without_finreg AS (
  SELECT
    b.id AS budget_id,
    b.total_amount / 100.0 AS amount_reais,
    IFF(TYPEOF(b.metadata:procedures) = 'ARRAY', ARRAY_SIZE(b.metadata:procedures), NULL) AS procedures_cnt,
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
  'characteristics' AS analysis_type,
  COUNT(*)::NUMBER AS total_budgets,
  COUNT(DISTINCT clinic_id)::NUMBER AS distinct_clinics,
  APPROX_PERCENTILE(amount_reais, 0.25) AS p25_amount_reais,
  APPROX_PERCENTILE(amount_reais, 0.50) AS p50_amount_reais,
  APPROX_PERCENTILE(amount_reais, 0.75) AS p75_amount_reais,
  APPROX_PERCENTILE(amount_reais, 0.90) AS p90_amount_reais,
  APPROX_PERCENTILE(procedures_cnt, 0.25) AS p25_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.50) AS p50_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.75) AS p75_procedures,
  APPROX_PERCENTILE(procedures_cnt, 0.90) AS p90_procedures,
  COUNT_IF(amount_reais = 0 OR amount_reais IS NULL)::NUMBER AS zero_amount_count,
  COUNT_IF(procedures_cnt IS NULL OR procedures_cnt = 0)::NUMBER AS zero_procedures_count
FROM budgets_without_finreg;

-- 4) Concentração por clinic (top clinics com mais budgets sem finreg)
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
),

budgets_without_finreg AS (
  SELECT
    b.id AS budget_id,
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
  clinic_id,
  COUNT(*)::NUMBER AS budgets_without_finreg_count
FROM budgets_without_finreg
GROUP BY 1
ORDER BY 2 DESC
LIMIT 20;

-- END_EDA_BUDGETS_FINISHED_WITHOUT_FINREG_PATTERNS

/* ========================================================================== */
/* ===== EDA: budgets NAO aprovados -> TIME_SLOTS apos criacao do budget ===== */
/* ========================================================================== */
-- BEGIN_EDA_BUDGETS_NONAPPROVED_TO_TIME_SLOTS
/* Objetivo:
   - Verificar se pacientes de budgets NAO aprovados possuem agenda criada
     apos a criacao do budget (time_slots).
   - Usar TIME_SLOTS como entidade principal (regra).
   - Segmentar importado vs natural (regra TIME_SLOTS.md).
*/

/* 1) Flag de importação (heurística simplificada; ver TIME_SLOTS.md) */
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
    t.start_date,
    t.event_kind,
    t.status,
    t.created_by,
    IFF(
      (
        (t.start_date IS NOT NULL AND DATEDIFF('day', t.created_at, t.start_date) < -365)
        OR
        (COUNT(*) OVER (PARTITION BY t.clinic_id, DATE_TRUNC('day', t.created_at)::DATE) > 100)
      ),
      TRUE,
      FALSE
    ) AS is_imported
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  CROSS JOIN params p
  WHERE t.created_at IS NOT NULL
    AND t.event_kind = 'appointment'
    AND t.created_at >= p.start_month
),
budgets_non_approved AS (
  SELECT
    b.id AS budget_id,
    b.clinic_id,
    b.patient_id,
    b.created_at AS budget_created_at,
    COALESCE(b.metadata:checkouts[0].payment_method::STRING, 'NULL') AS payment_method
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  CROSS JOIN params p
  WHERE b.discarded_at IS NULL
    AND b.status != 'finished'
    AND b.patient_id IS NOT NULL
    AND b.created_at IS NOT NULL
    AND b.created_at >= p.start_month
),
time_slots_after_budget AS (
  SELECT
    b.budget_id,
    b.clinic_id,
    b.patient_id,
    b.payment_method,
    b.budget_created_at,
    t.is_imported,
    COUNT(DISTINCT t.time_slot_id) AS time_slots_cnt,
    MIN(t.created_at) AS first_time_slot_created_at,
    DATEDIFF('day', b.budget_created_at, MIN(t.created_at)) AS days_to_first_time_slot
  FROM budgets_non_approved b
  LEFT JOIN time_slots_flagged t
    ON t.patient_id = b.patient_id
    AND t.clinic_id = b.clinic_id
    AND t.created_at > b.budget_created_at
  GROUP BY 1,2,3,4,5,6
)
SELECT
  CASE
    WHEN time_slots_cnt = 0 THEN 'no_time_slot'
    WHEN is_imported = TRUE THEN 'imported'
    ELSE 'natural'
  END AS time_slot_origin,
  COALESCE(payment_method, 'NULL') AS payment_method,
  COUNT(DISTINCT budget_id)::NUMBER AS budgets,
  COUNT_IF(time_slots_cnt > 0)::NUMBER AS budgets_with_time_slots_after,
  ROUND(100 * COUNT_IF(time_slots_cnt > 0) / NULLIF(COUNT(*), 0), 2) AS pct_with_time_slots_after,
  APPROX_PERCENTILE(time_slots_cnt, 0.50) AS p50_time_slots_after,
  APPROX_PERCENTILE(time_slots_cnt, 0.90) AS p90_time_slots_after,
  APPROX_PERCENTILE(days_to_first_time_slot, 0.50) AS p50_days_to_first,
  APPROX_PERCENTILE(days_to_first_time_slot, 0.90) AS p90_days_to_first
FROM time_slots_after_budget
GROUP BY 1, 2
ORDER BY time_slot_origin, budgets DESC;

/* 2) Visao geral (sem payment_method) */
SELECT
  CASE
    WHEN time_slots_cnt = 0 THEN 'no_time_slot'
    WHEN is_imported = TRUE THEN 'imported'
    ELSE 'natural'
  END AS time_slot_origin,
  COUNT(DISTINCT budget_id)::NUMBER AS budgets,
  COUNT_IF(time_slots_cnt > 0)::NUMBER AS budgets_with_time_slots_after,
  ROUND(100 * COUNT_IF(time_slots_cnt > 0) / NULLIF(COUNT(*), 0), 2) AS pct_with_time_slots_after,
  APPROX_PERCENTILE(time_slots_cnt, 0.50) AS p50_time_slots_after,
  APPROX_PERCENTILE(time_slots_cnt, 0.90) AS p90_time_slots_after,
  APPROX_PERCENTILE(days_to_first_time_slot, 0.50) AS p50_days_to_first,
  APPROX_PERCENTILE(days_to_first_time_slot, 0.90) AS p90_days_to_first
FROM time_slots_after_budget
GROUP BY 1
ORDER BY time_slot_origin;

-- END_EDA_BUDGETS_NONAPPROVED_TO_TIME_SLOTS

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

/* ========================================================================== */
/* ===== PLANO EXECUTÁVEL (Snowflake-first): estudo temporal de LEADS (v1) ==== */
/* ========================================================================== */
-- BEGIN_EDA_LEADS_STUDY_V1
/*
Objetivo:
  - Definir um dataset auditável (1 linha por clinic_id + patient_id) com os marcos:
      (A) paciente criado (captação)
      (B) 1º agendamento "natural" (time_slot appointment não importado)
      (C) 1º procedure após o lead
      (D) 1º budget criado e 1º budget finished após o lead
  - Medir volume e conversões mês-a-mês.

Guardrails mandatórios:
  - TIME_SLOTS: filtrar `event_kind='appointment'` e segmentar importado vs natural.
  - Importado (canônico): spikes por clínica em created_day usando mediana + MAD (robust_z).
  - Timestamps: normalizar para America/Sao_Paulo via `dateadd('hour', -3, ...)` (padrão dos mirrors).
*/

/* 0) PARÂMETROS (ajuste aqui a janela do estudo) */
WITH params AS (
  SELECT
    '2023-01-01'::DATE AS start_date,
    DATE_TRUNC('day', CURRENT_DATE())::DATE AS asof_date,
    30::NUMBER AS conv_days_30,
    60::NUMBER AS conv_days_60,
    90::NUMBER AS conv_days_90
),

/* 1) TIME_SLOTS base (somente appointment; normalizado em -3h) */
time_slots_base AS (
  SELECT
    t.id AS time_slot_id,
    t.clinic_id,
    t.patient_id,
    DATEADD('hour', -3, t.created_at) AS time_slot_created_at,
    DATEADD('hour', -3, t.start_date) AS time_slot_start_at,
    DATE_TRUNC('day', DATEADD('hour', -3, t.created_at))::DATE AS created_day,
    t.status,
    t.created_by,
    t.attended,
    /* gap created_at → start_date (sinal de importação; em dias) */
    IFF(
      t.start_date IS NOT NULL AND t.created_at IS NOT NULL,
      DATEDIFF('day', t.created_at, t.start_date),
      NULL
    ) AS days_created_to_start
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  CROSS JOIN params p
  WHERE t.created_at IS NOT NULL
    AND t.clinic_id IS NOT NULL
    AND t.patient_id IS NOT NULL
    AND t.discarded_at IS NULL
    AND t.event_kind = 'appointment'
    AND DATE_TRUNC('day', DATEADD('hour', -3, t.created_at))::DATE >= p.start_date
    AND DATE_TRUNC('day', DATEADD('hour', -3, t.created_at))::DATE < p.asof_date
),

/* 2) Detecção canônica de spikes (importação em massa) por clinic_id × created_day */
daily AS (
  SELECT
    clinic_id,
    created_day,
    COUNT(*)::NUMBER AS cnt,
    COUNT(DISTINCT patient_id)::NUMBER AS patients,
    DIV0(COUNT_IF(status = 'confirmed'), COUNT(*)) AS share_confirmed,
    DIV0(COUNT_IF(status = 'pending'), COUNT(*)) AS share_pending,
    DIV0(COUNT_IF(status = 'canceled'), COUNT(*)) AS share_canceled,
    DIV0(COUNT_IF(created_by = 'patient'), COUNT(*)) AS share_created_by_patient,
    DIV0(COUNT_IF(created_by = 'dentist'), COUNT(*)) AS share_created_by_dentist,
    DIV0(COUNT_IF(attended IS NOT NULL), COUNT(*)) AS share_attended_marked,
    MIN(time_slot_start_at) AS min_start_at,
    MAX(time_slot_start_at) AS max_start_at,
    APPROX_PERCENTILE(days_created_to_start, 0.50)::FLOAT AS days_created_to_start_p50,
    APPROX_PERCENTILE(days_created_to_start, 0.10)::FLOAT AS days_created_to_start_p10,
    APPROX_PERCENTILE(days_created_to_start, 0.90)::FLOAT AS days_created_to_start_p90
  FROM time_slots_base
  GROUP BY 1,2
),
clinic_baseline AS (
  SELECT
    clinic_id,
    APPROX_PERCENTILE(cnt, 0.50)::FLOAT AS median_cnt
  FROM daily
  GROUP BY 1
),
clinic_mad AS (
  SELECT
    d.clinic_id,
    APPROX_PERCENTILE(ABS(d.cnt - b.median_cnt), 0.50)::FLOAT AS mad_cnt
  FROM daily d
  JOIN clinic_baseline b
    ON b.clinic_id = d.clinic_id
  GROUP BY 1
),
scored AS (
  SELECT
    d.*,
    b.median_cnt,
    m.mad_cnt,
    IFF(m.mad_cnt > 0, 0.6745 * (d.cnt - b.median_cnt) / m.mad_cnt, NULL) AS robust_z,
    d.cnt / GREATEST(b.median_cnt, 1) AS ratio_to_baseline
  FROM daily d
  JOIN clinic_baseline b
    ON b.clinic_id = d.clinic_id
  JOIN clinic_mad m
    ON m.clinic_id = d.clinic_id
),
import_spikes AS (
  SELECT
    clinic_id,
    created_day
  FROM scored
  WHERE cnt >= 50
    AND (
      (robust_z IS NOT NULL AND robust_z >= 10)
      OR ratio_to_baseline >= 20
    )
),

/* 3) TIME_SLOTS com flag canônica is_imported */
time_slots_flagged AS (
  SELECT
    t.*,
    IFF(s.created_day IS NOT NULL, TRUE, FALSE) AS is_imported
  FROM time_slots_base t
  LEFT JOIN import_spikes s
    ON s.clinic_id = t.clinic_id
   AND s.created_day = t.created_day
),

/* 4) LEAD = 1º appointment NATURAL (não importado) por clinic_id + patient_id */
first_natural_appointment AS (
  SELECT
    clinic_id,
    patient_id,
    MIN(time_slot_created_at) AS lead_created_at,
    /* útil para análises de “consumo real” (visita) vs “momento do agendamento” */
    MIN(
      IFF(
        time_slot_start_at IS NOT NULL
        AND time_slot_start_at >= '2015-01-01'::TIMESTAMP_NTZ
        AND time_slot_start_at < DATEADD('year', 5, CURRENT_DATE()),
        time_slot_start_at,
        NULL
      )
    ) AS first_appointment_start_at
  FROM time_slots_flagged
  WHERE is_imported = FALSE
  GROUP BY 1,2
),

/* 5) PACIENTE (captação) */
patients AS (
  SELECT
    p.id AS patient_id,
    p.clinic_id,
    DATEADD('hour', -3, p.created_at) AS patient_created_at,
    p.creation_source AS patient_creation_source_raw,
    CASE
      WHEN p.creation_source IS NULL THEN 'unknown'
      WHEN p.creation_source = 'csv_upload' THEN 'import'
      WHEN p.creation_source IN ('calendar', 'artificial_intelligence') THEN 'auto'
      WHEN p.creation_source IN (
        'patients_module',
        'home',
        'tutorial',
        'self_appointment_link',
        'calculator',
        'documents',
        'financial_control'
      ) THEN 'organic'
      ELSE 'other'
    END AS patient_creation_source_kind,
    CASE
      WHEN p.creation_source IN ('calendar', 'self_appointment_link') THEN 'agenda'
      WHEN p.creation_source = 'csv_upload' THEN 'import'
      WHEN p.creation_source IN ('patients_module', 'home') THEN 'patients_module'
      WHEN p.creation_source = 'artificial_intelligence' THEN 'ai'
      WHEN p.creation_source IS NULL THEN 'unknown'
      ELSE 'other'
    END AS patient_creation_channel
  FROM CAPIM_DATA.DASH_PRODUCTION.PATIENTS p
  CROSS JOIN params par
  WHERE p.id IS NOT NULL
    AND p.clinic_id IS NOT NULL
    AND p.discarded_at IS NULL
    AND DATE_TRUNC('day', DATEADD('hour', -3, p.created_at))::DATE >= par.start_date
    AND DATE_TRUNC('day', DATEADD('hour', -3, p.created_at))::DATE < par.asof_date
),

/* 6) PROCEDURES (desfecho: 1º procedimento após lead) */
procedures AS (
  SELECT
    pr.id AS procedure_id,
    pr.clinic_id,
    pr.patient_id,
    DATEADD('hour', -3, pr.created_at) AS procedure_created_at
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURES pr
  CROSS JOIN params par
  WHERE pr.discarded_at IS NULL
    AND pr.clinic_id IS NOT NULL
    AND pr.patient_id IS NOT NULL
    AND pr.created_at IS NOT NULL
    AND DATE_TRUNC('day', DATEADD('hour', -3, pr.created_at))::DATE >= par.start_date
    AND DATE_TRUNC('day', DATEADD('hour', -3, pr.created_at))::DATE < par.asof_date
),

/* 7) BUDGETS (desfecho: 1º budget criado e 1º budget finished após lead) */
budgets AS (
  SELECT
    b.id AS budget_id,
    b.clinic_id,
    b.patient_id,
    DATEADD('hour', -3, b.created_at) AS budget_created_at,
    /* BUDGETS não tem finished_at; proxy v1: updated_at no momento em que status='finished' */
    IFF(
      b.status = 'finished' AND b.updated_at IS NOT NULL,
      DATEADD('hour', -3, b.updated_at),
      NULL
    ) AS budget_finished_at,
    b.status AS budget_status
  FROM CAPIM_DATA.DASH_PRODUCTION.BUDGETS b
  CROSS JOIN params par
  WHERE b.discarded_at IS NULL
    AND b.clinic_id IS NOT NULL
    AND b.patient_id IS NOT NULL
    AND b.created_at IS NOT NULL
    AND DATE_TRUNC('day', DATEADD('hour', -3, b.created_at))::DATE >= par.start_date
    AND DATE_TRUNC('day', DATEADD('hour', -3, b.created_at))::DATE < par.asof_date
),

/* 8) Dataset final (1 linha por clinic_id + patient_id) */
lead_base AS (
  SELECT
    l.clinic_id,
    l.patient_id,
    p.patient_created_at,
    p.patient_creation_source_kind,
    p.patient_creation_channel,
    l.lead_created_at,
    l.first_appointment_start_at,
    /* intervalos úteis */
    DATEDIFF('day', p.patient_created_at, l.lead_created_at) AS days_patient_create_to_lead
  FROM first_natural_appointment l
  LEFT JOIN patients p
    ON p.clinic_id = l.clinic_id
   AND p.patient_id = l.patient_id
),
lead_outcomes AS (
  SELECT
    lb.*,
    /* 1º procedure após lead */
    MIN(IFF(pr.procedure_created_at >= lb.lead_created_at, pr.procedure_created_at, NULL)) AS first_procedure_at,
    /* 1º budget criado após lead */
    MIN(IFF(b.budget_created_at >= lb.lead_created_at, b.budget_created_at, NULL)) AS first_budget_created_at,
    /* 1º budget finished após lead */
    MIN(IFF(b.budget_finished_at >= lb.lead_created_at, b.budget_finished_at, NULL)) AS first_budget_finished_at
  FROM lead_base lb
  LEFT JOIN procedures pr
    ON pr.clinic_id = lb.clinic_id
   AND pr.patient_id = lb.patient_id
  LEFT JOIN budgets b
    ON b.clinic_id = lb.clinic_id
   AND b.patient_id = lb.patient_id
  GROUP BY
    lb.clinic_id,
    lb.patient_id,
    lb.patient_created_at,
    lb.patient_creation_source_kind,
    lb.patient_creation_channel,
    lb.lead_created_at,
    lb.first_appointment_start_at,
    lb.days_patient_create_to_lead
),
lead_features AS (
  SELECT
    o.*,
    DATE_TRUNC('month', o.lead_created_at)::DATE AS lead_month,
    IFF(o.first_procedure_at IS NOT NULL, 1, 0) AS has_procedure,
    IFF(o.first_budget_created_at IS NOT NULL, 1, 0) AS has_budget,
    IFF(o.first_budget_finished_at IS NOT NULL, 1, 0) AS has_finished_budget,
    /* conversões em janelas (dias) a partir do lead_created_at */
    IFF(o.first_procedure_at <= DATEADD('day', (SELECT conv_days_30 FROM params), o.lead_created_at), 1, 0) AS proc_conv_30d,
    IFF(o.first_procedure_at <= DATEADD('day', (SELECT conv_days_60 FROM params), o.lead_created_at), 1, 0) AS proc_conv_60d,
    IFF(o.first_procedure_at <= DATEADD('day', (SELECT conv_days_90 FROM params), o.lead_created_at), 1, 0) AS proc_conv_90d,
    IFF(o.first_budget_created_at <= DATEADD('day', (SELECT conv_days_30 FROM params), o.lead_created_at), 1, 0) AS budget_conv_30d,
    IFF(o.first_budget_created_at <= DATEADD('day', (SELECT conv_days_60 FROM params), o.lead_created_at), 1, 0) AS budget_conv_60d,
    IFF(o.first_budget_created_at <= DATEADD('day', (SELECT conv_days_90 FROM params), o.lead_created_at), 1, 0) AS budget_conv_90d,
    IFF(o.first_budget_finished_at <= DATEADD('day', (SELECT conv_days_30 FROM params), o.lead_created_at), 1, 0) AS finished_budget_conv_30d,
    IFF(o.first_budget_finished_at <= DATEADD('day', (SELECT conv_days_60 FROM params), o.lead_created_at), 1, 0) AS finished_budget_conv_60d,
    IFF(o.first_budget_finished_at <= DATEADD('day', (SELECT conv_days_90 FROM params), o.lead_created_at), 1, 0) AS finished_budget_conv_90d
  FROM lead_outcomes o
)

/* 9) Saída única (filtre por section):
   - section='sample': amostra de leads (debug)
   - section='monthly': métricas mensais (volume + conversões)
*/
SELECT
  'sample'::TEXT AS section,
  lead_month,
  NULL::NUMBER AS leads,
  NULL::NUMBER AS clinics,
  NULL::NUMBER AS leads_patient_created_via_agenda,
  NULL::FLOAT AS pct_patient_created_via_agenda,
  NULL::FLOAT AS pct_proc_conv_30d,
  NULL::FLOAT AS pct_proc_conv_60d,
  NULL::FLOAT AS pct_proc_conv_90d,
  NULL::FLOAT AS pct_budget_conv_30d,
  NULL::FLOAT AS pct_budget_conv_60d,
  NULL::FLOAT AS pct_budget_conv_90d,
  NULL::FLOAT AS pct_finished_budget_conv_30d,
  NULL::FLOAT AS pct_finished_budget_conv_60d,
  NULL::FLOAT AS pct_finished_budget_conv_90d,
  clinic_id,
  patient_id,
  patient_created_at,
  patient_creation_source_kind,
  patient_creation_channel,
  lead_created_at,
  first_appointment_start_at,
  first_procedure_at,
  first_budget_created_at,
  first_budget_finished_at,
  days_patient_create_to_lead,
  proc_conv_30d,
  proc_conv_60d,
  proc_conv_90d,
  budget_conv_30d,
  budget_conv_60d,
  budget_conv_90d,
  finished_budget_conv_30d,
  finished_budget_conv_60d,
  finished_budget_conv_90d
FROM lead_features
QUALIFY ROW_NUMBER() OVER (ORDER BY lead_created_at DESC) <= 50

UNION ALL

SELECT
  'monthly'::TEXT AS section,
  lead_month,
  COUNT(*)::NUMBER AS leads,
  COUNT(DISTINCT clinic_id)::NUMBER AS clinics,
  /* mix de canal de criação do paciente (proxy de captação) */
  COUNT_IF(patient_creation_channel = 'agenda')::NUMBER AS leads_patient_created_via_agenda,
  ROUND(100 * COUNT_IF(patient_creation_channel = 'agenda') / NULLIF(COUNT(*),0), 2) AS pct_patient_created_via_agenda,
  /* conversões */
  ROUND(100 * AVG(proc_conv_30d), 2) AS pct_proc_conv_30d,
  ROUND(100 * AVG(proc_conv_60d), 2) AS pct_proc_conv_60d,
  ROUND(100 * AVG(proc_conv_90d), 2) AS pct_proc_conv_90d,
  ROUND(100 * AVG(budget_conv_30d), 2) AS pct_budget_conv_30d,
  ROUND(100 * AVG(budget_conv_60d), 2) AS pct_budget_conv_60d,
  ROUND(100 * AVG(budget_conv_90d), 2) AS pct_budget_conv_90d,
  ROUND(100 * AVG(finished_budget_conv_30d), 2) AS pct_finished_budget_conv_30d,
  ROUND(100 * AVG(finished_budget_conv_60d), 2) AS pct_finished_budget_conv_60d,
  ROUND(100 * AVG(finished_budget_conv_90d), 2) AS pct_finished_budget_conv_90d,
  NULL::NUMBER AS clinic_id,
  NULL::NUMBER AS patient_id,
  NULL::TIMESTAMP_NTZ AS patient_created_at,
  NULL::TEXT AS patient_creation_source_kind,
  NULL::TEXT AS patient_creation_channel,
  NULL::TIMESTAMP_NTZ AS lead_created_at,
  NULL::TIMESTAMP_NTZ AS first_appointment_start_at,
  NULL::TIMESTAMP_NTZ AS first_procedure_at,
  NULL::TIMESTAMP_NTZ AS first_budget_created_at,
  NULL::TIMESTAMP_NTZ AS first_budget_finished_at,
  NULL::NUMBER AS days_patient_create_to_lead,
  NULL::NUMBER AS proc_conv_30d,
  NULL::NUMBER AS proc_conv_60d,
  NULL::NUMBER AS proc_conv_90d,
  NULL::NUMBER AS budget_conv_30d,
  NULL::NUMBER AS budget_conv_60d,
  NULL::NUMBER AS budget_conv_90d,
  NULL::NUMBER AS finished_budget_conv_30d,
  NULL::NUMBER AS finished_budget_conv_60d,
  NULL::NUMBER AS finished_budget_conv_90d
FROM lead_features
GROUP BY 2
ORDER BY section, lead_month;

-- END_EDA_LEADS_STUDY_V1

/* ========================================================================== */
/* ===== LEADS (v2): paciente criado -> 1º appointment NATURAL (7/14/30d) ==== */
/* ========================================================================== */
-- BEGIN_EDA_LEADS_STUDY_V2_PATIENT_CREATED_TO_APPOINTMENT
/*
Objetivo:
  - Medir “captação pura”: paciente criado na clínica e a conversão para
    1º time_slot appointment NATURAL (não importado) em 7/14/30 dias.

Notas:
  - Esta v2 captura casos em que o paciente é criado, mas ainda não há agenda
    (proxy de “proposta/cadastro” que não vira consulta).
  - Mantém o guardrail canônico de importação (spikes) baseado em TIME_SLOTS.
*/

WITH params AS (
  SELECT
    '2023-01-01'::DATE AS start_date,
    DATE_TRUNC('day', CURRENT_DATE())::DATE AS asof_date,
    7::NUMBER AS conv_days_7,
    14::NUMBER AS conv_days_14,
    30::NUMBER AS conv_days_30
),

/* TIME_SLOTS base (appointment; -3h) */
time_slots_base AS (
  SELECT
    t.id AS time_slot_id,
    t.clinic_id,
    t.patient_id,
    DATEADD('hour', -3, t.created_at) AS time_slot_created_at,
    DATE_TRUNC('day', DATEADD('hour', -3, t.created_at))::DATE AS created_day,
    t.status,
    t.created_by,
    t.attended,
    IFF(
      t.start_date IS NOT NULL AND t.created_at IS NOT NULL,
      DATEDIFF('day', t.created_at, t.start_date),
      NULL
    ) AS days_created_to_start
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  CROSS JOIN params p
  WHERE t.created_at IS NOT NULL
    AND t.clinic_id IS NOT NULL
    AND t.patient_id IS NOT NULL
    AND t.discarded_at IS NULL
    AND t.event_kind = 'appointment'
    AND DATE_TRUNC('day', DATEADD('hour', -3, t.created_at))::DATE >= p.start_date
    AND DATE_TRUNC('day', DATEADD('hour', -3, t.created_at))::DATE < p.asof_date
),

/* Spikes canônicos (mediana + MAD) */
daily AS (
  SELECT
    clinic_id,
    created_day,
    COUNT(*)::NUMBER AS cnt
  FROM time_slots_base
  GROUP BY 1,2
),
clinic_baseline AS (
  SELECT clinic_id, APPROX_PERCENTILE(cnt, 0.50)::FLOAT AS median_cnt
  FROM daily
  GROUP BY 1
),
clinic_mad AS (
  SELECT
    d.clinic_id,
    APPROX_PERCENTILE(ABS(d.cnt - b.median_cnt), 0.50)::FLOAT AS mad_cnt
  FROM daily d
  JOIN clinic_baseline b
    ON b.clinic_id = d.clinic_id
  GROUP BY 1
),
scored AS (
  SELECT
    d.clinic_id,
    d.created_day,
    d.cnt,
    b.median_cnt,
    m.mad_cnt,
    IFF(m.mad_cnt > 0, 0.6745 * (d.cnt - b.median_cnt) / m.mad_cnt, NULL) AS robust_z,
    d.cnt / GREATEST(b.median_cnt, 1) AS ratio_to_baseline
  FROM daily d
  JOIN clinic_baseline b
    ON b.clinic_id = d.clinic_id
  JOIN clinic_mad m
    ON m.clinic_id = d.clinic_id
),
import_spikes AS (
  SELECT clinic_id, created_day
  FROM scored
  WHERE cnt >= 50
    AND ((robust_z IS NOT NULL AND robust_z >= 10) OR ratio_to_baseline >= 20)
),
time_slots_flagged AS (
  SELECT
    t.*,
    IFF(s.created_day IS NOT NULL, TRUE, FALSE) AS is_imported
  FROM time_slots_base t
  LEFT JOIN import_spikes s
    ON s.clinic_id = t.clinic_id
   AND s.created_day = t.created_day
),

/* Pacientes criados (captação) */
patients AS (
  SELECT
    p.id AS patient_id,
    p.clinic_id,
    DATEADD('hour', -3, p.created_at) AS patient_created_at,
    DATE_TRUNC('month', DATEADD('hour', -3, p.created_at))::DATE AS patient_created_month,
    CASE
      WHEN p.creation_source IS NULL THEN 'unknown'
      WHEN p.creation_source = 'csv_upload' THEN 'import'
      WHEN p.creation_source IN ('calendar', 'artificial_intelligence') THEN 'auto'
      WHEN p.creation_source IN (
        'patients_module',
        'home',
        'tutorial',
        'self_appointment_link',
        'calculator',
        'documents',
        'financial_control'
      ) THEN 'organic'
      ELSE 'other'
    END AS patient_creation_source_kind,
    CASE
      WHEN p.creation_source IN ('calendar', 'self_appointment_link') THEN 'agenda'
      WHEN p.creation_source = 'csv_upload' THEN 'import'
      WHEN p.creation_source IN ('patients_module', 'home') THEN 'patients_module'
      WHEN p.creation_source = 'artificial_intelligence' THEN 'ai'
      WHEN p.creation_source IS NULL THEN 'unknown'
      ELSE 'other'
    END AS patient_creation_channel
  FROM CAPIM_DATA.DASH_PRODUCTION.PATIENTS p
  CROSS JOIN params par
  WHERE p.discarded_at IS NULL
    AND p.clinic_id IS NOT NULL
    AND p.id IS NOT NULL
    AND p.created_at IS NOT NULL
    AND DATE_TRUNC('day', DATEADD('hour', -3, p.created_at))::DATE >= par.start_date
    AND DATE_TRUNC('day', DATEADD('hour', -3, p.created_at))::DATE < par.asof_date
),

/* 1º appointment NATURAL após criação do paciente */
first_natural_appointment_after_patient AS (
  SELECT
    p.clinic_id,
    p.patient_id,
    p.patient_created_at,
    p.patient_created_month,
    p.patient_creation_source_kind,
    p.patient_creation_channel,
    MIN(IFF(t.time_slot_created_at >= p.patient_created_at, t.time_slot_created_at, NULL)) AS first_appt_created_at
  FROM patients p
  LEFT JOIN time_slots_flagged t
    ON t.clinic_id = p.clinic_id
   AND t.patient_id = p.patient_id
   AND t.is_imported = FALSE
  GROUP BY 1,2,3,4,5,6
),
features AS (
  SELECT
    *,
    DATEDIFF('day', patient_created_at, first_appt_created_at) AS days_to_first_appt,
    /* conversões */
    IFF(first_appt_created_at IS NOT NULL AND first_appt_created_at <= DATEADD('day', (SELECT conv_days_7 FROM params), patient_created_at), 1, 0) AS conv_7d,
    IFF(first_appt_created_at IS NOT NULL AND first_appt_created_at <= DATEADD('day', (SELECT conv_days_14 FROM params), patient_created_at), 1, 0) AS conv_14d,
    IFF(first_appt_created_at IS NOT NULL AND first_appt_created_at <= DATEADD('day', (SELECT conv_days_30 FROM params), patient_created_at), 1, 0) AS conv_30d
  FROM first_natural_appointment_after_patient
)

SELECT
  DATE_TRUNC('month', patient_created_month)::DATE AS month,
  COUNT(*)::NUMBER AS patients_created,
  COUNT(DISTINCT clinic_id)::NUMBER AS clinics,
  ROUND(100 * AVG(conv_7d), 2) AS pct_patient_to_appt_7d,
  ROUND(100 * AVG(conv_14d), 2) AS pct_patient_to_appt_14d,
  ROUND(100 * AVG(conv_30d), 2) AS pct_patient_to_appt_30d,
  /* distribuição do tempo até 1º appointment (em dias), quando existe */
  APPROX_PERCENTILE(IFF(first_appt_created_at IS NOT NULL, days_to_first_appt, NULL), 0.50) AS p50_days_to_first_appt,
  APPROX_PERCENTILE(IFF(first_appt_created_at IS NOT NULL, days_to_first_appt, NULL), 0.90) AS p90_days_to_first_appt,
  /* mix: paciente criado via agenda */
  ROUND(100 * AVG(IFF(patient_creation_channel = 'agenda', 1, 0)), 2) AS pct_patient_created_via_agenda
FROM features
GROUP BY 1
ORDER BY month;

-- END_EDA_LEADS_STUDY_V2_PATIENT_CREATED_TO_APPOINTMENT

/* ========================================================================== */
/* ===== LEADS (v2b): split por patient_creation_channel ===================== */
/* ========================================================================== */
-- BEGIN_EDA_LEADS_STUDY_V2_BREAKDOWN_BY_CREATION_CHANNEL
/*
Objetivo:
  - Mesma v2 (paciente criado -> 1º appointment NATURAL),
    mas segmentando por `patient_creation_channel` para separar:
      - agenda (ex.: calendar / self_appointment_link)
      - patients_module (cadastro manual fora da agenda)
      - import (csv_upload)
      - ai, unknown, other
*/

WITH params AS (
  SELECT
    '2023-01-01'::DATE AS start_date,
    DATE_TRUNC('day', CURRENT_DATE())::DATE AS asof_date,
    7::NUMBER AS conv_days_7,
    14::NUMBER AS conv_days_14,
    30::NUMBER AS conv_days_30
),

time_slots_base AS (
  SELECT
    t.id AS time_slot_id,
    t.clinic_id,
    t.patient_id,
    DATEADD('hour', -3, t.created_at) AS time_slot_created_at,
    DATE_TRUNC('day', DATEADD('hour', -3, t.created_at))::DATE AS created_day,
    t.status,
    t.created_by
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  CROSS JOIN params p
  WHERE t.created_at IS NOT NULL
    AND t.clinic_id IS NOT NULL
    AND t.patient_id IS NOT NULL
    AND t.discarded_at IS NULL
    AND t.event_kind = 'appointment'
    AND DATE_TRUNC('day', DATEADD('hour', -3, t.created_at))::DATE >= p.start_date
    AND DATE_TRUNC('day', DATEADD('hour', -3, t.created_at))::DATE < p.asof_date
),
daily AS (
  SELECT clinic_id, created_day, COUNT(*)::NUMBER AS cnt
  FROM time_slots_base
  GROUP BY 1,2
),
clinic_baseline AS (
  SELECT clinic_id, APPROX_PERCENTILE(cnt, 0.50)::FLOAT AS median_cnt
  FROM daily
  GROUP BY 1
),
clinic_mad AS (
  SELECT
    d.clinic_id,
    APPROX_PERCENTILE(ABS(d.cnt - b.median_cnt), 0.50)::FLOAT AS mad_cnt
  FROM daily d
  JOIN clinic_baseline b
    ON b.clinic_id = d.clinic_id
  GROUP BY 1
),
scored AS (
  SELECT
    d.clinic_id,
    d.created_day,
    d.cnt,
    b.median_cnt,
    m.mad_cnt,
    IFF(m.mad_cnt > 0, 0.6745 * (d.cnt - b.median_cnt) / m.mad_cnt, NULL) AS robust_z,
    d.cnt / GREATEST(b.median_cnt, 1) AS ratio_to_baseline
  FROM daily d
  JOIN clinic_baseline b
    ON b.clinic_id = d.clinic_id
  JOIN clinic_mad m
    ON m.clinic_id = d.clinic_id
),
import_spikes AS (
  SELECT clinic_id, created_day
  FROM scored
  WHERE cnt >= 50
    AND ((robust_z IS NOT NULL AND robust_z >= 10) OR ratio_to_baseline >= 20)
),
time_slots_flagged AS (
  SELECT
    t.*,
    IFF(s.created_day IS NOT NULL, TRUE, FALSE) AS is_imported
  FROM time_slots_base t
  LEFT JOIN import_spikes s
    ON s.clinic_id = t.clinic_id
   AND s.created_day = t.created_day
),

patients AS (
  SELECT
    p.id AS patient_id,
    p.clinic_id,
    DATEADD('hour', -3, p.created_at) AS patient_created_at,
    DATE_TRUNC('month', DATEADD('hour', -3, p.created_at))::DATE AS patient_created_month,
    CASE
      WHEN p.creation_source IN ('calendar', 'self_appointment_link') THEN 'agenda'
      WHEN p.creation_source = 'csv_upload' THEN 'import'
      WHEN p.creation_source IN ('patients_module', 'home') THEN 'patients_module'
      WHEN p.creation_source = 'artificial_intelligence' THEN 'ai'
      WHEN p.creation_source IS NULL THEN 'unknown'
      ELSE 'other'
    END AS patient_creation_channel
  FROM CAPIM_DATA.DASH_PRODUCTION.PATIENTS p
  CROSS JOIN params par
  WHERE p.discarded_at IS NULL
    AND p.clinic_id IS NOT NULL
    AND p.id IS NOT NULL
    AND p.created_at IS NOT NULL
    AND DATE_TRUNC('day', DATEADD('hour', -3, p.created_at))::DATE >= par.start_date
    AND DATE_TRUNC('day', DATEADD('hour', -3, p.created_at))::DATE < par.asof_date
),

first_natural_appointment_after_patient AS (
  SELECT
    p.patient_created_month AS month,
    p.patient_creation_channel,
    p.clinic_id,
    p.patient_id,
    p.patient_created_at,
    MIN(IFF(t.time_slot_created_at >= p.patient_created_at, t.time_slot_created_at, NULL)) AS first_appt_created_at
  FROM patients p
  LEFT JOIN time_slots_flagged t
    ON t.clinic_id = p.clinic_id
   AND t.patient_id = p.patient_id
   AND t.is_imported = FALSE
  GROUP BY 1,2,3,4,5
),
features AS (
  SELECT
    *,
    IFF(first_appt_created_at IS NOT NULL AND first_appt_created_at <= DATEADD('day', (SELECT conv_days_7 FROM params), patient_created_at), 1, 0) AS conv_7d,
    IFF(first_appt_created_at IS NOT NULL AND first_appt_created_at <= DATEADD('day', (SELECT conv_days_14 FROM params), patient_created_at), 1, 0) AS conv_14d,
    IFF(first_appt_created_at IS NOT NULL AND first_appt_created_at <= DATEADD('day', (SELECT conv_days_30 FROM params), patient_created_at), 1, 0) AS conv_30d
  FROM first_natural_appointment_after_patient
)

SELECT
  month,
  patient_creation_channel,
  COUNT(*)::NUMBER AS patients_created,
  COUNT(DISTINCT clinic_id)::NUMBER AS clinics,
  ROUND(100 * AVG(conv_7d), 2) AS pct_patient_to_appt_7d,
  ROUND(100 * AVG(conv_14d), 2) AS pct_patient_to_appt_14d,
  ROUND(100 * AVG(conv_30d), 2) AS pct_patient_to_appt_30d
FROM features
GROUP BY 1,2
ORDER BY month, patients_created DESC;

-- END_EDA_LEADS_STUDY_V2_BREAKDOWN_BY_CREATION_CHANNEL

/* ========================================================================== */
/* ===== LEADS (v3): orgânico-only (excluir import/migração) ================= */
/* ========================================================================== */
-- BEGIN_EDA_LEADS_STUDY_V3_ORGANIC_ONLY_PATIENTS_TO_APPOINTMENT
/*
Objetivo:
  - Refinar a v2 (“paciente criado -> 1º appointment natural”) para um recorte
    **orgânico-only**, desconsiderando:
      (A) `patient_creation_channel='import'` (csv_upload)
      (B) spikes de criação de PACIENTES por clínica/dia (importação em massa)
      (C) janelas de migração por clínica a partir de MIGRATION_SOLICITATIONS/FILES

Interpretação:
  - Este bloco tenta separar “captação orgânica” vs “carga/migração de histórico”.
*/

WITH params AS (
  SELECT
    '2023-01-01'::DATE AS start_date,
    DATE_TRUNC('day', CURRENT_DATE())::DATE AS asof_date,
    7::NUMBER AS conv_days_7,
    14::NUMBER AS conv_days_14,
    30::NUMBER AS conv_days_30,
    /* janela para considerar contexto de migração (em dias) */
    14::NUMBER AS migration_window_days
),

/* TIME_SLOTS base (appointment; -3h) */
time_slots_base AS (
  SELECT
    t.id AS time_slot_id,
    t.clinic_id,
    t.patient_id,
    DATEADD('hour', -3, t.created_at) AS time_slot_created_at,
    DATE_TRUNC('day', DATEADD('hour', -3, t.created_at))::DATE AS created_day
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  CROSS JOIN params p
  WHERE t.created_at IS NOT NULL
    AND t.clinic_id IS NOT NULL
    AND t.patient_id IS NOT NULL
    AND t.discarded_at IS NULL
    AND t.event_kind = 'appointment'
    AND DATE_TRUNC('day', DATEADD('hour', -3, t.created_at))::DATE >= p.start_date
    AND DATE_TRUNC('day', DATEADD('hour', -3, t.created_at))::DATE < p.asof_date
),

/* Spikes canônicos (agenda) para marcar time_slots importados */
ts_daily AS (
  SELECT clinic_id, created_day, COUNT(*)::NUMBER AS cnt
  FROM time_slots_base
  GROUP BY 1,2
),
ts_clinic_baseline AS (
  SELECT clinic_id, APPROX_PERCENTILE(cnt, 0.50)::FLOAT AS median_cnt
  FROM ts_daily
  GROUP BY 1
),
ts_clinic_mad AS (
  SELECT
    d.clinic_id,
    APPROX_PERCENTILE(ABS(d.cnt - b.median_cnt), 0.50)::FLOAT AS mad_cnt
  FROM ts_daily d
  JOIN ts_clinic_baseline b
    ON b.clinic_id = d.clinic_id
  GROUP BY 1
),
ts_scored AS (
  SELECT
    d.clinic_id,
    d.created_day,
    d.cnt,
    b.median_cnt,
    m.mad_cnt,
    IFF(m.mad_cnt > 0, 0.6745 * (d.cnt - b.median_cnt) / m.mad_cnt, NULL) AS robust_z,
    d.cnt / GREATEST(b.median_cnt, 1) AS ratio_to_baseline
  FROM ts_daily d
  JOIN ts_clinic_baseline b
    ON b.clinic_id = d.clinic_id
  JOIN ts_clinic_mad m
    ON m.clinic_id = d.clinic_id
),
time_slot_import_spikes AS (
  SELECT clinic_id, created_day
  FROM ts_scored
  WHERE cnt >= 50
    AND ((robust_z IS NOT NULL AND robust_z >= 10) OR ratio_to_baseline >= 20)
),
time_slots_flagged AS (
  SELECT
    t.*,
    IFF(s.created_day IS NOT NULL, TRUE, FALSE) AS is_time_slot_imported
  FROM time_slots_base t
  LEFT JOIN time_slot_import_spikes s
    ON s.clinic_id = t.clinic_id
   AND s.created_day = t.created_day
),

/* PACIENTES base (captação) */
patients_base AS (
  SELECT
    p.id AS patient_id,
    p.clinic_id,
    DATEADD('hour', -3, p.created_at) AS patient_created_at,
    DATE_TRUNC('day', DATEADD('hour', -3, p.created_at))::DATE AS patient_created_day,
    DATE_TRUNC('month', DATEADD('hour', -3, p.created_at))::DATE AS patient_created_month,
    CASE
      WHEN p.creation_source IN ('calendar', 'self_appointment_link') THEN 'agenda'
      WHEN p.creation_source = 'csv_upload' THEN 'import'
      WHEN p.creation_source IN ('patients_module', 'home') THEN 'patients_module'
      WHEN p.creation_source = 'artificial_intelligence' THEN 'ai'
      WHEN p.creation_source IS NULL THEN 'unknown'
      ELSE 'other'
    END AS patient_creation_channel
  FROM CAPIM_DATA.DASH_PRODUCTION.PATIENTS p
  CROSS JOIN params par
  WHERE p.discarded_at IS NULL
    AND p.clinic_id IS NOT NULL
    AND p.id IS NOT NULL
    AND p.created_at IS NOT NULL
    AND DATE_TRUNC('day', DATEADD('hour', -3, p.created_at))::DATE >= par.start_date
    AND DATE_TRUNC('day', DATEADD('hour', -3, p.created_at))::DATE < par.asof_date
),

/* Spikes de criação de PACIENTES (importação em massa por clínica/dia) */
pt_daily AS (
  SELECT clinic_id, patient_created_day AS created_day, COUNT(*)::NUMBER AS cnt
  FROM patients_base
  GROUP BY 1,2
),
pt_clinic_baseline AS (
  SELECT clinic_id, APPROX_PERCENTILE(cnt, 0.50)::FLOAT AS median_cnt
  FROM pt_daily
  GROUP BY 1
),
pt_clinic_mad AS (
  SELECT
    d.clinic_id,
    APPROX_PERCENTILE(ABS(d.cnt - b.median_cnt), 0.50)::FLOAT AS mad_cnt
  FROM pt_daily d
  JOIN pt_clinic_baseline b
    ON b.clinic_id = d.clinic_id
  GROUP BY 1
),
pt_scored AS (
  SELECT
    d.clinic_id,
    d.created_day,
    d.cnt,
    b.median_cnt,
    m.mad_cnt,
    IFF(m.mad_cnt > 0, 0.6745 * (d.cnt - b.median_cnt) / m.mad_cnt, NULL) AS robust_z,
    d.cnt / GREATEST(b.median_cnt, 1) AS ratio_to_baseline
  FROM pt_daily d
  JOIN pt_clinic_baseline b
    ON b.clinic_id = d.clinic_id
  JOIN pt_clinic_mad m
    ON m.clinic_id = d.clinic_id
),
patient_import_spikes AS (
  SELECT clinic_id, created_day
  FROM pt_scored
  /* pacientes tendem a ter volumes maiores; corte mais conservador */
  WHERE cnt >= 200
    AND ((robust_z IS NOT NULL AND robust_z >= 10) OR ratio_to_baseline >= 20)
),

/* Contexto de migração por clínica (sinal fraco, mas útil como guardrail) */
migration_events AS (
  SELECT
    ms.clinic_id,
    DATE_TRUNC('day', ms.created_at)::DATE AS event_day,
    'solicitation' AS event_type,
    ms.step AS event_status
  FROM CAPIM_DATA.DASH_PRODUCTION.MIGRATION_SOLICITATIONS ms
  CROSS JOIN params p
  WHERE ms.clinic_id IS NOT NULL
    AND ms.created_at IS NOT NULL
    AND DATE_TRUNC('day', ms.created_at)::DATE >= p.start_date
    AND DATE_TRUNC('day', ms.created_at)::DATE < p.asof_date

  UNION ALL

  SELECT
    mf.clinic_id,
    DATE_TRUNC('day', mf.created_at)::DATE AS event_day,
    CONCAT('file_', mf.category) AS event_type,
    mf.status AS event_status
  FROM CAPIM_DATA.DASH_PRODUCTION.MIGRATION_SOLICITATION_FILES mf
  CROSS JOIN params p
  WHERE mf.clinic_id IS NOT NULL
    AND mf.created_at IS NOT NULL
    AND mf.discarded_at IS NULL
    AND DATE_TRUNC('day', mf.created_at)::DATE >= p.start_date
    AND DATE_TRUNC('day', mf.created_at)::DATE < p.asof_date
),
offsets AS (
  /* janela fixa; filtramos via migration_window_days */
  SELECT (SEQ4() - 30)::NUMBER AS day_offset
  FROM TABLE(GENERATOR(ROWCOUNT => 61))
),
migration_window_by_day AS (
  /* marca dias "em contexto de migração" por clínica (janela +- migration_window_days) */
  SELECT DISTINCT
    me.clinic_id,
    DATEADD('day', o.day_offset, me.event_day)::DATE AS day_in_migration_window
  FROM migration_events me
  CROSS JOIN offsets o
  CROSS JOIN params p
  WHERE ABS(o.day_offset) <= p.migration_window_days
),

patients_flagged AS (
  SELECT
    p.*,
    IFF(p.patient_creation_channel = 'import', TRUE, FALSE) AS is_patient_import_channel,
    IFF(ps.created_day IS NOT NULL, TRUE, FALSE) AS is_patient_import_spike,
    IFF(mw.day_in_migration_window IS NOT NULL, TRUE, FALSE) AS is_in_migration_window,
    IFF(
      p.patient_creation_channel = 'import'
      OR ps.created_day IS NOT NULL
      OR mw.day_in_migration_window IS NOT NULL,
      TRUE,
      FALSE
    ) AS is_patient_non_organic
  FROM patients_base p
  LEFT JOIN patient_import_spikes ps
    ON ps.clinic_id = p.clinic_id
   AND ps.created_day = p.patient_created_day
  LEFT JOIN migration_window_by_day mw
    ON mw.clinic_id = p.clinic_id
   AND mw.day_in_migration_window = p.patient_created_day
),

first_natural_appointment_after_patient AS (
  SELECT
    p.patient_created_month AS month,
    p.patient_creation_channel,
    p.is_patient_non_organic,
    p.clinic_id,
    p.patient_id,
    p.patient_created_at,
    MIN(
      IFF(
        t.is_time_slot_imported = FALSE
        AND t.time_slot_created_at >= p.patient_created_at,
        t.time_slot_created_at,
        NULL
      )
    ) AS first_appt_created_at
  FROM patients_flagged p
  LEFT JOIN time_slots_flagged t
    ON t.clinic_id = p.clinic_id
   AND t.patient_id = p.patient_id
  GROUP BY 1,2,3,4,5,6
),
features AS (
  SELECT
    *,
    IFF(first_appt_created_at IS NOT NULL AND first_appt_created_at <= DATEADD('day', (SELECT conv_days_7 FROM params), patient_created_at), 1, 0) AS conv_7d,
    IFF(first_appt_created_at IS NOT NULL AND first_appt_created_at <= DATEADD('day', (SELECT conv_days_14 FROM params), patient_created_at), 1, 0) AS conv_14d,
    IFF(first_appt_created_at IS NOT NULL AND first_appt_created_at <= DATEADD('day', (SELECT conv_days_30 FROM params), patient_created_at), 1, 0) AS conv_30d
  FROM first_natural_appointment_after_patient
)

SELECT
  month,
  patient_creation_channel,
  /* volume bruto */
  COUNT(*)::NUMBER AS patients_created,
  /* volume orgânico (exclui import/spike/migração) */
  COUNT_IF(is_patient_non_organic = FALSE)::NUMBER AS patients_created_organic,
  ROUND(100 * COUNT_IF(is_patient_non_organic = TRUE) / NULLIF(COUNT(*),0), 2) AS pct_non_organic_filtered_out,
  /* conversão orgânica: apenas denominador orgânico */
  ROUND(100 * AVG(IFF(is_patient_non_organic = FALSE, conv_7d, NULL)), 2) AS pct_org_patient_to_appt_7d,
  ROUND(100 * AVG(IFF(is_patient_non_organic = FALSE, conv_14d, NULL)), 2) AS pct_org_patient_to_appt_14d,
  ROUND(100 * AVG(IFF(is_patient_non_organic = FALSE, conv_30d, NULL)), 2) AS pct_org_patient_to_appt_30d
FROM features
GROUP BY 1,2
ORDER BY month, patients_created DESC;

-- END_EDA_LEADS_STUDY_V3_ORGANIC_ONLY_PATIENTS_TO_APPOINTMENT

/* ========================================================================== */
/* ===== TAG (recebíveis) × SaaS POS × Payfac — monitoramento v1 ============= */
/* ========================================================================== */
-- BEGIN_EDA_TAG_VS_SAAS_POS_PAYFAC_MONITORING_V1
/*
Contexto (docs):
  - TAG (histórico): CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS
  - TAG (snapshot):  CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS
  - Dicionário debtor (CNPJ -> nome): CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS
  - SaaS POS: DASH_PRODUCTION.REMOTE_TRANSACTIONS -> DASH_PRODUCTION.POINTS_OF_SALE (pos.source)
  - Payfac (não determinístico com SaaS): CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
    - linkage permitido (com guardrails): CAPIM_DATA_DEV.POSSANI_SANDBOX.PAYFAC_REMOTE_LINKAGE_V1

Objetivo:
  - Diagnóstico e proposta de métricas para:
    (1) cobertura TAG para clínicas com Capininha ativa (TAG e/ou SaaS)
    (2) interseção/divergência TAG vs SaaS
    (3) “divide balcão” TAG-first (debtor != debtor Capim)
    (4) fallback SaaS para clínicas sem TAG
    (5) discrepâncias Payfac × TAG (heurístico; sem inventar join determinístico)

Guardrails relevantes (confirmados em docs):
  - TAG.is_capim_pos é sinal POR recebível/arranjo (não assumir “por clínica”).
  - Em TAG (snapshot observado), is_capim_pos=TRUE aparece com debtor='40634135000123' (debtor Capim).
  - REMOTE_TRANSACTIONS.amount é inteiro (forte indício de centavos).
  - PAYFAC_TRANSACTIONS.transaction_amount tem frações (provável reais) e precisa x100 para comparar a remote (já documentado).
  - Linkage Payfac↔Remote é probabilístico: usar apenas IS_BIDIRECTIONAL_BEST + MATCH_QUALITY='high' quando exigir alta precisão.
*/

/* ----------------------------- parâmetros --------------------------------- */
WITH params AS (
  SELECT
    DATEADD('day', -180, CURRENT_DATE())::DATE AS start_date,
    CURRENT_DATE()::DATE AS asof_date,
    /* debtor (CNPJ) que identifica recebíveis do “POS Capim” na TAG (doc) */
    '40634135000123'::TEXT AS capim_debtor_cnpj
),

/* ------------------------------ TAG base ---------------------------------- */
tag_hist AS (
  SELECT
    t.clinic_id,
    t.due_date,
    t.settlement_date,
    t.payment_scheme,
    t.status,
    t.amount,
    t.debtor::TEXT AS debtor_cnpj,
    t.is_capim_pos,
    t.optin_request_timestamp
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS t
  WHERE t.clinic_id IS NOT NULL
    AND t.amount IS NOT NULL
    AND t.status IS NOT NULL
),
tag_latest_optin AS (
  SELECT MAX(optin_request_timestamp) AS max_optin_request_timestamp
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS
),
tag_debtors_dict AS (
  SELECT
    d.cnpj::TEXT AS debtor_cnpj,
    d.debtor_name::TEXT AS debtor_name
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS d
  WHERE d.cnpj IS NOT NULL
),
tag_hist_enriched AS (
  SELECT
    t.*,
    COALESCE(dd.debtor_name, IFF(t.debtor_cnpj = (SELECT capim_debtor_cnpj FROM params), 'CAPIM (fallback)', NULL)) AS debtor_name_enriched,
    IFF(t.optin_request_timestamp = (SELECT max_optin_request_timestamp FROM tag_latest_optin), TRUE, FALSE) AS is_latest_snapshot
  FROM tag_hist t
  LEFT JOIN tag_debtors_dict dd
    ON dd.debtor_cnpj = t.debtor_cnpj
),

/* ------------------------------ SaaS base --------------------------------- */
remote_tx_window AS (
  SELECT
    r.id AS remote_transaction_id,
    r.clinic_id,
    r.point_of_sale_id,
    r.status,
    r.payment_method,
    r.card_brand,
    r.amount,
    r.created_at,
    DATE_TRUNC('month', r.created_at)::DATE AS created_month
  FROM CAPIM_DATA.DASH_PRODUCTION.REMOTE_TRANSACTIONS r
  CROSS JOIN params p
  WHERE r.clinic_id IS NOT NULL
    AND r.point_of_sale_id IS NOT NULL
    AND r.created_at IS NOT NULL
    AND r.created_at::DATE >= p.start_date
    AND r.created_at::DATE < p.asof_date
),
pos_dim AS (
  SELECT
    pos.id AS point_of_sale_id,
    pos.clinic_id,
    pos.source AS point_of_sale_source,
    pos.created_at,
    pos.updated_at,
    pos.discarded_at
  FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
  WHERE pos.id IS NOT NULL
    AND pos.clinic_id IS NOT NULL
),
remote_tx_pos_window AS (
  SELECT
    r.*,
    pos.point_of_sale_source
  FROM remote_tx_window r
  JOIN pos_dim pos
    ON pos.point_of_sale_id = r.point_of_sale_id
),

/* ------------------- definição operacional (v1) --------------------------- */
capininha_active_saas_clinic_month AS (
  /*
  Definição (v1, SaaS): clínica-mês com >=1 REMOTE_TRANSACTION "approved"
  em POS com source='capim' na janela.
  */
  SELECT DISTINCT
    clinic_id,
    created_month AS month
  FROM remote_tx_pos_window
  WHERE point_of_sale_source = 'capim'
    AND status = 'approved'
),
capininha_active_tag_clinic_month AS (
  /*
  Definição (v1, TAG): clínica-mês com >=1 recebível "settled"
  com is_capim_pos=TRUE na janela (base settlement_date).
  */
  SELECT DISTINCT
    clinic_id,
    DATE_TRUNC('month', settlement_date)::DATE AS month
  FROM tag_hist_enriched
  CROSS JOIN params p
  WHERE status = 'settled'
    AND settlement_date IS NOT NULL
    AND settlement_date >= p.start_date
    AND settlement_date < p.asof_date
    AND is_capim_pos = TRUE
),
capininha_active_clinic_month AS (
  /* universo: Capininha ativa (TAG e/ou SaaS) por clínica-mês */
  SELECT clinic_id, month FROM capininha_active_saas_clinic_month
  UNION
  SELECT clinic_id, month FROM capininha_active_tag_clinic_month
),
capininha_active_clinic AS (
  SELECT DISTINCT clinic_id FROM capininha_active_clinic_month
),

/* ========================================================================== */
/* (1) Cobertura TAG: para clínicas com Capininha, % com TAG disponível?       */
/*     e em quais períodos/optins?                                            */
/* ========================================================================== */
tag_coverage_overall AS (
  SELECT
    'coverage_overall' AS section,
    COUNT(DISTINCT c.clinic_id)::NUMBER AS n_capininha_clinics,
    COUNT(DISTINCT IFF(t.clinic_id IS NOT NULL, c.clinic_id, NULL))::NUMBER AS n_capininha_clinics_with_tag_anytime,
    ROUND(
      100
      * COUNT(DISTINCT IFF(t.clinic_id IS NOT NULL, c.clinic_id, NULL))
      / NULLIF(COUNT(DISTINCT c.clinic_id), 0),
      2
    ) AS pct_capininha_clinics_with_tag_anytime
  FROM capininha_active_clinic c
  LEFT JOIN (
    SELECT DISTINCT clinic_id
    FROM tag_hist_enriched
  ) t
    ON t.clinic_id = c.clinic_id
),
tag_coverage_by_optin AS (
  SELECT
    'coverage_by_optin' AS section,
    t.optin_request_timestamp,
    COUNT(DISTINCT t.clinic_id)::NUMBER AS clinics_in_optin,
    MIN(t.settlement_date) AS min_settlement_date,
    MAX(t.settlement_date) AS max_settlement_date,
    COUNT(*)::NUMBER AS rows_in_optin
  FROM tag_hist_enriched t
  JOIN capininha_active_clinic c
    ON c.clinic_id = t.clinic_id
  GROUP BY 1, 2
),

/* ========================================================================== */
/* (2) Interseção TAG × SaaS: coincide? onde diverge?                          */
/* ========================================================================== */
intersection_by_clinic_month AS (
  SELECT
    cm.clinic_id,
    cm.month,
    IFF(st.clinic_id IS NOT NULL, 1, 0) AS has_saas_capininha_signal,
    IFF(tt.clinic_id IS NOT NULL, 1, 0) AS has_tag_capininha_signal
  FROM capininha_active_clinic_month cm
  LEFT JOIN capininha_active_saas_clinic_month st
    ON st.clinic_id = cm.clinic_id
   AND st.month = cm.month
  LEFT JOIN capininha_active_tag_clinic_month tt
    ON tt.clinic_id = cm.clinic_id
   AND tt.month = cm.month
),
intersection_summary AS (
  SELECT
    'intersection_summary' AS section,
    month,
    has_saas_capininha_signal,
    has_tag_capininha_signal,
    COUNT(*)::NUMBER AS clinic_months
  FROM intersection_by_clinic_month
  GROUP BY 1,2,3,4
),

/* ========================================================================== */
/* (3) Dividem balcão (TAG-first): debtor != debtor Capim no mesmo período     */
/* ========================================================================== */
tag_settled_window AS (
  SELECT
    t.clinic_id,
    DATE_TRUNC('month', t.settlement_date)::DATE AS month,
    t.debtor_cnpj,
    t.debtor_name_enriched,
    SUM(t.amount)::NUMBER AS amount_sum
  FROM tag_hist_enriched t
  CROSS JOIN params p
  WHERE t.status = 'settled'
    AND t.settlement_date IS NOT NULL
    AND t.settlement_date >= p.start_date
    AND t.settlement_date < p.asof_date
  GROUP BY 1,2,3,4
),
tag_divide_balcao_by_clinic_month AS (
  SELECT
    s.clinic_id,
    s.month,
    SUM(s.amount_sum)::NUMBER AS amount_all_debtors,
    SUM(IFF(s.debtor_cnpj = (SELECT capim_debtor_cnpj FROM params), s.amount_sum, 0))::NUMBER AS amount_capim_debtor,
    SUM(IFF(s.debtor_cnpj <> (SELECT capim_debtor_cnpj FROM params), s.amount_sum, 0))::NUMBER AS amount_other_debtors,
    COUNT(DISTINCT s.debtor_cnpj)::NUMBER AS n_distinct_debtors,
    COUNT(DISTINCT IFF(s.debtor_cnpj <> (SELECT capim_debtor_cnpj FROM params), s.debtor_cnpj, NULL))::NUMBER AS n_distinct_other_debtors,
    ROUND(
      100
      * SUM(IFF(s.debtor_cnpj <> (SELECT capim_debtor_cnpj FROM params), s.amount_sum, 0))
      / NULLIF(SUM(s.amount_sum), 0),
      2
    ) AS pct_amount_other_debtors
  FROM tag_settled_window s
  /* foco: clínicas-mês com sinal de Capininha via TAG */
  JOIN capininha_active_tag_clinic_month ct
    ON ct.clinic_id = s.clinic_id
   AND ct.month = s.month
  GROUP BY 1,2
),
tag_divide_balcao_summary AS (
  SELECT
    'tag_divide_balcao_summary' AS section,
    month,
    COUNT(*)::NUMBER AS clinic_months_with_tag_capininha,
    COUNT_IF(amount_other_debtors > 0)::NUMBER AS clinic_months_divide_balcao,
    ROUND(
      100 * COUNT_IF(amount_other_debtors > 0) / NULLIF(COUNT(*), 0),
      2
    ) AS pct_clinic_months_divide_balcao,
    APPROX_PERCENTILE(pct_amount_other_debtors, 0.50) AS p50_pct_amount_other_debtors,
    APPROX_PERCENTILE(pct_amount_other_debtors, 0.90) AS p90_pct_amount_other_debtors
  FROM tag_divide_balcao_by_clinic_month
  GROUP BY 1,2
),

/* ========================================================================== */
/* (4) Fallback (SaaS): clínicas sem TAG → proxy "divide balcão" por sources   */
/* ========================================================================== */
capininha_saas_clinics AS (
  SELECT DISTINCT clinic_id FROM capininha_active_saas_clinic_month
),
tag_anytime_clinics AS (
  SELECT DISTINCT clinic_id FROM tag_hist_enriched
),
capininha_saas_without_tag AS (
  SELECT c.clinic_id
  FROM capininha_saas_clinics c
  LEFT JOIN tag_anytime_clinics t
    ON t.clinic_id = c.clinic_id
  WHERE t.clinic_id IS NULL
),
saas_sources_by_clinic_month AS (
  SELECT
    r.clinic_id,
    r.created_month AS month,
    COUNT(DISTINCT r.point_of_sale_source)::NUMBER AS n_pos_sources,
    COUNT(DISTINCT r.point_of_sale_id)::NUMBER AS n_pos_ids
  FROM remote_tx_pos_window r
  JOIN capininha_saas_without_tag c
    ON c.clinic_id = r.clinic_id
  WHERE r.status = 'approved'
  GROUP BY 1,2
),
saas_divide_balcao_fallback_summary AS (
  SELECT
    'saas_divide_balcao_fallback_summary' AS section,
    month,
    COUNT(*)::NUMBER AS clinic_months,
    COUNT_IF(n_pos_sources >= 2)::NUMBER AS clinic_months_divide_balcao_proxy,
    ROUND(
      100 * COUNT_IF(n_pos_sources >= 2) / NULLIF(COUNT(*), 0),
      2
    ) AS pct_divide_balcao_proxy
  FROM saas_sources_by_clinic_month
  GROUP BY 1,2
),

/* ========================================================================== */
/* (5) Discrepâncias Payfac × TAG (heurístico)                                 */
/*     - Sem join determinístico com SaaS por ID                               */
/*     - Para auditoria "forte": usar linkage high-confidence Payfac↔Remote    */
/* ========================================================================== */
payfac_dedup_window AS (
  SELECT *
  FROM (
    SELECT
      p.payfac_transaction_id,
      p.clinic_id,
      p.payfac_transaction_created_at,
      p.payfac_transaction_date,
      p.payment_method,
      p.card_brand,
      p.transaction_amount,
      p.installments,
      p.status,
      ROW_NUMBER() OVER (
        PARTITION BY p.payfac_transaction_id
        ORDER BY p.payfac_transaction_created_at DESC
      ) AS rn
    FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
    CROSS JOIN params par
    WHERE p.payfac_transaction_date >= par.start_date
      AND p.payfac_transaction_date < par.asof_date
  )
  WHERE rn = 1
),
payfac_remote_link_high AS (
  SELECT
    l.payfac_transaction_id,
    l.remote_transaction_id
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.PAYFAC_REMOTE_LINKAGE_V1 l
  WHERE l.is_bidirectional_best
    AND l.match_quality = 'high'
),
payfac_with_remote AS (
  SELECT
    p.*,
    l.remote_transaction_id
  FROM payfac_dedup_window p
  LEFT JOIN payfac_remote_link_high l
    ON l.payfac_transaction_id = p.payfac_transaction_id
),
payfac_tag_availability AS (
  SELECT
    'payfac_tag_availability' AS section,
    COUNT(DISTINCT p.clinic_id)::NUMBER AS payfac_clinics,
    COUNT(DISTINCT IFF(t.clinic_id IS NOT NULL, p.clinic_id, NULL))::NUMBER AS payfac_clinics_with_tag_anytime,
    ROUND(
      100
      * COUNT(DISTINCT IFF(t.clinic_id IS NOT NULL, p.clinic_id, NULL))
      / NULLIF(COUNT(DISTINCT p.clinic_id), 0),
      2
    ) AS pct_payfac_clinics_with_tag_anytime
  FROM (SELECT DISTINCT clinic_id FROM payfac_with_remote) p
  LEFT JOIN tag_anytime_clinics t
    ON t.clinic_id = p.clinic_id
),
payfac_tag_match_debit_pix AS (
  /*
  Heurística “forte” (apenas debit/pix):
    - comparar amount (PAYFAC em reais → x100) com TAG.amount (centavos)
    - tolerância de data: settlement_date em [tx_date-2, tx_date+2]
  Observação: para credit (parcelado), espera-se mismatch por calendário de recebíveis.
  */
  SELECT
    'payfac_tag_match_debit_pix' AS section,
    COUNT(*)::NUMBER AS payfac_tx_debit_pix,
    COUNT_IF(matched = 1)::NUMBER AS payfac_tx_debit_pix_with_tag_match,
    ROUND(
      100 * COUNT_IF(matched = 1) / NULLIF(COUNT(*), 0),
      2
    ) AS pct_payfac_tx_debit_pix_with_tag_match
  FROM (
    SELECT
      p.payfac_transaction_id,
      IFF(t.clinic_id IS NOT NULL, 1, 0) AS matched
    FROM payfac_with_remote p
    CROSS JOIN params par
    LEFT JOIN (
      SELECT DISTINCT
        clinic_id,
        settlement_date,
        amount
      FROM tag_hist_enriched
      WHERE status = 'settled'
        AND is_capim_pos = TRUE
        AND settlement_date IS NOT NULL
    ) t
      ON t.clinic_id = p.clinic_id
     AND t.settlement_date BETWEEN DATEADD('day', -2, p.payfac_transaction_date) AND DATEADD('day', 2, p.payfac_transaction_date)
     AND t.amount = (p.transaction_amount * 100)::NUMBER
    WHERE p.payment_method IN ('debit', 'pix')
      AND p.status = 'processed'
  )
),
payfac_linkage_coverage AS (
  SELECT
    'payfac_linkage_coverage' AS section,
    COUNT(*)::NUMBER AS payfac_tx_in_window,
    COUNT_IF(remote_transaction_id IS NOT NULL)::NUMBER AS payfac_tx_with_high_conf_remote,
    ROUND(
      100 * COUNT_IF(remote_transaction_id IS NOT NULL) / NULLIF(COUNT(*), 0),
      2
    ) AS pct_with_high_conf_remote
  FROM payfac_with_remote
),
tag_other_debtors_top AS (
  /* “quem são os outros debtors” (top 200 por mês; por amount) */
  SELECT
    'tag_other_debtors_top' AS section,
    s.clinic_id,
    s.month,
    s.debtor_cnpj,
    s.debtor_name_enriched,
    s.amount_sum
  FROM tag_settled_window s
  JOIN capininha_active_tag_clinic_month ct
    ON ct.clinic_id = s.clinic_id
   AND ct.month = s.month
  WHERE s.debtor_cnpj <> (SELECT capim_debtor_cnpj FROM params)
  QUALIFY ROW_NUMBER() OVER (PARTITION BY s.month ORDER BY s.amount_sum DESC) <= 200
)

/* ===================== output único (long format) ========================== */
SELECT
  section,
  optin_request_timestamp,
  month,
  clinic_id,
  debtor_cnpj,
  debtor_name_enriched,
  has_saas_capininha_signal,
  has_tag_capininha_signal,
  /* métricas (preenchidas por seção; demais ficam nulas) */
  n_capininha_clinics,
  n_capininha_clinics_with_tag_anytime,
  pct_capininha_clinics_with_tag_anytime,
  clinics_in_optin,
  min_settlement_date,
  max_settlement_date,
  rows_in_optin,
  clinic_months,
  clinic_months_with_tag_capininha,
  clinic_months_divide_balcao,
  pct_clinic_months_divide_balcao,
  p50_pct_amount_other_debtors,
  p90_pct_amount_other_debtors,
  clinic_months_divide_balcao_proxy,
  pct_divide_balcao_proxy,
  payfac_clinics,
  payfac_clinics_with_tag_anytime,
  pct_payfac_clinics_with_tag_anytime,
  payfac_tx_in_window,
  payfac_tx_with_high_conf_remote,
  pct_with_high_conf_remote,
  payfac_tx_debit_pix,
  payfac_tx_debit_pix_with_tag_match,
  pct_payfac_tx_debit_pix_with_tag_match,
  amount_sum
FROM (
  /* (1) cobertura TAG */
  SELECT
    section,
    NULL::TIMESTAMP_NTZ AS optin_request_timestamp,
    NULL::DATE AS month,
    NULL::NUMBER AS clinic_id,
    NULL::TEXT AS debtor_cnpj,
    NULL::TEXT AS debtor_name_enriched,
    NULL::NUMBER AS has_saas_capininha_signal,
    NULL::NUMBER AS has_tag_capininha_signal,
    n_capininha_clinics,
    n_capininha_clinics_with_tag_anytime,
    pct_capininha_clinics_with_tag_anytime,
    NULL::NUMBER AS clinics_in_optin,
    NULL::DATE AS min_settlement_date,
    NULL::DATE AS max_settlement_date,
    NULL::NUMBER AS rows_in_optin,
    NULL::NUMBER AS clinic_months,
    NULL::NUMBER AS clinic_months_with_tag_capininha,
    NULL::NUMBER AS clinic_months_divide_balcao,
    NULL::FLOAT AS pct_clinic_months_divide_balcao,
    NULL::FLOAT AS p50_pct_amount_other_debtors,
    NULL::FLOAT AS p90_pct_amount_other_debtors,
    NULL::NUMBER AS clinic_months_divide_balcao_proxy,
    NULL::FLOAT AS pct_divide_balcao_proxy,
    NULL::NUMBER AS payfac_clinics,
    NULL::NUMBER AS payfac_clinics_with_tag_anytime,
    NULL::FLOAT AS pct_payfac_clinics_with_tag_anytime,
    NULL::NUMBER AS payfac_tx_in_window,
    NULL::NUMBER AS payfac_tx_with_high_conf_remote,
    NULL::FLOAT AS pct_with_high_conf_remote,
    NULL::NUMBER AS payfac_tx_debit_pix,
    NULL::NUMBER AS payfac_tx_debit_pix_with_tag_match,
    NULL::FLOAT AS pct_payfac_tx_debit_pix_with_tag_match,
    NULL::NUMBER AS amount_sum
  FROM tag_coverage_overall

  UNION ALL

  SELECT
    section,
    optin_request_timestamp,
    NULL::DATE AS month,
    NULL::NUMBER AS clinic_id,
    NULL::TEXT AS debtor_cnpj,
    NULL::TEXT AS debtor_name_enriched,
    NULL::NUMBER AS has_saas_capininha_signal,
    NULL::NUMBER AS has_tag_capininha_signal,
    NULL::NUMBER AS n_capininha_clinics,
    NULL::NUMBER AS n_capininha_clinics_with_tag_anytime,
    NULL::FLOAT AS pct_capininha_clinics_with_tag_anytime,
    clinics_in_optin,
    min_settlement_date,
    max_settlement_date,
    rows_in_optin,
    NULL::NUMBER AS clinic_months,
    NULL::NUMBER AS clinic_months_with_tag_capininha,
    NULL::NUMBER AS clinic_months_divide_balcao,
    NULL::FLOAT AS pct_clinic_months_divide_balcao,
    NULL::FLOAT AS p50_pct_amount_other_debtors,
    NULL::FLOAT AS p90_pct_amount_other_debtors,
    NULL::NUMBER AS clinic_months_divide_balcao_proxy,
    NULL::FLOAT AS pct_divide_balcao_proxy,
    NULL::NUMBER AS payfac_clinics,
    NULL::NUMBER AS payfac_clinics_with_tag_anytime,
    NULL::FLOAT AS pct_payfac_clinics_with_tag_anytime,
    NULL::NUMBER AS payfac_tx_in_window,
    NULL::NUMBER AS payfac_tx_with_high_conf_remote,
    NULL::FLOAT AS pct_with_high_conf_remote,
    NULL::NUMBER AS payfac_tx_debit_pix,
    NULL::NUMBER AS payfac_tx_debit_pix_with_tag_match,
    NULL::FLOAT AS pct_payfac_tx_debit_pix_with_tag_match,
    NULL::NUMBER AS amount_sum
  FROM tag_coverage_by_optin

  UNION ALL

  /* (2) interseção TAG × SaaS */
  SELECT
    section,
    NULL::TIMESTAMP_NTZ AS optin_request_timestamp,
    month,
    NULL::NUMBER AS clinic_id,
    NULL::TEXT AS debtor_cnpj,
    NULL::TEXT AS debtor_name_enriched,
    has_saas_capininha_signal,
    has_tag_capininha_signal,
    NULL::NUMBER AS n_capininha_clinics,
    NULL::NUMBER AS n_capininha_clinics_with_tag_anytime,
    NULL::FLOAT AS pct_capininha_clinics_with_tag_anytime,
    NULL::NUMBER AS clinics_in_optin,
    NULL::DATE AS min_settlement_date,
    NULL::DATE AS max_settlement_date,
    NULL::NUMBER AS rows_in_optin,
    clinic_months,
    NULL::NUMBER AS clinic_months_with_tag_capininha,
    NULL::NUMBER AS clinic_months_divide_balcao,
    NULL::FLOAT AS pct_clinic_months_divide_balcao,
    NULL::FLOAT AS p50_pct_amount_other_debtors,
    NULL::FLOAT AS p90_pct_amount_other_debtors,
    NULL::NUMBER AS clinic_months_divide_balcao_proxy,
    NULL::FLOAT AS pct_divide_balcao_proxy,
    NULL::NUMBER AS payfac_clinics,
    NULL::NUMBER AS payfac_clinics_with_tag_anytime,
    NULL::FLOAT AS pct_payfac_clinics_with_tag_anytime,
    NULL::NUMBER AS payfac_tx_in_window,
    NULL::NUMBER AS payfac_tx_with_high_conf_remote,
    NULL::FLOAT AS pct_with_high_conf_remote,
    NULL::NUMBER AS payfac_tx_debit_pix,
    NULL::NUMBER AS payfac_tx_debit_pix_with_tag_match,
    NULL::FLOAT AS pct_payfac_tx_debit_pix_with_tag_match,
    NULL::NUMBER AS amount_sum
  FROM intersection_summary

  UNION ALL

  /* (3) divide balcão (TAG-first) */
  SELECT
    section,
    NULL::TIMESTAMP_NTZ AS optin_request_timestamp,
    month,
    NULL::NUMBER AS clinic_id,
    NULL::TEXT AS debtor_cnpj,
    NULL::TEXT AS debtor_name_enriched,
    NULL::NUMBER AS has_saas_capininha_signal,
    NULL::NUMBER AS has_tag_capininha_signal,
    NULL::NUMBER AS n_capininha_clinics,
    NULL::NUMBER AS n_capininha_clinics_with_tag_anytime,
    NULL::FLOAT AS pct_capininha_clinics_with_tag_anytime,
    NULL::NUMBER AS clinics_in_optin,
    NULL::DATE AS min_settlement_date,
    NULL::DATE AS max_settlement_date,
    NULL::NUMBER AS rows_in_optin,
    NULL::NUMBER AS clinic_months,
    clinic_months_with_tag_capininha,
    clinic_months_divide_balcao,
    pct_clinic_months_divide_balcao,
    p50_pct_amount_other_debtors,
    p90_pct_amount_other_debtors,
    NULL::NUMBER AS clinic_months_divide_balcao_proxy,
    NULL::FLOAT AS pct_divide_balcao_proxy,
    NULL::NUMBER AS payfac_clinics,
    NULL::NUMBER AS payfac_clinics_with_tag_anytime,
    NULL::FLOAT AS pct_payfac_clinics_with_tag_anytime,
    NULL::NUMBER AS payfac_tx_in_window,
    NULL::NUMBER AS payfac_tx_with_high_conf_remote,
    NULL::FLOAT AS pct_with_high_conf_remote,
    NULL::NUMBER AS payfac_tx_debit_pix,
    NULL::NUMBER AS payfac_tx_debit_pix_with_tag_match,
    NULL::FLOAT AS pct_payfac_tx_debit_pix_with_tag_match,
    NULL::NUMBER AS amount_sum
  FROM tag_divide_balcao_summary

  UNION ALL

  /* (3b) detalhe: top debtors não-Capim (por mês) */
  SELECT
    section,
    NULL::TIMESTAMP_NTZ AS optin_request_timestamp,
    month,
    clinic_id,
    debtor_cnpj,
    debtor_name_enriched,
    NULL::NUMBER AS has_saas_capininha_signal,
    NULL::NUMBER AS has_tag_capininha_signal,
    NULL::NUMBER AS n_capininha_clinics,
    NULL::NUMBER AS n_capininha_clinics_with_tag_anytime,
    NULL::FLOAT AS pct_capininha_clinics_with_tag_anytime,
    NULL::NUMBER AS clinics_in_optin,
    NULL::DATE AS min_settlement_date,
    NULL::DATE AS max_settlement_date,
    NULL::NUMBER AS rows_in_optin,
    NULL::NUMBER AS clinic_months,
    NULL::NUMBER AS clinic_months_with_tag_capininha,
    NULL::NUMBER AS clinic_months_divide_balcao,
    NULL::FLOAT AS pct_clinic_months_divide_balcao,
    NULL::FLOAT AS p50_pct_amount_other_debtors,
    NULL::FLOAT AS p90_pct_amount_other_debtors,
    NULL::NUMBER AS clinic_months_divide_balcao_proxy,
    NULL::FLOAT AS pct_divide_balcao_proxy,
    NULL::NUMBER AS payfac_clinics,
    NULL::NUMBER AS payfac_clinics_with_tag_anytime,
    NULL::FLOAT AS pct_payfac_clinics_with_tag_anytime,
    NULL::NUMBER AS payfac_tx_in_window,
    NULL::NUMBER AS payfac_tx_with_high_conf_remote,
    NULL::FLOAT AS pct_with_high_conf_remote,
    NULL::NUMBER AS payfac_tx_debit_pix,
    NULL::NUMBER AS payfac_tx_debit_pix_with_tag_match,
    NULL::FLOAT AS pct_payfac_tx_debit_pix_with_tag_match,
    amount_sum
  FROM tag_other_debtors_top

  UNION ALL

  /* (4) fallback SaaS: proxy divide balcão */
  SELECT
    section,
    NULL::TIMESTAMP_NTZ AS optin_request_timestamp,
    month,
    NULL::NUMBER AS clinic_id,
    NULL::TEXT AS debtor_cnpj,
    NULL::TEXT AS debtor_name_enriched,
    NULL::NUMBER AS has_saas_capininha_signal,
    NULL::NUMBER AS has_tag_capininha_signal,
    NULL::NUMBER AS n_capininha_clinics,
    NULL::NUMBER AS n_capininha_clinics_with_tag_anytime,
    NULL::FLOAT AS pct_capininha_clinics_with_tag_anytime,
    NULL::NUMBER AS clinics_in_optin,
    NULL::DATE AS min_settlement_date,
    NULL::DATE AS max_settlement_date,
    NULL::NUMBER AS rows_in_optin,
    clinic_months,
    NULL::NUMBER AS clinic_months_with_tag_capininha,
    NULL::NUMBER AS clinic_months_divide_balcao,
    NULL::FLOAT AS pct_clinic_months_divide_balcao,
    NULL::FLOAT AS p50_pct_amount_other_debtors,
    NULL::FLOAT AS p90_pct_amount_other_debtors,
    clinic_months_divide_balcao_proxy,
    pct_divide_balcao_proxy,
    NULL::NUMBER AS payfac_clinics,
    NULL::NUMBER AS payfac_clinics_with_tag_anytime,
    NULL::FLOAT AS pct_payfac_clinics_with_tag_anytime,
    NULL::NUMBER AS payfac_tx_in_window,
    NULL::NUMBER AS payfac_tx_with_high_conf_remote,
    NULL::FLOAT AS pct_with_high_conf_remote,
    NULL::NUMBER AS payfac_tx_debit_pix,
    NULL::NUMBER AS payfac_tx_debit_pix_with_tag_match,
    NULL::FLOAT AS pct_payfac_tx_debit_pix_with_tag_match,
    NULL::NUMBER AS amount_sum
  FROM saas_divide_balcao_fallback_summary

  UNION ALL

  /* (5) Payfac × TAG */
  SELECT
    section,
    NULL::TIMESTAMP_NTZ AS optin_request_timestamp,
    NULL::DATE AS month,
    NULL::NUMBER AS clinic_id,
    NULL::TEXT AS debtor_cnpj,
    NULL::TEXT AS debtor_name_enriched,
    NULL::NUMBER AS has_saas_capininha_signal,
    NULL::NUMBER AS has_tag_capininha_signal,
    NULL::NUMBER AS n_capininha_clinics,
    NULL::NUMBER AS n_capininha_clinics_with_tag_anytime,
    NULL::FLOAT AS pct_capininha_clinics_with_tag_anytime,
    NULL::NUMBER AS clinics_in_optin,
    NULL::DATE AS min_settlement_date,
    NULL::DATE AS max_settlement_date,
    NULL::NUMBER AS rows_in_optin,
    NULL::NUMBER AS clinic_months,
    NULL::NUMBER AS clinic_months_with_tag_capininha,
    NULL::NUMBER AS clinic_months_divide_balcao,
    NULL::FLOAT AS pct_clinic_months_divide_balcao,
    NULL::FLOAT AS p50_pct_amount_other_debtors,
    NULL::FLOAT AS p90_pct_amount_other_debtors,
    NULL::NUMBER AS clinic_months_divide_balcao_proxy,
    NULL::FLOAT AS pct_divide_balcao_proxy,
    payfac_clinics,
    payfac_clinics_with_tag_anytime,
    pct_payfac_clinics_with_tag_anytime,
    NULL::NUMBER AS payfac_tx_in_window,
    NULL::NUMBER AS payfac_tx_with_high_conf_remote,
    NULL::FLOAT AS pct_with_high_conf_remote,
    NULL::NUMBER AS payfac_tx_debit_pix,
    NULL::NUMBER AS payfac_tx_debit_pix_with_tag_match,
    NULL::FLOAT AS pct_payfac_tx_debit_pix_with_tag_match,
    NULL::NUMBER AS amount_sum
  FROM payfac_tag_availability

  UNION ALL

  SELECT
    section,
    NULL::TIMESTAMP_NTZ AS optin_request_timestamp,
    NULL::DATE AS month,
    NULL::NUMBER AS clinic_id,
    NULL::TEXT AS debtor_cnpj,
    NULL::TEXT AS debtor_name_enriched,
    NULL::NUMBER AS has_saas_capininha_signal,
    NULL::NUMBER AS has_tag_capininha_signal,
    NULL::NUMBER AS n_capininha_clinics,
    NULL::NUMBER AS n_capininha_clinics_with_tag_anytime,
    NULL::FLOAT AS pct_capininha_clinics_with_tag_anytime,
    NULL::NUMBER AS clinics_in_optin,
    NULL::DATE AS min_settlement_date,
    NULL::DATE AS max_settlement_date,
    NULL::NUMBER AS rows_in_optin,
    NULL::NUMBER AS clinic_months,
    NULL::NUMBER AS clinic_months_with_tag_capininha,
    NULL::NUMBER AS clinic_months_divide_balcao,
    NULL::FLOAT AS pct_clinic_months_divide_balcao,
    NULL::FLOAT AS p50_pct_amount_other_debtors,
    NULL::FLOAT AS p90_pct_amount_other_debtors,
    NULL::NUMBER AS clinic_months_divide_balcao_proxy,
    NULL::FLOAT AS pct_divide_balcao_proxy,
    NULL::NUMBER AS payfac_clinics,
    NULL::NUMBER AS payfac_clinics_with_tag_anytime,
    NULL::FLOAT AS pct_payfac_clinics_with_tag_anytime,
    payfac_tx_in_window,
    payfac_tx_with_high_conf_remote,
    pct_with_high_conf_remote,
    NULL::NUMBER AS payfac_tx_debit_pix,
    NULL::NUMBER AS payfac_tx_debit_pix_with_tag_match,
    NULL::FLOAT AS pct_payfac_tx_debit_pix_with_tag_match,
    NULL::NUMBER AS amount_sum
  FROM payfac_linkage_coverage

  UNION ALL

  SELECT
    section,
    NULL::TIMESTAMP_NTZ AS optin_request_timestamp,
    NULL::DATE AS month,
    NULL::NUMBER AS clinic_id,
    NULL::TEXT AS debtor_cnpj,
    NULL::TEXT AS debtor_name_enriched,
    NULL::NUMBER AS has_saas_capininha_signal,
    NULL::NUMBER AS has_tag_capininha_signal,
    NULL::NUMBER AS n_capininha_clinics,
    NULL::NUMBER AS n_capininha_clinics_with_tag_anytime,
    NULL::FLOAT AS pct_capininha_clinics_with_tag_anytime,
    NULL::NUMBER AS clinics_in_optin,
    NULL::DATE AS min_settlement_date,
    NULL::DATE AS max_settlement_date,
    NULL::NUMBER AS rows_in_optin,
    NULL::NUMBER AS clinic_months,
    NULL::NUMBER AS clinic_months_with_tag_capininha,
    NULL::NUMBER AS clinic_months_divide_balcao,
    NULL::FLOAT AS pct_clinic_months_divide_balcao,
    NULL::FLOAT AS p50_pct_amount_other_debtors,
    NULL::FLOAT AS p90_pct_amount_other_debtors,
    NULL::NUMBER AS clinic_months_divide_balcao_proxy,
    NULL::FLOAT AS pct_divide_balcao_proxy,
    NULL::NUMBER AS payfac_clinics,
    NULL::NUMBER AS payfac_clinics_with_tag_anytime,
    NULL::FLOAT AS pct_payfac_clinics_with_tag_anytime,
    NULL::NUMBER AS payfac_tx_in_window,
    NULL::NUMBER AS payfac_tx_with_high_conf_remote,
    NULL::FLOAT AS pct_with_high_conf_remote,
    payfac_tx_debit_pix,
    payfac_tx_debit_pix_with_tag_match,
    pct_payfac_tx_debit_pix_with_tag_match,
    NULL::NUMBER AS amount_sum
  FROM payfac_tag_match_debit_pix
)
ORDER BY section, optin_request_timestamp DESC NULLS LAST, month, amount_sum DESC NULLS LAST;

-- END_EDA_TAG_VS_SAAS_POS_PAYFAC_MONITORING_V1

/* ========================================================================== */
/* ===== Capininha — Passo 0 (v1): definições e sanity checks (Payfac-first)  */
/* ========================================================================== */
-- BEGIN_EDA_CAPININHA_STEP0_V1
/*
Objetivo:
  Fixar e testar as 3 definições v1, com outputs de sanidade:
    (A) Vínculo (snapshot): CAPIM_ANALYTICS.CLINICS.has_capim_pos
    (B) Atividade Capininha (janela): PAYFAC_TRANSACTIONS (Capininha-only) com status='processed'
    (C) “Debtor Capim” (TAG): confirmar quais debtors aparecem quando is_capim_pos=TRUE (snapshot/histórico)

Notas:
  - Evitar dependência de CAPIM_DATA_DEV.POSSANI_SANDBOX (BI/Metabase).
  - Aqui o foco é apenas “passo 0”: definir universo e sanity. “Divide balcão” entra depois.
*/

WITH params AS (
  SELECT
    DATE_TRUNC('month', CURRENT_DATE())::DATE AS asof_month,
    DATEADD('month', -12, DATE_TRUNC('month', CURRENT_DATE()))::DATE AS start_month_12m,
    /* candidato a “debtor Capim” (doc TAG) */
    '40634135000123'::TEXT AS capim_debtor_cnpj
),

/* (A) vínculo (snapshot) */
clinics AS (
  SELECT
    clinic_id,
    COALESCE(has_capim_pos, FALSE) AS has_capim_pos
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
  WHERE clinic_id IS NOT NULL
),

/* (B) atividade Capininha (payfac-first) */
payfac_dedup AS (
  SELECT
    payfac_transaction_id,
    clinic_id,
    payfac_transaction_created_at,
    payfac_transaction_date,
    transaction_amount,
    status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY payfac_transaction_id
    ORDER BY payfac_transaction_created_at DESC
  ) = 1
),
payfac_monthly AS (
  SELECT
    clinic_id,
    DATE_TRUNC('month', payfac_transaction_date)::DATE AS month,
    COUNT(*)::NUMBER AS n_tx_processed,
    SUM(transaction_amount)::NUMBER AS amount_sum_processed
  FROM payfac_dedup
  CROSS JOIN params p
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
    AND DATE_TRUNC('month', payfac_transaction_date)::DATE >= p.start_month_12m
    AND DATE_TRUNC('month', payfac_transaction_date)::DATE <= p.asof_month
  GROUP BY 1,2
),
payfac_active_12m AS (
  SELECT DISTINCT clinic_id
  FROM payfac_monthly
),

/* (C) sanity TAG: quais debtors aparecem com is_capim_pos=TRUE (histórico) */
tag_debtors_capimpos_12m AS (
  SELECT
    t.debtor::TEXT AS debtor_cnpj,
    COUNT(*)::NUMBER AS rows_cnt
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS t
  CROSS JOIN params p
  WHERE t.is_capim_pos = TRUE
    AND t.status = 'settled'
    AND t.settlement_date IS NOT NULL
    AND DATE_TRUNC('month', t.settlement_date)::DATE >= p.start_month_12m
    AND DATE_TRUNC('month', t.settlement_date)::DATE <= p.asof_month
  GROUP BY 1
),
tag_debtors_capimpos_12m_enriched AS (
  SELECT
    d.debtor_cnpj,
    COALESCE(dd.debtor_name, IFF(d.debtor_cnpj = (SELECT capim_debtor_cnpj FROM params), 'CAPIM (fallback)', NULL)) AS debtor_name,
    d.rows_cnt
  FROM tag_debtors_capimpos_12m d
  LEFT JOIN CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS dd
    ON dd.cnpj::TEXT = d.debtor_cnpj
),

/* outputs (long format; 1 statement) */
summary AS (
  SELECT
    'summary' AS section,
    NULL::DATE AS month,
    COUNT(*)::NUMBER AS n_clinics_total,
    COUNT_IF(has_capim_pos)::NUMBER AS n_clinics_has_capim_pos_true,
    COUNT(DISTINCT a.clinic_id)::NUMBER AS n_clinics_payfac_active_12m,
    COUNT(DISTINCT IFF(has_capim_pos, a.clinic_id, NULL))::NUMBER AS n_clinics_overlap_has_capim_pos_and_active_12m,
    COUNT(DISTINCT IFF(has_capim_pos = TRUE AND a.clinic_id IS NULL, c.clinic_id, NULL))::NUMBER AS n_has_capim_pos_true_but_no_payfac_12m,
    COUNT(DISTINCT IFF(has_capim_pos = FALSE AND a.clinic_id IS NOT NULL, a.clinic_id, NULL))::NUMBER AS n_payfac_active_12m_but_has_capim_pos_false,
    NULL::TEXT AS debtor_cnpj,
    NULL::TEXT AS debtor_name,
    NULL::NUMBER AS rows_cnt,
    NULL::NUMBER AS n_tx_processed,
    NULL::NUMBER AS amount_sum_processed
  FROM clinics c
  LEFT JOIN payfac_active_12m a
    ON a.clinic_id = c.clinic_id
),
payfac_series AS (
  SELECT
    'payfac_monthly' AS section,
    month,
    NULL::NUMBER AS n_clinics_total,
    NULL::NUMBER AS n_clinics_has_capim_pos_true,
    COUNT(DISTINCT clinic_id)::NUMBER AS n_clinics_payfac_active_12m,
    NULL::NUMBER AS n_clinics_overlap_has_capim_pos_and_active_12m,
    NULL::NUMBER AS n_has_capim_pos_true_but_no_payfac_12m,
    NULL::NUMBER AS n_payfac_active_12m_but_has_capim_pos_false,
    NULL::TEXT AS debtor_cnpj,
    NULL::TEXT AS debtor_name,
    NULL::NUMBER AS rows_cnt,
    SUM(n_tx_processed)::NUMBER AS n_tx_processed,
    SUM(amount_sum_processed)::NUMBER AS amount_sum_processed
  FROM payfac_monthly
  GROUP BY 1,2
),
tag_debtors AS (
  SELECT
    'tag_debtors_is_capim_pos_true_12m' AS section,
    NULL::DATE AS month,
    NULL::NUMBER AS n_clinics_total,
    NULL::NUMBER AS n_clinics_has_capim_pos_true,
    NULL::NUMBER AS n_clinics_payfac_active_12m,
    NULL::NUMBER AS n_clinics_overlap_has_capim_pos_and_active_12m,
    NULL::NUMBER AS n_has_capim_pos_true_but_no_payfac_12m,
    NULL::NUMBER AS n_payfac_active_12m_but_has_capim_pos_false,
    debtor_cnpj,
    debtor_name,
    rows_cnt,
    NULL::NUMBER AS n_tx_processed,
    NULL::NUMBER AS amount_sum_processed
  FROM tag_debtors_capimpos_12m_enriched
)

SELECT * FROM summary
UNION ALL
SELECT * FROM payfac_series
UNION ALL
SELECT * FROM tag_debtors
ORDER BY section, month;

-- END_EDA_CAPININHA_STEP0_V1

/* ========================================================================== */
/* ===== TAG×Payfac×POS — blocos promovidos (2026-01) ======================= */
/* ========================================================================== */
/*
Promovidos para:
  - queries/studies/tag_payfac_pos/03__tag_only_outside_freshness_anchor_month_v1.sql
  - queries/studies/tag_payfac_pos/06__tag_only_outside_counts_anchor_month_v1.sql
  - queries/audit/tag_payfac_pos/01__tag_total_grid_amount_zero_microtest_v1.sql
  - queries/audit/tag_payfac_pos/02__tag_settlement_date_depuration_v1.sql
*/

/* ========================================================================== */
/* ===== DLT_TAG (histórico) — reprodução da EDA Payfac × TAG (2026-01) ===== */
/* ========================================================================== */
/*
Fonte (histórica, por load):
  - View: CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  - Grão: unique_id × obligation (obrigação expandida)
  - Temporalidade: load_id / load_inserted_at
  - Snapshot atual: is_latest_load = TRUE

Guardrails:
  - Não inferir dinâmica temporal via tabular (RESTRICTED.TAG_RECEIVABLES_AGENDAS).
  - Costura principal: unique_id (não assumir `key` como estável).
  - Bucket "balance>0" em missing usa o ÚLTIMO estado observado (last_seen) na janela.
*/

/* -------------------------------------------------------------------------- */
/* 1) Catálogo/healthcheck (baseline do dataset)                              */
/* -------------------------------------------------------------------------- */
-- BEGIN_EDA_DLT_TAG_ENRICHED_V1__CATALOG_HEALTHCHECK_V1
/*
Saídas:
  - 'load_window': janela temporal e latest (por is_latest_load)
  - 'all_rows': volumetria do dataset inteiro (grão expanded)
  - 'latest_snapshot': volumetria filtrando is_latest_load = TRUE
*/
WITH
base AS (
  SELECT *
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
),
loads AS (
  SELECT DISTINCT
    load_id,
    load_inserted_at,
    is_latest_load
  FROM base
  WHERE load_id IS NOT NULL
    AND load_inserted_at IS NOT NULL
),
load_window AS (
  SELECT
    'load_window'::TEXT AS section,
    COUNT(*)::NUMBER AS loads_cnt,
    MIN(load_inserted_at) AS min_load_inserted_at,
    MAX(load_inserted_at) AS max_load_inserted_at,
    MAX(IFF(is_latest_load, load_id, NULL)) AS latest_load_id,
    MAX(IFF(is_latest_load, load_inserted_at, NULL)) AS latest_load_inserted_at,
    NULL::NUMBER AS rows_cnt,
    NULL::NUMBER AS unique_ids_cnt,
    NULL::NUMBER AS clinics_cnt,
    NULL::NUMBER AS payment_schemes_cnt,
    NULL::NUMBER AS debtor_names_cnt,
    NULL::NUMBER AS debtor_name_null_rows_cnt,
    NULL::FLOAT AS debtor_name_null_rows_pct
  FROM loads
),
all_rows AS (
  SELECT
    'all_rows'::TEXT AS section,
    (SELECT loads_cnt FROM load_window)::NUMBER AS loads_cnt,
    (SELECT min_load_inserted_at FROM load_window) AS min_load_inserted_at,
    (SELECT max_load_inserted_at FROM load_window) AS max_load_inserted_at,
    (SELECT latest_load_id FROM load_window) AS latest_load_id,
    (SELECT latest_load_inserted_at FROM load_window) AS latest_load_inserted_at,
    COUNT(*)::NUMBER AS rows_cnt,
    COUNT(DISTINCT unique_id)::NUMBER AS unique_ids_cnt,
    COUNT(DISTINCT clinic_id)::NUMBER AS clinics_cnt,
    COUNT(DISTINCT payment_scheme)::NUMBER AS payment_schemes_cnt,
    COUNT(DISTINCT debtor_name)::NUMBER AS debtor_names_cnt,
    COUNT_IF(debtor_name IS NULL)::NUMBER AS debtor_name_null_rows_cnt,
    ROUND(100 * COUNT_IF(debtor_name IS NULL) / NULLIF(COUNT(*),0), 4) AS debtor_name_null_rows_pct
  FROM base
),
latest_snapshot AS (
  SELECT
    'latest_snapshot'::TEXT AS section,
    (SELECT loads_cnt FROM load_window)::NUMBER AS loads_cnt,
    (SELECT min_load_inserted_at FROM load_window) AS min_load_inserted_at,
    (SELECT max_load_inserted_at FROM load_window) AS max_load_inserted_at,
    (SELECT latest_load_id FROM load_window) AS latest_load_id,
    (SELECT latest_load_inserted_at FROM load_window) AS latest_load_inserted_at,
    COUNT(*)::NUMBER AS rows_cnt,
    COUNT(DISTINCT unique_id)::NUMBER AS unique_ids_cnt,
    COUNT(DISTINCT clinic_id)::NUMBER AS clinics_cnt,
    COUNT(DISTINCT payment_scheme)::NUMBER AS payment_schemes_cnt,
    COUNT(DISTINCT debtor_name)::NUMBER AS debtor_names_cnt,
    COUNT_IF(debtor_name IS NULL)::NUMBER AS debtor_name_null_rows_cnt,
    ROUND(100 * COUNT_IF(debtor_name IS NULL) / NULLIF(COUNT(*),0), 4) AS debtor_name_null_rows_pct
  FROM base
  WHERE is_latest_load = TRUE
),
out AS (
  SELECT * FROM load_window
  UNION ALL
  SELECT * FROM all_rows
  UNION ALL
  SELECT * FROM latest_snapshot
)
SELECT *
FROM out
ORDER BY section
;
-- END_EDA_DLT_TAG_ENRICHED_V1__CATALOG_HEALTHCHECK_V1


/* -------------------------------------------------------------------------- */
/* 3) Missing e "some‑e‑volta" por load (unique_id e clinic_id)               */
/* -------------------------------------------------------------------------- */
-- BEGIN_EDA_DLT_TAG_ENRICHED_V1__MISSING_SOMEVOLTA_BY_LOAD_V1
/*
Definições (janela = últimos K loads disponíveis na view):
  - present_in_latest: entidade aparece no latest load da janela
  - missing_now: NÃO aparece no latest, mas aparece em algum load da janela
  - some_e_volta: tem gap(s) entre first_rank e last_rank na janela
  - always_present: present_in_latest AND sem gaps AND presente em TODOS os loads da janela

Saídas:
  - 'window': metadados da janela (K, min/max, latest)
  - 'by_load': métricas por load (comparável a diagnostics__buckets_missing_by_load_v1.sql)
  - 'unique_bucket_summary' / 'clinic_bucket_summary': contagens e % na janela
*/
WITH
params AS (
  SELECT 12::NUMBER AS last_k_loads
),
base AS (
  SELECT *
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
),
loads AS (
  SELECT DISTINCT
    load_id,
    load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at
  FROM base
  WHERE load_id IS NOT NULL
    AND load_inserted_at IS NOT NULL
),
load_window AS (
  SELECT
    load_id,
    load_inserted_at,
    ROW_NUMBER() OVER (ORDER BY load_inserted_at ASC) AS load_rank_asc
  FROM (
    SELECT *
    FROM loads
    QUALIFY ROW_NUMBER() OVER (ORDER BY load_inserted_at DESC) <= (SELECT last_k_loads FROM params)
  )
),
latest AS (
  SELECT
    load_id AS latest_load_id,
    load_inserted_at AS latest_load_inserted_at,
    (SELECT COUNT(*) FROM load_window)::NUMBER AS loads_cnt
  FROM load_window
  QUALIFY ROW_NUMBER() OVER (ORDER BY load_inserted_at DESC) = 1
),
panel AS (
  SELECT DISTINCT
    w.load_rank_asc,
    w.load_id,
    w.load_inserted_at,
    b.clinic_id,
    b.unique_id
  FROM load_window w
  JOIN base b
    ON b.load_id = w.load_id
),
clinics_latest AS (
  SELECT DISTINCT clinic_id
  FROM panel
  WHERE load_id = (SELECT latest_load_id FROM latest)
    AND clinic_id IS NOT NULL
),
unique_latest AS (
  SELECT DISTINCT unique_id
  FROM panel
  WHERE load_id = (SELECT latest_load_id FROM latest)
    AND unique_id IS NOT NULL
),
per_clinic AS (
  SELECT
    clinic_id,
    MIN(load_rank_asc) AS first_rank,
    MAX(load_rank_asc) AS last_rank,
    COUNT(DISTINCT load_id)::NUMBER AS present_loads_cnt,
    (MAX(load_rank_asc) - MIN(load_rank_asc) + 1 - COUNT(DISTINCT load_id))::NUMBER AS gap_loads_cnt_between_first_last,
    IFF(clinic_id IN (SELECT clinic_id FROM clinics_latest), 1, 0)::NUMBER AS present_in_latest
  FROM panel
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),
per_unique AS (
  SELECT
    unique_id,
    MIN(load_rank_asc) AS first_rank,
    MAX(load_rank_asc) AS last_rank,
    COUNT(DISTINCT load_id)::NUMBER AS present_loads_cnt,
    (MAX(load_rank_asc) - MIN(load_rank_asc) + 1 - COUNT(DISTINCT load_id))::NUMBER AS gap_loads_cnt_between_first_last,
    IFF(unique_id IN (SELECT unique_id FROM unique_latest), 1, 0)::NUMBER AS present_in_latest
  FROM panel
  WHERE unique_id IS NOT NULL
  GROUP BY 1
),
clinic_flags AS (
  SELECT
    clinic_id,
    IFF(present_in_latest = 1 AND gap_loads_cnt_between_first_last = 0 AND present_loads_cnt = (SELECT loads_cnt FROM latest), 1, 0)::NUMBER AS is_always_present,
    IFF(present_in_latest = 0, 1, 0)::NUMBER AS is_missing_now,
    IFF(present_in_latest = 1 AND gap_loads_cnt_between_first_last > 0, 1, 0)::NUMBER AS is_some_e_volta
  FROM per_clinic
),
unique_flags AS (
  SELECT
    unique_id,
    IFF(present_in_latest = 1 AND gap_loads_cnt_between_first_last = 0 AND present_loads_cnt = (SELECT loads_cnt FROM latest), 1, 0)::NUMBER AS is_always_present,
    IFF(present_in_latest = 0, 1, 0)::NUMBER AS is_missing_now,
    IFF(present_in_latest = 1 AND gap_loads_cnt_between_first_last > 0, 1, 0)::NUMBER AS is_some_e_volta
  FROM per_unique
),
window_info AS (
  SELECT
    'window'::TEXT AS section,
    (SELECT last_k_loads FROM params)::NUMBER AS last_k_loads,
    (SELECT loads_cnt FROM latest)::NUMBER AS loads_cnt,
    MIN(load_inserted_at) AS min_load_inserted_at,
    MAX(load_inserted_at) AS max_load_inserted_at,
    (SELECT latest_load_id FROM latest) AS latest_load_id,
    (SELECT latest_load_inserted_at FROM latest) AS latest_load_inserted_at,
    NULL::NUMBER AS load_rank_asc,
    NULL::TEXT AS load_id,
    NULL::TIMESTAMP_NTZ AS load_inserted_at,
    NULL::NUMBER AS clinics_cnt,
    NULL::NUMBER AS clinics_missing_now_cnt,
    NULL::FLOAT AS clinics_missing_now_pct,
    NULL::NUMBER AS clinics_some_e_volta_cnt,
    NULL::FLOAT AS clinics_some_e_volta_pct,
    NULL::NUMBER AS clinics_always_present_cnt,
    NULL::FLOAT AS clinics_always_present_pct,
    NULL::NUMBER AS unique_ids_cnt,
    NULL::NUMBER AS unique_ids_missing_now_cnt,
    NULL::FLOAT AS unique_ids_missing_now_pct,
    NULL::NUMBER AS unique_ids_some_e_volta_cnt,
    NULL::FLOAT AS unique_ids_some_e_volta_pct,
    NULL::NUMBER AS unique_ids_always_present_cnt,
    NULL::FLOAT AS unique_ids_always_present_pct
  FROM load_window
),
by_load AS (
  SELECT
    'by_load'::TEXT AS section,
    (SELECT last_k_loads FROM params)::NUMBER AS last_k_loads,
    (SELECT loads_cnt FROM latest)::NUMBER AS loads_cnt,
    (SELECT MIN(load_inserted_at) FROM load_window) AS min_load_inserted_at,
    (SELECT MAX(load_inserted_at) FROM load_window) AS max_load_inserted_at,
    (SELECT latest_load_id FROM latest) AS latest_load_id,
    (SELECT latest_load_inserted_at FROM latest) AS latest_load_inserted_at,
    p.load_rank_asc,
    p.load_id,
    p.load_inserted_at,
    COUNT(DISTINCT p.clinic_id)::NUMBER AS clinics_cnt,
    COUNT(DISTINCT IFF(cf.is_missing_now = 1, p.clinic_id, NULL))::NUMBER AS clinics_missing_now_cnt,
    ROUND(
      100 * COUNT(DISTINCT IFF(cf.is_missing_now = 1, p.clinic_id, NULL))
      / NULLIF(COUNT(DISTINCT p.clinic_id),0),
      4
    ) AS clinics_missing_now_pct,
    COUNT(DISTINCT IFF(cf.is_some_e_volta = 1, p.clinic_id, NULL))::NUMBER AS clinics_some_e_volta_cnt,
    ROUND(
      100 * COUNT(DISTINCT IFF(cf.is_some_e_volta = 1, p.clinic_id, NULL))
      / NULLIF(COUNT(DISTINCT p.clinic_id),0),
      4
    ) AS clinics_some_e_volta_pct,
    COUNT(DISTINCT IFF(cf.is_always_present = 1, p.clinic_id, NULL))::NUMBER AS clinics_always_present_cnt,
    ROUND(
      100 * COUNT(DISTINCT IFF(cf.is_always_present = 1, p.clinic_id, NULL))
      / NULLIF(COUNT(DISTINCT p.clinic_id),0),
      4
    ) AS clinics_always_present_pct,
    COUNT(DISTINCT p.unique_id)::NUMBER AS unique_ids_cnt,
    COUNT(DISTINCT IFF(uf.is_missing_now = 1, p.unique_id, NULL))::NUMBER AS unique_ids_missing_now_cnt,
    ROUND(
      100 * COUNT(DISTINCT IFF(uf.is_missing_now = 1, p.unique_id, NULL))
      / NULLIF(COUNT(DISTINCT p.unique_id),0),
      4
    ) AS unique_ids_missing_now_pct,
    COUNT(DISTINCT IFF(uf.is_some_e_volta = 1, p.unique_id, NULL))::NUMBER AS unique_ids_some_e_volta_cnt,
    ROUND(
      100 * COUNT(DISTINCT IFF(uf.is_some_e_volta = 1, p.unique_id, NULL))
      / NULLIF(COUNT(DISTINCT p.unique_id),0),
      4
    ) AS unique_ids_some_e_volta_pct,
    COUNT(DISTINCT IFF(uf.is_always_present = 1, p.unique_id, NULL))::NUMBER AS unique_ids_always_present_cnt,
    ROUND(
      100 * COUNT(DISTINCT IFF(uf.is_always_present = 1, p.unique_id, NULL))
      / NULLIF(COUNT(DISTINCT p.unique_id),0),
      4
    ) AS unique_ids_always_present_pct
  FROM panel p
  LEFT JOIN clinic_flags cf
    ON cf.clinic_id = p.clinic_id
  LEFT JOIN unique_flags uf
    ON uf.unique_id = p.unique_id
  GROUP BY 1,2,3,4,5,6,7,8,9,10
),
unique_bucket_summary AS (
  SELECT
    'unique_bucket_summary'::TEXT AS section,
    (SELECT last_k_loads FROM params)::NUMBER AS last_k_loads,
    (SELECT loads_cnt FROM latest)::NUMBER AS loads_cnt,
    (SELECT MIN(load_inserted_at) FROM load_window) AS min_load_inserted_at,
    (SELECT MAX(load_inserted_at) FROM load_window) AS max_load_inserted_at,
    (SELECT latest_load_id FROM latest) AS latest_load_id,
    (SELECT latest_load_inserted_at FROM latest) AS latest_load_inserted_at,
    NULL::NUMBER AS load_rank_asc,
    NULL::TEXT AS load_id,
    NULL::TIMESTAMP_NTZ AS load_inserted_at,
    NULL::NUMBER AS clinics_cnt,
    NULL::NUMBER AS clinics_missing_now_cnt,
    NULL::FLOAT AS clinics_missing_now_pct,
    NULL::NUMBER AS clinics_some_e_volta_cnt,
    NULL::FLOAT AS clinics_some_e_volta_pct,
    NULL::NUMBER AS clinics_always_present_cnt,
    NULL::FLOAT AS clinics_always_present_pct,
    COUNT(*)::NUMBER AS unique_ids_cnt,
    SUM(is_missing_now)::NUMBER AS unique_ids_missing_now_cnt,
    ROUND(100 * SUM(is_missing_now) / NULLIF(COUNT(*),0), 4) AS unique_ids_missing_now_pct,
    SUM(is_some_e_volta)::NUMBER AS unique_ids_some_e_volta_cnt,
    ROUND(100 * SUM(is_some_e_volta) / NULLIF(COUNT(*),0), 4) AS unique_ids_some_e_volta_pct,
    SUM(is_always_present)::NUMBER AS unique_ids_always_present_cnt,
    ROUND(100 * SUM(is_always_present) / NULLIF(COUNT(*),0), 4) AS unique_ids_always_present_pct
  FROM unique_flags
),
clinic_bucket_summary AS (
  SELECT
    'clinic_bucket_summary'::TEXT AS section,
    (SELECT last_k_loads FROM params)::NUMBER AS last_k_loads,
    (SELECT loads_cnt FROM latest)::NUMBER AS loads_cnt,
    (SELECT MIN(load_inserted_at) FROM load_window) AS min_load_inserted_at,
    (SELECT MAX(load_inserted_at) FROM load_window) AS max_load_inserted_at,
    (SELECT latest_load_id FROM latest) AS latest_load_id,
    (SELECT latest_load_inserted_at FROM latest) AS latest_load_inserted_at,
    NULL::NUMBER AS load_rank_asc,
    NULL::TEXT AS load_id,
    NULL::TIMESTAMP_NTZ AS load_inserted_at,
    COUNT(*)::NUMBER AS clinics_cnt,
    SUM(is_missing_now)::NUMBER AS clinics_missing_now_cnt,
    ROUND(100 * SUM(is_missing_now) / NULLIF(COUNT(*),0), 4) AS clinics_missing_now_pct,
    SUM(is_some_e_volta)::NUMBER AS clinics_some_e_volta_cnt,
    ROUND(100 * SUM(is_some_e_volta) / NULLIF(COUNT(*),0), 4) AS clinics_some_e_volta_pct,
    SUM(is_always_present)::NUMBER AS clinics_always_present_cnt,
    ROUND(100 * SUM(is_always_present) / NULLIF(COUNT(*),0), 4) AS clinics_always_present_pct,
    NULL::NUMBER AS unique_ids_cnt,
    NULL::NUMBER AS unique_ids_missing_now_cnt,
    NULL::FLOAT AS unique_ids_missing_now_pct,
    NULL::NUMBER AS unique_ids_some_e_volta_cnt,
    NULL::FLOAT AS unique_ids_some_e_volta_pct,
    NULL::NUMBER AS unique_ids_always_present_cnt,
    NULL::FLOAT AS unique_ids_always_present_pct
  FROM clinic_flags
),
out AS (
  SELECT * FROM window_info
  UNION ALL
  SELECT * FROM unique_bucket_summary
  UNION ALL
  SELECT * FROM clinic_bucket_summary
  UNION ALL
  SELECT * FROM by_load
)
SELECT *
FROM out
ORDER BY
  section,
  load_rank_asc NULLS LAST
;
-- END_EDA_DLT_TAG_ENRICHED_V1__MISSING_SOMEVOLTA_BY_LOAD_V1


/* -------------------------------------------------------------------------- */
/* 4) Bucket crítico: missing focado em ativos abertos (header_balance_amount>0) */
/* -------------------------------------------------------------------------- */
-- BEGIN_EDA_DLT_TAG_ENRICHED_V1__MISSING_BALANCE_GT0_V1
/*
Estratégia:
  - Definir janela (últimos K loads da view) e latest.
  - Identificar unique_ids missing_now (ausentes no latest).
  - Para cada unique_id missing_now, pegar o ÚLTIMO estado observado na janela (last_seen).
  - Bucket crítico: last_seen.header_balance_amount > 0.

Saídas:
  - 'missing_bucket_summary': buckets do missing (last state)
  - 'missing_horizon_summary': horizonte do missing (header_expected_settlement_date vs latest)
  - 'missing_balance_gt0_by_debtor_scheme_horizon': breakdown do bucket crítico
  - 'missing_balance_gt0_obligation_type': obrigação-level (se fizer sentido) para o bucket crítico
*/
WITH
params AS (
  SELECT 12::NUMBER AS last_k_loads
),
base AS (
  SELECT *
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
),
loads AS (
  SELECT DISTINCT
    load_id,
    load_inserted_at
  FROM base
  WHERE load_id IS NOT NULL
    AND load_inserted_at IS NOT NULL
),
load_window AS (
  SELECT
    load_id,
    load_inserted_at
  FROM loads
  QUALIFY ROW_NUMBER() OVER (ORDER BY load_inserted_at DESC) <= (SELECT last_k_loads FROM params)
),
latest AS (
  SELECT
    load_id AS latest_load_id,
    load_inserted_at AS latest_load_inserted_at
  FROM load_window
  QUALIFY ROW_NUMBER() OVER (ORDER BY load_inserted_at DESC) = 1
),
latest_unique AS (
  SELECT DISTINCT unique_id
  FROM base
  WHERE load_id = (SELECT latest_load_id FROM latest)
    AND unique_id IS NOT NULL
),
last_seen AS (
  /* 1 linha por unique_id: último estado observado na janela (campos de header) */
  SELECT
    b.unique_id,
    b.clinic_id,
    b.payment_scheme,
    b.debtor,
    b.debtor_name,
    b.load_id AS last_seen_load_id,
    b.load_inserted_at AS last_seen_load_inserted_at,
    b.header_expected_settlement_date,
    b.header_balance_amount,
    b.header_settled_amount,
    b.header_committed_amount,
    b.header_uncommitted_amount
  FROM base b
  JOIN load_window w
    ON w.load_id = b.load_id
  WHERE b.unique_id IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (PARTITION BY b.unique_id ORDER BY b.load_inserted_at DESC) = 1
),
missing_now AS (
  SELECT
    x.*,
    CASE
      WHEN x.header_expected_settlement_date IS NULL THEN '__NULL__'
      WHEN x.horizon_days_from_latest < 0 THEN 'past(<0d)'
      WHEN x.horizon_days_from_latest BETWEEN 0 AND 7 THEN '0-7d'
      WHEN x.horizon_days_from_latest BETWEEN 8 AND 30 THEN '8-30d'
      WHEN x.horizon_days_from_latest BETWEEN 31 AND 90 THEN '31-90d'
      ELSE '91+d'
    END::TEXT AS horizon_bucket
  FROM (
    SELECT
      l.*,
      IFF(l.unique_id IN (SELECT unique_id FROM latest_unique), 0, 1)::NUMBER AS is_missing_now,
      DATEDIFF('day', (SELECT latest_load_inserted_at::DATE FROM latest), l.header_expected_settlement_date::DATE)::NUMBER AS horizon_days_from_latest
    FROM last_seen l
  ) x
  WHERE x.is_missing_now = 1
),
missing_bucket_summary AS (
  SELECT
    'missing_bucket_summary'::TEXT AS section,
    (SELECT latest_load_id FROM latest) AS latest_load_id,
    (SELECT latest_load_inserted_at FROM latest) AS latest_load_inserted_at,
    COUNT(*)::NUMBER AS missing_unique_ids_cnt,
    COUNT_IF(header_balance_amount > 0)::NUMBER AS missing_balance_gt0_cnt,
    ROUND(100 * COUNT_IF(header_balance_amount > 0) / NULLIF(COUNT(*),0), 4) AS missing_balance_gt0_pct,
    COUNT_IF(COALESCE(header_balance_amount, 0) = 0 AND COALESCE(header_settled_amount, 0) = 0)::NUMBER AS missing_balance0_settled0_cnt,
    ROUND(
      100 * COUNT_IF(COALESCE(header_balance_amount, 0) = 0 AND COALESCE(header_settled_amount, 0) = 0)
      / NULLIF(COUNT(*),0),
      4
    ) AS missing_balance0_settled0_pct,
    COUNT_IF(COALESCE(header_balance_amount, 0) = 0 AND COALESCE(header_settled_amount, 0) > 0)::NUMBER AS missing_balance0_settledgt0_cnt,
    ROUND(
      100 * COUNT_IF(COALESCE(header_balance_amount, 0) = 0 AND COALESCE(header_settled_amount, 0) > 0)
      / NULLIF(COUNT(*),0),
      4
    ) AS missing_balance0_settledgt0_pct,
    NULL::TEXT AS debtor_name,
    NULL::TEXT AS payment_scheme,
    NULL::TEXT AS horizon_bucket,
    NULL::TEXT AS obligation_type,
    NULL::NUMBER AS rows_cnt,
    NULL::NUMBER AS unique_ids_cnt,
    NULL::NUMBER AS balance_amount_sum
  FROM missing_now
),
missing_horizon_summary AS (
  SELECT
    'missing_horizon_summary'::TEXT AS section,
    (SELECT latest_load_id FROM latest) AS latest_load_id,
    (SELECT latest_load_inserted_at FROM latest) AS latest_load_inserted_at,
    NULL::NUMBER AS missing_unique_ids_cnt,
    NULL::NUMBER AS missing_balance_gt0_cnt,
    NULL::FLOAT AS missing_balance_gt0_pct,
    NULL::NUMBER AS missing_balance0_settled0_cnt,
    NULL::FLOAT AS missing_balance0_settled0_pct,
    NULL::NUMBER AS missing_balance0_settledgt0_cnt,
    NULL::FLOAT AS missing_balance0_settledgt0_pct,
    NULL::TEXT AS debtor_name,
    NULL::TEXT AS payment_scheme,
    horizon_bucket,
    NULL::TEXT AS obligation_type,
    COUNT(*)::NUMBER AS rows_cnt, /* n_unique_ids */
    COUNT(*)::NUMBER AS unique_ids_cnt,
    NULL::NUMBER AS balance_amount_sum
  FROM missing_now
  GROUP BY 1,2,3, horizon_bucket
),
missing_balance_gt0 AS (
  SELECT *
  FROM missing_now
  WHERE header_balance_amount > 0
),
missing_balance_gt0_by_debtor_scheme_horizon AS (
  SELECT
    'missing_balance_gt0_by_debtor_scheme_horizon'::TEXT AS section,
    (SELECT latest_load_id FROM latest) AS latest_load_id,
    (SELECT latest_load_inserted_at FROM latest) AS latest_load_inserted_at,
    NULL::NUMBER AS missing_unique_ids_cnt,
    NULL::NUMBER AS missing_balance_gt0_cnt,
    NULL::FLOAT AS missing_balance_gt0_pct,
    NULL::NUMBER AS missing_balance0_settled0_cnt,
    NULL::FLOAT AS missing_balance0_settled0_pct,
    NULL::NUMBER AS missing_balance0_settledgt0_cnt,
    NULL::FLOAT AS missing_balance0_settledgt0_pct,
    COALESCE(debtor_name, '__NULL__') AS debtor_name,
    COALESCE(payment_scheme, '__NULL__') AS payment_scheme,
    horizon_bucket,
    NULL::TEXT AS obligation_type,
    COUNT(*)::NUMBER AS rows_cnt, /* n_unique_ids */
    COUNT(*)::NUMBER AS unique_ids_cnt,
    ROUND(SUM(header_balance_amount), 2)::NUMBER AS balance_amount_sum
  FROM missing_balance_gt0
  GROUP BY
    1,2,3,
    COALESCE(debtor_name, '__NULL__'),
    COALESCE(payment_scheme, '__NULL__'),
    horizon_bucket
  QUALIFY ROW_NUMBER() OVER (
    ORDER BY
      rows_cnt DESC,
      balance_amount_sum DESC,
      COALESCE(debtor_name, '__NULL__'),
      COALESCE(payment_scheme, '__NULL__'),
      horizon_bucket
  ) <= 200
),
missing_balance_gt0_obligation_type AS (
  /* obligation-level no last_seen_load do unique_id */
  SELECT
    'missing_balance_gt0_obligation_type'::TEXT AS section,
    (SELECT latest_load_id FROM latest) AS latest_load_id,
    (SELECT latest_load_inserted_at FROM latest) AS latest_load_inserted_at,
    NULL::NUMBER AS missing_unique_ids_cnt,
    NULL::NUMBER AS missing_balance_gt0_cnt,
    NULL::FLOAT AS missing_balance_gt0_pct,
    NULL::NUMBER AS missing_balance0_settled0_cnt,
    NULL::FLOAT AS missing_balance0_settled0_pct,
    NULL::NUMBER AS missing_balance0_settledgt0_cnt,
    NULL::FLOAT AS missing_balance0_settledgt0_pct,
    NULL::TEXT AS debtor_name,
    NULL::TEXT AS payment_scheme,
    NULL::TEXT AS horizon_bucket,
    COALESCE(b.obligation_type, '__NULL__') AS obligation_type,
    COUNT(*)::NUMBER AS rows_cnt, /* n_obligations_rows */
    COUNT(DISTINCT b.unique_id)::NUMBER AS unique_ids_cnt,
    NULL::NUMBER AS balance_amount_sum
  FROM base b
  JOIN missing_balance_gt0 m
    ON m.unique_id = b.unique_id
   AND m.last_seen_load_id = b.load_id
  GROUP BY 1,2,3, COALESCE(b.obligation_type, '__NULL__')
)
SELECT * FROM missing_bucket_summary
UNION ALL
SELECT * FROM missing_horizon_summary
UNION ALL
SELECT * FROM missing_balance_gt0_by_debtor_scheme_horizon
UNION ALL
SELECT * FROM missing_balance_gt0_obligation_type
ORDER BY section, rows_cnt DESC NULLS LAST
;
-- END_EDA_DLT_TAG_ENRICHED_V1__MISSING_BALANCE_GT0_V1


/* ========================================================================== */
/* ===== TAG × Payfac × POS (Capininha) — versão DLT (base view histórica) == */
/* ========================================================================== */
/*
Objetivo:
  Reproduzir os blocos da investigação `eda/tag_payfac_pos/README.md`, porém
  usando DLT (via view) em vez do tabular snapshot `RESTRICTED.TAG_RECEIVABLES_AGENDAS`.

Como substituímos o tabular:
  - `due_date`: usamos `due_date` (nível obrigação) da view DLT enriquecida.
  - `settlement_date`: recuperamos via join no DLT de settlements:
      DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS
      (chave: _dlt_parent_id = obligation_dlt_id).
  - `status='settled'`: aproximado por settlement rows com is_rejected = FALSE (ou NULL).
  - `is_capim_pos`: proxy por `debtor='40634135000123'` (debtor Capim) — coerente com guardrail do estudo.

Guardrails:
  - O "ever" aqui é "ever dentro da janela confiável da view" (nov/2025+).
  - A view é grão unique_id × obligation; para joins com settlements, deduplicamos
    o mapeamento por obligation_dlt_id para evitar duplicação entre loads.
*/

/* -------------------------------------------------------------------------- */
/* Trilha A) Mês âncora — KPIs de presença/ausência (DLT)                     */
/* -------------------------------------------------------------------------- */
-- BEGIN_EDA_TAG_PAYFAC_POS__ANCHOR_MONTH_COUNTS__DLT_V1
WITH
params AS (
  SELECT
    DATE_TRUNC('month', CURRENT_DATE())::DATE AS anchor_month,
    LAST_DAY(CURRENT_DATE())::DATE AS anchor_month_end,
    '40634135000123'::TEXT AS capim_debtor_cnpj
),

/* Payfac: universo (mês) */
payfac_dedup AS (
  SELECT
    p.payfac_transaction_id,
    p.clinic_id,
    p.payfac_transaction_created_at,
    p.payfac_transaction_date,
    p.status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY p.payfac_transaction_id
    ORDER BY p.payfac_transaction_created_at DESC
  ) = 1
),
payfac_active_anchor_month AS (
  SELECT DISTINCT p.clinic_id
  FROM payfac_dedup p
  CROSS JOIN params par
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.status = 'processed'
    AND DATE_TRUNC('month', p.payfac_transaction_date)::DATE = par.anchor_month
),

/* TAG via DLT view: dimensão de obrigação (dedupe por obligation_dlt_id) */
dlt_view AS (
  SELECT *
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
),
obligation_dim AS (
  SELECT
    obligation_dlt_id,
    clinic_id,
    debtor::TEXT AS debtor,
    debtor_name,
    due_date::DATE AS due_date
  FROM dlt_view
  WHERE obligation_dlt_id IS NOT NULL
    AND clinic_id IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY obligation_dlt_id
    ORDER BY load_inserted_at DESC
  ) = 1
),
settlements AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    s.settlement_date::DATE AS settlement_date,
    s.is_rejected,
    s.amount::NUMBER AS settlement_amount
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  WHERE s._dlt_parent_id IS NOT NULL
),
settlements_joined AS (
  SELECT
    d.clinic_id,
    d.debtor,
    d.debtor_name,
    s.settlement_date,
    s.is_rejected,
    s.settlement_amount
  FROM settlements s
  JOIN obligation_dim d
    ON d.obligation_dlt_id = s.obligation_dlt_id
),

tag_ever_dlt AS (
  SELECT DISTINCT clinic_id
  FROM obligation_dim
),
tag_dlt_metrics AS (
  SELECT
    o.clinic_id,
    MAX(IFF(DATE_TRUNC('month', o.due_date)::DATE = (SELECT anchor_month FROM params), 1, 0))::NUMBER
      AS tag_has_due_in_anchor_month_any,
    MAX(o.due_date)::DATE AS tag_last_due_date_any,
    MAX(IFF(o.debtor = (SELECT capim_debtor_cnpj FROM params), o.due_date, NULL))::DATE AS tag_last_due_date_capimpos
  FROM obligation_dim o
  GROUP BY 1
),
tag_dlt_settlement_metrics AS (
  SELECT
    s.clinic_id,
    MAX(IFF(
      (s.is_rejected = FALSE OR s.is_rejected IS NULL)
      AND s.settlement_date IS NOT NULL
      AND DATE_TRUNC('month', s.settlement_date)::DATE = (SELECT anchor_month FROM params),
      1, 0
    ))::NUMBER AS tag_has_settled_in_anchor_month_any,
    MAX(IFF(
      (s.is_rejected = FALSE OR s.is_rejected IS NULL)
      AND s.settlement_date IS NOT NULL
      AND DATE_TRUNC('month', s.settlement_date)::DATE = (SELECT anchor_month FROM params)
      AND s.debtor = (SELECT capim_debtor_cnpj FROM params),
      1, 0
    ))::NUMBER AS tag_has_settled_in_anchor_month_capimpos,
    MAX(IFF((s.is_rejected = FALSE OR s.is_rejected IS NULL), s.settlement_date, NULL))::DATE AS tag_last_settlement_date_any,
    MAX(IFF((s.is_rejected = FALSE OR s.is_rejected IS NULL) AND s.debtor = (SELECT capim_debtor_cnpj FROM params), s.settlement_date, NULL))::DATE
      AS tag_last_settlement_date_capimpos
  FROM settlements_joined s
  GROUP BY 1
),

base AS (
  SELECT
    p.clinic_id,
    IFF(e.clinic_id IS NOT NULL, TRUE, FALSE) AS tag_has_ever_dlt,
    COALESCE(sm.tag_has_settled_in_anchor_month_any, 0)::NUMBER AS tag_has_settled_in_anchor_month_any,
    COALESCE(sm.tag_has_settled_in_anchor_month_capimpos, 0)::NUMBER AS tag_has_settled_in_anchor_month_capimpos,
    COALESCE(m.tag_has_due_in_anchor_month_any, 0)::NUMBER AS tag_has_due_in_anchor_month_any,
    sm.tag_last_settlement_date_any,
    sm.tag_last_settlement_date_capimpos,
    m.tag_last_due_date_any,
    m.tag_last_due_date_capimpos
  FROM payfac_active_anchor_month p
  LEFT JOIN tag_ever_dlt e
    ON e.clinic_id = p.clinic_id
  LEFT JOIN tag_dlt_metrics m
    ON m.clinic_id = p.clinic_id
  LEFT JOIN tag_dlt_settlement_metrics sm
    ON sm.clinic_id = p.clinic_id
),
flags AS (
  SELECT
    b.*,
    IFF(tag_has_ever_dlt AND tag_has_settled_in_anchor_month_any = 0, TRUE, FALSE) AS tag_not_in_month_by_settlement,
    IFF(tag_has_ever_dlt AND tag_has_due_in_anchor_month_any = 0, TRUE, FALSE) AS tag_not_in_month_by_due,
    IFF(tag_has_ever_dlt AND tag_has_settled_in_anchor_month_any = 0 AND tag_has_due_in_anchor_month_any = 0, TRUE, FALSE) AS tag_not_in_month_by_both,
    IFF(tag_has_ever_dlt AND tag_last_settlement_date_any IS NULL, TRUE, FALSE) AS tag_never_settled_in_dlt_window
  FROM base b
),
summary AS (
  SELECT
    (SELECT anchor_month FROM params) AS anchor_month,
    COUNT(*)::NUMBER AS payfac_active_clinics,
    COUNT_IF(tag_has_ever_dlt)::NUMBER AS payfac_active_tag_ever_dlt,
    COUNT_IF(NOT tag_has_ever_dlt)::NUMBER AS payfac_active_tag_absent_dlt,
    COUNT_IF(tag_not_in_month_by_settlement)::NUMBER AS payfac_active_tag_not_in_month_by_settlement,
    COUNT_IF(tag_not_in_month_by_due)::NUMBER AS payfac_active_tag_not_in_month_by_due,
    COUNT_IF(tag_not_in_month_by_both)::NUMBER AS payfac_active_tag_not_in_month_by_both,
    COUNT_IF(tag_never_settled_in_dlt_window)::NUMBER AS payfac_active_tag_never_settled_in_dlt_window
  FROM flags
)
SELECT * FROM summary
;
-- END_EDA_TAG_PAYFAC_POS__ANCHOR_MONTH_COUNTS__DLT_V1


/* -------------------------------------------------------------------------- */
/* Trilha A) Mês âncora — “TAG só fora” (freshness) em 2 eixos (DLT)          */
/* -------------------------------------------------------------------------- */
-- BEGIN_EDA_TAG_PAYFAC_POS__ANCHOR_MONTH_ONLY_OUTSIDE_FRESHNESS__DLT_V1
WITH
params AS (
  SELECT
    CURRENT_DATE()::DATE AS asof_date,
    DATE_TRUNC('month', CURRENT_DATE())::DATE AS anchor_month,
    LAST_DAY(CURRENT_DATE())::DATE AS anchor_month_end,
    '40634135000123'::TEXT AS capim_debtor_cnpj
),

/* Payfac (mês) */
payfac_dedup AS (
  SELECT
    p.payfac_transaction_id,
    p.clinic_id,
    p.payfac_transaction_created_at,
    p.payfac_transaction_date,
    p.transaction_amount,
    p.installments,
    p.status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY p.payfac_transaction_id
    ORDER BY p.payfac_transaction_created_at DESC
  ) = 1
),
payfac_active_anchor_month AS (
  SELECT
    p.clinic_id,
    COUNT(*)::NUMBER AS payfac_tx_cnt_anchor_month,
    SUM(p.transaction_amount)::NUMBER AS payfac_amount_sum_anchor_month,
    APPROX_PERCENTILE(p.transaction_amount, 0.50) AS payfac_amount_p50_anchor_month,
    APPROX_PERCENTILE(p.transaction_amount, 0.90) AS payfac_amount_p90_anchor_month,
    APPROX_PERCENTILE(p.installments, 0.50) AS payfac_installments_p50_anchor_month,
    APPROX_PERCENTILE(p.installments, 0.90) AS payfac_installments_p90_anchor_month
  FROM payfac_dedup p
  CROSS JOIN params par
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.status = 'processed'
    AND DATE_TRUNC('month', p.payfac_transaction_date)::DATE = par.anchor_month
  GROUP BY 1
),

/* TAG via DLT view + settlements */
dlt_view AS (
  SELECT *
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
),
obligation_dim AS (
  SELECT
    obligation_dlt_id,
    clinic_id,
    debtor::TEXT AS debtor,
    due_date::DATE AS due_date
  FROM dlt_view
  WHERE obligation_dlt_id IS NOT NULL
    AND clinic_id IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY obligation_dlt_id
    ORDER BY load_inserted_at DESC
  ) = 1
),
settlements AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    s.settlement_date::DATE AS settlement_date,
    s.is_rejected
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  WHERE s._dlt_parent_id IS NOT NULL
),
settlements_joined AS (
  SELECT
    d.clinic_id,
    d.debtor,
    s.settlement_date,
    s.is_rejected
  FROM settlements s
  JOIN obligation_dim d
    ON d.obligation_dlt_id = s.obligation_dlt_id
),
tag_ever_dlt AS (
  SELECT DISTINCT clinic_id
  FROM obligation_dim
),
tag_metrics_by_clinic AS (
  SELECT
    o.clinic_id,
    MAX(IFF(DATE_TRUNC('month', o.due_date)::DATE = (SELECT anchor_month FROM params), 1, 0))::NUMBER AS tag_has_due_in_anchor_month_any,
    MAX(o.due_date)::DATE AS tag_last_due_date_any,
    MAX(IFF(o.debtor = (SELECT capim_debtor_cnpj FROM params), o.due_date, NULL))::DATE AS tag_last_due_date_capimpos
  FROM obligation_dim o
  GROUP BY 1
),
tag_settlement_metrics_by_clinic AS (
  SELECT
    s.clinic_id,
    MAX(IFF(
      (s.is_rejected = FALSE OR s.is_rejected IS NULL)
      AND s.settlement_date IS NOT NULL
      AND DATE_TRUNC('month', s.settlement_date)::DATE = (SELECT anchor_month FROM params),
      1, 0
    ))::NUMBER AS tag_has_settled_in_anchor_month_any,
    MAX(IFF((s.is_rejected = FALSE OR s.is_rejected IS NULL), s.settlement_date, NULL))::DATE AS tag_last_settlement_date_any,
    MAX(IFF((s.is_rejected = FALSE OR s.is_rejected IS NULL) AND s.debtor = (SELECT capim_debtor_cnpj FROM params), s.settlement_date, NULL))::DATE
      AS tag_last_settlement_date_capimpos
  FROM settlements_joined s
  GROUP BY 1
),

base AS (
  SELECT
    p.clinic_id,
    p.payfac_tx_cnt_anchor_month,
    p.payfac_amount_sum_anchor_month,
    p.payfac_amount_p50_anchor_month,
    p.payfac_amount_p90_anchor_month,
    p.payfac_installments_p50_anchor_month,
    p.payfac_installments_p90_anchor_month,
    IFF(e.clinic_id IS NOT NULL, TRUE, FALSE) AS tag_has_ever_dlt,
    COALESCE(sm.tag_has_settled_in_anchor_month_any, 0)::NUMBER AS tag_has_settled_in_anchor_month_any,
    COALESCE(m.tag_has_due_in_anchor_month_any, 0)::NUMBER AS tag_has_due_in_anchor_month_any,
    sm.tag_last_settlement_date_any,
    sm.tag_last_settlement_date_capimpos,
    m.tag_last_due_date_any,
    m.tag_last_due_date_capimpos
  FROM payfac_active_anchor_month p
  LEFT JOIN tag_ever_dlt e
    ON e.clinic_id = p.clinic_id
  LEFT JOIN tag_metrics_by_clinic m
    ON m.clinic_id = p.clinic_id
  LEFT JOIN tag_settlement_metrics_by_clinic sm
    ON sm.clinic_id = p.clinic_id
),
derived AS (
  SELECT
    b.*,
    par.anchor_month,
    par.anchor_month_end,
    DATEDIFF('month', b.tag_last_settlement_date_any, par.anchor_month_end) AS delta_months_last_settlement_any,
    DATEDIFF('month', b.tag_last_due_date_any, par.anchor_month_end) AS delta_months_last_due_any,
    IFF(b.tag_has_ever_dlt AND b.tag_last_settlement_date_any IS NULL, TRUE, FALSE) AS tag_never_settled_in_dlt_window,
    CASE
      WHEN b.tag_last_settlement_date_any IS NULL THEN 'sem data'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, par.anchor_month_end) < 0 THEN '<0m (futuro)'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, par.anchor_month_end) BETWEEN 0 AND 1 THEN '0-1m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, par.anchor_month_end) BETWEEN 2 AND 3 THEN '2-3m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, par.anchor_month_end) BETWEEN 4 AND 6 THEN '4-6m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, par.anchor_month_end) BETWEEN 7 AND 12 THEN '7-12m'
      ELSE '13m+'
    END AS bucket_last_settlement_any,
    CASE
      WHEN b.tag_last_due_date_any IS NULL THEN 'sem data'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, par.anchor_month_end) < 0 THEN '<0m (futuro)'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, par.anchor_month_end) BETWEEN 0 AND 1 THEN '0-1m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, par.anchor_month_end) BETWEEN 2 AND 3 THEN '2-3m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, par.anchor_month_end) BETWEEN 4 AND 6 THEN '4-6m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, par.anchor_month_end) BETWEEN 7 AND 12 THEN '7-12m'
      ELSE '13m+'
    END AS bucket_last_due_any
  FROM base b
  CROSS JOIN params par
),
tag_only_outside_settlement AS (
  SELECT *
  FROM derived
  WHERE tag_has_ever_dlt
    AND tag_has_settled_in_anchor_month_any = 0
),
tag_only_outside_due AS (
  SELECT *
  FROM derived
  WHERE tag_has_ever_dlt
    AND tag_has_due_in_anchor_month_any = 0
),
out AS (
  SELECT
    'summary_counts'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    NULL::TEXT AS axis,
    NULL::TEXT AS bucket,
    COUNT(*)::NUMBER AS payfac_active_clinics,
    COUNT_IF(tag_has_ever_dlt)::NUMBER AS payfac_active_tag_ever_dlt,
    COUNT_IF(NOT tag_has_ever_dlt)::NUMBER AS payfac_active_tag_absent_dlt
  FROM derived

  UNION ALL

  SELECT
    'dist_tag_only_outside'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    'settlement_date'::TEXT AS axis,
    bucket_last_settlement_any::TEXT AS bucket,
    COUNT(*)::NUMBER AS payfac_active_clinics,
    NULL::NUMBER AS payfac_active_tag_ever_dlt,
    NULL::NUMBER AS payfac_active_tag_absent_dlt
  FROM tag_only_outside_settlement
  GROUP BY 1,2,3,4

  UNION ALL

  SELECT
    'dist_tag_only_outside'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    'due_date'::TEXT AS axis,
    bucket_last_due_any::TEXT AS bucket,
    COUNT(*)::NUMBER AS payfac_active_clinics,
    NULL::NUMBER AS payfac_active_tag_ever_dlt,
    NULL::NUMBER AS payfac_active_tag_absent_dlt
  FROM tag_only_outside_due
  GROUP BY 1,2,3,4
)
SELECT *
FROM out
ORDER BY section, axis, bucket
;
-- END_EDA_TAG_PAYFAC_POS__ANCHOR_MONTH_ONLY_OUTSIDE_FRESHNESS__DLT_V1


/* -------------------------------------------------------------------------- */
/* Controle: Trilha A) Counts (DLT) restringindo ao latest load (as-of)       */
/* -------------------------------------------------------------------------- */
-- BEGIN_EDA_TAG_PAYFAC_POS__ANCHOR_MONTH_COUNTS__DLT_LATEST_ONLY_V1
WITH
params AS (
  SELECT
    DATE_TRUNC('month', CURRENT_DATE())::DATE AS anchor_month,
    '40634135000123'::TEXT AS capim_debtor_cnpj
),
payfac_dedup AS (
  SELECT
    p.payfac_transaction_id,
    p.clinic_id,
    p.payfac_transaction_created_at,
    p.payfac_transaction_date,
    p.status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY p.payfac_transaction_id
    ORDER BY p.payfac_transaction_created_at DESC
  ) = 1
),
payfac_active_anchor_month AS (
  SELECT DISTINCT p.clinic_id
  FROM payfac_dedup p
  CROSS JOIN params par
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.status = 'processed'
    AND DATE_TRUNC('month', p.payfac_transaction_date)::DATE = par.anchor_month
),
dlt_latest AS (
  SELECT *
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE is_latest_load = TRUE
),
obligation_latest AS (
  SELECT
    obligation_dlt_id,
    clinic_id,
    debtor::TEXT AS debtor,
    debtor_name,
    due_date::DATE AS due_date
  FROM dlt_latest
  WHERE obligation_dlt_id IS NOT NULL
    AND clinic_id IS NOT NULL
),
settlements AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    s.settlement_date::DATE AS settlement_date,
    s.is_rejected,
    s.amount::NUMBER AS settlement_amount
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  WHERE s._dlt_parent_id IS NOT NULL
),
settlements_joined AS (
  SELECT
    o.clinic_id,
    o.debtor,
    o.debtor_name,
    s.settlement_date,
    s.is_rejected,
    s.settlement_amount
  FROM settlements s
  JOIN obligation_latest o
    ON o.obligation_dlt_id = s.obligation_dlt_id
),
tag_ever_latest AS (
  SELECT DISTINCT clinic_id
  FROM obligation_latest
),
tag_metrics_latest AS (
  SELECT
    o.clinic_id,
    MAX(IFF(DATE_TRUNC('month', o.due_date)::DATE = (SELECT anchor_month FROM params), 1, 0))::NUMBER
      AS tag_has_due_in_anchor_month_any
  FROM obligation_latest o
  GROUP BY 1
),
tag_settlement_metrics_latest AS (
  SELECT
    s.clinic_id,
    MAX(IFF(
      (s.is_rejected = FALSE OR s.is_rejected IS NULL)
      AND s.settlement_date IS NOT NULL
      AND DATE_TRUNC('month', s.settlement_date)::DATE = (SELECT anchor_month FROM params),
      1, 0
    ))::NUMBER AS tag_has_settled_in_anchor_month_any,
    MAX(IFF((s.is_rejected = FALSE OR s.is_rejected IS NULL), s.settlement_date, NULL))::DATE AS tag_last_settlement_date_any
  FROM settlements_joined s
  GROUP BY 1
),
base AS (
  SELECT
    p.clinic_id,
    IFF(e.clinic_id IS NOT NULL, TRUE, FALSE) AS tag_has_ever_dlt_latest_only,
    COALESCE(sm.tag_has_settled_in_anchor_month_any, 0)::NUMBER AS tag_has_settled_in_anchor_month_any,
    COALESCE(m.tag_has_due_in_anchor_month_any, 0)::NUMBER AS tag_has_due_in_anchor_month_any,
    sm.tag_last_settlement_date_any
  FROM payfac_active_anchor_month p
  LEFT JOIN tag_ever_latest e
    ON e.clinic_id = p.clinic_id
  LEFT JOIN tag_metrics_latest m
    ON m.clinic_id = p.clinic_id
  LEFT JOIN tag_settlement_metrics_latest sm
    ON sm.clinic_id = p.clinic_id
),
summary AS (
  SELECT
    (SELECT anchor_month FROM params) AS anchor_month,
    COUNT(*)::NUMBER AS payfac_active_clinics,
    COUNT_IF(tag_has_ever_dlt_latest_only)::NUMBER AS payfac_active_tag_ever_dlt_latest_only,
    COUNT_IF(NOT tag_has_ever_dlt_latest_only)::NUMBER AS payfac_active_tag_absent_dlt_latest_only,
    COUNT_IF(tag_has_ever_dlt_latest_only AND tag_has_settled_in_anchor_month_any = 0)::NUMBER AS payfac_active_tag_not_in_month_by_settlement,
    COUNT_IF(tag_has_ever_dlt_latest_only AND tag_has_due_in_anchor_month_any = 0)::NUMBER AS payfac_active_tag_not_in_month_by_due,
    COUNT_IF(tag_has_ever_dlt_latest_only AND tag_has_settled_in_anchor_month_any = 0 AND tag_has_due_in_anchor_month_any = 0)::NUMBER AS payfac_active_tag_not_in_month_by_both,
    COUNT_IF(tag_has_ever_dlt_latest_only AND tag_last_settlement_date_any IS NULL)::NUMBER AS payfac_active_tag_never_settled_latest_only
  FROM base
)
SELECT * FROM summary
;
-- END_EDA_TAG_PAYFAC_POS__ANCHOR_MONTH_COUNTS__DLT_LATEST_ONLY_V1


/* -------------------------------------------------------------------------- */
/* Trilha B) Janela móvel — resumo wide (U1 ∪ U2) — DLT (7/15/30d)            */
/* -------------------------------------------------------------------------- */
-- BEGIN_EDA_TAG_PAYFAC_POS__WINDOW_WIDE_SUMMARY__DLT_V1
WITH
params AS (
  SELECT
    window_end,
    window_days,
    DATEADD('day', -window_days, window_end)::DATE AS window_start,
    saas_min_tx_per_source,
    '40634135000123'::TEXT AS capim_debtor_cnpj
  FROM (
    SELECT * FROM VALUES
      (CURRENT_DATE()::DATE, 7::NUMBER, 3::NUMBER),
      (CURRENT_DATE()::DATE, 15::NUMBER, 3::NUMBER),
      (CURRENT_DATE()::DATE, 30::NUMBER, 3::NUMBER)
  ) v(window_end, window_days, saas_min_tx_per_source)
),

/* -------------------- Universo U1 ∪ U2 ----------------------------------- */
clinics_snap AS (
  SELECT
    clinic_id,
    has_capim_pos AS has_capim_pos_snapshot
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
  WHERE clinic_id IS NOT NULL
),
payfac_dedup AS (
  SELECT
    payfac_transaction_id,
    clinic_id,
    payfac_transaction_created_at,
    payfac_transaction_date,
    transaction_amount,
    status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY payfac_transaction_id
    ORDER BY payfac_transaction_created_at DESC
  ) = 1
),
payfac_all AS (
  SELECT
    clinic_id,
    MIN(payfac_transaction_date)::DATE AS payfac_first_tx_at,
    MAX(payfac_transaction_date)::DATE AS payfac_last_tx_at
  FROM payfac_dedup
  WHERE clinic_id IS NOT NULL
    AND status = 'processed'
    AND payfac_transaction_date IS NOT NULL
  GROUP BY 1
),
payfac_window AS (
  SELECT
    p.clinic_id,
    prm.window_end,
    prm.window_days,
    COUNT(DISTINCT p.payfac_transaction_id)::NUMBER AS payfac_tx_cnt_window,
    SUM(p.transaction_amount)::NUMBER AS payfac_amount_sum_window
  FROM payfac_dedup p
  CROSS JOIN params prm
  WHERE p.clinic_id IS NOT NULL
    AND p.status = 'processed'
    AND p.payfac_transaction_date IS NOT NULL
    AND p.payfac_transaction_date::DATE BETWEEN prm.window_start AND prm.window_end
  GROUP BY 1,2,3
),
universe_clinics AS (
  SELECT clinic_id FROM clinics_snap WHERE has_capim_pos_snapshot = TRUE
  UNION
  SELECT clinic_id FROM payfac_all
),

/* -------------------- SaaS POS registry (cadastro; snapshot) -------------- */
pos_norm AS (
  SELECT
    pos.clinic_id,
    pos.source AS pos_source,
    DATEADD('hour', -3, pos.created_at) AS pos_created_at,
    DATEADD('hour', -3, pos.discarded_at) AS pos_discarded_at
  FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
  JOIN universe_clinics u
    ON u.clinic_id = pos.clinic_id
  WHERE pos.source IS NOT NULL
),
pos_registry_snapshot AS (
  SELECT
    clinic_id,
    COUNT(*)::NUMBER AS pos_registry_total_cnt,
    COUNT_IF(pos_discarded_at IS NULL)::NUMBER AS pos_registry_active_cnt,
    COUNT(DISTINCT pos_source)::NUMBER AS pos_registry_distinct_sources_total,
    COUNT(DISTINCT IFF(pos_discarded_at IS NULL, pos_source, NULL))::NUMBER AS pos_registry_distinct_sources_active,
    COUNT_IF(pos_discarded_at IS NULL AND pos_source = 'capim')::NUMBER AS pos_registry_active_cnt_capim,
    COUNT_IF(pos_discarded_at IS NULL AND pos_source <> 'capim')::NUMBER AS pos_registry_active_cnt_non_capim,
    COUNT(DISTINCT IFF(pos_discarded_at IS NULL AND pos_source <> 'capim', pos_source, NULL))::NUMBER AS pos_registry_distinct_sources_active_non_capim,

    /* Proxy de recência (cadastro/capacidade): created_at */
    MIN(pos_created_at)::TIMESTAMP_NTZ AS pos_registry_min_created_at,
    MAX(pos_created_at)::TIMESTAMP_NTZ AS pos_registry_max_created_at,
    MIN(IFF(pos_discarded_at IS NULL, pos_created_at, NULL))::TIMESTAMP_NTZ AS pos_registry_active_min_created_at,
    MAX(IFF(pos_discarded_at IS NULL, pos_created_at, NULL))::TIMESTAMP_NTZ AS pos_registry_active_max_created_at,
    MIN(IFF(pos_discarded_at IS NULL AND pos_source <> 'capim', pos_created_at, NULL))::TIMESTAMP_NTZ AS pos_registry_active_non_capim_min_created_at,
    MAX(IFF(pos_discarded_at IS NULL AND pos_source <> 'capim', pos_created_at, NULL))::TIMESTAMP_NTZ AS pos_registry_active_non_capim_max_created_at
  FROM pos_norm
  GROUP BY 1
),

/* -------------------- SaaS operacional (janela) --------------------------- */
time_slots_norm AS (
  SELECT
    t.clinic_id,
    t.patient_id,
    t.event_kind,
    t.status,
    t.discarded_at,
    DATEADD('hour', -3, t.start_date) AS time_slot_start_date_at
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  JOIN universe_clinics u
    ON u.clinic_id = t.clinic_id
),
saas_time_slots_window AS (
  SELECT
    ts.clinic_id,
    prm.window_end,
    prm.window_days,
    COUNT(*)::NUMBER AS saas_time_slots_appointments_cnt_window,
    COUNT(DISTINCT ts.patient_id)::NUMBER AS saas_time_slots_distinct_patients_cnt_window
  FROM time_slots_norm ts
  CROSS JOIN params prm
  WHERE ts.event_kind = 'appointment'
    AND ts.discarded_at IS NULL
    AND ts.status IN ('confirmed', 'pending')
    AND ts.time_slot_start_date_at IS NOT NULL
    AND ts.time_slot_start_date_at::DATE BETWEEN prm.window_start AND prm.window_end
  GROUP BY 1,2,3
),
patients_norm AS (
  SELECT
    p.clinic_id,
    DATEADD('hour', -3, p.created_at) AS patient_created_at,
    p.creation_source,
    p.discarded_at
  FROM CAPIM_DATA.DASH_PRODUCTION.PATIENTS p
  JOIN universe_clinics u
    ON u.clinic_id = p.clinic_id
),
saas_patients_window AS (
  SELECT
    pn.clinic_id,
    prm.window_end,
    prm.window_days,
    COUNT(*)::NUMBER AS saas_patients_created_cnt_window,
    COUNT_IF(pn.creation_source = 'csv_upload')::NUMBER AS saas_patients_created_import_cnt_window,
    COUNT_IF(pn.creation_source <> 'csv_upload' OR pn.creation_source IS NULL)::NUMBER AS saas_patients_created_non_import_cnt_window
  FROM patients_norm pn
  CROSS JOIN params prm
  WHERE pn.discarded_at IS NULL
    AND pn.patient_created_at IS NOT NULL
    AND pn.patient_created_at::DATE BETWEEN prm.window_start AND prm.window_end
  GROUP BY 1,2,3
),

/* -------------------- SaaS transacional (REMOTE_TRANSACTIONS; janela) ----- */
remote_tx_norm AS (
  SELECT
    r.clinic_id,
    r.point_of_sale_id,
    r.amount,
    r.status,
    DATEADD('hour', -3, r.created_at) AS remote_created_at
  FROM CAPIM_DATA.DASH_PRODUCTION.REMOTE_TRANSACTIONS r
  JOIN universe_clinics u
    ON u.clinic_id = r.clinic_id
  WHERE r.point_of_sale_id IS NOT NULL
),
remote_tx_joined AS (
  SELECT
    r.clinic_id,
    r.amount,
    r.status,
    r.remote_created_at,
    pos.source AS pos_source
  FROM remote_tx_norm r
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
    ON pos.id = r.point_of_sale_id
),
remote_tx_window AS (
  SELECT
    r.clinic_id,
    prm.window_end,
    prm.window_days,
    prm.saas_min_tx_per_source,
    r.pos_source,
    COUNT(*)::NUMBER AS tx_cnt_source_window,
    SUM(r.amount)::NUMBER AS amount_sum_source_window
  FROM remote_tx_joined r
  CROSS JOIN params prm
  WHERE r.status = 'approved'
    AND r.remote_created_at IS NOT NULL
    AND r.remote_created_at::DATE BETWEEN prm.window_start AND prm.window_end
    AND r.pos_source IS NOT NULL
  GROUP BY 1,2,3,4,5
),
remote_tx_window_summary AS (
  SELECT
    clinic_id,
    window_end,
    window_days,
    SUM(tx_cnt_source_window)::NUMBER AS saas_tx_cnt_window,
    SUM(amount_sum_source_window)::NUMBER AS saas_amount_sum_window,
    COUNT(DISTINCT IFF(tx_cnt_source_window >= saas_min_tx_per_source, pos_source, NULL))::NUMBER AS saas_distinct_pos_sources_window,
    IFF(saas_distinct_pos_sources_window >= 2, TRUE, FALSE) AS saas_has_multi_source_window
  FROM remote_tx_window
  GROUP BY 1,2,3, saas_min_tx_per_source
),
remote_tx_top_source AS (
  SELECT
    clinic_id,
    window_end,
    window_days,
    pos_source AS saas_top_source_1,
    tx_cnt_source_window::NUMBER AS saas_top_source_1_tx_cnt
  FROM remote_tx_window
  QUALIFY ROW_NUMBER() OVER (PARTITION BY clinic_id, window_end, window_days ORDER BY tx_cnt_source_window DESC, pos_source) = 1
),

/* -------------------- TAG via DLT view + settlements (janela) ------------- */
dlt_view AS (
  SELECT *
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
),
obligation_dim AS (
  SELECT
    obligation_dlt_id,
    clinic_id,
    debtor::TEXT AS debtor,
    debtor_name,
    due_date::DATE AS due_date
  FROM dlt_view
  WHERE obligation_dlt_id IS NOT NULL
    AND clinic_id IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (PARTITION BY obligation_dlt_id ORDER BY load_inserted_at DESC) = 1
),
settlements AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    s.settlement_date::DATE AS settlement_date,
    s.is_rejected,
    s.amount::NUMBER AS settlement_amount
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  WHERE s._dlt_parent_id IS NOT NULL
),
settlements_joined AS (
  SELECT
    d.clinic_id,
    d.debtor,
    d.debtor_name,
    d.due_date,
    s.settlement_date,
    s.is_rejected,
    s.settlement_amount
  FROM settlements s
  JOIN obligation_dim d
    ON d.obligation_dlt_id = s.obligation_dlt_id
),
tag_ever AS (
  SELECT
    clinic_id,
    TRUE AS tag_has_ever,
    MAX(IFF(debtor = '40634135000123', 1, 0))::NUMBER AS tag_has_capimpos_ever,
    MAX(due_date)::DATE AS tag_last_seen_due_date
  FROM obligation_dim
  GROUP BY 1
),
tag_last_seen_settlement AS (
  SELECT
    clinic_id,
    MAX(IFF((is_rejected = FALSE OR is_rejected IS NULL), settlement_date, NULL))::DATE AS tag_last_seen_settlement_date
  FROM settlements_joined
  GROUP BY 1
),
tag_window_settled AS (
  SELECT
    s.clinic_id,
    prm.window_end,
    prm.window_days,
    s.debtor,
    s.debtor_name,
    IFF(s.debtor = prm.capim_debtor_cnpj, TRUE, FALSE) AS is_capimpos_proxy,
    s.settlement_amount
  FROM settlements_joined s
  CROSS JOIN params prm
  WHERE (s.is_rejected = FALSE OR s.is_rejected IS NULL)
    AND s.settlement_date IS NOT NULL
    AND s.settlement_date::DATE BETWEEN prm.window_start AND prm.window_end
),
tag_window_summary AS (
  SELECT
    clinic_id,
    window_end,
    window_days,
    SUM(settlement_amount)::NUMBER AS tag_settled_amount_total,
    SUM(IFF(is_capimpos_proxy, settlement_amount, 0))::NUMBER AS tag_settled_amount_capim,
    SUM(IFF(NOT is_capimpos_proxy, settlement_amount, 0))::NUMBER AS tag_settled_amount_other,
    COUNT(DISTINCT IFF(NOT is_capimpos_proxy, debtor, NULL))::NUMBER AS tag_settled_n_other_debtors
  FROM tag_window_settled
  GROUP BY 1,2,3
),
tag_top_other_debtor AS (
  SELECT
    clinic_id,
    window_end,
    window_days,
    debtor AS tag_top_other_debtor_1,
    MAX(debtor_name) AS tag_top_other_debtor_1_name,
    SUM(settlement_amount)::NUMBER AS tag_top_other_debtor_1_amount
  FROM tag_window_settled
  WHERE NOT is_capimpos_proxy
  GROUP BY 1,2,3,4
  QUALIFY ROW_NUMBER() OVER (PARTITION BY clinic_id, window_end, window_days ORDER BY tag_top_other_debtor_1_amount DESC, debtor) = 1
),

/* -------------------- Output (wide) -------------------------------------- */
panel AS (
  SELECT
    u.clinic_id,
    prm.window_end,
    prm.window_days,

    cs.has_capim_pos_snapshot,
    pa.payfac_first_tx_at,
    pa.payfac_last_tx_at,
    IFF(COALESCE(pw.payfac_tx_cnt_window, 0) > 0, TRUE, FALSE) AS payfac_active_window,
    COALESCE(pw.payfac_tx_cnt_window, 0)::NUMBER AS payfac_tx_cnt_window,
    COALESCE(pw.payfac_amount_sum_window, 0)::NUMBER AS payfac_amount_sum_window,

    COALESCE(te.tag_has_ever, FALSE) AS tag_has_ever,
    IFF(COALESCE(te.tag_has_capimpos_ever, 0) > 0, TRUE, FALSE) AS tag_has_capimpos_ever,
    tls.tag_last_seen_settlement_date,
    te.tag_last_seen_due_date,

    IFF(COALESCE(tw.tag_settled_amount_total, 0) > 0, TRUE, FALSE) AS tag_has_settled_in_window,
    COALESCE(tw.tag_settled_amount_total, 0)::NUMBER AS tag_settled_amount_total,
    COALESCE(tw.tag_settled_amount_capim, 0)::NUMBER AS tag_settled_amount_capim,
    COALESCE(tw.tag_settled_amount_other, 0)::NUMBER AS tag_settled_amount_other,
    ROUND(100 * COALESCE(tw.tag_settled_amount_other, 0) / NULLIF(COALESCE(tw.tag_settled_amount_total, 0), 0), 4) AS tag_settled_pct_other,
    IFF(COALESCE(tw.tag_settled_amount_other, 0) > 0, TRUE, FALSE) AS tag_has_other_debtor_settled_in_window,
    COALESCE(tw.tag_settled_n_other_debtors, 0)::NUMBER AS tag_settled_n_other_debtors,
    tod.tag_top_other_debtor_1,
    tod.tag_top_other_debtor_1_name,
    ROUND(100 * COALESCE(tod.tag_top_other_debtor_1_amount, 0) / NULLIF(COALESCE(tw.tag_settled_amount_other, 0), 0), 4) AS tag_top_other_debtor_1_pct_within_other,

    /* Classe de observabilidade TAG (janela) */
    CASE
      WHEN COALESCE(tw.tag_settled_amount_total, 0) > 0 THEN 'tag_contemporary_settled'
      WHEN COALESCE(te.tag_has_ever, FALSE) THEN 'tag_only_outside_window'
      ELSE 'tag_absent'
    END::TEXT AS tag_visibility_class_window,

    /* POS registry (snapshot; capacidade) */
    COALESCE(pr.pos_registry_total_cnt, 0)::NUMBER AS pos_registry_total_cnt,
    COALESCE(pr.pos_registry_active_cnt, 0)::NUMBER AS pos_registry_active_cnt,
    COALESCE(pr.pos_registry_distinct_sources_total, 0)::NUMBER AS pos_registry_distinct_sources_total,
    COALESCE(pr.pos_registry_distinct_sources_active, 0)::NUMBER AS pos_registry_distinct_sources_active,
    IFF(COALESCE(pr.pos_registry_distinct_sources_active,0) >= 2, TRUE, FALSE) AS pos_registry_has_multi_source_active,
    COALESCE(pr.pos_registry_active_cnt_capim, 0)::NUMBER AS pos_registry_active_cnt_capim,
    COALESCE(pr.pos_registry_active_cnt_non_capim, 0)::NUMBER AS pos_registry_active_cnt_non_capim,
    IFF(COALESCE(pr.pos_registry_active_cnt_non_capim,0) > 0, TRUE, FALSE) AS pos_registry_has_non_capim_active,

    /* POS registry: proxy de recência */
    pr.pos_registry_min_created_at,
    pr.pos_registry_max_created_at,
    pr.pos_registry_active_min_created_at,
    pr.pos_registry_active_max_created_at,
    pr.pos_registry_active_non_capim_min_created_at,
    pr.pos_registry_active_non_capim_max_created_at,

    /* SaaS vivo (operacional) */
    COALESCE(st.saas_time_slots_appointments_cnt_window, 0)::NUMBER AS saas_time_slots_appointments_cnt_window,
    COALESCE(st.saas_time_slots_distinct_patients_cnt_window, 0)::NUMBER AS saas_time_slots_distinct_patients_cnt_window,
    COALESCE(sp.saas_patients_created_cnt_window, 0)::NUMBER AS saas_patients_created_cnt_window,
    COALESCE(sp.saas_patients_created_import_cnt_window, 0)::NUMBER AS saas_patients_created_import_cnt_window,
    IFF(
      COALESCE(st.saas_time_slots_appointments_cnt_window, 0) > 0
      OR COALESCE(sp.saas_patients_created_non_import_cnt_window, 0) > 0,
      TRUE, FALSE
    ) AS saas_alive_window,

    /* SaaS transacional (remote) */
    COALESCE(rt.saas_tx_cnt_window, 0)::NUMBER AS saas_tx_cnt_window,
    COALESCE(rt.saas_amount_sum_window, 0)::NUMBER AS saas_amount_sum_window,
    COALESCE(rt.saas_distinct_pos_sources_window, 0)::NUMBER AS saas_distinct_pos_sources_window,
    COALESCE(rt.saas_has_multi_source_window, FALSE) AS saas_has_multi_source_window,
    rtop.saas_top_source_1,
    ROUND(100 * COALESCE(rtop.saas_top_source_1_tx_cnt, 0) / NULLIF(COALESCE(rt.saas_tx_cnt_window, 0), 0), 4) AS saas_top_source_1_pct_tx
  FROM universe_clinics u
  CROSS JOIN params prm
  LEFT JOIN clinics_snap cs
    ON cs.clinic_id = u.clinic_id
  LEFT JOIN payfac_all pa
    ON pa.clinic_id = u.clinic_id
  LEFT JOIN payfac_window pw
    ON pw.clinic_id = u.clinic_id
   AND pw.window_end = prm.window_end
   AND pw.window_days = prm.window_days
  LEFT JOIN pos_registry_snapshot pr
    ON pr.clinic_id = u.clinic_id
  LEFT JOIN saas_time_slots_window st
    ON st.clinic_id = u.clinic_id
   AND st.window_end = prm.window_end
   AND st.window_days = prm.window_days
  LEFT JOIN saas_patients_window sp
    ON sp.clinic_id = u.clinic_id
   AND sp.window_end = prm.window_end
   AND sp.window_days = prm.window_days
  LEFT JOIN remote_tx_window_summary rt
    ON rt.clinic_id = u.clinic_id
   AND rt.window_end = prm.window_end
   AND rt.window_days = prm.window_days
  LEFT JOIN remote_tx_top_source rtop
    ON rtop.clinic_id = u.clinic_id
   AND rtop.window_end = prm.window_end
   AND rtop.window_days = prm.window_days
  LEFT JOIN tag_ever te
    ON te.clinic_id = u.clinic_id
  LEFT JOIN tag_last_seen_settlement tls
    ON tls.clinic_id = u.clinic_id
  LEFT JOIN tag_window_summary tw
    ON tw.clinic_id = u.clinic_id
   AND tw.window_end = prm.window_end
   AND tw.window_days = prm.window_days
  LEFT JOIN tag_top_other_debtor tod
    ON tod.clinic_id = u.clinic_id
   AND tod.window_end = prm.window_end
   AND tod.window_days = prm.window_days
)
SELECT *
FROM panel
ORDER BY clinic_id, window_days
;
-- END_EDA_TAG_PAYFAC_POS__WINDOW_WIDE_SUMMARY__DLT_V1


/* -------------------------------------------------------------------------- */
/* Trilha B) Janela móvel — mix de debtor (TAG) — DLT (7/15/30d)              */
/* -------------------------------------------------------------------------- */
-- BEGIN_EDA_TAG_PAYFAC_POS__WINDOW_TAG_DEBTOR_MIX__DLT_V1
WITH
params AS (
  SELECT
    window_end,
    window_days,
    DATEADD('day', -window_days, window_end)::DATE AS window_start
  FROM (
    SELECT * FROM VALUES
      (CURRENT_DATE()::DATE, 7::NUMBER),
      (CURRENT_DATE()::DATE, 15::NUMBER),
      (CURRENT_DATE()::DATE, 30::NUMBER)
  ) v(window_end, window_days)
),

universe_clinics AS (
  /* U1 ∪ U2 (igual ao estudo): vínculo OU Payfac ever */
  WITH payfac_dedup AS (
    SELECT
      payfac_transaction_id,
      clinic_id,
      payfac_transaction_created_at,
      payfac_transaction_date,
      status
    FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
    QUALIFY ROW_NUMBER() OVER (
      PARTITION BY payfac_transaction_id
      ORDER BY payfac_transaction_created_at DESC
    ) = 1
  ),
  payfac_any AS (
    SELECT DISTINCT clinic_id
    FROM payfac_dedup
    WHERE clinic_id IS NOT NULL
      AND status = 'processed'
  ),
  clinics_has AS (
    SELECT clinic_id
    FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
    WHERE has_capim_pos = TRUE
      AND clinic_id IS NOT NULL
  )
  SELECT clinic_id FROM clinics_has
  UNION
  SELECT clinic_id FROM payfac_any
),

/* TAG via DLT view + settlements (dedupe por obligation_dlt_id) */
dlt_view AS (
  SELECT *
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
),
obligation_dim AS (
  SELECT
    obligation_dlt_id,
    clinic_id,
    debtor::TEXT AS debtor,
    debtor_name
  FROM dlt_view
  WHERE obligation_dlt_id IS NOT NULL
    AND clinic_id IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (PARTITION BY obligation_dlt_id ORDER BY load_inserted_at DESC) = 1
),
settlements AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    s.settlement_date::DATE AS settlement_date,
    s.is_rejected,
    s.amount::NUMBER AS settlement_amount
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  WHERE s._dlt_parent_id IS NOT NULL
),
tag_window AS (
  SELECT
    d.clinic_id,
    d.debtor,
    COALESCE(d.debtor_name, '<unknown>') AS debtor_name,
    IFF(d.debtor = '40634135000123', 1, 0)::NUMBER AS is_capim_pos_num_proxy,
    s.settlement_amount AS amount,
    p.window_days
  FROM settlements s
  JOIN obligation_dim d
    ON d.obligation_dlt_id = s.obligation_dlt_id
  CROSS JOIN params p
  JOIN universe_clinics u
    ON u.clinic_id = d.clinic_id
  WHERE (s.is_rejected = FALSE OR s.is_rejected IS NULL)
    AND s.settlement_date IS NOT NULL
    AND s.settlement_date::DATE BETWEEN p.window_start AND p.window_end
),
mix_raw AS (
  SELECT
    clinic_id,
    debtor,
    debtor_name,
    window_days,
    SUM(amount)::NUMBER AS amount_total,
    SUM(IFF(is_capim_pos_num_proxy = 1, amount, 0))::NUMBER AS amount_capim_pos,
    SUM(IFF(is_capim_pos_num_proxy = 0, amount, 0))::NUMBER AS amount_non_capim_pos
  FROM tag_window
  GROUP BY 1,2,3,4
),
mix_with_totals AS (
  SELECT
    m.*,
    SUM(m.amount_total) OVER (PARTITION BY m.clinic_id, m.window_days)::NUMBER AS clinic_amount_total,
    SUM(m.amount_non_capim_pos) OVER (PARTITION BY m.clinic_id, m.window_days)::NUMBER AS clinic_amount_non_capim_pos
  FROM mix_raw m
)
SELECT
  m.clinic_id,
  m.window_days,
  m.debtor,
  m.debtor_name,
  m.amount_total,
  m.amount_capim_pos,
  m.amount_non_capim_pos,
  m.clinic_amount_total,
  ROUND(100 * m.amount_total / NULLIF(m.clinic_amount_total, 0), 4) AS pct_of_clinic_amount_total,
  ROUND(100 * m.amount_non_capim_pos / NULLIF(m.clinic_amount_total, 0), 4) AS pct_of_clinic_amount_non_capim_over_total,
  ROUND(100 * m.amount_non_capim_pos / NULLIF(m.clinic_amount_non_capim_pos, 0), 4) AS pct_of_clinic_non_capim_amount_within_non_capim
FROM mix_with_totals m
ORDER BY
  m.clinic_id,
  m.window_days,
  m.amount_total DESC
;
-- END_EDA_TAG_PAYFAC_POS__WINDOW_TAG_DEBTOR_MIX__DLT_V1


/* -------------------------------------------------------------------------- */
/* Investigação: antecipação automática — clínicas “bem observáveis” no DLT    */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__AUTO_ANTICIPATION__CLINIC_SAMPLE_V1
/*
Objetivo:
  - Selecionar clínicas Payfac com:
    (a) antecipação automática (CAPIM_ANALYTICS.CAPIM_POS)
    (b) observabilidade "completa" na view DLT (presente em todos os loads da janela confiável)
  - Retornar amostra pequena para engenharia reversa do ciclo de vida das URs.

Saídas:
  - section='summary': contagens
  - section='sample': top N clínicas candidatas (com métricas de contexto)
*/
WITH
params AS (
  SELECT
    25::NUMBER AS top_n,
    '40634135000123'::TEXT AS capim_debtor_cnpj
),
dlt AS (
  SELECT *
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
),
loads AS (
  SELECT DISTINCT
    load_id,
    load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at
  FROM dlt
  WHERE load_id IS NOT NULL
    AND load_inserted_at IS NOT NULL
),
load_window AS (
  SELECT
    load_id,
    load_inserted_at,
    ROW_NUMBER() OVER (ORDER BY load_inserted_at ASC) AS load_rank_asc
  FROM loads
),
window_meta AS (
  SELECT
    COUNT(*)::NUMBER AS loads_cnt,
    MIN(load_inserted_at) AS min_load_inserted_at,
    MAX(load_inserted_at) AS max_load_inserted_at
  FROM load_window
),
clinic_presence AS (
  SELECT
    clinic_id,
    COUNT(DISTINCT load_id)::NUMBER AS present_loads_cnt
  FROM dlt
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),
clinics_fully_observable AS (
  SELECT
    c.clinic_id
  FROM clinic_presence c
  WHERE c.present_loads_cnt = (SELECT loads_cnt FROM window_meta)
),
payfac_clinics_ever AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND status = 'processed'
    AND payfac_transaction_date IS NOT NULL
),
capim_pos_by_clinic AS (
  SELECT
    clinic_id,
    COUNT(DISTINCT anticipation_type)::NUMBER AS anticipation_type_distinct_cnt,
    CASE
      WHEN COUNT(DISTINCT anticipation_type) = 0 THEN NULL
      WHEN COUNT(DISTINCT anticipation_type) = 1 THEN MIN(anticipation_type)::TEXT
      ELSE 'multiple'::TEXT
    END AS anticipation_type
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),
candidates AS (
  SELECT
    cfo.clinic_id
  FROM clinics_fully_observable cfo
  JOIN payfac_clinics_ever p
    ON p.clinic_id = cfo.clinic_id
  JOIN capim_pos_by_clinic cp
    ON cp.clinic_id = cfo.clinic_id
  WHERE cp.anticipation_type = 'automatic'
    AND cp.anticipation_type_distinct_cnt = 1
),
context AS (
  SELECT
    d.clinic_id,
    COUNT(DISTINCT d.unique_id)::NUMBER AS unique_ids_cnt_window,
    COUNT(*)::NUMBER AS rows_cnt_window,
    COUNT(DISTINCT d.debtor)::NUMBER AS distinct_debtors_cnt_window,
    MAX(IFF(d.debtor = (SELECT capim_debtor_cnpj FROM params), 1, 0))::NUMBER AS has_capim_debtor_any
  FROM dlt d
  JOIN candidates c
    ON c.clinic_id = d.clinic_id
  GROUP BY 1
),
summary AS (
  SELECT
    'summary'::TEXT AS section,
    (SELECT loads_cnt FROM window_meta)::NUMBER AS loads_cnt,
    (SELECT min_load_inserted_at FROM window_meta) AS min_load_inserted_at,
    (SELECT max_load_inserted_at FROM window_meta) AS max_load_inserted_at,
    (SELECT COUNT(*) FROM candidates)::NUMBER AS clinics_candidates_cnt,
    NULL::NUMBER AS clinic_id,
    NULL::NUMBER AS unique_ids_cnt_window,
    NULL::NUMBER AS rows_cnt_window,
    NULL::NUMBER AS distinct_debtors_cnt_window,
    NULL::NUMBER AS has_capim_debtor_any
),
sample_out AS (
  SELECT
    'sample'::TEXT AS section,
    (SELECT loads_cnt FROM window_meta)::NUMBER AS loads_cnt,
    (SELECT min_load_inserted_at FROM window_meta) AS min_load_inserted_at,
    (SELECT max_load_inserted_at FROM window_meta) AS max_load_inserted_at,
    NULL::NUMBER AS clinics_candidates_cnt,
    ctx.clinic_id,
    ctx.unique_ids_cnt_window,
    ctx.rows_cnt_window,
    ctx.distinct_debtors_cnt_window,
    ctx.has_capim_debtor_any
  FROM context ctx
  QUALIFY ROW_NUMBER() OVER (ORDER BY unique_ids_cnt_window DESC, rows_cnt_window DESC, clinic_id) <= (SELECT top_n FROM params)
)
SELECT * FROM summary
UNION ALL
SELECT * FROM sample_out
ORDER BY section, unique_ids_cnt_window DESC NULLS LAST
;
-- END_INV_DLT_TAG__AUTO_ANTICIPATION__CLINIC_SAMPLE_V1


/* -------------------------------------------------------------------------- */
/* Investigação: ciclo de vida das URs (unique_id) — amostra automática        */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__AUTO_ANTICIPATION__UR_LIFECYCLE_V1
/*
Objetivo:
  - Para uma amostra de clínicas (auto-anticipation + fully observable),
    descrever nascimento/continuidade/morte de unique_ids por load.
  - Medir "como nasce" olhando o primeiro load de cada unique_id:
    - relação due_date vs obligation_expected_settlement_date
    - proxy de antecipação via settlement_date < due_date (via join no DLT settlements)
*/
WITH
params AS (
  SELECT
    10::NUMBER AS top_n_clinics,
    '40634135000123'::TEXT AS capim_debtor_cnpj
),
dlt AS (
  SELECT *
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
),
loads AS (
  SELECT DISTINCT
    load_id,
    load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at
  FROM dlt
  WHERE load_id IS NOT NULL
    AND load_inserted_at IS NOT NULL
),
load_window AS (
  SELECT
    load_id,
    load_inserted_at,
    ROW_NUMBER() OVER (ORDER BY load_inserted_at ASC) AS load_rank_asc
  FROM loads
),
window_meta AS (
  SELECT COUNT(*)::NUMBER AS loads_cnt FROM load_window
),
clinic_presence AS (
  SELECT
    clinic_id,
    COUNT(DISTINCT load_id)::NUMBER AS present_loads_cnt
  FROM dlt
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),
clinics_fully_observable AS (
  SELECT clinic_id
  FROM clinic_presence
  WHERE present_loads_cnt = (SELECT loads_cnt FROM window_meta)
),
capim_pos_by_clinic AS (
  SELECT
    clinic_id,
    COUNT(DISTINCT anticipation_type)::NUMBER AS anticipation_type_distinct_cnt,
    CASE
      WHEN COUNT(DISTINCT anticipation_type) = 0 THEN NULL
      WHEN COUNT(DISTINCT anticipation_type) = 1 THEN MIN(anticipation_type)::TEXT
      ELSE 'multiple'::TEXT
    END AS anticipation_type
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),
payfac_clinics_ever AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND status = 'processed'
    AND payfac_transaction_date IS NOT NULL
),
candidates AS (
  SELECT cfo.clinic_id
  FROM clinics_fully_observable cfo
  JOIN payfac_clinics_ever p
    ON p.clinic_id = cfo.clinic_id
  JOIN capim_pos_by_clinic cp
    ON cp.clinic_id = cfo.clinic_id
  WHERE cp.anticipation_type = 'automatic'
    AND cp.anticipation_type_distinct_cnt = 1
),
top_clinics AS (
  SELECT
    c.clinic_id,
    COUNT(DISTINCT d.unique_id)::NUMBER AS unique_ids_cnt
  FROM candidates c
  JOIN dlt d
    ON d.clinic_id = c.clinic_id
  GROUP BY 1
  QUALIFY ROW_NUMBER() OVER (ORDER BY unique_ids_cnt DESC, c.clinic_id) <= (SELECT top_n_clinics FROM params)
),
panel AS (
  SELECT DISTINCT
    w.load_rank_asc,
    w.load_id,
    w.load_inserted_at,
    d.clinic_id,
    d.unique_id,
    d.obligation_dlt_id,
    d.due_date::DATE AS due_date,
    d.obligation_expected_settlement_date::DATE AS obligation_expected_settlement_date
  FROM dlt d
  JOIN load_window w
    ON w.load_id = d.load_id
  JOIN top_clinics tc
    ON tc.clinic_id = d.clinic_id
  WHERE d.unique_id IS NOT NULL
),
per_unique AS (
  SELECT
    p.clinic_id,
    p.unique_id,
    MIN(load_rank_asc) AS first_load_rank,
    MAX(load_rank_asc) AS last_load_rank,
    COUNT(DISTINCT load_id)::NUMBER AS present_loads_cnt
  FROM panel p
  GROUP BY 1,2
),
by_load_unique AS (
  SELECT
    p.clinic_id,
    p.load_rank_asc,
    COUNT(DISTINCT p.unique_id)::NUMBER AS unique_ids_cnt_in_load,
    COUNT(DISTINCT IFF(u.first_load_rank = p.load_rank_asc, p.unique_id, NULL))::NUMBER AS unique_ids_born_in_load,
    COUNT(DISTINCT IFF(u.last_load_rank = p.load_rank_asc, p.unique_id, NULL))::NUMBER AS unique_ids_last_seen_in_load
  FROM panel p
  JOIN per_unique u
    ON u.clinic_id = p.clinic_id
   AND u.unique_id = p.unique_id
  GROUP BY 1,2
),

/* "como nasce": olhar obrigações no primeiro load de cada unique_id */
birth_obligations AS (
  SELECT DISTINCT
    p.clinic_id,
    p.unique_id,
    p.obligation_dlt_id,
    p.due_date,
    p.obligation_expected_settlement_date,
    IFF(p.obligation_expected_settlement_date IS NOT NULL AND p.due_date IS NOT NULL
        AND p.obligation_expected_settlement_date < p.due_date, 1, 0)::NUMBER AS is_expected_before_due
  FROM panel p
  JOIN per_unique u
    ON u.clinic_id = p.clinic_id
   AND u.unique_id = p.unique_id
  WHERE p.load_rank_asc = u.first_load_rank
),
settlements AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    s.settlement_date::DATE AS settlement_date,
    s.is_rejected
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  WHERE s._dlt_parent_id IS NOT NULL
),
birth_obligations_with_settlement AS (
  SELECT
    b.*,
    MIN(IFF(s.is_rejected = FALSE OR s.is_rejected IS NULL, s.settlement_date, NULL)) AS first_settlement_date_any
  FROM birth_obligations b
  LEFT JOIN settlements s
    ON s.obligation_dlt_id = b.obligation_dlt_id
  GROUP BY 1,2,3,4,5,6
),
birth_summary AS (
  SELECT
    'birth_summary'::TEXT AS section,
    b.clinic_id,
    NULL::NUMBER AS load_rank_asc,
    NULL::NUMBER AS unique_ids_cnt_in_load,
    NULL::NUMBER AS unique_ids_born_in_load,
    NULL::NUMBER AS unique_ids_last_seen_in_load,
    COUNT(DISTINCT unique_id)::NUMBER AS unique_ids_born_cnt,
    COUNT(*)::NUMBER AS obligations_cnt,
    ROUND(100 * AVG(is_expected_before_due), 4) AS pct_obligations_expected_before_due,
    ROUND(
      100 * AVG(IFF(first_settlement_date_any IS NOT NULL AND due_date IS NOT NULL AND first_settlement_date_any < due_date, 1, 0)),
      4
    ) AS pct_obligations_with_anticipation_settlement_lt_due
  FROM birth_obligations_with_settlement b
  GROUP BY 1,2
),
lifecyle_by_load AS (
  SELECT
    'lifecycle_by_load'::TEXT AS section,
    bl.clinic_id,
    bl.load_rank_asc,
    bl.unique_ids_cnt_in_load,
    bl.unique_ids_born_in_load,
    bl.unique_ids_last_seen_in_load,
    NULL::NUMBER AS unique_ids_born_cnt,
    NULL::NUMBER AS obligations_cnt,
    NULL::FLOAT AS pct_obligations_expected_before_due,
    NULL::FLOAT AS pct_obligations_with_anticipation_settlement_lt_due
  FROM by_load_unique bl
),
out AS (
  SELECT * FROM birth_summary
  UNION ALL
  SELECT * FROM lifecyle_by_load
)
SELECT *
FROM out
ORDER BY section, clinic_id, load_rank_asc
;
-- END_INV_DLT_TAG__AUTO_ANTICIPATION__UR_LIFECYCLE_V1

/* -------------------------------------------------------------------------- */
/* Investigação: estabilidade de due_date (obrigação) na view DLT              */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__DUE_DATE_STABILITY_V1
/*
Objetivo:
  Testar empiricamente se `due_date` (nível obrigação) é estável:
  - por `obligation_dlt_id` (ID técnico do DLT)
  - por `obligation_key` (campo da API; pode driftar)

Saídas:
  - section='summary_obligation_dlt_id' / 'summary_obligation_key'
  - section='examples_obligation_dlt_id' / 'examples_obligation_key' (casos com due_date variando)
*/
WITH
base AS (
  SELECT
    obligation_dlt_id,
    obligation_key,
    due_date::DATE AS due_date,
    load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at,
    clinic_id,
    unique_id
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE obligation_dlt_id IS NOT NULL
    AND due_date IS NOT NULL
),
per_obligation_dlt_id AS (
  SELECT
    obligation_dlt_id,
    COUNT(DISTINCT due_date)::NUMBER AS distinct_due_dates_cnt,
    MIN(due_date) AS min_due_date,
    MAX(due_date) AS max_due_date,
    COUNT(DISTINCT load_inserted_at)::NUMBER AS distinct_loads_seen_cnt,
    MIN(load_inserted_at) AS first_seen_load_inserted_at,
    MAX(load_inserted_at) AS last_seen_load_inserted_at,
    MIN(clinic_id)::NUMBER AS example_clinic_id,
    MIN(unique_id)::TEXT AS example_unique_id
  FROM base
  GROUP BY 1
),
per_obligation_key AS (
  SELECT
    obligation_key,
    COUNT(DISTINCT due_date)::NUMBER AS distinct_due_dates_cnt,
    MIN(due_date) AS min_due_date,
    MAX(due_date) AS max_due_date,
    COUNT(DISTINCT load_inserted_at)::NUMBER AS distinct_loads_seen_cnt,
    MIN(load_inserted_at) AS first_seen_load_inserted_at,
    MAX(load_inserted_at) AS last_seen_load_inserted_at,
    MIN(clinic_id)::NUMBER AS example_clinic_id,
    MIN(unique_id)::TEXT AS example_unique_id
  FROM base
  WHERE obligation_key IS NOT NULL
  GROUP BY 1
),
summary_obligation_dlt_id AS (
  SELECT
    'summary_obligation_dlt_id'::TEXT AS section,
    COUNT(*)::NUMBER AS obligations_cnt,
    COUNT_IF(distinct_due_dates_cnt >= 2)::NUMBER AS obligations_with_due_date_change_cnt,
    ROUND(100 * COUNT_IF(distinct_due_dates_cnt >= 2) / NULLIF(COUNT(*),0), 6) AS pct_with_due_date_change,
    NULL::TEXT AS obligation_key,
    NULL::TEXT AS obligation_dlt_id,
    NULL::NUMBER AS distinct_due_dates_cnt,
    NULL::DATE AS min_due_date,
    NULL::DATE AS max_due_date,
    NULL::NUMBER AS distinct_loads_seen_cnt,
    NULL::TIMESTAMP_NTZ AS first_seen_load_inserted_at,
    NULL::TIMESTAMP_NTZ AS last_seen_load_inserted_at,
    NULL::NUMBER AS example_clinic_id,
    NULL::TEXT AS example_unique_id
  FROM per_obligation_dlt_id
),
summary_obligation_key AS (
  SELECT
    'summary_obligation_key'::TEXT AS section,
    COUNT(*)::NUMBER AS obligations_cnt,
    COUNT_IF(distinct_due_dates_cnt >= 2)::NUMBER AS obligations_with_due_date_change_cnt,
    ROUND(100 * COUNT_IF(distinct_due_dates_cnt >= 2) / NULLIF(COUNT(*),0), 6) AS pct_with_due_date_change,
    NULL::TEXT AS obligation_key,
    NULL::TEXT AS obligation_dlt_id,
    NULL::NUMBER AS distinct_due_dates_cnt,
    NULL::DATE AS min_due_date,
    NULL::DATE AS max_due_date,
    NULL::NUMBER AS distinct_loads_seen_cnt,
    NULL::TIMESTAMP_NTZ AS first_seen_load_inserted_at,
    NULL::TIMESTAMP_NTZ AS last_seen_load_inserted_at,
    NULL::NUMBER AS example_clinic_id,
    NULL::TEXT AS example_unique_id
  FROM per_obligation_key
),
examples_obligation_dlt_id AS (
  SELECT
    'examples_obligation_dlt_id'::TEXT AS section,
    NULL::NUMBER AS obligations_cnt,
    NULL::NUMBER AS obligations_with_due_date_change_cnt,
    NULL::FLOAT AS pct_with_due_date_change,
    NULL::TEXT AS obligation_key,
    obligation_dlt_id::TEXT AS obligation_dlt_id,
    distinct_due_dates_cnt,
    min_due_date,
    max_due_date,
    distinct_loads_seen_cnt,
    first_seen_load_inserted_at,
    last_seen_load_inserted_at,
    example_clinic_id,
    example_unique_id
  FROM per_obligation_dlt_id
  WHERE distinct_due_dates_cnt >= 2
  QUALIFY ROW_NUMBER() OVER (ORDER BY distinct_due_dates_cnt DESC, distinct_loads_seen_cnt DESC, obligation_dlt_id) <= 50
),
examples_obligation_key AS (
  SELECT
    'examples_obligation_key'::TEXT AS section,
    NULL::NUMBER AS obligations_cnt,
    NULL::NUMBER AS obligations_with_due_date_change_cnt,
    NULL::FLOAT AS pct_with_due_date_change,
    obligation_key::TEXT AS obligation_key,
    NULL::TEXT AS obligation_dlt_id,
    distinct_due_dates_cnt,
    min_due_date,
    max_due_date,
    distinct_loads_seen_cnt,
    first_seen_load_inserted_at,
    last_seen_load_inserted_at,
    example_clinic_id,
    example_unique_id
  FROM per_obligation_key
  WHERE distinct_due_dates_cnt >= 2
  QUALIFY ROW_NUMBER() OVER (ORDER BY distinct_due_dates_cnt DESC, distinct_loads_seen_cnt DESC, obligation_key) <= 50
),
out AS (
  SELECT * FROM summary_obligation_dlt_id
  UNION ALL
  SELECT * FROM summary_obligation_key
  UNION ALL
  SELECT * FROM examples_obligation_dlt_id
  UNION ALL
  SELECT * FROM examples_obligation_key
)
SELECT *
FROM out
ORDER BY section, distinct_due_dates_cnt DESC NULLS LAST
;
-- END_INV_DLT_TAG__DUE_DATE_STABILITY_V1

/* -------------------------------------------------------------------------- */
/* Investigação: antecipação “observável” (settlement<due) — selecionar clínicas */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__ANTICIPATION_OBSERVED__TOP_CLINICS_V1
/*
Objetivo:
  - Selecionar clínicas Payfac com boa observabilidade na view (presente em todos os loads)
    e com evidência EMPÍRICA de antecipação: settlement_date < due_date.
  - Reportar ranking para usar em engenharia reversa do "nascimento" de URs nesse cenário.

Notas:
  - Antecipação é medida no nível de obrigação/liquidação (via join settlements).
  - Usamos apenas settlements não rejeitados.
*/
WITH
params AS (
  SELECT
    30::NUMBER AS top_n,
    '40634135000123'::TEXT AS capim_debtor_cnpj
),
dlt AS (
  SELECT *
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
),
loads AS (
  SELECT DISTINCT
    load_id,
    load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at
  FROM dlt
  WHERE load_id IS NOT NULL
    AND load_inserted_at IS NOT NULL
),
window_meta AS (
  SELECT COUNT(*)::NUMBER AS loads_cnt FROM loads
),
clinic_presence AS (
  SELECT
    clinic_id,
    COUNT(DISTINCT load_id)::NUMBER AS present_loads_cnt
  FROM dlt
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),
clinics_fully_observable AS (
  SELECT clinic_id
  FROM clinic_presence
  WHERE present_loads_cnt = (SELECT loads_cnt FROM window_meta)
),
payfac_clinics_ever AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND status = 'processed'
    AND payfac_transaction_date IS NOT NULL
),
obligation_dim AS (
  /* dedupe por obligation_dlt_id para ter due_date/clinic/debtor estáveis */
  SELECT
    obligation_dlt_id,
    clinic_id,
    debtor::TEXT AS debtor,
    due_date::DATE AS due_date
  FROM dlt
  WHERE obligation_dlt_id IS NOT NULL
    AND clinic_id IS NOT NULL
    AND due_date IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (PARTITION BY obligation_dlt_id ORDER BY load_inserted_at DESC) = 1
),
settlements AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    s.settlement_date::DATE AS settlement_date,
    s.is_rejected
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  WHERE s._dlt_parent_id IS NOT NULL
    AND s.settlement_date IS NOT NULL
),
joined AS (
  SELECT
    o.clinic_id,
    o.debtor,
    o.due_date,
    s.settlement_date,
    s.is_rejected,
    IFF(s.is_rejected = FALSE OR s.is_rejected IS NULL, 1, 0)::NUMBER AS is_non_rejected,
    IFF((s.is_rejected = FALSE OR s.is_rejected IS NULL) AND s.settlement_date < o.due_date, 1, 0)::NUMBER AS is_anticipated
  FROM settlements s
  JOIN obligation_dim o
    ON o.obligation_dlt_id = s.obligation_dlt_id
),
per_clinic AS (
  SELECT
    j.clinic_id,
    COUNT_IF(is_non_rejected = 1)::NUMBER AS settlements_cnt,
    COUNT_IF(is_anticipated = 1)::NUMBER AS anticipated_cnt,
    ROUND(100 * anticipated_cnt / NULLIF(settlements_cnt, 0), 4) AS anticipated_pct,
    COUNT_IF(is_non_rejected = 1 AND j.debtor = (SELECT capim_debtor_cnpj FROM params))::NUMBER AS capim_settlements_cnt,
    COUNT_IF(is_anticipated = 1 AND j.debtor = (SELECT capim_debtor_cnpj FROM params))::NUMBER AS capim_anticipated_cnt,
    ROUND(100 * capim_anticipated_cnt / NULLIF(capim_settlements_cnt, 0), 4) AS capim_anticipated_pct
  FROM joined j
  GROUP BY 1
),
ranked AS (
  SELECT
    p.clinic_id,
    p.settlements_cnt,
    p.anticipated_cnt,
    p.anticipated_pct,
    p.capim_settlements_cnt,
    p.capim_anticipated_cnt,
    p.capim_anticipated_pct,
    ROW_NUMBER() OVER (
      ORDER BY
        p.capim_anticipated_pct DESC NULLS LAST,
        p.capim_settlements_cnt DESC,
        p.anticipated_pct DESC,
        p.settlements_cnt DESC,
        p.clinic_id
    ) AS rk
  FROM per_clinic p
  JOIN clinics_fully_observable fo
    ON fo.clinic_id = p.clinic_id
  JOIN payfac_clinics_ever pc
    ON pc.clinic_id = p.clinic_id
  WHERE p.settlements_cnt >= 10
)
SELECT
  rk AS rank,
  clinic_id,
  settlements_cnt,
  anticipated_cnt,
  anticipated_pct,
  capim_settlements_cnt,
  capim_anticipated_cnt,
  capim_anticipated_pct
FROM ranked
WHERE rk <= (SELECT top_n FROM params)
ORDER BY rank
;
-- END_INV_DLT_TAG__ANTICIPATION_OBSERVED__TOP_CLINICS_V1

/* -------------------------------------------------------------------------- */
/* Sanity check: taxa de antecipação no DLT (settlement_date < due_date)       */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__ANTICIPATION_RATE_SANITY_V1
WITH
params AS (
  SELECT '40634135000123'::TEXT AS capim_debtor_cnpj
),
dlt AS (
  SELECT
    obligation_dlt_id,
    obligation_type,
    debtor::TEXT AS debtor,
    due_date::DATE AS due_date,
    load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE obligation_dlt_id IS NOT NULL
    AND due_date IS NOT NULL
),
obligation_dim AS (
  SELECT
    obligation_dlt_id,
    MAX(obligation_type) AS obligation_type,
    MAX(debtor) AS debtor,
    MIN(due_date) AS due_date
  FROM dlt
  GROUP BY 1
),
settlements AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    s.settlement_date::DATE AS settlement_date,
    s.is_rejected
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  WHERE s._dlt_parent_id IS NOT NULL
    AND s.settlement_date IS NOT NULL
),
joined AS (
  SELECT
    o.obligation_type,
    IFF(o.debtor = (SELECT capim_debtor_cnpj FROM params), 'capim', 'other') AS debtor_group,
    s.settlement_date,
    o.due_date,
    s.is_rejected,
    IFF((s.is_rejected = FALSE OR s.is_rejected IS NULL), 1, 0)::NUMBER AS is_non_rejected,
    IFF((s.is_rejected = FALSE OR s.is_rejected IS NULL) AND s.settlement_date < o.due_date, 1, 0)::NUMBER AS is_anticipated
  FROM settlements s
  JOIN obligation_dim o
    ON o.obligation_dlt_id = s.obligation_dlt_id
),
by_group AS (
  SELECT
    'by_group'::TEXT AS section,
    obligation_type,
    debtor_group,
    COUNT_IF(is_non_rejected = 1)::NUMBER AS settlements_cnt,
    COUNT_IF(is_anticipated = 1)::NUMBER AS anticipated_cnt,
    ROUND(100 * anticipated_cnt / NULLIF(settlements_cnt, 0), 4) AS anticipated_pct
  FROM joined
  GROUP BY 1,2,3
),
overall AS (
  SELECT
    'overall'::TEXT AS section,
    NULL::TEXT AS obligation_type,
    NULL::TEXT AS debtor_group,
    COUNT_IF(is_non_rejected = 1)::NUMBER AS settlements_cnt,
    COUNT_IF(is_anticipated = 1)::NUMBER AS anticipated_cnt,
    ROUND(100 * anticipated_cnt / NULLIF(settlements_cnt, 0), 4) AS anticipated_pct
  FROM joined
)
SELECT * FROM overall
UNION ALL
SELECT * FROM by_group
ORDER BY section, obligation_type, debtor_group
;
-- END_INV_DLT_TAG__ANTICIPATION_RATE_SANITY_V1

/* -------------------------------------------------------------------------- */
/* Autópsia UR (unique_id): nascimento/obrigações/liquidações (sem pressupor) */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__UR_AUTOPSY__AUTO_ANTICIPATION_V1
/*
Objetivo:
  - Eng. reversa do ciclo de vida de URs no cenário mais comum (Payfac + CAPIM_POS.anticipation_type='automatic'),
    SEM assumir que "antecipação" necessariamente se manifesta como settlement_date < due_date.
  - Para um conjunto pequeno de clínicas bem observáveis (presentes em todos os loads da view),
    analisar URs "nascidas" e suas entidades filhas:
      unique_id (header/UR) -> obrigações -> liquidações (settlements)

Saídas:
  - section='clinic_sample': clínicas selecionadas
  - section='ur_birth_profile': perfil das URs no 1º load observado (datas e contagens)
  - section='ur_birth_obligation_examples': exemplos (top) de obrigações no nascimento com suas datas
  - section='ur_birth_settlement_examples': exemplos (top) de liquidações ligadas às obrigações do nascimento

Notas:
  - A view é load-aware; settlements não são load-aware. Aqui a autópsia usa:
    - "nascimento" = primeiro load em que o unique_id aparece na view
    - "liquidação" = settlements existentes para as obrigações daquele unique_id (pode ocorrer após o nascimento)
*/
WITH
params AS (
  SELECT
    5::NUMBER AS top_n_clinics,
    30::NUMBER AS top_n_examples,
    '40634135000123'::TEXT AS capim_debtor_cnpj
),
dlt AS (
  SELECT *
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
),
loads AS (
  SELECT DISTINCT
    load_id,
    load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at
  FROM dlt
  WHERE load_id IS NOT NULL
    AND load_inserted_at IS NOT NULL
),
load_window AS (
  SELECT
    load_id,
    load_inserted_at,
    ROW_NUMBER() OVER (ORDER BY load_inserted_at ASC) AS load_rank_asc
  FROM loads
),
window_meta AS (
  SELECT COUNT(*)::NUMBER AS loads_cnt FROM load_window
),
clinic_presence AS (
  SELECT
    clinic_id,
    COUNT(DISTINCT load_id)::NUMBER AS present_loads_cnt
  FROM dlt
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),
clinics_fully_observable AS (
  SELECT clinic_id
  FROM clinic_presence
  WHERE present_loads_cnt = (SELECT loads_cnt FROM window_meta)
),
payfac_clinics_ever AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND status = 'processed'
    AND payfac_transaction_date IS NOT NULL
),
capim_pos_by_clinic AS (
  SELECT
    clinic_id,
    COUNT(DISTINCT anticipation_type)::NUMBER AS anticipation_type_distinct_cnt,
    CASE
      WHEN COUNT(DISTINCT anticipation_type) = 0 THEN NULL
      WHEN COUNT(DISTINCT anticipation_type) = 1 THEN MIN(anticipation_type)::TEXT
      ELSE 'multiple'::TEXT
    END AS anticipation_type
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),
candidate_clinics AS (
  SELECT cfo.clinic_id
  FROM clinics_fully_observable cfo
  JOIN payfac_clinics_ever p
    ON p.clinic_id = cfo.clinic_id
  JOIN capim_pos_by_clinic cp
    ON cp.clinic_id = cfo.clinic_id
  WHERE cp.anticipation_type = 'automatic'
    AND cp.anticipation_type_distinct_cnt = 1
),
top_clinics AS (
  SELECT
    c.clinic_id,
    COUNT(DISTINCT d.unique_id)::NUMBER AS unique_ids_cnt
  FROM candidate_clinics c
  JOIN dlt d
    ON d.clinic_id = c.clinic_id
  GROUP BY 1
  QUALIFY ROW_NUMBER() OVER (ORDER BY unique_ids_cnt DESC, c.clinic_id) <= (SELECT top_n_clinics FROM params)
),
clinic_sample AS (
  SELECT
    'clinic_sample'::TEXT AS section,
    tc.clinic_id,
    tc.unique_ids_cnt::NUMBER AS metric_1,
    NULL::NUMBER AS metric_2,
    NULL::TEXT AS info_1,
    NULL::TEXT AS info_2,
    NULL::TEXT AS info_3
  FROM top_clinics tc
),

/* Painel load-aware (header+obligation) */
panel AS (
  SELECT DISTINCT
    w.load_rank_asc,
    w.load_id,
    w.load_inserted_at,
    d.clinic_id,
    d.unique_id,
    d.debtor::TEXT AS debtor,
    d.debtor_name,
    d.payment_scheme,
    d.header_expected_settlement_date::DATE AS header_expected_settlement_date,
    d.header_balance_amount,
    d.obligation_dlt_id,
    d.obligation_key,
    d.due_date::DATE AS due_date,
    d.obligation_expected_settlement_date::DATE AS obligation_expected_settlement_date,
    d.obligation_type
  FROM dlt d
  JOIN load_window w
    ON w.load_id = d.load_id
  JOIN top_clinics tc
    ON tc.clinic_id = d.clinic_id
  WHERE d.unique_id IS NOT NULL
    AND d.obligation_dlt_id IS NOT NULL
),
per_unique AS (
  SELECT
    clinic_id,
    unique_id,
    MIN(load_rank_asc) AS first_load_rank,
    MAX(load_rank_asc) AS last_load_rank,
    COUNT(DISTINCT load_id)::NUMBER AS present_loads_cnt
  FROM panel
  GROUP BY 1,2
),
birth_panel AS (
  SELECT
    p.*
  FROM panel p
  JOIN per_unique u
    ON u.clinic_id = p.clinic_id
   AND u.unique_id = p.unique_id
  WHERE p.load_rank_asc = u.first_load_rank
),

/* Settlements (filhas das obrigações do nascimento) */
settlements AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    s.settlement_date::DATE AS settlement_date,
    s.is_rejected,
    s.amount::NUMBER AS settlement_amount
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  WHERE s._dlt_parent_id IS NOT NULL
),
birth_settlements AS (
  SELECT
    b.clinic_id,
    b.unique_id,
    b.debtor,
    b.debtor_name,
    b.payment_scheme,
    b.obligation_dlt_id,
    b.obligation_type,
    b.due_date,
    b.obligation_expected_settlement_date,
    b.header_expected_settlement_date,
    s.settlement_date,
    s.is_rejected,
    s.settlement_amount
  FROM birth_panel b
  LEFT JOIN settlements s
    ON s.obligation_dlt_id = b.obligation_dlt_id
),

ur_birth_profile AS (
  SELECT
    'ur_birth_profile'::TEXT AS section,
    b.clinic_id,
    COUNT(DISTINCT b.unique_id)::NUMBER AS metric_1, /* n_unique_ids_born (na amostra) */
    COUNT(*)::NUMBER AS metric_2,                    /* n_obligations_rows */
    NULL::TEXT AS info_1,
    NULL::TEXT AS info_2,
    NULL::TEXT AS info_3
  FROM birth_panel b
  GROUP BY 1,2
),

ur_birth_obligation_examples AS (
  SELECT
    'ur_birth_obligation_examples'::TEXT AS section,
    b.clinic_id,
    NULL::NUMBER AS metric_1,
    NULL::NUMBER AS metric_2,
    (b.unique_id::TEXT) AS info_1,
    (b.obligation_type::TEXT || ' | debtor=' || COALESCE(b.debtor_name, b.debtor) || ' | scheme=' || COALESCE(b.payment_scheme,'__NULL__')) AS info_2,
    ('due=' || COALESCE(b.due_date::TEXT,'__NULL__')
      || ' | exp_obl=' || COALESCE(b.obligation_expected_settlement_date::TEXT,'__NULL__')
      || ' | exp_hdr=' || COALESCE(b.header_expected_settlement_date::TEXT,'__NULL__')
    ) AS info_3
  FROM birth_panel b
  QUALIFY ROW_NUMBER() OVER (ORDER BY b.clinic_id, b.unique_id, b.due_date, b.obligation_type, b.obligation_dlt_id) <= (SELECT top_n_examples FROM params)
),

ur_birth_settlement_examples AS (
  SELECT
    'ur_birth_settlement_examples'::TEXT AS section,
    s.clinic_id,
    NULL::NUMBER AS metric_1,
    NULL::NUMBER AS metric_2,
    (s.unique_id::TEXT) AS info_1,
    (s.obligation_type::TEXT || ' | debtor=' || COALESCE(s.debtor_name, s.debtor) || ' | rejected=' || COALESCE(s.is_rejected::TEXT,'__NULL__')) AS info_2,
    ('settle=' || COALESCE(s.settlement_date::TEXT,'__NULL__')
      || ' | due=' || COALESCE(s.due_date::TEXT,'__NULL__')
      || ' | exp_obl=' || COALESCE(s.obligation_expected_settlement_date::TEXT,'__NULL__')
      || ' | amount=' || COALESCE(s.settlement_amount::TEXT,'__NULL__')
    ) AS info_3
  FROM birth_settlements s
  WHERE s.settlement_date IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (ORDER BY s.clinic_id, s.unique_id, s.settlement_date, s.due_date) <= (SELECT top_n_examples FROM params)
),

out AS (
  SELECT * FROM clinic_sample
  UNION ALL
  SELECT * FROM ur_birth_profile
  UNION ALL
  SELECT * FROM ur_birth_obligation_examples
  UNION ALL
  SELECT * FROM ur_birth_settlement_examples
)
SELECT *
FROM out
ORDER BY section, clinic_id
;
-- END_INV_DLT_TAG__UR_AUTOPSY__AUTO_ANTICIPATION_V1


/* -------------------------------------------------------------------------- */
/* Autópsia UR (unique_id) — agregados de datas + liquidações (amostra)        */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__UR_AUTOPSY__AUTO_ANTICIPATION_AGG_V1
/*
Objetivo:
  Ampliar a autópsia com agregados (não só exemplos) para clínicas:
    - Payfac ever
    - CAPIM_POS.anticipation_type='automatic'
    - presentes em todos os loads da view (observabilidade completa)

Sem pressupor "antecipação = settlement<due", reportamos padrões:
  - igualdade/diferença entre (due_date, obligation_expected_settlement_date, header_expected_settlement_date)
  - timing de settlements (se existe, e como se compara com due/expected)
  - se o conjunto de obrigações por unique_id muda entre loads (proxy de "UR muda" vs "UR nasce/morre")
*/
WITH
params AS (
  SELECT
    10::NUMBER AS top_n_clinics,
    '40634135000123'::TEXT AS capim_debtor_cnpj
),
dlt AS (
  SELECT *
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
),
loads AS (
  SELECT DISTINCT
    load_id,
    load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at
  FROM dlt
  WHERE load_id IS NOT NULL
    AND load_inserted_at IS NOT NULL
),
window_meta AS (
  SELECT COUNT(*)::NUMBER AS loads_cnt FROM loads
),
clinic_presence AS (
  SELECT
    clinic_id,
    COUNT(DISTINCT load_id)::NUMBER AS present_loads_cnt
  FROM dlt
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),
clinics_fully_observable AS (
  SELECT clinic_id
  FROM clinic_presence
  WHERE present_loads_cnt = (SELECT loads_cnt FROM window_meta)
),
payfac_clinics_ever AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND status = 'processed'
    AND payfac_transaction_date IS NOT NULL
),
capim_pos_by_clinic AS (
  SELECT
    clinic_id,
    COUNT(DISTINCT anticipation_type)::NUMBER AS anticipation_type_distinct_cnt,
    CASE
      WHEN COUNT(DISTINCT anticipation_type) = 0 THEN NULL
      WHEN COUNT(DISTINCT anticipation_type) = 1 THEN MIN(anticipation_type)::TEXT
      ELSE 'multiple'::TEXT
    END AS anticipation_type
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),
candidates AS (
  SELECT cfo.clinic_id
  FROM clinics_fully_observable cfo
  JOIN payfac_clinics_ever p
    ON p.clinic_id = cfo.clinic_id
  JOIN capim_pos_by_clinic cp
    ON cp.clinic_id = cfo.clinic_id
  WHERE cp.anticipation_type = 'automatic'
    AND cp.anticipation_type_distinct_cnt = 1
),
top_clinics AS (
  SELECT
    c.clinic_id,
    COUNT(DISTINCT d.unique_id)::NUMBER AS unique_ids_cnt
  FROM candidates c
  JOIN dlt d
    ON d.clinic_id = c.clinic_id
  GROUP BY 1
  QUALIFY ROW_NUMBER() OVER (ORDER BY unique_ids_cnt DESC, c.clinic_id) <= (SELECT top_n_clinics FROM params)
),
panel AS (
  SELECT DISTINCT
    d.load_id,
    d.load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at,
    d.clinic_id,
    d.unique_id,
    d.debtor::TEXT AS debtor,
    d.payment_scheme,
    d.header_expected_settlement_date::DATE AS header_expected_settlement_date,
    d.obligation_dlt_id,
    d.obligation_type,
    d.due_date::DATE AS due_date,
    d.obligation_expected_settlement_date::DATE AS obligation_expected_settlement_date
  FROM dlt d
  JOIN top_clinics tc
    ON tc.clinic_id = d.clinic_id
  WHERE d.unique_id IS NOT NULL
    AND d.obligation_dlt_id IS NOT NULL
),
per_unique AS (
  SELECT
    clinic_id,
    unique_id,
    MIN(load_inserted_at) AS first_load_inserted_at
  FROM panel
  GROUP BY 1,2
),
birth_panel AS (
  SELECT
    p.*
  FROM panel p
  JOIN per_unique u
    ON u.clinic_id = p.clinic_id
   AND u.unique_id = p.unique_id
  WHERE p.load_inserted_at = u.first_load_inserted_at
),
settlements AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    s.settlement_date::DATE AS settlement_date,
    s.is_rejected,
    s.amount::NUMBER AS settlement_amount
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  WHERE s._dlt_parent_id IS NOT NULL
    AND s.settlement_date IS NOT NULL
),
birth_joined AS (
  SELECT
    b.*,
    MIN(IFF(s.is_rejected = FALSE OR s.is_rejected IS NULL, s.settlement_date, NULL)) AS first_settlement_date_any
  FROM birth_panel b
  LEFT JOIN settlements s
    ON s.obligation_dlt_id = b.obligation_dlt_id
  GROUP BY 1,2,3,4,5,6,7,8,9,10,11
),

birth_agg AS (
  SELECT
    'birth_agg'::TEXT AS section,
    clinic_id,
    COUNT(DISTINCT unique_id)::NUMBER AS unique_ids_born_cnt,
    COUNT(*)::NUMBER AS obligations_cnt,
    ROUND(100 * AVG(IFF(due_date = obligation_expected_settlement_date, 1, 0)), 4) AS pct_due_eq_exp_obl,
    ROUND(100 * AVG(IFF(due_date = header_expected_settlement_date, 1, 0)), 4) AS pct_due_eq_exp_hdr,
    ROUND(100 * AVG(IFF(obligation_expected_settlement_date = header_expected_settlement_date, 1, 0)), 4) AS pct_exp_obl_eq_exp_hdr,
    ROUND(100 * AVG(IFF(obligation_expected_settlement_date < due_date, 1, 0)), 4) AS pct_exp_obl_lt_due,
    ROUND(100 * AVG(IFF(first_settlement_date_any IS NOT NULL, 1, 0)), 4) AS pct_has_any_settlement_for_birth_obligation,
    ROUND(100 * AVG(IFF(first_settlement_date_any IS NOT NULL AND first_settlement_date_any = due_date, 1, 0)), 4) AS pct_settlement_eq_due,
    ROUND(100 * AVG(IFF(first_settlement_date_any IS NOT NULL AND obligation_expected_settlement_date IS NOT NULL AND first_settlement_date_any = obligation_expected_settlement_date, 1, 0)), 4)
      AS pct_settlement_eq_exp_obl,
    ROUND(100 * AVG(IFF(first_settlement_date_any IS NOT NULL AND first_settlement_date_any < due_date, 1, 0)), 4) AS pct_settlement_lt_due,
    ROUND(AVG(DATEDIFF('day', first_settlement_date_any, due_date)), 2) AS avg_days_due_minus_settlement, /* positivo quando settlement antes do due */
    NULL::NUMBER AS unique_ids_cnt,
    NULL::FLOAT AS pct_uid_obligations_cnt_changes,
    NULL::FLOAT AS pct_uid_due_range_changes
  FROM birth_joined
  WHERE due_date IS NOT NULL
  GROUP BY 1,2
),

/* UR muda? proxy: obrigações por unique_id por load */
per_uid_per_load AS (
  SELECT
    clinic_id,
    unique_id,
    load_id,
    load_inserted_at,
    COUNT(DISTINCT obligation_dlt_id)::NUMBER AS obligations_cnt,
    MIN(due_date) AS min_due_date,
    MAX(due_date) AS max_due_date
  FROM panel
  GROUP BY 1,2,3,4
),
uid_drift AS (
  SELECT
    'uid_drift'::TEXT AS section,
    clinic_id,
    NULL::NUMBER AS unique_ids_born_cnt,
    NULL::NUMBER AS obligations_cnt,
    NULL::FLOAT AS pct_due_eq_exp_obl,
    NULL::FLOAT AS pct_due_eq_exp_hdr,
    NULL::FLOAT AS pct_exp_obl_eq_exp_hdr,
    NULL::FLOAT AS pct_exp_obl_lt_due,
    NULL::FLOAT AS pct_has_any_settlement_for_birth_obligation,
    NULL::FLOAT AS pct_settlement_eq_due,
    NULL::FLOAT AS pct_settlement_eq_exp_obl,
    NULL::FLOAT AS pct_settlement_lt_due,
    NULL::FLOAT AS avg_days_due_minus_settlement,
    COUNT(*)::NUMBER AS unique_ids_cnt,
    ROUND(100 * COUNT_IF(distinct_obligations_cnt >= 2) / NULLIF(COUNT(*),0), 4) AS pct_uid_obligations_cnt_changes,
    ROUND(100 * COUNT_IF(distinct_min_due >= 2 OR distinct_max_due >= 2) / NULLIF(COUNT(*),0), 4) AS pct_uid_due_range_changes
  FROM (
    SELECT
      clinic_id,
      unique_id,
      COUNT(DISTINCT obligations_cnt)::NUMBER AS distinct_obligations_cnt,
      COUNT(DISTINCT min_due_date)::NUMBER AS distinct_min_due,
      COUNT(DISTINCT max_due_date)::NUMBER AS distinct_max_due
    FROM per_uid_per_load
    GROUP BY 1,2
  )
  GROUP BY 1,2
),

out AS (
  SELECT * FROM birth_agg
  UNION ALL
  SELECT * FROM uid_drift
)
SELECT *
FROM out
ORDER BY section, clinic_id
;
-- END_INV_DLT_TAG__UR_AUTOPSY__AUTO_ANTICIPATION_AGG_V1

/* -------------------------------------------------------------------------- */
/* Evidência de "hard delete" vs mutação interna do unique_id                  */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__UR_HARD_DELETE_EVIDENCE_V1
/*
Objetivo:
  Medir empiricamente se o unique_id (UR) "muta" internamente entre loads ou se
  o padrão é "morre e nasce outra".

Sinais que olhar:
  - estabilidade de atributos identitários no unique_id: debtor, payment_scheme, header_expected_settlement_date
  - estabilidade do conjunto de obrigações no unique_id (proxy): contagem de obligation_dlt_id por load

Saídas:
  - summary: % de unique_ids com drift de (debtor/scheme/header_expected) e com mudança de obligations_cnt
  - examples: top exemplos (se existirem) onde obligations_cnt muda ou attrs mudam
*/
WITH
base AS (
  SELECT
    load_id,
    load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at,
    clinic_id,
    unique_id,
    debtor::TEXT AS debtor,
    payment_scheme,
    header_expected_settlement_date::DATE AS header_expected_settlement_date,
    obligation_dlt_id
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE clinic_id IS NOT NULL
    AND unique_id IS NOT NULL
    AND obligation_dlt_id IS NOT NULL
    AND load_id IS NOT NULL
    AND load_inserted_at IS NOT NULL
),
per_uid_per_load AS (
  SELECT
    clinic_id,
    unique_id,
    load_id,
    load_inserted_at,
    MAX(debtor) AS debtor,
    MAX(payment_scheme) AS payment_scheme,
    MAX(header_expected_settlement_date) AS header_expected_settlement_date,
    COUNT(DISTINCT obligation_dlt_id)::NUMBER AS obligations_cnt
  FROM base
  GROUP BY 1,2,3,4
),
per_uid AS (
  SELECT
    clinic_id,
    unique_id,
    COUNT(DISTINCT load_id)::NUMBER AS loads_seen_cnt,
    COUNT(DISTINCT debtor)::NUMBER AS distinct_debtor_cnt,
    COUNT(DISTINCT payment_scheme)::NUMBER AS distinct_scheme_cnt,
    COUNT(DISTINCT header_expected_settlement_date)::NUMBER AS distinct_header_expected_cnt,
    COUNT(DISTINCT obligations_cnt)::NUMBER AS distinct_obligations_cnt_versions,
    MIN(obligations_cnt)::NUMBER AS min_obligations_cnt,
    MAX(obligations_cnt)::NUMBER AS max_obligations_cnt,
    MIN(load_inserted_at) AS first_seen_load_inserted_at,
    MAX(load_inserted_at) AS last_seen_load_inserted_at
  FROM per_uid_per_load
  GROUP BY 1,2
),
summary AS (
  SELECT
    'summary'::TEXT AS section,
    COUNT(*)::NUMBER AS unique_ids_cnt,
    ROUND(100 * COUNT_IF(loads_seen_cnt >= 2 AND distinct_debtor_cnt >= 2) / NULLIF(COUNT(*),0), 6) AS pct_uid_debtor_changes,
    ROUND(100 * COUNT_IF(loads_seen_cnt >= 2 AND distinct_scheme_cnt >= 2) / NULLIF(COUNT(*),0), 6) AS pct_uid_scheme_changes,
    ROUND(100 * COUNT_IF(loads_seen_cnt >= 2 AND distinct_header_expected_cnt >= 2) / NULLIF(COUNT(*),0), 6) AS pct_uid_header_expected_changes,
    ROUND(100 * COUNT_IF(loads_seen_cnt >= 2 AND distinct_obligations_cnt_versions >= 2) / NULLIF(COUNT(*),0), 6) AS pct_uid_obligations_cnt_changes,
    NULL::NUMBER AS clinic_id,
    NULL::TEXT AS unique_id,
    NULL::NUMBER AS loads_seen_cnt,
    NULL::NUMBER AS distinct_debtor_cnt,
    NULL::NUMBER AS distinct_obligations_cnt_versions,
    NULL::NUMBER AS min_obligations_cnt,
    NULL::NUMBER AS max_obligations_cnt,
    NULL::TIMESTAMP_NTZ AS first_seen_load_inserted_at,
    NULL::TIMESTAMP_NTZ AS last_seen_load_inserted_at
  FROM per_uid
),
examples AS (
  SELECT
    'examples'::TEXT AS section,
    NULL::NUMBER AS unique_ids_cnt,
    NULL::FLOAT AS pct_uid_debtor_changes,
    NULL::FLOAT AS pct_uid_scheme_changes,
    NULL::FLOAT AS pct_uid_header_expected_changes,
    NULL::FLOAT AS pct_uid_obligations_cnt_changes,
    clinic_id,
    unique_id,
    loads_seen_cnt,
    distinct_debtor_cnt,
    distinct_obligations_cnt_versions,
    min_obligations_cnt,
    max_obligations_cnt,
    first_seen_load_inserted_at,
    last_seen_load_inserted_at
  FROM per_uid
  WHERE loads_seen_cnt >= 2
    AND (distinct_debtor_cnt >= 2 OR distinct_scheme_cnt >= 2 OR distinct_header_expected_cnt >= 2 OR distinct_obligations_cnt_versions >= 2)
  QUALIFY ROW_NUMBER() OVER (
    ORDER BY
      distinct_debtor_cnt DESC,
      distinct_obligations_cnt_versions DESC,
      loads_seen_cnt DESC,
      (max_obligations_cnt - min_obligations_cnt) DESC,
      clinic_id,
      unique_id
  ) <= 50
),
out AS (
  SELECT * FROM summary
  UNION ALL
  SELECT * FROM examples
)
SELECT *
FROM out
ORDER BY section, loads_seen_cnt DESC NULLS LAST
;
-- END_INV_DLT_TAG__UR_HARD_DELETE_EVIDENCE_V1


/* -------------------------------------------------------------------------- */
/* Rearranjo entre debtors: fingerprint SEM debtor + substituição por load     */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__FP_REARRANJO_DEBTOR_V1
/*
Objetivo:
  Detectar rearranjo "entre credores/debtors" mantendo a hipótese principal:
  a UR original morre e uma nova nasce.

Estratégia:
  - Definir um fingerprint estrutural SEM debtor (deixa o debtor livre para variar):
      fp_no_debtor = clinic_id | payment_scheme | obligation_type | due_date
  - Para cada fp_no_debtor, ver se aparece com 2+ debtors ao longo dos loads.
  - Medir padrão de substituição:
      existe debtor A presente "antes" e ausente no latest
      e debtor B presente no latest e (idealmente) ausente "antes"

Saídas:
  - summary: quantos fps têm multi-debtor e quantos têm padrão de substituição
  - top_examples: exemplos com detalhes (fp, debtors envolvidos, intervalos de presença, e unique_ids)
*/
WITH
params AS (
  SELECT 50::NUMBER AS top_n
),
base AS (
  SELECT DISTINCT
    load_id,
    load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at,
    clinic_id,
    unique_id,
    payment_scheme,
    obligation_type,
    due_date::DATE AS due_date,
    debtor::TEXT AS debtor,
    debtor_name
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE load_id IS NOT NULL
    AND load_inserted_at IS NOT NULL
    AND clinic_id IS NOT NULL
    AND unique_id IS NOT NULL
    AND due_date IS NOT NULL
    AND obligation_type IS NOT NULL
    AND payment_scheme IS NOT NULL
    AND debtor IS NOT NULL
),
loads AS (
  SELECT DISTINCT load_id, load_inserted_at
  FROM base
),
load_window AS (
  SELECT
    load_id,
    load_inserted_at,
    ROW_NUMBER() OVER (ORDER BY load_inserted_at ASC) AS load_rank_asc
  FROM loads
),
latest AS (
  SELECT
    MAX(load_rank_asc)::NUMBER AS latest_rank,
    MAX_BY(load_id, load_rank_asc) AS latest_load_id,
    MAX(load_inserted_at) AS latest_load_inserted_at
  FROM load_window
),
panel AS (
  SELECT
    w.load_rank_asc,
    b.load_id,
    b.load_inserted_at,
    b.clinic_id,
    b.unique_id,
    b.payment_scheme,
    b.obligation_type,
    b.due_date,
    b.debtor,
    b.debtor_name,
    (b.clinic_id::TEXT || '|' || b.payment_scheme || '|' || b.obligation_type || '|' || b.due_date::TEXT)::TEXT AS fp_no_debtor
  FROM base b
  JOIN load_window w
    ON w.load_id = b.load_id
),
per_fp_debtor AS (
  SELECT
    fp_no_debtor,
    debtor,
    MAX(debtor_name) AS debtor_name,
    COUNT(DISTINCT unique_id)::NUMBER AS distinct_unique_ids_cnt,
    MIN(load_rank_asc) AS first_rank,
    MAX(load_rank_asc) AS last_rank,
    MAX(IFF(load_rank_asc = (SELECT latest_rank FROM latest), 1, 0))::NUMBER AS is_in_latest
  FROM panel
  GROUP BY 1,2
),
per_fp_uid AS (
  SELECT
    fp_no_debtor,
    COUNT(DISTINCT unique_id)::NUMBER AS distinct_unique_ids_cnt
  FROM panel
  GROUP BY 1
),
per_fp AS (
  SELECT
    d.fp_no_debtor,
    COUNT(DISTINCT d.debtor)::NUMBER AS distinct_debtors_cnt,
    u.distinct_unique_ids_cnt,
    MAX(d.is_in_latest)::NUMBER AS any_in_latest,
    /* substituição (debtors): tem algum debtor in_latest e algum debtor not_in_latest */
    IFF(MAX(d.is_in_latest)=1 AND MIN(d.is_in_latest)=0, 1, 0)::NUMBER AS is_debtor_replacement_pattern
  FROM per_fp_debtor d
  JOIN per_fp_uid u
    ON u.fp_no_debtor = d.fp_no_debtor
  GROUP BY 1,3
),
summary AS (
  SELECT
    'summary'::TEXT AS section,
    (SELECT latest_load_inserted_at FROM latest) AS asof_inserted_at,
    COUNT(*)::NUMBER AS fps_cnt,
    COUNT_IF(distinct_debtors_cnt >= 2)::NUMBER AS fps_multi_debtor_cnt,
    ROUND(100 * COUNT_IF(distinct_debtors_cnt >= 2) / NULLIF(COUNT(*),0), 4) AS pct_fp_multi_debtor,
    COUNT_IF(is_debtor_replacement_pattern = 1)::NUMBER AS fps_debtor_replacement_cnt,
    ROUND(100 * COUNT_IF(is_debtor_replacement_pattern = 1) / NULLIF(COUNT(*),0), 4) AS pct_fp_debtor_replacement,
    NULL::TEXT AS fp_no_debtor,
    NULL::VARIANT AS details
  FROM per_fp
),
top_examples AS (
  SELECT
    'top_examples'::TEXT AS section,
    (SELECT latest_load_inserted_at FROM latest) AS asof_inserted_at,
    NULL::NUMBER AS fps_cnt,
    NULL::NUMBER AS fps_multi_debtor_cnt,
    NULL::FLOAT AS pct_fp_multi_debtor,
    NULL::NUMBER AS fps_debtor_replacement_cnt,
    NULL::FLOAT AS pct_fp_debtor_replacement,
    p.fp_no_debtor,
    OBJECT_CONSTRUCT(
      'distinct_debtors_cnt', f.distinct_debtors_cnt,
      'distinct_unique_ids_cnt', f.distinct_unique_ids_cnt,
      'is_debtor_replacement_pattern', f.is_debtor_replacement_pattern,
      'debtors', ARRAY_AGG(OBJECT_CONSTRUCT(
        'debtor', p.debtor,
        'debtor_name', p.debtor_name,
        'first_rank', p.first_rank,
        'last_rank', p.last_rank,
        'is_in_latest', p.is_in_latest,
        'distinct_unique_ids_cnt', p.distinct_unique_ids_cnt
      ))
    ) AS details
  FROM per_fp_debtor p
  JOIN per_fp f
    ON f.fp_no_debtor = p.fp_no_debtor
  WHERE f.distinct_debtors_cnt >= 2
    AND f.is_debtor_replacement_pattern = 1
  GROUP BY
    section,
    asof_inserted_at,
    p.fp_no_debtor,
    f.distinct_debtors_cnt,
    f.distinct_unique_ids_cnt,
    f.is_debtor_replacement_pattern
  QUALIFY ROW_NUMBER() OVER (
    ORDER BY
      f.distinct_debtors_cnt DESC,
      f.distinct_unique_ids_cnt DESC,
      p.fp_no_debtor
  ) <= (SELECT top_n FROM params)
),
out AS (
  SELECT * FROM summary
  UNION ALL
  SELECT * FROM top_examples
)
SELECT *
FROM out
ORDER BY section, fps_cnt DESC NULLS LAST
;
-- END_INV_DLT_TAG__FP_REARRANJO_DEBTOR_V1

/* -------------------------------------------------------------------------- */
/* Estabilidade “no nível UR”: quais datas/atributos ficam estáveis no unique_id */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__UR_STABILITY__DATES_V1
/*
Objetivo:
  - Medir estabilidade no nível do unique_id (UR) através dos loads:
    - header_expected_settlement_date (candidato a âncora "do ativo")
    - agregados de due_date no conjunto de obrigações do unique_id (min/max)
    - agregados de obligation_expected_settlement_date (min/max)
  - Reportar % de unique_ids com drift por campo.
*/
WITH
base AS (
  SELECT
    load_id,
    load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at,
    clinic_id,
    unique_id,
    header_expected_settlement_date::DATE AS header_expected_settlement_date,
    debtor::TEXT AS debtor,
    payment_scheme,
    obligation_dlt_id,
    due_date::DATE AS due_date,
    obligation_expected_settlement_date::DATE AS obligation_expected_settlement_date
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE unique_id IS NOT NULL
    AND clinic_id IS NOT NULL
    AND obligation_dlt_id IS NOT NULL
),
per_uid_per_load AS (
  SELECT
    clinic_id,
    unique_id,
    load_id,
    load_inserted_at,
    MAX(header_expected_settlement_date) AS header_expected_settlement_date,
    MAX(debtor) AS debtor,
    MAX(payment_scheme) AS payment_scheme,
    MIN(due_date) AS min_due_date,
    MAX(due_date) AS max_due_date,
    MIN(obligation_expected_settlement_date) AS min_obl_expected,
    MAX(obligation_expected_settlement_date) AS max_obl_expected,
    COUNT(DISTINCT obligation_dlt_id)::NUMBER AS obligations_cnt
  FROM base
  GROUP BY 1,2,3,4
),
per_uid AS (
  SELECT
    clinic_id,
    unique_id,
    COUNT(DISTINCT load_id)::NUMBER AS loads_seen_cnt,
    COUNT(DISTINCT header_expected_settlement_date)::NUMBER AS distinct_header_expected_cnt,
    COUNT(DISTINCT debtor)::NUMBER AS distinct_debtor_cnt,
    COUNT(DISTINCT payment_scheme)::NUMBER AS distinct_payment_scheme_cnt,
    COUNT(DISTINCT min_due_date)::NUMBER AS distinct_min_due_cnt,
    COUNT(DISTINCT max_due_date)::NUMBER AS distinct_max_due_cnt,
    COUNT(DISTINCT min_obl_expected)::NUMBER AS distinct_min_obl_expected_cnt,
    COUNT(DISTINCT max_obl_expected)::NUMBER AS distinct_max_obl_expected_cnt,
    COUNT(DISTINCT obligations_cnt)::NUMBER AS distinct_obligations_cnt_versions
  FROM per_uid_per_load
  GROUP BY 1,2
),
summary AS (
  SELECT
    'summary'::TEXT AS section,
    COUNT(*)::NUMBER AS unique_ids_cnt,
    ROUND(100 * COUNT_IF(distinct_header_expected_cnt >= 2) / NULLIF(COUNT(*),0), 4) AS pct_uid_header_expected_changes,
    ROUND(100 * COUNT_IF(distinct_min_due_cnt >= 2 OR distinct_max_due_cnt >= 2) / NULLIF(COUNT(*),0), 4) AS pct_uid_due_range_changes,
    ROUND(100 * COUNT_IF(distinct_min_obl_expected_cnt >= 2 OR distinct_max_obl_expected_cnt >= 2) / NULLIF(COUNT(*),0), 4) AS pct_uid_obl_expected_range_changes,
    ROUND(100 * COUNT_IF(distinct_obligations_cnt_versions >= 2) / NULLIF(COUNT(*),0), 4) AS pct_uid_obligations_cnt_changes,
    ROUND(100 * COUNT_IF(distinct_debtor_cnt >= 2 OR distinct_payment_scheme_cnt >= 2) / NULLIF(COUNT(*),0), 4) AS pct_uid_identity_attrs_change,
    NULL::NUMBER AS clinic_id,
    NULL::TEXT AS unique_id,
    NULL::NUMBER AS loads_seen_cnt,
    NULL::NUMBER AS distinct_header_expected_cnt,
    NULL::NUMBER AS distinct_min_due_cnt
  FROM per_uid
),
examples AS (
  SELECT
    'examples'::TEXT AS section,
    NULL::NUMBER AS unique_ids_cnt,
    NULL::FLOAT AS pct_uid_header_expected_changes,
    NULL::FLOAT AS pct_uid_due_range_changes,
    NULL::FLOAT AS pct_uid_obl_expected_range_changes,
    NULL::FLOAT AS pct_uid_obligations_cnt_changes,
    NULL::FLOAT AS pct_uid_identity_attrs_change,
    clinic_id,
    unique_id,
    loads_seen_cnt,
    distinct_header_expected_cnt,
    distinct_min_due_cnt
  FROM per_uid
  WHERE loads_seen_cnt >= 2
    AND (distinct_header_expected_cnt >= 2 OR distinct_min_due_cnt >= 2 OR distinct_obligations_cnt_versions >= 2)
  QUALIFY ROW_NUMBER() OVER (ORDER BY loads_seen_cnt DESC, distinct_header_expected_cnt DESC, distinct_min_due_cnt DESC, clinic_id, unique_id) <= 50
),
out AS (
  SELECT * FROM summary
  UNION ALL
  SELECT * FROM examples
)
SELECT *
FROM out
ORDER BY section, loads_seen_cnt DESC NULLS LAST
;
-- END_INV_DLT_TAG__UR_STABILITY__DATES_V1

/* -------------------------------------------------------------------------- */
/* Deep dive — clínica específica (DLT)                                       */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__CLINIC_DEEPDIVE_21927_V1
/*
Objetivo:
  Explicar o que a clínica 21927 “mostra” no DLT, com foco em:
  - presença por load (quantos unique_ids, volumes, saldo>0, horizonte)
  - mix de debtor no header (por load)
  - evidência de liquidação + proxy de antecipação (settlement_date < due_date)
  - “some‑e‑volta”/missing de unique_id dentro da própria clínica

Fonte:
  - View: CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 (já filtrada para loads confiáveis)
  - Liquidações: DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS
*/
WITH
params AS (
  SELECT
    21927::NUMBER AS target_clinic_id
),
base AS (
  SELECT
    load_id,
    load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at,
    is_latest_load,
    load_rank_desc,
    clinic_id,
    unique_id,
    debtor::TEXT AS debtor,
    debtor_name::TEXT AS debtor_name,
    payment_scheme::TEXT AS payment_scheme,
    header_expected_settlement_date::DATE AS header_expected_settlement_date,
    header_total_amount::NUMBER AS header_total_amount,
    header_balance_amount::NUMBER AS header_balance_amount,
    header_settled_amount::NUMBER AS header_settled_amount,
    obligation_dlt_id,
    due_date::DATE AS due_date,
    obligation_type::TEXT AS obligation_type
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE clinic_id = (SELECT target_clinic_id FROM params)
),
load_window AS (
  SELECT
    COUNT(DISTINCT load_id)::NUMBER AS loads_cnt,
    MIN(load_inserted_at) AS min_load_inserted_at,
    MAX(load_inserted_at) AS max_load_inserted_at,
    MAX_BY(load_id, load_inserted_at) AS latest_load_id,
    MAX(load_inserted_at) AS latest_load_inserted_at
  FROM base
),
per_uid_per_load AS (
  SELECT
    clinic_id,
    load_id,
    load_inserted_at,
    MAX(is_latest_load) AS is_latest_load,
    MAX(load_rank_desc) AS load_rank_desc,
    unique_id,
    MAX(debtor) AS debtor,
    MAX(debtor_name) AS debtor_name,
    MAX(payment_scheme) AS payment_scheme,
    MAX(header_expected_settlement_date) AS header_expected_settlement_date,
    MAX(header_total_amount) AS header_total_amount,
    MAX(header_balance_amount) AS header_balance_amount,
    MAX(header_settled_amount) AS header_settled_amount
  FROM base
  GROUP BY 1,2,3,6
),
loads AS (
  SELECT
    clinic_id,
    load_id,
    load_inserted_at,
    is_latest_load,
    DENSE_RANK() OVER (ORDER BY load_inserted_at ASC) AS load_rank_asc
  FROM (
    SELECT DISTINCT
      clinic_id, load_id, load_inserted_at, is_latest_load
    FROM per_uid_per_load
  )
),
by_load AS (
  SELECT
    l.clinic_id,
    l.load_rank_asc,
    l.load_id,
    l.load_inserted_at,
    l.is_latest_load,
    COUNT(DISTINCT u.unique_id)::NUMBER AS unique_ids_cnt,
    COUNT_IF(u.header_balance_amount > 0)::NUMBER AS unique_ids_with_balance_gt0_cnt,
    SUM(u.header_balance_amount)::NUMBER AS header_balance_amount_sum,
    SUM(u.header_total_amount)::NUMBER AS header_total_amount_sum,
    SUM(u.header_settled_amount)::NUMBER AS header_settled_amount_sum,
    MIN(u.header_expected_settlement_date) AS min_header_expected_settlement_date,
    MAX(u.header_expected_settlement_date) AS max_header_expected_settlement_date,
    COUNT(DISTINCT u.debtor)::NUMBER AS distinct_debtors_cnt
  FROM loads l
  JOIN per_uid_per_load u
    ON u.clinic_id = l.clinic_id
   AND u.load_id = l.load_id
  GROUP BY 1,2,3,4,5
),
by_load_debtor_header AS (
  SELECT
    l.clinic_id,
    l.load_rank_asc,
    l.load_id,
    l.load_inserted_at,
    l.is_latest_load,
    u.debtor,
    MAX(u.debtor_name) AS debtor_name,
    u.payment_scheme,
    COUNT(DISTINCT u.unique_id)::NUMBER AS unique_ids_cnt
  FROM loads l
  JOIN per_uid_per_load u
    ON u.clinic_id = l.clinic_id
   AND u.load_id = l.load_id
  GROUP BY 1,2,3,4,5,6,8
),
per_uid_presence AS (
  SELECT
    p.clinic_id,
    p.unique_id,
    COUNT(DISTINCT p.load_id)::NUMBER AS loads_seen_cnt,
    MIN(l.load_rank_asc) AS first_rank,
    MAX(l.load_rank_asc) AS last_rank,
    MAX(IFF(l.is_latest_load, 1, 0))::NUMBER AS is_in_latest
  FROM per_uid_per_load p
  JOIN loads l
    ON l.clinic_id = p.clinic_id
   AND l.load_id = p.load_id
  GROUP BY 1,2
),
uid_buckets AS (
  SELECT
    clinic_id,
    unique_id,
    loads_seen_cnt,
    first_rank,
    last_rank,
    is_in_latest,
    IFF(loads_seen_cnt = (last_rank - first_rank + 1), 0, 1)::NUMBER AS is_some_e_volta
  FROM per_uid_presence
),
uid_bucket_summary AS (
  SELECT
    clinic_id,
    COUNT(*)::NUMBER AS unique_ids_cnt,
    COUNT_IF(is_in_latest = 0)::NUMBER AS unique_ids_missing_now_cnt,
    COUNT_IF(is_some_e_volta = 1)::NUMBER AS unique_ids_some_e_volta_cnt,
    COUNT_IF(is_in_latest = 1 AND is_some_e_volta = 0)::NUMBER AS unique_ids_always_present_cnt
  FROM uid_buckets
  GROUP BY 1
),
settlements AS (
  SELECT
    b.clinic_id,
    b.load_id,
    b.load_inserted_at,
    b.is_latest_load,
    b.debtor,
    b.obligation_type,
    b.due_date,
    s.settlement_date::DATE AS settlement_date,
    s.is_rejected::BOOLEAN AS is_rejected,
    s.amount::NUMBER AS amount
  FROM base b
  JOIN DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
    ON s._dlt_parent_id = b.obligation_dlt_id
),
settlements_by_group AS (
  SELECT
    l.clinic_id,
    l.load_rank_asc,
    l.load_id,
    l.load_inserted_at,
    l.is_latest_load,
    s.obligation_type,
    IFF(s.debtor = '40634135000123', 'capim', 'other')::TEXT AS debtor_group,
    COUNT_IF(NOT COALESCE(s.is_rejected, FALSE))::NUMBER AS settlements_cnt,
    SUM(IFF(NOT COALESCE(s.is_rejected, FALSE), s.amount, 0))::NUMBER AS settlement_amount_sum,
    COUNT_IF(NOT COALESCE(s.is_rejected, FALSE) AND s.settlement_date IS NOT NULL AND s.due_date IS NOT NULL AND s.settlement_date < s.due_date)::NUMBER AS anticipated_cnt,
    ROUND(100 * COUNT_IF(NOT COALESCE(s.is_rejected, FALSE) AND s.settlement_date IS NOT NULL AND s.due_date IS NOT NULL AND s.settlement_date < s.due_date) / NULLIF(COUNT_IF(NOT COALESCE(s.is_rejected, FALSE)),0), 4) AS anticipated_pct
  FROM loads l
  LEFT JOIN settlements s
    ON s.clinic_id = l.clinic_id
   AND s.load_id = l.load_id
  GROUP BY 1,2,3,4,5,6,7
),
out AS (
  SELECT
    'window'::TEXT AS section,
    (SELECT target_clinic_id FROM params) AS clinic_id,
    NULL::NUMBER AS load_rank_asc,
    NULL::NUMBER AS load_id,
    NULL::TIMESTAMP_NTZ AS load_inserted_at,
    NULL::BOOLEAN AS is_latest_load,
    NULL::NUMBER AS unique_ids_cnt,
    NULL::NUMBER AS unique_ids_with_balance_gt0_cnt,
    NULL::NUMBER AS header_balance_amount_sum,
    NULL::NUMBER AS header_total_amount_sum,
    NULL::NUMBER AS header_settled_amount_sum,
    NULL::DATE AS min_header_expected_settlement_date,
    NULL::DATE AS max_header_expected_settlement_date,
    NULL::NUMBER AS distinct_debtors_cnt,
    NULL::TEXT AS debtor,
    NULL::TEXT AS debtor_name,
    NULL::TEXT AS payment_scheme,
    NULL::NUMBER AS unique_ids_cnt_for_debtor,
    NULL::TEXT AS obligation_type,
    NULL::TEXT AS debtor_group,
    NULL::NUMBER AS settlements_cnt,
    NULL::NUMBER AS settlement_amount_sum,
    NULL::NUMBER AS anticipated_cnt,
    NULL::FLOAT AS anticipated_pct,
    (SELECT loads_cnt FROM load_window) AS loads_cnt,
    (SELECT min_load_inserted_at FROM load_window) AS min_load_inserted_at,
    (SELECT max_load_inserted_at FROM load_window) AS max_load_inserted_at,
    (SELECT latest_load_id FROM load_window) AS latest_load_id,
    (SELECT latest_load_inserted_at FROM load_window) AS latest_load_inserted_at,
    NULL::NUMBER AS unique_ids_missing_now_cnt,
    NULL::NUMBER AS unique_ids_some_e_volta_cnt,
    NULL::NUMBER AS unique_ids_always_present_cnt

  UNION ALL

  SELECT
    'by_load'::TEXT AS section,
    clinic_id,
    load_rank_asc,
    load_id,
    load_inserted_at,
    is_latest_load,
    unique_ids_cnt,
    unique_ids_with_balance_gt0_cnt,
    header_balance_amount_sum,
    header_total_amount_sum,
    header_settled_amount_sum,
    min_header_expected_settlement_date,
    max_header_expected_settlement_date,
    distinct_debtors_cnt,
    NULL::TEXT AS debtor,
    NULL::TEXT AS debtor_name,
    NULL::TEXT AS payment_scheme,
    NULL::NUMBER AS unique_ids_cnt_for_debtor,
    NULL::TEXT AS obligation_type,
    NULL::TEXT AS debtor_group,
    NULL::NUMBER AS settlements_cnt,
    NULL::NUMBER AS settlement_amount_sum,
    NULL::NUMBER AS anticipated_cnt,
    NULL::FLOAT AS anticipated_pct,
    NULL::NUMBER AS loads_cnt,
    NULL::TIMESTAMP_NTZ AS min_load_inserted_at,
    NULL::TIMESTAMP_NTZ AS max_load_inserted_at,
    NULL::NUMBER AS latest_load_id,
    NULL::TIMESTAMP_NTZ AS latest_load_inserted_at,
    NULL::NUMBER AS unique_ids_missing_now_cnt,
    NULL::NUMBER AS unique_ids_some_e_volta_cnt,
    NULL::NUMBER AS unique_ids_always_present_cnt
  FROM by_load

  UNION ALL

  SELECT
    'by_load_debtor_header'::TEXT AS section,
    clinic_id,
    load_rank_asc,
    load_id,
    load_inserted_at,
    is_latest_load,
    NULL::NUMBER AS unique_ids_cnt,
    NULL::NUMBER AS unique_ids_with_balance_gt0_cnt,
    NULL::NUMBER AS header_balance_amount_sum,
    NULL::NUMBER AS header_total_amount_sum,
    NULL::NUMBER AS header_settled_amount_sum,
    NULL::DATE AS min_header_expected_settlement_date,
    NULL::DATE AS max_header_expected_settlement_date,
    NULL::NUMBER AS distinct_debtors_cnt,
    debtor,
    debtor_name,
    payment_scheme,
    unique_ids_cnt AS unique_ids_cnt_for_debtor,
    NULL::TEXT AS obligation_type,
    NULL::TEXT AS debtor_group,
    NULL::NUMBER AS settlements_cnt,
    NULL::NUMBER AS settlement_amount_sum,
    NULL::NUMBER AS anticipated_cnt,
    NULL::FLOAT AS anticipated_pct,
    NULL::NUMBER AS loads_cnt,
    NULL::TIMESTAMP_NTZ AS min_load_inserted_at,
    NULL::TIMESTAMP_NTZ AS max_load_inserted_at,
    NULL::NUMBER AS latest_load_id,
    NULL::TIMESTAMP_NTZ AS latest_load_inserted_at,
    NULL::NUMBER AS unique_ids_missing_now_cnt,
    NULL::NUMBER AS unique_ids_some_e_volta_cnt,
    NULL::NUMBER AS unique_ids_always_present_cnt
  FROM by_load_debtor_header

  UNION ALL

  SELECT
    'uid_bucket_summary'::TEXT AS section,
    clinic_id,
    NULL::NUMBER AS load_rank_asc,
    NULL::NUMBER AS load_id,
    NULL::TIMESTAMP_NTZ AS load_inserted_at,
    NULL::BOOLEAN AS is_latest_load,
    unique_ids_cnt,
    NULL::NUMBER AS unique_ids_with_balance_gt0_cnt,
    NULL::NUMBER AS header_balance_amount_sum,
    NULL::NUMBER AS header_total_amount_sum,
    NULL::NUMBER AS header_settled_amount_sum,
    NULL::DATE AS min_header_expected_settlement_date,
    NULL::DATE AS max_header_expected_settlement_date,
    NULL::NUMBER AS distinct_debtors_cnt,
    NULL::TEXT AS debtor,
    NULL::TEXT AS debtor_name,
    NULL::TEXT AS payment_scheme,
    NULL::NUMBER AS unique_ids_cnt_for_debtor,
    NULL::TEXT AS obligation_type,
    NULL::TEXT AS debtor_group,
    NULL::NUMBER AS settlements_cnt,
    NULL::NUMBER AS settlement_amount_sum,
    NULL::NUMBER AS anticipated_cnt,
    NULL::FLOAT AS anticipated_pct,
    NULL::NUMBER AS loads_cnt,
    NULL::TIMESTAMP_NTZ AS min_load_inserted_at,
    NULL::TIMESTAMP_NTZ AS max_load_inserted_at,
    NULL::NUMBER AS latest_load_id,
    NULL::TIMESTAMP_NTZ AS latest_load_inserted_at,
    unique_ids_missing_now_cnt,
    unique_ids_some_e_volta_cnt,
    unique_ids_always_present_cnt
  FROM uid_bucket_summary

  UNION ALL

  SELECT
    'settlements_by_group'::TEXT AS section,
    clinic_id,
    load_rank_asc,
    load_id,
    load_inserted_at,
    is_latest_load,
    NULL::NUMBER AS unique_ids_cnt,
    NULL::NUMBER AS unique_ids_with_balance_gt0_cnt,
    NULL::NUMBER AS header_balance_amount_sum,
    NULL::NUMBER AS header_total_amount_sum,
    NULL::NUMBER AS header_settled_amount_sum,
    NULL::DATE AS min_header_expected_settlement_date,
    NULL::DATE AS max_header_expected_settlement_date,
    NULL::NUMBER AS distinct_debtors_cnt,
    NULL::TEXT AS debtor,
    NULL::TEXT AS debtor_name,
    NULL::TEXT AS payment_scheme,
    NULL::NUMBER AS unique_ids_cnt_for_debtor,
    obligation_type,
    debtor_group,
    settlements_cnt,
    settlement_amount_sum,
    anticipated_cnt,
    anticipated_pct,
    NULL::NUMBER AS loads_cnt,
    NULL::TIMESTAMP_NTZ AS min_load_inserted_at,
    NULL::TIMESTAMP_NTZ AS max_load_inserted_at,
    NULL::NUMBER AS latest_load_id,
    NULL::TIMESTAMP_NTZ AS latest_load_inserted_at,
    NULL::NUMBER AS unique_ids_missing_now_cnt,
    NULL::NUMBER AS unique_ids_some_e_volta_cnt,
    NULL::NUMBER AS unique_ids_always_present_cnt
  FROM settlements_by_group
)
SELECT *
FROM out
ORDER BY
  section,
  load_rank_asc NULLS FIRST,
  debtor_name NULLS LAST,
  payment_scheme NULLS LAST,
  debtor_group NULLS LAST,
  obligation_type NULLS LAST
;
-- END_INV_DLT_TAG__CLINIC_DEEPDIVE_21927_V1

/* -------------------------------------------------------------------------- */
/* Payfac — autópsia de transações (clínica 21927)                             */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_PAYFAC__CLINIC_21927__TRANSACTION_AUTOPSY_V1
/*
Objetivo:
  - Listar e “autopsiar” as transações Payfac da clínica 21927 (atributos por transação)
  - Evitar o termo "tx" (preferir "transação")
  - Deduplicar por `payfac_transaction_id` (manter a versão mais recente por created_at)

Notas:
  - A fonte canônica é CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  - Esta tabela costuma ter múltiplas linhas por id (reprocessamentos/atualizações de status).
*/
WITH
params AS (
  SELECT
    21927::NUMBER AS clinic_id,
    DATEADD('day', -120, CURRENT_DATE())::DATE AS min_date
),
dedup AS (
  SELECT
    p.*
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
  JOIN params par
    ON par.clinic_id = p.clinic_id
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.payfac_transaction_date::DATE >= par.min_date
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY p.payfac_transaction_id
    ORDER BY p.payfac_transaction_created_at DESC
  ) = 1
),
out AS (
  SELECT
    'payfac_transaction_autopsy'::TEXT AS section,
    d.*
  FROM dedup d
)
SELECT *
FROM out
ORDER BY
  payfac_transaction_date DESC,
  payfac_transaction_created_at DESC,
  payfac_transaction_id
;
-- END_INV_PAYFAC__CLINIC_21927__TRANSACTION_AUTOPSY_V1

/* -------------------------------------------------------------------------- */
/* SaaS — POS registry (criação + marca/source) (clínica 21927)                */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_SAAS__CLINIC_21927__POS_REGISTRY_V1
/*
Objetivo:
  - Listar POS cadastrados no SaaS para a clínica 21927
  - Responder: “foram criados quando?” e “quais são as marcas/sources?”

Notas:
  - `POINTS_OF_SALE` é cadastro/capacidade (não usar created_at como âncora do fenômeno).
*/
WITH params AS (
  SELECT 21927::NUMBER AS clinic_id
)
SELECT
  'pos_registry'::TEXT AS section,
  p.*
FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE p
JOIN params par
  ON par.clinic_id = p.clinic_id
WHERE p.clinic_id IS NOT NULL
ORDER BY
  p.created_at ASC NULLS LAST,
  p.id
;
-- END_INV_SAAS__CLINIC_21927__POS_REGISTRY_V1

/* -------------------------------------------------------------------------- */
/* SaaS — perfil operacional (agenda + pacientes) (clínica 21927)              */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_SAAS__CLINIC_21927__OPERATIONAL_PROFILE_V1
/*
Objetivo:
  - Descrever comportamento operacional da clínica 21927 no SaaS:
    - TIME_SLOTS (agenda; appointments)
    - PATIENTS (criação; import vs não-import)
  - Saídas agregadas por mês (últimos ~12 meses)
*/
WITH
params AS (
  SELECT
    21927::NUMBER AS clinic_id,
    DATEADD('month', -12, DATE_TRUNC('month', CURRENT_DATE()))::DATE AS min_month
),
slots AS (
  SELECT
    DATE_TRUNC('month', DATEADD('hour', -3, t.start_date))::DATE AS month,
    COUNT_IF(t.event_kind = 'appointment')::NUMBER AS appointments_cnt,
    COUNT(DISTINCT IFF(t.event_kind='appointment', t.patient_id, NULL))::NUMBER AS distinct_patients_with_appointment_cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  JOIN params par
    ON par.clinic_id = t.clinic_id
  WHERE t.clinic_id IS NOT NULL
    AND t.start_date IS NOT NULL
    AND DATE_TRUNC('month', DATEADD('hour', -3, t.start_date))::DATE >= (SELECT min_month FROM params)
  GROUP BY 1
),
patients AS (
  SELECT
    DATE_TRUNC('month', DATEADD('hour', -3, p.created_at))::DATE AS month,
    COUNT(*)::NUMBER AS patients_created_cnt,
    COUNT_IF(p.creation_source = 'csv_upload')::NUMBER AS patients_created_import_cnt,
    COUNT_IF(p.creation_source <> 'csv_upload' OR p.creation_source IS NULL)::NUMBER AS patients_created_non_import_cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.PATIENTS p
  JOIN params par
    ON par.clinic_id = p.clinic_id
  WHERE p.clinic_id IS NOT NULL
    AND p.created_at IS NOT NULL
    AND DATE_TRUNC('month', DATEADD('hour', -3, p.created_at))::DATE >= (SELECT min_month FROM params)
  GROUP BY 1
),
months AS (
  SELECT DISTINCT month FROM slots
  UNION
  SELECT DISTINCT month FROM patients
),
out AS (
  SELECT
    'saas_operational_monthly'::TEXT AS section,
    m.month,
    COALESCE(s.appointments_cnt, 0)::NUMBER AS appointments_cnt,
    COALESCE(s.distinct_patients_with_appointment_cnt, 0)::NUMBER AS distinct_patients_with_appointment_cnt,
    COALESCE(p.patients_created_cnt, 0)::NUMBER AS patients_created_cnt,
    COALESCE(p.patients_created_import_cnt, 0)::NUMBER AS patients_created_import_cnt,
    COALESCE(p.patients_created_non_import_cnt, 0)::NUMBER AS patients_created_non_import_cnt
  FROM months m
  LEFT JOIN slots s
    ON s.month = m.month
  LEFT JOIN patients p
    ON p.month = m.month
)
SELECT *
FROM out
ORDER BY month DESC
;
-- END_INV_SAAS__CLINIC_21927__OPERATIONAL_PROFILE_V1

/* -------------------------------------------------------------------------- */
/* DLT — explicar unique_ids “missing now” (clínica 21927)                     */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__CLINIC_21927__MISSING_UNIQUE_ID_EXPLAIN_V1
/*
Objetivo:
  - Explicar os unique_ids que aparecem em loads anteriores mas não aparecem no latest (missing now)
  - Testar a hipótese "UR morreu e virou outra" via fingerprint estrutural simples

Saídas:
  - summary: contagens
  - missing_uids: lista dos missing (com último estado conhecido)
  - replacement_candidates: se existe unique_id no latest com mesmo fingerprint (proxy de substituição)
*/
WITH
params AS (
  SELECT 21927::NUMBER AS clinic_id
),
base AS (
  SELECT
    load_id,
    load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at,
    is_latest_load,
    clinic_id,
    unique_id,
    debtor::TEXT AS debtor,
    payment_scheme::TEXT AS payment_scheme,
    header_expected_settlement_date::DATE AS header_expected_settlement_date,
    header_balance_amount::NUMBER AS header_balance_amount,
    header_settled_amount::NUMBER AS header_settled_amount,
    obligation_type::TEXT AS obligation_type,
    due_date::DATE AS due_date
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE clinic_id = (SELECT clinic_id FROM params)
),
loads AS (
  SELECT DISTINCT
    load_id,
    load_inserted_at,
    is_latest_load,
    DENSE_RANK() OVER (ORDER BY load_inserted_at ASC) AS load_rank_asc
  FROM base
),
uids_any AS (
  SELECT DISTINCT unique_id FROM base
),
uids_latest AS (
  SELECT DISTINCT unique_id
  FROM base
  WHERE is_latest_load = TRUE
),
missing_uids AS (
  SELECT a.unique_id
  FROM uids_any a
  LEFT JOIN uids_latest l
    ON l.unique_id = a.unique_id
  WHERE l.unique_id IS NULL
),
per_uid_per_load AS (
  SELECT
    b.unique_id,
    b.load_id,
    b.load_inserted_at,
    MAX(b.header_expected_settlement_date) AS header_expected_settlement_date,
    MAX(b.debtor) AS debtor,
    MAX(b.payment_scheme) AS payment_scheme,
    MAX(b.header_balance_amount) AS header_balance_amount,
    MAX(b.header_settled_amount) AS header_settled_amount,
    MIN(b.due_date) AS min_due_date,
    MAX(b.due_date) AS max_due_date,
    COUNT(DISTINCT b.obligation_type || '|' || b.due_date)::NUMBER AS obligations_cnt_proxy
  FROM base b
  GROUP BY 1,2,3
),
last_state AS (
  SELECT
    p.unique_id,
    MAX_BY(p.load_id, p.load_inserted_at) AS last_seen_load_id,
    MAX(p.load_inserted_at) AS last_seen_load_inserted_at,
    MAX_BY(p.header_expected_settlement_date, p.load_inserted_at) AS last_header_expected_settlement_date,
    MAX_BY(p.debtor, p.load_inserted_at) AS last_debtor,
    MAX_BY(p.payment_scheme, p.load_inserted_at) AS last_payment_scheme,
    MAX_BY(p.header_balance_amount, p.load_inserted_at) AS last_header_balance_amount,
    MAX_BY(p.header_settled_amount, p.load_inserted_at) AS last_header_settled_amount,
    MAX_BY(p.min_due_date, p.load_inserted_at) AS last_min_due_date,
    MAX_BY(p.max_due_date, p.load_inserted_at) AS last_max_due_date,
    MAX_BY(p.obligations_cnt_proxy, p.load_inserted_at) AS last_obligations_cnt_proxy
  FROM per_uid_per_load p
  GROUP BY 1
),
fp_per_uid AS (
  SELECT
    b.unique_id,
    MD5(
      LISTAGG(
        DISTINCT (b.payment_scheme || '|' || b.debtor || '|' || b.obligation_type || '|' || TO_CHAR(b.due_date)),
        '||'
      ) WITHIN GROUP (
        ORDER BY (b.payment_scheme || '|' || b.debtor || '|' || b.obligation_type || '|' || TO_CHAR(b.due_date))
      )
    ) AS fp_with_debtor
  FROM base b
  GROUP BY 1
),
fp_latest AS (
  SELECT
    f.unique_id,
    f.fp_with_debtor
  FROM fp_per_uid f
  JOIN uids_latest l
    ON l.unique_id = f.unique_id
),
fp_missing AS (
  SELECT
    f.unique_id,
    f.fp_with_debtor
  FROM fp_per_uid f
  JOIN missing_uids m
    ON m.unique_id = f.unique_id
),
replacement_candidates AS (
  SELECT
    m.unique_id AS missing_unique_id,
    m.fp_with_debtor,
    COUNT(DISTINCT l.unique_id)::NUMBER AS candidate_latest_unique_ids_cnt,
    LISTAGG(DISTINCT l.unique_id::TEXT, ', ') AS candidate_latest_unique_ids
  FROM fp_missing m
  LEFT JOIN fp_latest l
    ON l.fp_with_debtor = m.fp_with_debtor
  GROUP BY 1,2
),
summary AS (
  SELECT
    'summary'::TEXT AS section,
    COUNT(DISTINCT a.unique_id)::NUMBER AS unique_ids_any_cnt,
    COUNT(DISTINCT l.unique_id)::NUMBER AS unique_ids_latest_cnt,
    COUNT(DISTINCT m.unique_id)::NUMBER AS unique_ids_missing_now_cnt,
    NULL::TEXT AS unique_id,
    NULL::NUMBER AS last_seen_load_id,
    NULL::TIMESTAMP_NTZ AS last_seen_load_inserted_at,
    NULL::DATE AS last_header_expected_settlement_date,
    NULL::TEXT AS last_debtor,
    NULL::TEXT AS last_payment_scheme,
    NULL::NUMBER AS last_header_balance_amount,
    NULL::NUMBER AS last_header_settled_amount,
    NULL::DATE AS last_min_due_date,
    NULL::DATE AS last_max_due_date,
    NULL::NUMBER AS last_obligations_cnt_proxy,
    NULL::NUMBER AS candidate_latest_unique_ids_cnt,
    NULL::TEXT AS candidate_latest_unique_ids
  FROM uids_any a
  LEFT JOIN uids_latest l ON 1=1
  LEFT JOIN missing_uids m ON 1=1
),
missing_uids_out AS (
  SELECT
    'missing_uids'::TEXT AS section,
    NULL::NUMBER AS unique_ids_any_cnt,
    NULL::NUMBER AS unique_ids_latest_cnt,
    NULL::NUMBER AS unique_ids_missing_now_cnt,
    s.unique_id::TEXT AS unique_id,
    s.last_seen_load_id,
    s.last_seen_load_inserted_at,
    s.last_header_expected_settlement_date,
    s.last_debtor,
    s.last_payment_scheme,
    s.last_header_balance_amount,
    s.last_header_settled_amount,
    s.last_min_due_date,
    s.last_max_due_date,
    s.last_obligations_cnt_proxy,
    NULL::NUMBER AS candidate_latest_unique_ids_cnt,
    NULL::TEXT AS candidate_latest_unique_ids
  FROM last_state s
  JOIN missing_uids m
    ON m.unique_id = s.unique_id
),
replacement_out AS (
  SELECT
    'replacement_candidates'::TEXT AS section,
    NULL::NUMBER AS unique_ids_any_cnt,
    NULL::NUMBER AS unique_ids_latest_cnt,
    NULL::NUMBER AS unique_ids_missing_now_cnt,
    r.missing_unique_id::TEXT AS unique_id,
    s.last_seen_load_id,
    s.last_seen_load_inserted_at,
    s.last_header_expected_settlement_date,
    s.last_debtor,
    s.last_payment_scheme,
    s.last_header_balance_amount,
    s.last_header_settled_amount,
    s.last_min_due_date,
    s.last_max_due_date,
    s.last_obligations_cnt_proxy,
    r.candidate_latest_unique_ids_cnt,
    r.candidate_latest_unique_ids
  FROM replacement_candidates r
  LEFT JOIN last_state s
    ON s.unique_id = r.missing_unique_id
)
SELECT *
FROM (
  SELECT * FROM summary
  UNION ALL
  SELECT * FROM missing_uids_out
  UNION ALL
  SELECT * FROM replacement_out
)
ORDER BY
  section,
  last_seen_load_inserted_at DESC NULLS LAST
;
-- END_INV_DLT_TAG__CLINIC_21927__MISSING_UNIQUE_ID_EXPLAIN_V1

/* -------------------------------------------------------------------------- */
/* DLT — detalhar os unique_ids com balance>0 no latest (clínica 21927)        */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__CLINIC_21927__BALANCE_GT0_UIDS_LATEST_V1
/*
Objetivo:
  - Listar os unique_ids do latest load com header_balance_amount > 0
  - Trazer detalhes do header e o recorte de obrigações (due_date, type, balances)
*/
WITH
params AS (
  SELECT 21927::NUMBER AS clinic_id
),
latest AS (
  SELECT *
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE clinic_id = (SELECT clinic_id FROM params)
    AND is_latest_load = TRUE
),
uids_gt0 AS (
  SELECT DISTINCT unique_id
  FROM latest
  WHERE header_balance_amount > 0
),
out AS (
  SELECT
    'balance_gt0_latest'::TEXT AS section,
    l.load_id,
    l.load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at,
    l.clinic_id,
    l.unique_id,
    l.debtor,
    l.debtor_name,
    l.payment_scheme,
    l.header_expected_settlement_date,
    l.header_total_amount,
    l.header_balance_amount,
    l.header_settled_amount,
    l.obligation_dlt_id,
    l.obligation_type,
    l.due_date,
    l.obligation_expected_settlement_date,
    l.obligation_total_amount,
    l.obligation_balance_amount,
    l.obligation_settled_amount
  FROM latest l
  JOIN uids_gt0 u
    ON u.unique_id = l.unique_id
)
SELECT *
FROM out
ORDER BY
  header_balance_amount DESC,
  unique_id,
  due_date,
  obligation_type
;
-- END_INV_DLT_TAG__CLINIC_21927__BALANCE_GT0_UIDS_LATEST_V1

/* -------------------------------------------------------------------------- */
/* Payfac ↔ TAG (DLT) — linkage heurístico (clínica 21927)                     */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V1
/*
Objetivo:
  Tentar “linkar” uma transação Payfac a uma entidade da TAG (UR/obrigação),
  criando uma chave estrangeira heurística (sem chave natural clara).

Ideia:
  - Para débito: transação tende a liquidar perto da data da transação.
    Tentamos casar por: clinic_id + (settlement_date ~ transaction_date) + amount.
  - Para crédito parcelado: uma transação pode “virar” múltiplas obrigações/URs ao longo do tempo.
    Aqui a estratégia é: (i) reconhecer que 1→N é esperado; (ii) tentar casar o valor por parcela (amount/instalments) com obrigações.

Saídas:
  - section='daily_reconciliation_debit': reconciliação por dia (somatórios)
  - section='candidates': top-N candidatos por transação (scoring)

Observação:
  - Valores: Payfac está em reais; TAG normalmente está em centavos.
*/
WITH
params AS (
  SELECT
    21927::NUMBER AS clinic_id,
    DATEADD('day', -90, CURRENT_DATE())::DATE AS min_date,
    2::NUMBER AS date_tolerance_days,
    100::NUMBER AS amount_tolerance_cents -- R$ 1,00
),
payfac AS (
  SELECT
    p.payfac_transaction_id,
    p.clinic_id,
    p.payfac_transaction_created_at,
    p.payfac_transaction_date::DATE AS transaction_date,
    p.payment_method::TEXT AS payment_method,
    p.card_brand::TEXT AS card_brand,
    p.installments::NUMBER AS installments,
    p.transaction_amount::NUMBER AS transaction_amount_brl,
    ROUND(p.transaction_amount * 100)::NUMBER AS transaction_amount_cents,
    p.status::TEXT AS status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
  JOIN params par
    ON par.clinic_id = p.clinic_id
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.payfac_transaction_date::DATE >= (SELECT min_date FROM params)
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY p.payfac_transaction_id
    ORDER BY p.payfac_transaction_created_at DESC
  ) = 1
),
payfac_processed AS (
  SELECT *
  FROM payfac
  WHERE status = 'processed'
),
payfac_daily_debit AS (
  SELECT
    clinic_id,
    transaction_date,
    COUNT(*)::NUMBER AS transactions_cnt,
    SUM(transaction_amount_cents)::NUMBER AS amount_cents_sum
  FROM payfac_processed
  WHERE payment_method = 'debit'
  GROUP BY 1,2
),
tag_obligation_dim AS (
  /* Dimensão da obrigação (pega a versão mais recente por obligation_dlt_id) */
  SELECT
    v.obligation_dlt_id,
    v.clinic_id,
    v.unique_id,
    v.debtor::TEXT AS debtor,
    v.debtor_name::TEXT AS debtor_name,
    v.payment_scheme::TEXT AS payment_scheme,
    v.due_date::DATE AS due_date,
    v.obligation_type::TEXT AS obligation_type
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 v
  WHERE v.clinic_id = (SELECT clinic_id FROM params)
    AND v.obligation_dlt_id IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (PARTITION BY v.obligation_dlt_id ORDER BY v.load_inserted_at DESC) = 1
),
tag_settlements_daily AS (
  SELECT
    d.clinic_id,
    s.settlement_date::DATE AS settlement_date,
    d.debtor,
    d.debtor_name,
    d.payment_scheme,
    SUM(IFF(NOT COALESCE(s.is_rejected, FALSE), s.amount, 0))::NUMBER AS settlement_amount_cents_sum,
    COUNT_IF(NOT COALESCE(s.is_rejected, FALSE))::NUMBER AS settlements_cnt
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  JOIN tag_obligation_dim d
    ON d.obligation_dlt_id = s._dlt_parent_id
  WHERE s._dlt_parent_id IS NOT NULL
    AND s.settlement_date IS NOT NULL
  GROUP BY 1,2,3,4,5
),
daily_recon_debit AS (
  SELECT
    'daily_reconciliation_debit'::TEXT AS section,
    p.transaction_date,
    p.transactions_cnt AS payfac_transactions_cnt,
    p.amount_cents_sum AS payfac_amount_cents_sum,
    COALESCE(t.settlement_amount_cents_sum, 0)::NUMBER AS tag_settlement_amount_cents_sum,
    COALESCE(t.settlements_cnt, 0)::NUMBER AS tag_settlements_cnt,
    (p.amount_cents_sum - COALESCE(t.settlement_amount_cents_sum, 0))::NUMBER AS diff_cents
  FROM payfac_daily_debit p
  LEFT JOIN (
    SELECT
      clinic_id,
      settlement_date,
      SUM(settlement_amount_cents_sum)::NUMBER AS settlement_amount_cents_sum,
      SUM(settlements_cnt)::NUMBER AS settlements_cnt
    FROM tag_settlements_daily
    WHERE debtor = '40634135000123'
    GROUP BY 1,2
  ) t
    ON t.clinic_id = p.clinic_id
   AND t.settlement_date = p.transaction_date
),
candidates AS (
  SELECT
    'candidates'::TEXT AS section,
    p.payfac_transaction_id,
    p.transaction_date,
    p.payment_method,
    p.card_brand,
    p.installments,
    p.transaction_amount_brl,
    p.transaction_amount_cents,

    t.settlement_date,
    t.debtor,
    t.debtor_name,
    t.payment_scheme,
    t.settlement_amount_cents_sum,
    t.settlements_cnt,

    ABS(DATEDIFF('day', p.transaction_date, t.settlement_date))::NUMBER AS abs_date_diff_days,
    ABS(p.transaction_amount_cents - t.settlement_amount_cents_sum)::NUMBER AS abs_amount_diff_cents,
    IFF(p.payment_method = 'debit' AND RIGHT(t.payment_scheme, 1) = 'D', 1, 0)::NUMBER AS scheme_method_match,
    (
      ABS(DATEDIFF('day', p.transaction_date, t.settlement_date)) * 10
      + ABS(p.transaction_amount_cents - t.settlement_amount_cents_sum)
      + IFF(p.payment_method = 'debit' AND RIGHT(t.payment_scheme, 1) = 'D', 0, 500)
    )::NUMBER AS score
  FROM payfac_processed p
  JOIN tag_settlements_daily t
    ON t.clinic_id = p.clinic_id
  WHERE t.debtor = '40634135000123' -- proxy: recebível “Capim”
    AND t.settlement_date BETWEEN DATEADD('day', -(SELECT date_tolerance_days FROM params), p.transaction_date)
                             AND DATEADD('day',  (SELECT date_tolerance_days FROM params), p.transaction_date)
    AND ABS(p.transaction_amount_cents - t.settlement_amount_cents_sum) <= (SELECT amount_tolerance_cents FROM params)
),
top_candidates AS (
  SELECT *
  FROM candidates
  QUALIFY ROW_NUMBER() OVER (PARTITION BY payfac_transaction_id ORDER BY score ASC, abs_amount_diff_cents ASC, abs_date_diff_days ASC, payment_scheme, settlement_date) <= 5
),
out AS (
  SELECT
    section,
    NULL::NUMBER AS clinic_id,
    NULL::DATE AS transaction_date,
    NULL::NUMBER AS payfac_transactions_cnt,
    NULL::NUMBER AS payfac_amount_cents_sum,
    NULL::NUMBER AS tag_settlement_amount_cents_sum,
    NULL::NUMBER AS tag_settlements_cnt,
    NULL::NUMBER AS diff_cents,

    NULL::NUMBER AS payfac_transaction_id,
    NULL::TEXT AS payment_method,
    NULL::TEXT AS card_brand,
    NULL::NUMBER AS installments,
    NULL::NUMBER AS transaction_amount_brl,
    NULL::NUMBER AS transaction_amount_cents,
    NULL::DATE AS settlement_date,
    NULL::TEXT AS debtor,
    NULL::TEXT AS debtor_name,
    NULL::TEXT AS payment_scheme,
    NULL::NUMBER AS settlement_amount_cents_sum,
    NULL::NUMBER AS settlements_cnt,
    NULL::NUMBER AS abs_date_diff_days,
    NULL::NUMBER AS abs_amount_diff_cents,
    NULL::NUMBER AS scheme_method_match,
    NULL::NUMBER AS score
  FROM (SELECT 'header'::TEXT AS section)

  UNION ALL

  SELECT
    section,
    (SELECT clinic_id FROM params) AS clinic_id,
    transaction_date,
    payfac_transactions_cnt,
    payfac_amount_cents_sum,
    tag_settlement_amount_cents_sum,
    tag_settlements_cnt,
    diff_cents,

    NULL::NUMBER AS payfac_transaction_id,
    NULL::TEXT AS payment_method,
    NULL::TEXT AS card_brand,
    NULL::NUMBER AS installments,
    NULL::NUMBER AS transaction_amount_brl,
    NULL::NUMBER AS transaction_amount_cents,
    NULL::DATE AS settlement_date,
    NULL::TEXT AS debtor,
    NULL::TEXT AS debtor_name,
    NULL::TEXT AS payment_scheme,
    NULL::NUMBER AS settlement_amount_cents_sum,
    NULL::NUMBER AS settlements_cnt,
    NULL::NUMBER AS abs_date_diff_days,
    NULL::NUMBER AS abs_amount_diff_cents,
    NULL::NUMBER AS scheme_method_match,
    NULL::NUMBER AS score
  FROM daily_recon_debit

  UNION ALL

  SELECT
    section,
    (SELECT clinic_id FROM params) AS clinic_id,
    transaction_date,
    NULL::NUMBER AS payfac_transactions_cnt,
    NULL::NUMBER AS payfac_amount_cents_sum,
    NULL::NUMBER AS tag_settlement_amount_cents_sum,
    NULL::NUMBER AS tag_settlements_cnt,
    NULL::NUMBER AS diff_cents,

    payfac_transaction_id,
    payment_method,
    card_brand,
    installments,
    transaction_amount_brl,
    transaction_amount_cents,
    settlement_date,
    debtor,
    debtor_name,
    payment_scheme,
    settlement_amount_cents_sum,
    settlements_cnt,
    abs_date_diff_days,
    abs_amount_diff_cents,
    scheme_method_match,
    score
  FROM top_candidates
)
SELECT *
FROM out
ORDER BY
  section,
  transaction_date DESC NULLS LAST,
  payfac_transaction_id NULLS LAST,
  score ASC NULLS LAST
;
-- END_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V1

/* -------------------------------------------------------------------------- */
/* Payfac ↔ TAG (DLT) — linkage heurístico (clínica 21927) — v2                */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V2
/*
Mudanças vs v1:
  - Não filtrar por debtor=Capim (pode ser Stone/Pagar.me etc.)
  - Produzir candidatos por transação (top-N) por settlement_date ± tolerância
  - Produzir reconciliação diária por método (débito/crédito) vs settlements

Limitação (fundamental):
  - Não há chave natural; e a relação pode ser 1 transação → N obrigações/URs (parcelado).
  - Portanto, o “link” é probabilístico e deve ser interpretado como *candidato*.
*/
WITH
params AS (
  SELECT
    21927::NUMBER AS clinic_id,
    DATEADD('day', -90, CURRENT_DATE())::DATE AS min_date,
    3::NUMBER AS date_tolerance_days,
    500::NUMBER AS amount_tolerance_cents -- R$ 5,00
),
payfac AS (
  SELECT
    p.payfac_transaction_id,
    p.clinic_id,
    p.payfac_transaction_created_at,
    p.payfac_transaction_date::DATE AS transaction_date,
    p.payment_method::TEXT AS payment_method,
    p.card_brand::TEXT AS card_brand,
    p.installments::NUMBER AS installments,
    p.transaction_amount::NUMBER AS transaction_amount_brl,
    ROUND(p.transaction_amount * 100)::NUMBER AS transaction_amount_cents,
    p.status::TEXT AS status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
  JOIN params par
    ON par.clinic_id = p.clinic_id
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.payfac_transaction_date::DATE >= (SELECT min_date FROM params)
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY p.payfac_transaction_id
    ORDER BY p.payfac_transaction_created_at DESC
  ) = 1
),
payfac_processed AS (
  SELECT *
  FROM payfac
  WHERE status = 'processed'
),
payfac_daily AS (
  SELECT
    clinic_id,
    payment_method,
    transaction_date,
    COUNT(*)::NUMBER AS transactions_cnt,
    SUM(transaction_amount_cents)::NUMBER AS amount_cents_sum
  FROM payfac_processed
  GROUP BY 1,2,3
),
tag_obligation_dim AS (
  SELECT
    v.obligation_dlt_id,
    v.clinic_id,
    v.unique_id,
    v.debtor::TEXT AS debtor,
    v.debtor_name::TEXT AS debtor_name,
    v.payment_scheme::TEXT AS payment_scheme,
    v.due_date::DATE AS due_date,
    v.obligation_type::TEXT AS obligation_type
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 v
  WHERE v.clinic_id = (SELECT clinic_id FROM params)
    AND v.obligation_dlt_id IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (PARTITION BY v.obligation_dlt_id ORDER BY v.load_inserted_at DESC) = 1
),
tag_settlements_daily AS (
  SELECT
    d.clinic_id,
    s.settlement_date::DATE AS settlement_date,
    d.debtor,
    d.debtor_name,
    d.payment_scheme,
    SUM(IFF(NOT COALESCE(s.is_rejected, FALSE), s.amount, 0))::NUMBER AS settlement_amount_cents_sum,
    COUNT_IF(NOT COALESCE(s.is_rejected, FALSE))::NUMBER AS settlements_cnt
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  JOIN tag_obligation_dim d
    ON d.obligation_dlt_id = s._dlt_parent_id
  WHERE s._dlt_parent_id IS NOT NULL
    AND s.settlement_date IS NOT NULL
  GROUP BY 1,2,3,4,5
),
tag_daily AS (
  SELECT
    clinic_id,
    settlement_date,
    SUM(settlement_amount_cents_sum)::NUMBER AS settlement_amount_cents_sum,
    SUM(settlements_cnt)::NUMBER AS settlements_cnt
  FROM tag_settlements_daily
  GROUP BY 1,2
),
daily_recon AS (
  SELECT
    'daily_reconciliation'::TEXT AS section,
    p.transaction_date,
    p.payment_method,
    p.transactions_cnt AS payfac_transactions_cnt,
    p.amount_cents_sum AS payfac_amount_cents_sum,
    COALESCE(t.settlement_amount_cents_sum, 0)::NUMBER AS tag_settlement_amount_cents_sum,
    COALESCE(t.settlements_cnt, 0)::NUMBER AS tag_settlements_cnt,
    (p.amount_cents_sum - COALESCE(t.settlement_amount_cents_sum, 0))::NUMBER AS diff_cents
  FROM payfac_daily p
  LEFT JOIN tag_daily t
    ON t.clinic_id = p.clinic_id
   AND t.settlement_date = p.transaction_date
),
candidates AS (
  SELECT
    'candidates'::TEXT AS section,
    p.payfac_transaction_id,
    p.transaction_date,
    p.payment_method,
    p.card_brand,
    p.installments,
    p.transaction_amount_brl,
    p.transaction_amount_cents,

    t.settlement_date,
    t.debtor,
    t.debtor_name,
    t.payment_scheme,
    t.settlement_amount_cents_sum,
    t.settlements_cnt,

    ABS(DATEDIFF('day', p.transaction_date, t.settlement_date))::NUMBER AS abs_date_diff_days,
    ABS(p.transaction_amount_cents - t.settlement_amount_cents_sum)::NUMBER AS abs_amount_diff_cents,
    IFF(p.payment_method = 'debit' AND RIGHT(t.payment_scheme, 1) = 'D', 1, 0)::NUMBER AS scheme_method_match,
    (
      ABS(DATEDIFF('day', p.transaction_date, t.settlement_date)) * 10
      + ABS(p.transaction_amount_cents - t.settlement_amount_cents_sum)
      + IFF(p.payment_method = 'debit' AND RIGHT(t.payment_scheme, 1) = 'D', 0, 300)
    )::NUMBER AS score
  FROM payfac_processed p
  JOIN tag_settlements_daily t
    ON t.clinic_id = p.clinic_id
  WHERE t.settlement_date BETWEEN DATEADD('day', -(SELECT date_tolerance_days FROM params), p.transaction_date)
                             AND DATEADD('day',  (SELECT date_tolerance_days FROM params), p.transaction_date)
    AND ABS(p.transaction_amount_cents - t.settlement_amount_cents_sum) <= (SELECT amount_tolerance_cents FROM params)
),
top_candidates AS (
  SELECT *
  FROM candidates
  QUALIFY ROW_NUMBER() OVER (PARTITION BY payfac_transaction_id ORDER BY score ASC, abs_amount_diff_cents ASC, abs_date_diff_days ASC, debtor_name, payment_scheme) <= 5
)
SELECT *
FROM (
  SELECT
    section,
    NULL::DATE AS transaction_date,
    NULL::TEXT AS payment_method,
    NULL::NUMBER AS payfac_transactions_cnt,
    NULL::NUMBER AS payfac_amount_cents_sum,
    NULL::NUMBER AS tag_settlement_amount_cents_sum,
    NULL::NUMBER AS tag_settlements_cnt,
    NULL::NUMBER AS diff_cents,

    NULL::NUMBER AS payfac_transaction_id,
    NULL::TEXT AS card_brand,
    NULL::NUMBER AS installments,
    NULL::NUMBER AS transaction_amount_brl,
    NULL::NUMBER AS transaction_amount_cents,
    NULL::DATE AS settlement_date,
    NULL::TEXT AS debtor,
    NULL::TEXT AS debtor_name,
    NULL::TEXT AS payment_scheme,
    NULL::NUMBER AS settlement_amount_cents_sum,
    NULL::NUMBER AS settlements_cnt,
    NULL::NUMBER AS abs_date_diff_days,
    NULL::NUMBER AS abs_amount_diff_cents,
    NULL::NUMBER AS scheme_method_match,
    NULL::NUMBER AS score
  FROM (SELECT 'header'::TEXT AS section)

  UNION ALL

  SELECT
    section,
    transaction_date,
    payment_method,
    payfac_transactions_cnt,
    payfac_amount_cents_sum,
    tag_settlement_amount_cents_sum,
    tag_settlements_cnt,
    diff_cents,

    NULL, NULL, NULL, NULL, NULL,
    NULL, NULL, NULL, NULL,
    NULL, NULL, NULL, NULL, NULL, NULL
  FROM daily_recon

  UNION ALL

  SELECT
    section,
    transaction_date,
    payment_method,
    NULL, NULL, NULL, NULL, NULL,

    payfac_transaction_id,
    card_brand,
    installments,
    transaction_amount_brl,
    transaction_amount_cents,
    settlement_date,
    debtor,
    debtor_name,
    payment_scheme,
    settlement_amount_cents_sum,
    settlements_cnt,
    abs_date_diff_days,
    abs_amount_diff_cents,
    scheme_method_match,
    score
  FROM top_candidates
)
ORDER BY
  section,
  transaction_date DESC NULLS LAST,
  payfac_transaction_id NULLS LAST,
  score ASC NULLS LAST
;
-- END_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V2

/* -------------------------------------------------------------------------- */
/* Payfac ↔ TAG — linkage para crédito parcelado (clínica 21927) — v3          */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V3_CREDIT_SCHEDULE_V1
/*
Objetivo:
  Para transações Payfac com `payment_method='credit'` e `installments>=2`,
  gerar um “cronograma hipotético” de parcelas e procurar obrigações TAG
  compatíveis por (due_date ~ parcela_date) e (amount ~ parcela_amount).

Assunções (explicitadas):
  - Parcela k vence ~ k meses após a data da transação (aproximação).
  - Valor por parcela ~ amount/installments (arredondamento em centavos).
  - Essa heurística é imperfeita; serve para achar *candidatos*, não prova.
*/
WITH
params AS (
  SELECT
    21927::NUMBER AS clinic_id,
    DATEADD('day', -120, CURRENT_DATE())::DATE AS min_date,
    10::NUMBER AS due_tolerance_days,
    5000::NUMBER AS amount_tolerance_cents -- R$ 50,00 (exploratório)
),
payfac AS (
  SELECT
    p.payfac_transaction_id,
    p.clinic_id,
    p.payfac_transaction_created_at,
    p.payfac_transaction_date::DATE AS transaction_date,
    p.payment_method::TEXT AS payment_method,
    p.installments::NUMBER AS installments,
    p.transaction_amount::NUMBER AS transaction_amount_brl,
    ROUND(p.transaction_amount * 100)::NUMBER AS transaction_amount_cents,
    p.status::TEXT AS status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
  JOIN params par
    ON par.clinic_id = p.clinic_id
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.payfac_transaction_date::DATE >= (SELECT min_date FROM params)
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY p.payfac_transaction_id
    ORDER BY p.payfac_transaction_created_at DESC
  ) = 1
),
payfac_credit AS (
  SELECT *
  FROM payfac
  WHERE status = 'processed'
    AND payment_method = 'credit'
    AND installments >= 2
    AND installments <= 18
),
seq AS (
  /* gera 1..18 */
  SELECT
    ROW_NUMBER() OVER (ORDER BY seq4())::NUMBER AS k
  FROM TABLE(GENERATOR(ROWCOUNT => 18))
),
schedule AS (
  SELECT
    p.payfac_transaction_id,
    p.transaction_date,
    p.installments,
    p.transaction_amount_cents,
    s.k AS installment_n,
    DATEADD('month', s.k - 1, p.transaction_date)::DATE AS expected_due_date,
    ROUND(p.transaction_amount_cents / p.installments)::NUMBER AS expected_installment_amount_cents
  FROM payfac_credit p
  JOIN seq s
    ON s.k <= p.installments
),
tag_obligations_latest AS (
  SELECT
    v.clinic_id,
    v.unique_id,
    v.debtor,
    v.debtor_name,
    v.payment_scheme,
    v.obligation_dlt_id,
    v.obligation_type,
    v.due_date::DATE AS due_date,
    v.obligation_total_amount::NUMBER AS obligation_total_amount
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 v
  WHERE v.clinic_id = (SELECT clinic_id FROM params)
    AND v.is_latest_load = TRUE
    AND v.obligation_dlt_id IS NOT NULL
),
candidates AS (
  SELECT
    'candidates'::TEXT AS section,
    sch.payfac_transaction_id,
    sch.transaction_date,
    sch.installments,
    sch.installment_n,
    sch.expected_due_date,
    sch.expected_installment_amount_cents,
    t.unique_id,
    t.debtor,
    t.debtor_name,
    t.payment_scheme,
    t.obligation_type,
    t.due_date,
    t.obligation_total_amount,
    ABS(DATEDIFF('day', sch.expected_due_date, t.due_date))::NUMBER AS abs_due_diff_days,
    ABS(sch.expected_installment_amount_cents - t.obligation_total_amount)::NUMBER AS abs_amount_diff_cents,
    (
      ABS(DATEDIFF('day', sch.expected_due_date, t.due_date)) * 10
      + ABS(sch.expected_installment_amount_cents - t.obligation_total_amount)
    )::NUMBER AS score
  FROM schedule sch
  JOIN tag_obligations_latest t
    ON t.clinic_id = (SELECT clinic_id FROM params)
  WHERE ABS(DATEDIFF('day', sch.expected_due_date, t.due_date)) <= (SELECT due_tolerance_days FROM params)
    AND ABS(sch.expected_installment_amount_cents - t.obligation_total_amount) <= (SELECT amount_tolerance_cents FROM params)
),
top_candidates AS (
  SELECT *
  FROM candidates
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY payfac_transaction_id, installment_n
    ORDER BY score ASC, abs_amount_diff_cents ASC, abs_due_diff_days ASC, debtor_name, payment_scheme
  ) <= 5
)
SELECT *
FROM top_candidates
ORDER BY payfac_transaction_id, installment_n, score
;
-- END_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V3_CREDIT_SCHEDULE_V1

/* -------------------------------------------------------------------------- */
/* DLT — autópsia do balance>0 “antigo” (clínica 21927)                         */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__CLINIC_21927__BALANCE_GT0_AUTOPSY_V1
/*
Objetivo:
  Entender por que existem URs com `header_balance_amount > 0` mesmo com due/expected antigos:
  - existe liquidação rejeitada?
  - existe liquidação parcial registrada?
  - há evidência de “rearranjo” (mesma obrigação aparecendo sob outro unique_id)?
*/
WITH
params AS (
  SELECT 21927::NUMBER AS clinic_id
),
latest AS (
  SELECT *
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE clinic_id = (SELECT clinic_id FROM params)
    AND is_latest_load = TRUE
),
uids_gt0 AS (
  SELECT DISTINCT unique_id
  FROM latest
  WHERE header_balance_amount > 0
),
obligations AS (
  SELECT
    l.unique_id,
    l.debtor,
    l.debtor_name,
    l.payment_scheme,
    l.header_expected_settlement_date::DATE AS header_expected_settlement_date,
    l.header_total_amount,
    l.header_balance_amount,
    l.header_settled_amount,
    l.obligation_dlt_id,
    l.obligation_type,
    l.due_date::DATE AS due_date,
    l.obligation_total_amount,
    l.obligation_balance_amount,
    l.obligation_settled_amount
  FROM latest l
  JOIN uids_gt0 u
    ON u.unique_id = l.unique_id
),
settlements_rows AS (
  SELECT
    s._dlt_parent_id AS obligation_dlt_id,
    s.settlement_date::DATE AS settlement_date,
    COALESCE(s.is_rejected, FALSE)::BOOLEAN AS is_rejected,
    s.amount::NUMBER AS amount
  FROM DLT_DATA.TAG.RECEIVABLES_AGENDA__SETTLEMENT_OBLIGATIONS__SETTLEMENTS s
  WHERE s._dlt_parent_id IS NOT NULL
),
settlements_agg AS (
  SELECT
    obligation_dlt_id,
    COUNT(*)::NUMBER AS settlement_rows_cnt,
    COUNT_IF(is_rejected)::NUMBER AS rejected_rows_cnt,
    COUNT_IF(NOT is_rejected)::NUMBER AS non_rejected_rows_cnt,
    MIN(IFF(NOT is_rejected, settlement_date, NULL)) AS min_settlement_date_non_rejected,
    MAX(IFF(NOT is_rejected, settlement_date, NULL)) AS max_settlement_date_non_rejected,
    SUM(IFF(NOT is_rejected, amount, 0))::NUMBER AS settlement_amount_sum_non_rejected
  FROM settlements_rows
  GROUP BY 1
),
fp_no_debtor AS (
  /* fingerprint estrutural sem debtor (proxy de rearranjo) */
  SELECT
    o.unique_id,
    MD5(
      LISTAGG(
        DISTINCT (o.payment_scheme || '|' || o.obligation_type || '|' || TO_CHAR(o.due_date)),
        '||'
      ) WITHIN GROUP (ORDER BY (o.payment_scheme || '|' || o.obligation_type || '|' || TO_CHAR(o.due_date)))
    ) AS fp_no_debtor
  FROM obligations o
  GROUP BY 1
),
latest_uid_fp AS (
  /* fingerprint no latest (por unique_id) para poder agrupar sem explodir join */
  SELECT
    l.unique_id,
    MD5(
      LISTAGG(
        DISTINCT (l.payment_scheme || '|' || l.obligation_type || '|' || TO_CHAR(l.due_date::DATE)),
        '||'
      ) WITHIN GROUP (ORDER BY (l.payment_scheme || '|' || l.obligation_type || '|' || TO_CHAR(l.due_date::DATE)))
    ) AS fp_no_debtor
  FROM latest l
  WHERE l.obligation_dlt_id IS NOT NULL
  GROUP BY 1
),
fp_stats AS (
  SELECT
    f.fp_no_debtor,
    COUNT(DISTINCT l.unique_id)::NUMBER AS fp_distinct_unique_ids_cnt,
    COUNT(DISTINCT l.debtor)::NUMBER AS fp_distinct_debtors_cnt,
    LISTAGG(DISTINCT l.debtor_name, ', ') AS fp_debtor_names
  FROM latest l
  JOIN latest_uid_fp f
    ON f.unique_id = l.unique_id
  GROUP BY 1
),
out AS (
  SELECT
    'balance_gt0_obligations'::TEXT AS section,
    o.unique_id,
    o.debtor,
    o.debtor_name,
    o.payment_scheme,
    o.header_expected_settlement_date,
    o.header_total_amount,
    o.header_balance_amount,
    o.header_settled_amount,
    o.obligation_dlt_id,
    o.obligation_type,
    o.due_date,
    o.obligation_total_amount,
    o.obligation_balance_amount,
    o.obligation_settled_amount,
    sa.settlement_rows_cnt,
    sa.rejected_rows_cnt,
    sa.non_rejected_rows_cnt,
    sa.min_settlement_date_non_rejected,
    sa.max_settlement_date_non_rejected,
    sa.settlement_amount_sum_non_rejected,
    f.fp_no_debtor,
    fs.fp_distinct_unique_ids_cnt,
    fs.fp_distinct_debtors_cnt,
    fs.fp_debtor_names
  FROM obligations o
  LEFT JOIN settlements_agg sa
    ON sa.obligation_dlt_id = o.obligation_dlt_id
  LEFT JOIN fp_no_debtor f
    ON f.unique_id = o.unique_id
  LEFT JOIN fp_stats fs
    ON fs.fp_no_debtor = f.fp_no_debtor
)
SELECT *
FROM out
ORDER BY header_balance_amount DESC, unique_id, due_date
;
-- END_INV_DLT_TAG__CLINIC_21927__BALANCE_GT0_AUTOPSY_V1

/* -------------------------------------------------------------------------- */
/* DLT — existe padrão “UR mais velha some”? (missing_now vs presente)         */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__MISSING_NOW_AGE_PATTERN_V1
/*
Objetivo:
  Medir se `unique_id` que “somem no latest” (missing_now) são, em geral, mais antigos.

Método:
  - Definir presença no latest (is_latest_load=TRUE)
  - Usar `header_expected_settlement_date` como proxy de “idade” do ativo (eixo regulatório da UR)
  - Comparar distribuições: missing_now vs present_now
*/
WITH
base AS (
  SELECT
    unique_id,
    is_latest_load,
    load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at,
    header_expected_settlement_date::DATE AS header_expected_settlement_date
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE unique_id IS NOT NULL
),
latest AS (
  SELECT
    MAX(load_inserted_at)::TIMESTAMP_NTZ AS latest_load_inserted_at
  FROM base
  WHERE is_latest_load = TRUE
),
per_uid AS (
  SELECT
    unique_id,
    MAX(IFF(is_latest_load, 1, 0))::NUMBER AS is_in_latest,
    MAX(header_expected_settlement_date) AS header_expected_settlement_date
  FROM base
  GROUP BY 1
),
bucketed AS (
  SELECT
    IFF(is_in_latest = 1, 'present_now', 'missing_now')::TEXT AS presence,
    header_expected_settlement_date,
    DATEDIFF('day', header_expected_settlement_date, (SELECT latest_load_inserted_at::DATE FROM latest))::NUMBER AS age_days_vs_latest,
    CASE
      WHEN header_expected_settlement_date IS NULL THEN '__NULL__'
      WHEN age_days_vs_latest < 0 THEN 'future'
      WHEN age_days_vs_latest <= 30 THEN '0-30d'
      WHEN age_days_vs_latest <= 90 THEN '31-90d'
      WHEN age_days_vs_latest <= 365 THEN '91-365d'
      WHEN age_days_vs_latest <= 730 THEN '1-2y'
      ELSE '2y+'
    END AS age_bucket
  FROM per_uid
),
summary AS (
  SELECT
    'summary'::TEXT AS section,
    presence,
    age_bucket,
    COUNT(*)::NUMBER AS unique_ids_cnt,
    ROUND(100 * COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (PARTITION BY presence),0), 4) AS pct_within_presence
  FROM bucketed
  GROUP BY 1,2,3
)
SELECT *
FROM summary
ORDER BY presence, unique_ids_cnt DESC
;
-- END_INV_DLT_TAG__MISSING_NOW_AGE_PATTERN_V1

/* -------------------------------------------------------------------------- */
/* Payfac (crédito parcelado) ↔ TAG (UR por data): agregação por due_date      */
/* Clínica 21927                                                               */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V4__CREDIT_AGG_BY_DUE_DATE_V1
/*
Objetivo:
  Estressar o mapeamento “conceitual” de UR para crédito parcelado:
  - UR é agregação por (clinic/seller, debtor, arranjo/scheme, data de liquidação).
  - Para parcelado, 1 transação gera N “pedaços” (parcelas) com múltiplas datas.
  - Então o teste correto é: somar o “fluxo estimado” Payfac por data e comparar com o total de obrigações TAG por data.

O que este bloco faz:
  1) Gera cronograma hipotético de parcelas (k=1..installments) por transação Payfac (crédito, processed).
     - parcela 1: transaction_date + 0 meses
     - parcela k: transaction_date + (k-1) meses
  2) Agrega por expected_due_date (e também por mês) para reduzir ruído.
  3) Agrega TAG (latest) por due_date (obrigação) e compara.

Limitações:
  - Payfac_amount é bruto (R$), TAG pode ser líquido/ajustado (centavos).
  - Datas reais de liquidação de cartão podem ter regras do arranjo (não é exatamente “mês a mês”).
  - Mesmo assim, este é o melhor teste “UR-first” sem chave natural.
*/
WITH
params AS (
  SELECT
    21927::NUMBER AS clinic_id,
    DATEADD('day', -180, CURRENT_DATE())::DATE AS min_date,
    15::NUMBER AS day_tolerance,
    0.15::FLOAT AS rel_tol -- 15% (exploratório)
),
payfac_dedup AS (
  SELECT
    p.payfac_transaction_id,
    p.clinic_id,
    p.payfac_transaction_created_at,
    p.payfac_transaction_date::DATE AS transaction_date,
    p.payment_method::TEXT AS payment_method,
    p.installments::NUMBER AS installments,
    p.transaction_amount::NUMBER AS transaction_amount_brl,
    ROUND(p.transaction_amount * 100)::NUMBER AS transaction_amount_cents,
    p.status::TEXT AS status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
  JOIN params par
    ON par.clinic_id = p.clinic_id
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.payfac_transaction_date::DATE >= (SELECT min_date FROM params)
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY p.payfac_transaction_id
    ORDER BY p.payfac_transaction_created_at DESC
  ) = 1
),
payfac_credit AS (
  SELECT *
  FROM payfac_dedup
  WHERE status = 'processed'
    AND payment_method = 'credit'
    AND installments >= 1
    AND installments <= 18
),
seq AS (
  SELECT ROW_NUMBER() OVER (ORDER BY seq4())::NUMBER AS k
  FROM TABLE(GENERATOR(ROWCOUNT => 18))
),
schedule AS (
  SELECT
    p.payfac_transaction_id,
    p.transaction_date,
    p.installments,
    p.transaction_amount_cents,
    s.k AS installment_n,
    DATEADD('month', s.k - 1, p.transaction_date)::DATE AS expected_due_date,
    ROUND(p.transaction_amount_cents / p.installments)::NUMBER AS expected_installment_amount_cents
  FROM payfac_credit p
  JOIN seq s
    ON s.k <= p.installments
),
payfac_by_due_date AS (
  SELECT
    expected_due_date,
    DATE_TRUNC('month', expected_due_date)::DATE AS expected_due_month,
    COUNT(*)::NUMBER AS installment_legs_cnt,
    COUNT(DISTINCT payfac_transaction_id)::NUMBER AS transactions_cnt,
    SUM(expected_installment_amount_cents)::NUMBER AS expected_amount_cents_sum
  FROM schedule
  GROUP BY 1,2
),
tag_latest AS (
  SELECT
    v.obligation_dlt_id,
    v.unique_id,
    v.debtor,
    v.debtor_name,
    v.payment_scheme,
    v.obligation_type,
    v.due_date::DATE AS due_date,
    v.obligation_total_amount::NUMBER AS obligation_total_amount
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 v
  WHERE v.clinic_id = (SELECT clinic_id FROM params)
    AND v.is_latest_load = TRUE
    AND v.obligation_dlt_id IS NOT NULL
    AND v.due_date IS NOT NULL
),
tag_by_due_date AS (
  SELECT
    due_date,
    DATE_TRUNC('month', due_date)::DATE AS due_month,
    COUNT(DISTINCT obligation_dlt_id)::NUMBER AS obligations_cnt,
    COUNT(DISTINCT unique_id)::NUMBER AS unique_ids_cnt,
    COUNT(DISTINCT debtor)::NUMBER AS distinct_debtors_cnt,
    SUM(obligation_total_amount)::NUMBER AS obligation_amount_cents_sum
  FROM tag_latest
  GROUP BY 1,2
),
joined_by_date AS (
  SELECT
    'by_due_date'::TEXT AS section,
    p.expected_due_date AS due_date,
    p.expected_due_month AS due_month,
    p.transactions_cnt AS payfac_transactions_cnt,
    p.installment_legs_cnt AS payfac_installment_legs_cnt,
    p.expected_amount_cents_sum AS payfac_expected_amount_cents_sum,
    COALESCE(t.obligations_cnt, 0)::NUMBER AS tag_obligations_cnt,
    COALESCE(t.unique_ids_cnt, 0)::NUMBER AS tag_unique_ids_cnt,
    COALESCE(t.distinct_debtors_cnt, 0)::NUMBER AS tag_distinct_debtors_cnt,
    COALESCE(t.obligation_amount_cents_sum, 0)::NUMBER AS tag_obligation_amount_cents_sum,
    (p.expected_amount_cents_sum - COALESCE(t.obligation_amount_cents_sum, 0))::NUMBER AS diff_cents,
    ROUND(100 * (p.expected_amount_cents_sum - COALESCE(t.obligation_amount_cents_sum, 0)) / NULLIF(p.expected_amount_cents_sum,0), 2) AS diff_pct_vs_payfac
  FROM payfac_by_due_date p
  LEFT JOIN tag_by_due_date t
    ON t.due_date = p.expected_due_date
),
joined_by_month AS (
  SELECT
    'by_due_month'::TEXT AS section,
    NULL::DATE AS due_date,
    p.expected_due_month AS due_month,
    SUM(p.transactions_cnt)::NUMBER AS payfac_transactions_cnt,
    SUM(p.installment_legs_cnt)::NUMBER AS payfac_installment_legs_cnt,
    SUM(p.expected_amount_cents_sum)::NUMBER AS payfac_expected_amount_cents_sum,
    SUM(COALESCE(t.obligations_cnt, 0))::NUMBER AS tag_obligations_cnt,
    SUM(COALESCE(t.unique_ids_cnt, 0))::NUMBER AS tag_unique_ids_cnt,
    MAX(COALESCE(t.distinct_debtors_cnt, 0))::NUMBER AS tag_distinct_debtors_cnt,
    SUM(COALESCE(t.obligation_amount_cents_sum, 0))::NUMBER AS tag_obligation_amount_cents_sum,
    (SUM(p.expected_amount_cents_sum) - SUM(COALESCE(t.obligation_amount_cents_sum, 0)))::NUMBER AS diff_cents,
    ROUND(100 * (SUM(p.expected_amount_cents_sum) - SUM(COALESCE(t.obligation_amount_cents_sum, 0))) / NULLIF(SUM(p.expected_amount_cents_sum),0), 2) AS diff_pct_vs_payfac
  FROM payfac_by_due_date p
  LEFT JOIN tag_by_due_date t
    ON t.due_month = p.expected_due_month
  GROUP BY 1,2,3
),
out AS (
  SELECT * FROM joined_by_date
  UNION ALL
  SELECT * FROM joined_by_month
)
SELECT *
FROM out
ORDER BY section, due_month DESC NULLS LAST, due_date DESC NULLS LAST
;
-- END_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V4__CREDIT_AGG_BY_DUE_DATE_V1

/* -------------------------------------------------------------------------- */
/* Payfac (crédito) ↔ TAG (UR por data) — com corte por debtor/scheme (21927)  */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V4B__CREDIT_AGG_BY_DUE_DATE_V2
/*
Objetivo:
  Refinar o teste UR-first:
  - Payfac (crédito) → fluxo futuro estimado por due_date.
  - TAG → obrigações no latest agregadas por due_date, separando:
    - debtor_group: capim vs other
    - scheme_group: credit vs debit (pelo sufixo do payment_scheme)
*/
WITH
params AS (
  SELECT
    21927::NUMBER AS clinic_id,
    DATEADD('day', -900, CURRENT_DATE())::DATE AS min_date,
    '40634135000123'::TEXT AS capim_debtor
),
payfac_dedup AS (
  SELECT
    p.payfac_transaction_id,
    p.clinic_id,
    p.payfac_transaction_created_at,
    p.payfac_transaction_date::DATE AS transaction_date,
    p.payment_method::TEXT AS payment_method,
    p.installments::NUMBER AS installments,
    ROUND(p.transaction_amount * 100)::NUMBER AS transaction_amount_cents,
    p.status::TEXT AS status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
  JOIN params par
    ON par.clinic_id = p.clinic_id
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.payfac_transaction_date::DATE >= (SELECT min_date FROM params)
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY p.payfac_transaction_id
    ORDER BY p.payfac_transaction_created_at DESC
  ) = 1
),
payfac_credit AS (
  SELECT *
  FROM payfac_dedup
  WHERE status = 'processed'
    AND payment_method = 'credit'
    AND installments >= 1
    AND installments <= 18
),
seq AS (
  SELECT ROW_NUMBER() OVER (ORDER BY seq4())::NUMBER AS k
  FROM TABLE(GENERATOR(ROWCOUNT => 18))
),
schedule AS (
  SELECT
    p.payfac_transaction_id,
    p.transaction_date,
    p.installments,
    s.k AS installment_n,
    DATEADD('month', s.k - 1, p.transaction_date)::DATE AS expected_due_date,
    ROUND(p.transaction_amount_cents / p.installments)::NUMBER AS expected_installment_amount_cents
  FROM payfac_credit p
  JOIN seq s
    ON s.k <= p.installments
),
payfac_by_due_month AS (
  SELECT
    DATE_TRUNC('month', expected_due_date)::DATE AS due_month,
    COUNT(*)::NUMBER AS installment_legs_cnt,
    COUNT(DISTINCT payfac_transaction_id)::NUMBER AS transactions_cnt,
    SUM(expected_installment_amount_cents)::NUMBER AS expected_amount_cents_sum
  FROM schedule
  GROUP BY 1
),
tag_latest AS (
  SELECT
    v.debtor::TEXT AS debtor,
    v.payment_scheme::TEXT AS payment_scheme,
    v.due_date::DATE AS due_date,
    v.obligation_total_amount::NUMBER AS obligation_total_amount
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 v
  WHERE v.clinic_id = (SELECT clinic_id FROM params)
    AND v.is_latest_load = TRUE
    AND v.obligation_dlt_id IS NOT NULL
    AND v.due_date IS NOT NULL
),
tag_by_month AS (
  SELECT
    DATE_TRUNC('month', due_date)::DATE AS due_month,
    IFF(debtor = (SELECT capim_debtor FROM params), 'capim', 'other')::TEXT AS debtor_group,
    IFF(RIGHT(payment_scheme, 1) = 'C', 'credit', IFF(RIGHT(payment_scheme, 1) = 'D', 'debit', 'other'))::TEXT AS scheme_group,
    SUM(obligation_total_amount)::NUMBER AS obligation_amount_cents_sum,
    COUNT(*)::NUMBER AS obligations_rows_cnt
  FROM tag_latest
  GROUP BY 1,2,3
),
pivot_tag AS (
  SELECT
    due_month,
    SUM(IFF(debtor_group='capim' AND scheme_group='credit', obligation_amount_cents_sum, 0))::NUMBER AS tag_capim_credit_cents,
    SUM(IFF(debtor_group='capim' AND scheme_group<>'credit', obligation_amount_cents_sum, 0))::NUMBER AS tag_capim_non_credit_cents,
    SUM(IFF(debtor_group='other' AND scheme_group='credit', obligation_amount_cents_sum, 0))::NUMBER AS tag_other_credit_cents,
    SUM(IFF(debtor_group='other' AND scheme_group<>'credit', obligation_amount_cents_sum, 0))::NUMBER AS tag_other_non_credit_cents,
    SUM(obligation_amount_cents_sum)::NUMBER AS tag_total_cents
  FROM tag_by_month
  GROUP BY 1
),
joined AS (
  SELECT
    'by_due_month'::TEXT AS section,
    p.due_month,
    p.transactions_cnt AS payfac_credit_transactions_cnt,
    p.installment_legs_cnt AS payfac_installment_legs_cnt,
    p.expected_amount_cents_sum AS payfac_expected_cents_sum,
    COALESCE(t.tag_capim_credit_cents, 0) AS tag_capim_credit_cents,
    COALESCE(t.tag_other_credit_cents, 0) AS tag_other_credit_cents,
    COALESCE(t.tag_total_cents, 0) AS tag_total_cents
  FROM payfac_by_due_month p
  LEFT JOIN pivot_tag t
    ON t.due_month = p.due_month
)
SELECT *
FROM joined
ORDER BY due_month DESC
;
-- END_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V4B__CREDIT_AGG_BY_DUE_DATE_V2

/* -------------------------------------------------------------------------- */
/* Payfac (crédito) ↔ TAG — estresse de calendário (lags) (clínica 21927)      */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V4C__CREDIT_CALENDAR_LAGS_V1
/*
Objetivo:
  Testar alternativas de calendário para crédito parcelado:
  - hipótese A: 1ª parcela no mesmo dia (lag 0)
  - hipótese B: 1ª parcela ~ D+30 (lag 30)
  - hipótese C: 1ª parcela ~ D+45 (lag 45)

Comparar, por mês:
  - Payfac “fluxo estimado” (parcelas) vs TAG capim+credit (latest) por due_month
*/
WITH
params AS (
  SELECT
    21927::NUMBER AS clinic_id,
    DATEADD('day', -180, CURRENT_DATE())::DATE AS min_date,
    '40634135000123'::TEXT AS capim_debtor
),
lags AS (
  SELECT * FROM VALUES (0::NUMBER), (30::NUMBER), (45::NUMBER) v(first_installment_lag_days)
),
payfac_dedup AS (
  SELECT
    p.payfac_transaction_id,
    p.clinic_id,
    p.payfac_transaction_created_at,
    p.payfac_transaction_date::DATE AS transaction_date,
    p.payment_method::TEXT AS payment_method,
    p.installments::NUMBER AS installments,
    ROUND(p.transaction_amount * 100)::NUMBER AS transaction_amount_cents,
    p.status::TEXT AS status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
  JOIN params par
    ON par.clinic_id = p.clinic_id
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.payfac_transaction_date::DATE >= (SELECT min_date FROM params)
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY p.payfac_transaction_id
    ORDER BY p.payfac_transaction_created_at DESC
  ) = 1
),
payfac_credit AS (
  SELECT *
  FROM payfac_dedup
  WHERE status = 'processed'
    AND payment_method = 'credit'
    AND installments >= 1
    AND installments <= 18
),
seq AS (
  SELECT ROW_NUMBER() OVER (ORDER BY seq4())::NUMBER AS k
  FROM TABLE(GENERATOR(ROWCOUNT => 18))
),
schedule AS (
  SELECT
    l.first_installment_lag_days,
    p.payfac_transaction_id,
    p.transaction_date,
    p.installments,
    s.k AS installment_n,
    DATEADD(
      'day',
      l.first_installment_lag_days,
      DATEADD('month', s.k - 1, p.transaction_date)
    )::DATE AS expected_due_date,
    ROUND(p.transaction_amount_cents / p.installments)::NUMBER AS expected_installment_amount_cents
  FROM payfac_credit p
  JOIN seq s
    ON s.k <= p.installments
  CROSS JOIN lags l
),
payfac_by_month AS (
  SELECT
    first_installment_lag_days,
    DATE_TRUNC('month', expected_due_date)::DATE AS due_month,
    COUNT(*)::NUMBER AS installment_legs_cnt,
    COUNT(DISTINCT payfac_transaction_id)::NUMBER AS transactions_cnt,
    SUM(expected_installment_amount_cents)::NUMBER AS expected_amount_cents_sum
  FROM schedule
  GROUP BY 1,2
),
tag_capim_credit_by_month AS (
  SELECT
    DATE_TRUNC('month', v.due_date::DATE)::DATE AS due_month,
    SUM(v.obligation_total_amount)::NUMBER AS tag_capim_credit_cents
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 v
  JOIN params par
    ON par.clinic_id = v.clinic_id
  WHERE v.is_latest_load = TRUE
    AND v.obligation_dlt_id IS NOT NULL
    AND v.debtor = (SELECT capim_debtor FROM params)
    AND RIGHT(v.payment_scheme, 1) = 'C'
    AND v.due_date IS NOT NULL
  GROUP BY 1
),
joined AS (
  SELECT
    'by_due_month'::TEXT AS section,
    p.first_installment_lag_days,
    p.due_month,
    p.transactions_cnt AS payfac_credit_transactions_cnt,
    p.installment_legs_cnt AS payfac_installment_legs_cnt,
    p.expected_amount_cents_sum AS payfac_expected_cents_sum,
    COALESCE(t.tag_capim_credit_cents, 0)::NUMBER AS tag_capim_credit_cents,
    (p.expected_amount_cents_sum - COALESCE(t.tag_capim_credit_cents, 0))::NUMBER AS diff_cents,
    ROUND(100 * (p.expected_amount_cents_sum - COALESCE(t.tag_capim_credit_cents, 0)) / NULLIF(p.expected_amount_cents_sum,0), 2) AS diff_pct_vs_payfac
  FROM payfac_by_month p
  LEFT JOIN tag_capim_credit_by_month t
    ON t.due_month = p.due_month
)
SELECT *
FROM joined
ORDER BY first_installment_lag_days, due_month DESC
;
-- END_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V4C__CREDIT_CALENDAR_LAGS_V1

/* -------------------------------------------------------------------------- */
/* Payfac (crédito) ↔ TAG (UR-first) — comparar por data comum (expected_date) */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V5__CREDIT_COMPARE_BY_UR_EXPECTED_DATE_V1
/*
Objetivo:
  Estressar o mapeamento crédito Payfac → UR/TAG respeitando a definição de UR:
  - UR agrega obrigações por uma data comum (proxy: header_expected_settlement_date).

  Em vez de “casar transação → UR”, comparamos o fluxo estimado da Payfac
  (parcelas agregadas por data esperada) vs o “estoque” TAG (URs do latest),
  também agregado por header_expected_settlement_date.

Saídas:
  - ranking de lags (0..60 dias) pelo menor erro absoluto total
  - timeseries (top 120 datas) do melhor lag para inspeção
*/
WITH
params AS (
  SELECT
    21927::NUMBER AS clinic_id,
    DATEADD('day', -365, CURRENT_DATE())::DATE AS min_transaction_date,
    '40634135000123'::TEXT AS capim_debtor
),
lags AS (
  SELECT seq4()::NUMBER AS first_installment_lag_days
  FROM TABLE(GENERATOR(ROWCOUNT => 61)) -- 0..60
),
payfac_dedup AS (
  SELECT
    p.payfac_transaction_id,
    p.clinic_id,
    p.payfac_transaction_created_at,
    p.payfac_transaction_date::DATE AS transaction_date,
    p.payment_method::TEXT AS payment_method,
    p.installments::NUMBER AS installments,
    ROUND(p.transaction_amount * 100)::NUMBER AS transaction_amount_cents,
    p.status::TEXT AS status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
  JOIN params par
    ON par.clinic_id = p.clinic_id
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.payfac_transaction_date::DATE >= (SELECT min_transaction_date FROM params)
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY p.payfac_transaction_id
    ORDER BY p.payfac_transaction_created_at DESC
  ) = 1
),
payfac_credit AS (
  SELECT *
  FROM payfac_dedup
  WHERE status = 'processed'
    AND payment_method = 'credit'
    AND installments >= 1
    AND installments <= 18
),
seq AS (
  SELECT ROW_NUMBER() OVER (ORDER BY seq4())::NUMBER AS k
  FROM TABLE(GENERATOR(ROWCOUNT => 18))
),
schedule AS (
  SELECT
    l.first_installment_lag_days,
    p.payfac_transaction_id,
    p.transaction_date,
    p.installments,
    s.k AS installment_n,
    DATEADD(
      'day',
      l.first_installment_lag_days,
      DATEADD('month', s.k - 1, p.transaction_date)
    )::DATE AS expected_settlement_date,
    ROUND(p.transaction_amount_cents / p.installments)::NUMBER AS expected_installment_amount_cents
  FROM payfac_credit p
  JOIN seq s
    ON s.k <= p.installments
  CROSS JOIN lags l
),
payfac_by_date AS (
  SELECT
    first_installment_lag_days,
    expected_settlement_date,
    COUNT(*)::NUMBER AS installment_legs_cnt,
    COUNT(DISTINCT payfac_transaction_id)::NUMBER AS transactions_cnt,
    SUM(expected_installment_amount_cents)::NUMBER AS expected_amount_cents_sum
  FROM schedule
  GROUP BY 1,2
),
tag_ur_latest AS (
  SELECT
    v.unique_id,
    v.header_expected_settlement_date::DATE AS header_expected_settlement_date,
    v.header_total_amount::NUMBER AS header_total_amount_cents,
    v.debtor::TEXT AS debtor,
    v.payment_scheme::TEXT AS payment_scheme
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 v
  WHERE v.clinic_id = (SELECT clinic_id FROM params)
    AND v.is_latest_load = TRUE
    AND v.unique_id IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (PARTITION BY v.unique_id ORDER BY v.obligation_dlt_id NULLS LAST) = 1
),
tag_capim_credit_ur_by_date AS (
  SELECT
    header_expected_settlement_date AS expected_settlement_date,
    COUNT(*)::NUMBER AS unique_ids_cnt,
    SUM(header_total_amount_cents)::NUMBER AS tag_ur_total_amount_cents_sum
  FROM tag_ur_latest
  WHERE debtor = (SELECT capim_debtor FROM params)
    AND RIGHT(payment_scheme, 1) = 'C'
    AND header_expected_settlement_date IS NOT NULL
  GROUP BY 1
),
joined AS (
  SELECT
    p.first_installment_lag_days,
    p.expected_settlement_date,
    p.transactions_cnt AS payfac_credit_transactions_cnt,
    p.installment_legs_cnt AS payfac_installment_legs_cnt,
    p.expected_amount_cents_sum AS payfac_expected_cents_sum,
    COALESCE(t.unique_ids_cnt, 0)::NUMBER AS tag_unique_ids_cnt,
    COALESCE(t.tag_ur_total_amount_cents_sum, 0)::NUMBER AS tag_ur_total_amount_cents_sum,
    ABS(p.expected_amount_cents_sum - COALESCE(t.tag_ur_total_amount_cents_sum, 0))::NUMBER AS abs_diff_cents
  FROM payfac_by_date p
  LEFT JOIN tag_capim_credit_ur_by_date t
    ON t.expected_settlement_date = p.expected_settlement_date
),
lag_metrics AS (
  SELECT
    'lag_ranking'::TEXT AS section,
    first_installment_lag_days,
    NULL::DATE AS expected_settlement_date,
    SUM(payfac_expected_cents_sum)::NUMBER AS payfac_expected_cents_sum,
    SUM(tag_ur_total_amount_cents_sum)::NUMBER AS tag_ur_total_amount_cents_sum,
    SUM(abs_diff_cents)::NUMBER AS abs_diff_cents_sum,
    ROUND(100 * SUM(abs_diff_cents) / NULLIF(SUM(payfac_expected_cents_sum),0), 2) AS abs_diff_pct_vs_payfac,
    NULL::NUMBER AS abs_diff_cents,
    NULL::NUMBER AS payfac_credit_transactions_cnt,
    NULL::NUMBER AS payfac_installment_legs_cnt,
    NULL::NUMBER AS tag_unique_ids_cnt
  FROM joined
  GROUP BY 1,2,3
),
best_lag AS (
  SELECT first_installment_lag_days
  FROM lag_metrics
  ORDER BY abs_diff_cents_sum ASC, first_installment_lag_days ASC
  LIMIT 1
),
best_timeseries AS (
  SELECT
    'best_lag_timeseries'::TEXT AS section,
    j.first_installment_lag_days,
    j.expected_settlement_date,
    j.payfac_expected_cents_sum,
    j.tag_ur_total_amount_cents_sum,
    NULL::NUMBER AS abs_diff_cents_sum,
    NULL::FLOAT AS abs_diff_pct_vs_payfac,
    j.abs_diff_cents,
    j.payfac_credit_transactions_cnt,
    j.payfac_installment_legs_cnt,
    j.tag_unique_ids_cnt
  FROM joined j
  WHERE j.first_installment_lag_days = (SELECT first_installment_lag_days FROM best_lag)
  QUALIFY ROW_NUMBER() OVER (ORDER BY expected_settlement_date DESC) <= 120
)
SELECT *
FROM (
  SELECT * FROM lag_metrics
  UNION ALL
  SELECT * FROM best_timeseries
)
ORDER BY
  section,
  abs_diff_cents_sum ASC NULLS LAST,
  expected_settlement_date DESC NULLS LAST
;
-- END_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V5__CREDIT_COMPARE_BY_UR_EXPECTED_DATE_V1

/* -------------------------------------------------------------------------- */
/* Payfac (crédito) ↔ TAG (UR-first) — onde “cai” sem assumir debtor=Capim     */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V5B__CREDIT_BY_UR_EXPECTED_DATE__TOP_DEBTORS_V1
/*
Objetivo:
  O V5 mostrou que “Capim + crédito” quase não explica o fluxo Payfac por data.
  Este bloco estressa outra alternativa: talvez as URs correspondentes estejam
  em outros debtors (Stone/Ton, Pagar.me etc.).

Como:
  - Payfac (crédito) → schedule por data (lag 0..60d).
  - TAG (latest) → URs por header_expected_settlement_date, filtrando apenas scheme=crédito,
    mas SEM filtrar debtor.
  - Saídas:
    (1) ranking de lags (erro vs TAG total crédito, todos debtors)
    (2) para o melhor lag, top debtors por volume TAG nos dias em que Payfac tem fluxo
*/
WITH
params AS (
  SELECT
    21927::NUMBER AS clinic_id,
    DATEADD('day', -365, CURRENT_DATE())::DATE AS min_transaction_date
),
lags AS (
  SELECT seq4()::NUMBER AS first_installment_lag_days
  FROM TABLE(GENERATOR(ROWCOUNT => 61)) -- 0..60
),
payfac_dedup AS (
  SELECT
    p.payfac_transaction_id,
    p.clinic_id,
    p.payfac_transaction_created_at,
    p.payfac_transaction_date::DATE AS transaction_date,
    p.payment_method::TEXT AS payment_method,
    p.installments::NUMBER AS installments,
    ROUND(p.transaction_amount * 100)::NUMBER AS transaction_amount_cents,
    p.status::TEXT AS status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
  JOIN params par
    ON par.clinic_id = p.clinic_id
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.payfac_transaction_date::DATE >= (SELECT min_transaction_date FROM params)
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY p.payfac_transaction_id
    ORDER BY p.payfac_transaction_created_at DESC
  ) = 1
),
payfac_credit AS (
  SELECT *
  FROM payfac_dedup
  WHERE status = 'processed'
    AND payment_method = 'credit'
    AND installments >= 1
    AND installments <= 18
),
seq AS (
  SELECT ROW_NUMBER() OVER (ORDER BY seq4())::NUMBER AS k
  FROM TABLE(GENERATOR(ROWCOUNT => 18))
),
schedule AS (
  SELECT
    l.first_installment_lag_days,
    p.payfac_transaction_id,
    p.transaction_date,
    p.installments,
    s.k AS installment_n,
    DATEADD(
      'day',
      l.first_installment_lag_days,
      DATEADD('month', s.k - 1, p.transaction_date)
    )::DATE AS expected_settlement_date,
    ROUND(p.transaction_amount_cents / p.installments)::NUMBER AS expected_installment_amount_cents
  FROM payfac_credit p
  JOIN seq s
    ON s.k <= p.installments
  CROSS JOIN lags l
),
payfac_by_date AS (
  SELECT
    first_installment_lag_days,
    expected_settlement_date,
    COUNT(*)::NUMBER AS installment_legs_cnt,
    COUNT(DISTINCT payfac_transaction_id)::NUMBER AS transactions_cnt,
    SUM(expected_installment_amount_cents)::NUMBER AS expected_amount_cents_sum
  FROM schedule
  GROUP BY 1,2
),
tag_ur_latest AS (
  SELECT
    v.unique_id,
    v.header_expected_settlement_date::DATE AS header_expected_settlement_date,
    v.header_total_amount::NUMBER AS header_total_amount_cents,
    COALESCE(v.debtor_name, v.debtor)::TEXT AS debtor_name,
    v.payment_scheme::TEXT AS payment_scheme
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 v
  WHERE v.clinic_id = (SELECT clinic_id FROM params)
    AND v.is_latest_load = TRUE
    AND v.unique_id IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (PARTITION BY v.unique_id ORDER BY v.obligation_dlt_id NULLS LAST) = 1
),
tag_credit_ur_by_date_debtor AS (
  SELECT
    header_expected_settlement_date AS expected_settlement_date,
    debtor_name,
    SUM(header_total_amount_cents)::NUMBER AS tag_ur_total_amount_cents_sum
  FROM tag_ur_latest
  WHERE RIGHT(payment_scheme, 1) = 'C'
    AND header_expected_settlement_date IS NOT NULL
  GROUP BY 1,2
),
tag_credit_ur_by_date_all AS (
  SELECT
    expected_settlement_date,
    SUM(tag_ur_total_amount_cents_sum)::NUMBER AS tag_total_credit_cents_sum
  FROM tag_credit_ur_by_date_debtor
  GROUP BY 1
),
joined AS (
  SELECT
    p.first_installment_lag_days,
    p.expected_settlement_date,
    p.transactions_cnt AS payfac_credit_transactions_cnt,
    p.installment_legs_cnt AS payfac_installment_legs_cnt,
    p.expected_amount_cents_sum AS payfac_expected_cents_sum,
    COALESCE(t.tag_total_credit_cents_sum, 0)::NUMBER AS tag_total_credit_cents_sum,
    ABS(p.expected_amount_cents_sum - COALESCE(t.tag_total_credit_cents_sum, 0))::NUMBER AS abs_diff_cents
  FROM payfac_by_date p
  LEFT JOIN tag_credit_ur_by_date_all t
    ON t.expected_settlement_date = p.expected_settlement_date
),
lag_metrics AS (
  SELECT
    'lag_ranking'::TEXT AS section,
    first_installment_lag_days,
    SUM(payfac_expected_cents_sum)::NUMBER AS payfac_expected_cents_sum,
    SUM(tag_total_credit_cents_sum)::NUMBER AS tag_total_credit_cents_sum,
    SUM(abs_diff_cents)::NUMBER AS abs_diff_cents_sum,
    ROUND(100 * SUM(abs_diff_cents) / NULLIF(SUM(payfac_expected_cents_sum),0), 2) AS abs_diff_pct_vs_payfac
  FROM joined
  GROUP BY 1,2
),
best_lag AS (
  SELECT first_installment_lag_days
  FROM lag_metrics
  ORDER BY abs_diff_cents_sum ASC, first_installment_lag_days ASC
  LIMIT 1
),
days_with_payfac_flow AS (
  SELECT DISTINCT expected_settlement_date
  FROM payfac_by_date
  WHERE first_installment_lag_days = (SELECT first_installment_lag_days FROM best_lag)
),
top_debtors AS (
  SELECT
    'top_debtors_on_matching_days'::TEXT AS section,
    (SELECT first_installment_lag_days FROM best_lag)::NUMBER AS first_installment_lag_days,
    debtor_name,
    SUM(tag_ur_total_amount_cents_sum)::NUMBER AS tag_ur_total_amount_cents_sum
  FROM tag_credit_ur_by_date_debtor
  WHERE expected_settlement_date IN (SELECT expected_settlement_date FROM days_with_payfac_flow)
  GROUP BY 1,2,3
  ORDER BY tag_ur_total_amount_cents_sum DESC, debtor_name
  LIMIT 25
)
SELECT
  section,
  first_installment_lag_days,
  payfac_expected_cents_sum,
  tag_total_credit_cents_sum,
  abs_diff_cents_sum,
  abs_diff_pct_vs_payfac,
  NULL::TEXT AS debtor_name,
  NULL::NUMBER AS tag_ur_total_amount_cents_sum
FROM lag_metrics
UNION ALL
SELECT
  section,
  first_installment_lag_days,
  NULL::NUMBER AS payfac_expected_cents_sum,
  NULL::NUMBER AS tag_total_credit_cents_sum,
  NULL::NUMBER AS abs_diff_cents_sum,
  NULL::FLOAT AS abs_diff_pct_vs_payfac,
  debtor_name,
  tag_ur_total_amount_cents_sum
FROM top_debtors
ORDER BY section, abs_diff_cents_sum ASC NULLS LAST, tag_ur_total_amount_cents_sum DESC NULLS LAST
;
-- END_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V5B__CREDIT_BY_UR_EXPECTED_DATE__TOP_DEBTORS_V1

/* -------------------------------------------------------------------------- */
/* Payfac (crédito) ↔ TAG (UR-first) — checar “horizonte” (Payfac vs TAG)      */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V5C__HORIZON_PAYFAC_VS_TAG_V1
/*
Objetivo:
  Testar a hipótese de “horizonte/escopo”:
  - Payfac tem parcelas projetadas bem no futuro (por installments).
  - O latest da TAG pode estar retornando apenas um recorte temporal das URs (por query window),
    o que explicaria:
      (a) mismatch Payfac→TAG por data, e
      (b) missing_future dominado por balance>0 sem settlement observado.
*/
WITH
params AS (
  SELECT
    21927::NUMBER AS clinic_id,
    DATEADD('day', -365, CURRENT_DATE())::DATE AS min_transaction_date,
    '40634135000123'::TEXT AS capim_debtor
),
payfac_dedup AS (
  SELECT
    p.payfac_transaction_id,
    p.clinic_id,
    p.payfac_transaction_created_at,
    p.payfac_transaction_date::DATE AS transaction_date,
    p.payment_method::TEXT AS payment_method,
    p.installments::NUMBER AS installments,
    ROUND(p.transaction_amount * 100)::NUMBER AS transaction_amount_cents,
    p.status::TEXT AS status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
  JOIN params par
    ON par.clinic_id = p.clinic_id
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.payfac_transaction_date::DATE >= (SELECT min_transaction_date FROM params)
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY p.payfac_transaction_id
    ORDER BY p.payfac_transaction_created_at DESC
  ) = 1
),
payfac_credit AS (
  SELECT *
  FROM payfac_dedup
  WHERE status = 'processed'
    AND payment_method = 'credit'
    AND installments >= 1
    AND installments <= 18
),
payfac_horizon AS (
  SELECT
    'payfac_credit'::TEXT AS section,
    COUNT(*)::NUMBER AS transactions_cnt,
    MIN(transaction_date)::DATE AS min_transaction_date,
    MAX(transaction_date)::DATE AS max_transaction_date,
    MIN(DATEADD('month', installments - 1, transaction_date))::DATE AS min_expected_last_installment_date,
    MAX(DATEADD('month', installments - 1, transaction_date))::DATE AS max_expected_last_installment_date,
    SUM(transaction_amount_cents)::NUMBER AS transaction_amount_cents_sum,
    MAX(installments)::NUMBER AS max_installments
  FROM payfac_credit
),
tag_ur_latest AS (
  SELECT
    v.unique_id,
    v.debtor::TEXT AS debtor,
    COALESCE(v.debtor_name, v.debtor)::TEXT AS debtor_name,
    v.payment_scheme::TEXT AS payment_scheme,
    v.header_expected_settlement_date::DATE AS header_expected_settlement_date,
    v.header_total_amount::NUMBER AS header_total_amount_cents
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 v
  WHERE v.clinic_id = (SELECT clinic_id FROM params)
    AND v.is_latest_load = TRUE
    AND v.unique_id IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (PARTITION BY v.unique_id ORDER BY v.obligation_dlt_id NULLS LAST) = 1
),
tag_credit_all AS (
  SELECT
    'tag_latest_credit_all_debtors'::TEXT AS section,
    COUNT(*)::NUMBER AS unique_ids_cnt,
    MIN(header_expected_settlement_date)::DATE AS min_header_expected_settlement_date,
    MAX(header_expected_settlement_date)::DATE AS max_header_expected_settlement_date,
    SUM(header_total_amount_cents)::NUMBER AS header_total_amount_cents_sum
  FROM tag_ur_latest
  WHERE RIGHT(payment_scheme, 1) = 'C'
),
tag_credit_capim AS (
  SELECT
    'tag_latest_credit_capim_debtor'::TEXT AS section,
    COUNT(*)::NUMBER AS unique_ids_cnt,
    MIN(header_expected_settlement_date)::DATE AS min_header_expected_settlement_date,
    MAX(header_expected_settlement_date)::DATE AS max_header_expected_settlement_date,
    SUM(header_total_amount_cents)::NUMBER AS header_total_amount_cents_sum
  FROM tag_ur_latest
  WHERE RIGHT(payment_scheme, 1) = 'C'
    AND debtor = (SELECT capim_debtor FROM params)
)
SELECT
  section,
  transactions_cnt,
  min_transaction_date,
  max_transaction_date,
  min_expected_last_installment_date,
  max_expected_last_installment_date,
  transaction_amount_cents_sum,
  max_installments,
  NULL::NUMBER AS unique_ids_cnt,
  NULL::DATE AS min_header_expected_settlement_date,
  NULL::DATE AS max_header_expected_settlement_date,
  NULL::NUMBER AS header_total_amount_cents_sum
FROM payfac_horizon
UNION ALL
SELECT
  section,
  NULL::NUMBER AS transactions_cnt,
  NULL::DATE AS min_transaction_date,
  NULL::DATE AS max_transaction_date,
  NULL::DATE AS min_expected_last_installment_date,
  NULL::DATE AS max_expected_last_installment_date,
  NULL::NUMBER AS transaction_amount_cents_sum,
  NULL::NUMBER AS max_installments,
  unique_ids_cnt,
  min_header_expected_settlement_date,
  max_header_expected_settlement_date,
  header_total_amount_cents_sum
FROM tag_credit_all
UNION ALL
SELECT
  section,
  NULL::NUMBER AS transactions_cnt,
  NULL::DATE AS min_transaction_date,
  NULL::DATE AS max_transaction_date,
  NULL::DATE AS min_expected_last_installment_date,
  NULL::DATE AS max_expected_last_installment_date,
  NULL::NUMBER AS transaction_amount_cents_sum,
  NULL::NUMBER AS max_installments,
  unique_ids_cnt,
  min_header_expected_settlement_date,
  max_header_expected_settlement_date,
  header_total_amount_cents_sum
FROM tag_credit_capim
;
-- END_INV_PAYFAC_TAG_LINKAGE__CLINIC_21927_V5C__HORIZON_PAYFAC_VS_TAG_V1

/* -------------------------------------------------------------------------- */
/* Missing_now (future vs past) — evidência de “renascimento” via fingerprint  */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__MISSING_NOW__FUTURE_VS_PAST__REAPPEAR_FINGERPRINT_V1
/*
Objetivo:
  Para unique_ids missing no latest, separar FUTURE vs PAST e medir evidência de
  “morte → renascimento” no sentido:
    - obrigações (fingerprints) do último estado do unique_id reaparecem em loads
      posteriores sob outro unique_id (mesmo clinic/scheme/debtor/due/type/valor).

Leitura esperada:
  - missing_future com reappear alto sugere “substituição por reemissão” (UR muda)
  - missing_past com reappear alto sugere “rearranjo/reconciliação” a posteriori
*/
WITH
base_raw AS (
  SELECT
    v.load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at,
    v.is_latest_load,
    v.load_rank_desc,
    v.unique_id,
    v.clinic_id,
    v.payment_scheme::TEXT AS payment_scheme,
    v.debtor::TEXT AS debtor,
    v.header_expected_settlement_date::DATE AS header_expected_settlement_date,
    v.header_balance_amount::NUMBER AS header_balance_amount,
    v.header_settled_amount::NUMBER AS header_settled_amount,
    v.due_date::DATE AS due_date,
    v.obligation_type::TEXT AS obligation_type,
    v.obligation_total_amount::NUMBER AS obligation_total_amount_cents
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 v
  WHERE v.unique_id IS NOT NULL
    AND v.clinic_id IS NOT NULL
    AND v.payment_scheme IS NOT NULL
    AND v.debtor IS NOT NULL
    AND v.obligation_dlt_id IS NOT NULL
    AND v.due_date IS NOT NULL
    AND v.obligation_type IS NOT NULL
),
base AS (
  SELECT
    *,
    CONCAT_WS(
      '|',
      clinic_id::TEXT,
      payment_scheme,
      debtor,
      TO_CHAR(due_date, 'YYYY-MM-DD'),
      obligation_type,
      obligation_total_amount_cents::TEXT
    ) AS obligation_fingerprint
  FROM base_raw
),
latest AS (
  SELECT MAX(load_inserted_at)::TIMESTAMP_NTZ AS latest_load_inserted_at
  FROM base
  WHERE is_latest_load = TRUE
),
per_uid AS (
  SELECT
    unique_id,
    MAX(IFF(is_latest_load, 1, 0))::NUMBER AS is_in_latest,
    MAX(load_inserted_at)::TIMESTAMP_NTZ AS last_seen_load_inserted_at,
    MAX_BY(header_expected_settlement_date, load_inserted_at) AS last_header_expected_settlement_date,
    MAX_BY(header_balance_amount, load_inserted_at) AS last_header_balance_amount,
    MAX_BY(header_settled_amount, load_inserted_at) AS last_header_settled_amount
  FROM base
  GROUP BY 1
),
missing_uids AS (
  SELECT
    p.*,
    CASE
      WHEN p.last_header_expected_settlement_date IS NULL THEN 'missing_unknown_date'
      WHEN p.last_header_expected_settlement_date > (SELECT latest_load_inserted_at::DATE FROM latest) THEN 'missing_future'
      ELSE 'missing_past'
    END AS missing_kind
  FROM per_uid p
  WHERE p.is_in_latest = 0
),
missing_last_obligations AS (
  SELECT
    b.unique_id,
    m.missing_kind,
    m.last_seen_load_inserted_at,
    b.obligation_fingerprint
  FROM base b
  JOIN missing_uids m
    ON m.unique_id = b.unique_id
   AND b.load_inserted_at = m.last_seen_load_inserted_at
  GROUP BY 1,2,3,4
),
reappears AS (
  SELECT
    o.unique_id AS old_unique_id,
    o.missing_kind,
    COUNT(*)::NUMBER AS obligation_fingerprints_cnt,
    COUNT_IF(r.new_unique_id IS NOT NULL)::NUMBER AS obligation_fingerprints_reappeared_cnt
  FROM missing_last_obligations o
  LEFT JOIN (
    SELECT
      o2.old_unique_id,
      o2.obligation_fingerprint,
      MIN(b2.load_inserted_at)::TIMESTAMP_NTZ AS first_reappear_load_inserted_at,
      MIN_BY(b2.unique_id, b2.load_inserted_at) AS new_unique_id
    FROM (
      SELECT DISTINCT unique_id AS old_unique_id, obligation_fingerprint, last_seen_load_inserted_at
      FROM missing_last_obligations
    ) o2
    JOIN base b2
      ON b2.obligation_fingerprint = o2.obligation_fingerprint
     AND b2.load_inserted_at > o2.last_seen_load_inserted_at
     AND b2.unique_id <> o2.old_unique_id
    GROUP BY 1,2
  ) r
    ON r.old_unique_id = o.unique_id
   AND r.obligation_fingerprint = o.obligation_fingerprint
  GROUP BY 1,2
),
summary AS (
  SELECT
    'summary'::TEXT AS section,
    missing_kind,
    COUNT(*)::NUMBER AS missing_unique_ids_cnt,
    COUNT_IF(obligation_fingerprints_reappeared_cnt > 0)::NUMBER AS missing_unique_ids_with_any_reappear_cnt,
    ROUND(100 * COUNT_IF(obligation_fingerprints_reappeared_cnt > 0) / NULLIF(COUNT(*),0), 2) AS pct_uids_with_any_reappear,
    APPROX_PERCENTILE(obligation_fingerprints_cnt, 0.50) AS p50_obligation_fingerprints_cnt,
    APPROX_PERCENTILE(obligation_fingerprints_reappeared_cnt, 0.50) AS p50_reappeared_fingerprints_cnt
  FROM reappears
  GROUP BY 1,2
),
examples AS (
  SELECT
    'examples'::TEXT AS section,
    m.missing_kind,
    m.unique_id AS old_unique_id,
    m.last_seen_load_inserted_at,
    m.last_header_expected_settlement_date,
    m.last_header_balance_amount,
    m.last_header_settled_amount,
    r.obligation_fingerprints_cnt,
    r.obligation_fingerprints_reappeared_cnt
  FROM missing_uids m
  JOIN reappears r
    ON r.old_unique_id = m.unique_id
  WHERE r.obligation_fingerprints_reappeared_cnt > 0
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY m.missing_kind
    ORDER BY r.obligation_fingerprints_reappeared_cnt DESC, r.obligation_fingerprints_cnt DESC, m.last_seen_load_inserted_at DESC
  ) <= 25
)
SELECT *
FROM (
  SELECT
    section,
    missing_kind,
    missing_unique_ids_cnt,
    missing_unique_ids_with_any_reappear_cnt,
    pct_uids_with_any_reappear,
    p50_obligation_fingerprints_cnt,
    p50_reappeared_fingerprints_cnt,
    NULL::TEXT AS old_unique_id,
    NULL::TIMESTAMP_NTZ AS last_seen_load_inserted_at,
    NULL::DATE AS last_header_expected_settlement_date,
    NULL::NUMBER AS last_header_balance_amount,
    NULL::NUMBER AS last_header_settled_amount,
    NULL::NUMBER AS obligation_fingerprints_cnt,
    NULL::NUMBER AS obligation_fingerprints_reappeared_cnt
  FROM summary
  UNION ALL
  SELECT
    section,
    missing_kind,
    NULL::NUMBER AS missing_unique_ids_cnt,
    NULL::NUMBER AS missing_unique_ids_with_any_reappear_cnt,
    NULL::FLOAT AS pct_uids_with_any_reappear,
    NULL::NUMBER AS p50_obligation_fingerprints_cnt,
    NULL::NUMBER AS p50_reappeared_fingerprints_cnt,
    old_unique_id,
    last_seen_load_inserted_at,
    last_header_expected_settlement_date,
    last_header_balance_amount,
    last_header_settled_amount,
    obligation_fingerprints_cnt,
    obligation_fingerprints_reappeared_cnt
  FROM examples
)
ORDER BY section, missing_kind, obligation_fingerprints_reappeared_cnt DESC NULLS LAST
;
-- END_INV_DLT_TAG__MISSING_NOW__FUTURE_VS_PAST__REAPPEAR_FINGERPRINT_V1

/* -------------------------------------------------------------------------- */
/* Missing_now: separar FUTURE vs PAST e cruzar com buckets (saldo/settled)    */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__MISSING_NOW__FUTURE_VS_PAST_V1
/*
Objetivo:
  Separar `missing_now` em:
  - missing_future: header_expected_settlement_date > latest_date
  - missing_past:   header_expected_settlement_date <= latest_date
  E cruzar com buckets de saldo (balance/settled) e debtor_name.
*/
WITH
base AS (
  SELECT
    unique_id,
    is_latest_load,
    load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at,
    header_expected_settlement_date::DATE AS header_expected_settlement_date,
    header_balance_amount::NUMBER AS header_balance_amount,
    header_settled_amount::NUMBER AS header_settled_amount,
    debtor_name::TEXT AS debtor_name,
    payment_scheme::TEXT AS payment_scheme
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE unique_id IS NOT NULL
),
latest AS (
  SELECT MAX(load_inserted_at)::TIMESTAMP_NTZ AS latest_load_inserted_at
  FROM base
  WHERE is_latest_load = TRUE
),
per_uid_last AS (
  SELECT
    unique_id,
    MAX(IFF(is_latest_load, 1, 0))::NUMBER AS is_in_latest,
    MAX_BY(header_expected_settlement_date, load_inserted_at) AS last_header_expected_settlement_date,
    MAX_BY(header_balance_amount, load_inserted_at) AS last_header_balance_amount,
    MAX_BY(header_settled_amount, load_inserted_at) AS last_header_settled_amount,
    MAX_BY(debtor_name, load_inserted_at) AS last_debtor_name,
    MAX_BY(payment_scheme, load_inserted_at) AS last_payment_scheme
  FROM base
  GROUP BY 1
),
missing_now AS (
  SELECT *
  FROM per_uid_last
  WHERE is_in_latest = 0
),
missing_classified AS (
  SELECT
    CASE
      WHEN last_header_expected_settlement_date IS NULL THEN 'missing_unknown_date'
      WHEN last_header_expected_settlement_date > (SELECT latest_load_inserted_at::DATE FROM latest) THEN 'missing_future'
      ELSE 'missing_past'
    END AS missing_kind,
    CASE
      WHEN COALESCE(last_header_balance_amount, 0) > 0 THEN 'balance>0'
      WHEN COALESCE(last_header_balance_amount, 0) = 0 AND COALESCE(last_header_settled_amount, 0) > 0 THEN 'balance=0 & settled>0'
      ELSE 'balance=0 & settled=0'
    END AS balance_bucket,
    last_debtor_name,
    last_payment_scheme
  FROM missing_now
),
summary AS (
  SELECT
    'summary'::TEXT AS section,
    missing_kind,
    balance_bucket,
    COUNT(*)::NUMBER AS unique_ids_cnt,
    ROUND(100 * COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (PARTITION BY missing_kind),0), 2) AS pct_within_kind,
    NULL::TEXT AS debtor_name,
    NULL::TEXT AS payment_scheme
  FROM missing_classified
  GROUP BY 1,2,3
),
top_debtors AS (
  SELECT
    'top_debtors'::TEXT AS section,
    missing_kind,
    balance_bucket,
    COUNT(*)::NUMBER AS unique_ids_cnt,
    NULL::FLOAT AS pct_within_kind,
    COALESCE(last_debtor_name, '__NULL__') AS debtor_name,
    COALESCE(last_payment_scheme, '__NULL__') AS payment_scheme
  FROM missing_classified
  GROUP BY 1,2,3,6,7
  QUALIFY ROW_NUMBER() OVER (PARTITION BY missing_kind, balance_bucket ORDER BY unique_ids_cnt DESC, debtor_name, payment_scheme) <= 20
)
SELECT *
FROM (
  SELECT * FROM summary
  UNION ALL
  SELECT * FROM top_debtors
)
ORDER BY section, missing_kind, unique_ids_cnt DESC
;
-- END_INV_DLT_TAG__MISSING_NOW__FUTURE_VS_PAST_V1

/* -------------------------------------------------------------------------- */
/* Missing_now: FUTURE vs PAST, mas olhando “tempo efetivo” (settlements agg)  */
/* -------------------------------------------------------------------------- */
-- BEGIN_INV_DLT_TAG__MISSING_NOW__FUTURE_VS_PAST__SETTLEMENTS_SIGNAL_V1
/*
Objetivo:
  Diferenciar “missing no futuro” vs “missing no passado” com um sinal adicional:
  existência (ou não) de liquidações não rejeitadas observadas na árvore de settlements.

Por quê:
  - missing_future sem liquidação observada é compatível com (a) horizonte/escopo da consulta,
    (b) morte/transformação antes de liquidar (rearranjo), (c) miopia por debtor.
  - missing_past com liquidação observada deveria “sumir” naturalmente; missing_past sem liquidação
    permanece enigmático (pode ser reconciliação/rearranjo ou lacuna de cobertura).
*/
WITH
base AS (
  SELECT
    unique_id,
    is_latest_load,
    load_inserted_at::TIMESTAMP_NTZ AS load_inserted_at,
    header_expected_settlement_date::DATE AS header_expected_settlement_date,
    header_balance_amount::NUMBER AS header_balance_amount,
    header_settled_amount::NUMBER AS header_settled_amount,
    MAX(max_settlement_date_non_rejected)::DATE AS max_settlement_date_non_rejected_uid,
    SUM(COALESCE(settlement_amount_sum_non_rejected, 0))::NUMBER AS settlement_amount_sum_non_rejected_uid
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE unique_id IS NOT NULL
  GROUP BY 1,2,3,4,5,6
),
latest AS (
  SELECT MAX(load_inserted_at)::TIMESTAMP_NTZ AS latest_load_inserted_at
  FROM base
  WHERE is_latest_load = TRUE
),
per_uid_last AS (
  SELECT
    unique_id,
    MAX(IFF(is_latest_load, 1, 0))::NUMBER AS is_in_latest,
    MAX(load_inserted_at)::TIMESTAMP_NTZ AS last_seen_load_inserted_at,
    MAX_BY(header_expected_settlement_date, load_inserted_at) AS last_header_expected_settlement_date,
    MAX_BY(header_balance_amount, load_inserted_at) AS last_header_balance_amount,
    MAX_BY(header_settled_amount, load_inserted_at) AS last_header_settled_amount,
    MAX_BY(max_settlement_date_non_rejected_uid, load_inserted_at) AS last_max_settlement_date_non_rejected_uid,
    MAX_BY(settlement_amount_sum_non_rejected_uid, load_inserted_at) AS last_settlement_amount_sum_non_rejected_uid
  FROM base
  GROUP BY 1
),
missing_now AS (
  SELECT *
  FROM per_uid_last
  WHERE is_in_latest = 0
),
classified AS (
  SELECT
    CASE
      WHEN last_header_expected_settlement_date IS NULL THEN 'missing_unknown_date'
      WHEN last_header_expected_settlement_date > (SELECT latest_load_inserted_at::DATE FROM latest) THEN 'missing_future'
      ELSE 'missing_past'
    END AS missing_kind,
    CASE
      WHEN COALESCE(last_header_balance_amount, 0) > 0 THEN 'balance>0'
      WHEN COALESCE(last_header_balance_amount, 0) = 0 AND COALESCE(last_header_settled_amount, 0) > 0 THEN 'balance=0 & settled>0'
      ELSE 'balance=0 & settled=0'
    END AS balance_bucket,
    CASE
      WHEN last_max_settlement_date_non_rejected_uid IS NULL THEN 'no_settlement_observed'
      ELSE 'has_settlement_observed'
    END AS settlement_signal
  FROM missing_now
),
summary AS (
  SELECT
    'summary'::TEXT AS section,
    missing_kind,
    balance_bucket,
    settlement_signal,
    COUNT(*)::NUMBER AS unique_ids_cnt,
    ROUND(100 * COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (PARTITION BY missing_kind),0), 2) AS pct_within_missing_kind
  FROM classified
  GROUP BY 1,2,3,4
)
SELECT *
FROM summary
ORDER BY missing_kind, unique_ids_cnt DESC
;
-- END_INV_DLT_TAG__MISSING_NOW__FUTURE_VS_PAST__SETTLEMENTS_SIGNAL_V1

/* -------------------------------------------------------------------------- */
/* Snowflake — contexto de conexão (role/db/schema/warehouse)                  */
/* -------------------------------------------------------------------------- */
-- BEGIN_DIAG_SNOWFLAKE_CONTEXT_V1
/*
Objetivo:
  Diagnosticar erros de DDL (ex.: "Unknown error" ao criar view) entendendo o
  contexto da sessão/role usada pelo runner.
*/
SELECT
  CURRENT_USER()::TEXT AS current_user,
  CURRENT_ROLE()::TEXT AS current_role,
  CURRENT_WAREHOUSE()::TEXT AS current_warehouse,
  CURRENT_DATABASE()::TEXT AS current_database,
  CURRENT_SCHEMA()::TEXT AS current_schema
;
-- END_DIAG_SNOWFLAKE_CONTEXT_V1

/* ========================================================================== */
/* ===== TAG buckets (TAG ever) × sinais SaaS (POS + operacional) — v1 ======= */
/* ========================================================================== */
-- BEGIN_EDA_TAG_BUCKETS_CROSS_SAAS_OPERATIONAL_V1
/*
Objetivo:
  - No mês ancorado (parcial; CURRENT_DATE + LAST_DAY), para clínicas Payfac-ativas (processed):
    - considerar universo TAG ever (SOURCE_STAGING)
    - computar buckets de recência:
      - last_settlement_date_any (apenas status='settled') vs anchor_month_end
      - last_due_date_any (qualquer status) vs anchor_month_end
    - cruzar com sinais SaaS:
      (1) operacional: TIME_SLOTS (appointments) + PATIENTS (criados não-import)
      (2) POS cadastro: POINTS_OF_SALE (active + sources)
      (3) POS transacional: REMOTE_TRANSACTIONS (approved) + POS.source
  - Saídas:
    - resumos por bucket (universo TAG ever, e subgrupos "TAG só fora" por settlement e por due)
    - drilldown leve (top 20 clínicas por bucket) com métricas SaaS + TAG
*/

WITH params AS (
  SELECT
    DATE_TRUNC('month', CURRENT_DATE())::DATE AS anchor_month,
    LAST_DAY(CURRENT_DATE())::DATE AS anchor_month_end
),

/* ------------------------------- Payfac (mês) ----------------------------- */
payfac_dedup AS (
  SELECT
    p.payfac_transaction_id,
    p.clinic_id,
    p.payfac_transaction_created_at,
    p.payfac_transaction_date,
    p.transaction_amount,
    p.installments,
    p.status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY p.payfac_transaction_id
    ORDER BY p.payfac_transaction_created_at DESC
  ) = 1
),
payfac_active_anchor_month AS (
  SELECT
    p.clinic_id,
    COUNT(*)::NUMBER AS payfac_tx_cnt_anchor_month,
    SUM(p.transaction_amount)::NUMBER AS payfac_amount_sum_anchor_month,
    APPROX_PERCENTILE(p.transaction_amount, 0.50) AS payfac_amount_p50_anchor_month,
    APPROX_PERCENTILE(p.installments, 0.50) AS payfac_installments_p50_anchor_month
  FROM payfac_dedup p
  CROSS JOIN params par
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.status = 'processed'
    AND DATE_TRUNC('month', p.payfac_transaction_date)::DATE = par.anchor_month
  GROUP BY 1
),

/* ------------------------------- TAG ever --------------------------------- */
tag_ever_source_any AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS
  WHERE clinic_id IS NOT NULL
),

/* ------------------------------ TAG (snapshot) ---------------------------- */
tag_restricted_metrics AS (
  SELECT
    t.clinic_id,
    MAX(IFF(t.status = 'settled'
            AND t.settlement_date IS NOT NULL
            AND DATE_TRUNC('month', t.settlement_date)::DATE = (SELECT anchor_month FROM params),
            1, 0))::NUMBER AS tag_has_settled_in_anchor_month_any,
    MAX(IFF(t.due_date IS NOT NULL
            AND DATE_TRUNC('month', t.due_date)::DATE = (SELECT anchor_month FROM params),
            1, 0))::NUMBER AS tag_has_due_in_anchor_month_any,
    MAX(IFF(t.status = 'settled', t.settlement_date, NULL))::DATE AS tag_last_settlement_date_any,
    MAX(t.due_date)::DATE AS tag_last_due_date_any,
    COUNT_IF(t.status = 'total')::NUMBER AS tag_rows_total,
    COUNT_IF(t.status = 'total' AND t.amount > 0)::NUMBER AS tag_rows_total_amount_gt0
  FROM CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS t
  WHERE t.clinic_id IS NOT NULL
  GROUP BY 1
),

/* ----------------------------- SaaS operacional --------------------------- */
time_slots_month AS (
  SELECT
    t.clinic_id,
    COUNT_IF(t.event_kind = 'appointment')::NUMBER AS saas_appointments_cnt_anchor_month,
    COUNT(DISTINCT IFF(t.event_kind='appointment', t.patient_id, NULL))::NUMBER AS saas_appointments_distinct_patients_anchor_month
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  JOIN payfac_active_anchor_month p
    ON p.clinic_id = t.clinic_id
  CROSS JOIN params par
  WHERE t.clinic_id IS NOT NULL
    AND t.start_date IS NOT NULL
    AND DATE_TRUNC('month', DATEADD('hour', -3, t.start_date))::DATE = par.anchor_month
  GROUP BY 1
),
patients_month AS (
  SELECT
    p.clinic_id,
    COUNT(*)::NUMBER AS saas_patients_created_cnt_anchor_month,
    COUNT_IF(p.creation_source = 'csv_upload')::NUMBER AS saas_patients_created_import_cnt_anchor_month,
    COUNT_IF(p.creation_source <> 'csv_upload' OR p.creation_source IS NULL)::NUMBER AS saas_patients_created_non_import_cnt_anchor_month
  FROM CAPIM_DATA.DASH_PRODUCTION.PATIENTS p
  JOIN payfac_active_anchor_month u
    ON u.clinic_id = p.clinic_id
  CROSS JOIN params par
  WHERE p.clinic_id IS NOT NULL
    AND p.created_at IS NOT NULL
    AND DATE_TRUNC('month', DATEADD('hour', -3, p.created_at))::DATE = par.anchor_month
  GROUP BY 1
),

/* ------------------------------- SaaS POS registry ------------------------ */
pos_registry AS (
  SELECT
    pos.clinic_id,
    COUNT(*)::NUMBER AS pos_registry_total_cnt,
    COUNT_IF(pos.discarded_at IS NULL)::NUMBER AS pos_registry_active_cnt,
    COUNT(DISTINCT pos.source)::NUMBER AS pos_registry_distinct_sources_total,
    COUNT(DISTINCT IFF(pos.discarded_at IS NULL, pos.source, NULL))::NUMBER AS pos_registry_distinct_sources_active,
    COUNT_IF(pos.discarded_at IS NULL AND pos.source <> 'capim')::NUMBER AS pos_registry_active_cnt_non_capim,
    COUNT_IF(pos.discarded_at IS NULL AND pos.source = 'capim')::NUMBER AS pos_registry_active_cnt_capim
  FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
  JOIN payfac_active_anchor_month p
    ON p.clinic_id = pos.clinic_id
  WHERE pos.clinic_id IS NOT NULL
  GROUP BY 1
),

/* ------------------------------- SaaS POS transacional -------------------- */
remote_tx_month AS (
  SELECT
    r.clinic_id,
    COUNT(*)::NUMBER AS saas_remote_tx_cnt_anchor_month,
    SUM(r.amount)::NUMBER AS saas_remote_amount_sum_anchor_month,
    COUNT(DISTINCT pos.source)::NUMBER AS saas_remote_distinct_pos_sources_anchor_month,
    COUNT(DISTINCT r.point_of_sale_id)::NUMBER AS saas_remote_distinct_pos_ids_anchor_month,
    COUNT_IF(pos.source = 'capim')::NUMBER AS saas_remote_tx_cnt_capim_source_anchor_month,
    COUNT_IF(pos.source <> 'capim')::NUMBER AS saas_remote_tx_cnt_non_capim_source_anchor_month
  FROM CAPIM_DATA.DASH_PRODUCTION.REMOTE_TRANSACTIONS r
  JOIN payfac_active_anchor_month p
    ON p.clinic_id = r.clinic_id
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
    ON pos.id = r.point_of_sale_id
  CROSS JOIN params par
  WHERE r.clinic_id IS NOT NULL
    AND r.created_at IS NOT NULL
    AND DATE_TRUNC('month', DATEADD('hour', -3, r.created_at))::DATE = par.anchor_month
    AND r.status = 'approved'
    AND r.point_of_sale_id IS NOT NULL
  GROUP BY 1
),

/* ------------------------------- Base (join) ------------------------------ */
base AS (
  SELECT
    p.clinic_id,
    p.payfac_tx_cnt_anchor_month,
    p.payfac_amount_sum_anchor_month,
    p.payfac_amount_p50_anchor_month,
    p.payfac_installments_p50_anchor_month,

    IFF(te.clinic_id IS NOT NULL, TRUE, FALSE) AS tag_has_ever_source_any,
    tm.tag_has_settled_in_anchor_month_any,
    tm.tag_has_due_in_anchor_month_any,
    tm.tag_last_settlement_date_any,
    tm.tag_last_due_date_any,
    tm.tag_rows_total,
    tm.tag_rows_total_amount_gt0,

    COALESCE(ts.saas_appointments_cnt_anchor_month, 0) AS saas_appointments_cnt_anchor_month,
    COALESCE(ts.saas_appointments_distinct_patients_anchor_month, 0) AS saas_appointments_distinct_patients_anchor_month,
    COALESCE(pa.saas_patients_created_cnt_anchor_month, 0) AS saas_patients_created_cnt_anchor_month,
    COALESCE(pa.saas_patients_created_import_cnt_anchor_month, 0) AS saas_patients_created_import_cnt_anchor_month,
    COALESCE(pa.saas_patients_created_non_import_cnt_anchor_month, 0) AS saas_patients_created_non_import_cnt_anchor_month,

    COALESCE(pr.pos_registry_active_cnt, 0) AS pos_registry_active_cnt,
    COALESCE(pr.pos_registry_active_cnt_non_capim, 0) AS pos_registry_active_cnt_non_capim,
    COALESCE(pr.pos_registry_distinct_sources_active, 0) AS pos_registry_distinct_sources_active,

    COALESCE(rt.saas_remote_tx_cnt_anchor_month, 0) AS saas_remote_tx_cnt_anchor_month,
    COALESCE(rt.saas_remote_distinct_pos_sources_anchor_month, 0) AS saas_remote_distinct_pos_sources_anchor_month,
    COALESCE(rt.saas_remote_tx_cnt_non_capim_source_anchor_month, 0) AS saas_remote_tx_cnt_non_capim_source_anchor_month
  FROM payfac_active_anchor_month p
  LEFT JOIN tag_ever_source_any te
    ON te.clinic_id = p.clinic_id
  LEFT JOIN tag_restricted_metrics tm
    ON tm.clinic_id = p.clinic_id
  LEFT JOIN time_slots_month ts
    ON ts.clinic_id = p.clinic_id
  LEFT JOIN patients_month pa
    ON pa.clinic_id = p.clinic_id
  LEFT JOIN pos_registry pr
    ON pr.clinic_id = p.clinic_id
  LEFT JOIN remote_tx_month rt
    ON rt.clinic_id = p.clinic_id
),

derived AS (
  SELECT
    b.*,
    (SELECT anchor_month FROM params) AS anchor_month,
    (SELECT anchor_month_end FROM params) AS anchor_month_end,

    /* flags SaaS */
    IFF(b.saas_appointments_cnt_anchor_month > 0 OR b.saas_patients_created_non_import_cnt_anchor_month > 0, TRUE, FALSE) AS saas_alive_anchor_month,
    IFF(b.pos_registry_active_cnt_non_capim > 0, TRUE, FALSE) AS saas_has_non_capim_pos_registry_active,
    IFF(b.saas_remote_tx_cnt_non_capim_source_anchor_month > 0, TRUE, FALSE) AS saas_has_non_capim_remote_tx_anchor_month,
    IFF(b.saas_remote_distinct_pos_sources_anchor_month >= 2, TRUE, FALSE) AS saas_has_multi_pos_source_anchor_month,

    /* TAG buckets */
    CASE
      WHEN b.tag_last_settlement_date_any IS NULL THEN 'sem data'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) < 0 THEN '<0m (futuro)'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 0 AND 1 THEN '0-1m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 2 AND 3 THEN '2-3m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 4 AND 6 THEN '4-6m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 7 AND 12 THEN '7-12m'
      ELSE '13m+'
    END AS bucket_last_settlement_any,

    CASE
      WHEN b.tag_last_due_date_any IS NULL THEN 'sem data'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) < 0 THEN '<0m (futuro)'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 0 AND 1 THEN '0-1m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 2 AND 3 THEN '2-3m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 4 AND 6 THEN '4-6m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 7 AND 12 THEN '7-12m'
      ELSE '13m+'
    END AS bucket_last_due_any,

    /* TAG “não aparece no mês” (condicionado a TAG ever) */
    IFF(b.tag_has_ever_source_any AND COALESCE(b.tag_has_settled_in_anchor_month_any, 0) = 0, TRUE, FALSE) AS tag_not_in_month_by_settlement,
    IFF(b.tag_has_ever_source_any AND COALESCE(b.tag_has_due_in_anchor_month_any, 0) = 0, TRUE, FALSE) AS tag_not_in_month_by_due
  FROM base b
),

/* ----------------------------- agregações por bucket ---------------------- */
agg_template AS (
  SELECT
    NULL::TEXT AS section,
    anchor_month,
    NULL::TEXT AS axis,
    NULL::TEXT AS bucket,
    NULL::NUMBER AS clinics,
    NULL::FLOAT AS pct_saas_alive,
    NULL::FLOAT AS pct_has_non_capim_pos_registry,
    NULL::FLOAT AS pct_has_non_capim_remote_tx,
    NULL::FLOAT AS pct_has_multi_pos_source_remote,
    NULL::FLOAT AS p50_appointments,
    NULL::FLOAT AS p50_patients_non_import,
    NULL::FLOAT AS p50_payfac_tx
  FROM (SELECT DISTINCT anchor_month FROM derived)
  WHERE 1=0
),

agg_tag_ever_settlement AS (
  SELECT
    'tag_ever'::TEXT AS section,
    anchor_month,
    'settlement_date'::TEXT AS axis,
    bucket_last_settlement_any AS bucket,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * AVG(IFF(saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(saas_has_non_capim_pos_registry_active, 1, 0)), 2) AS pct_has_non_capim_pos_registry,
    ROUND(100 * AVG(IFF(saas_has_non_capim_remote_tx_anchor_month, 1, 0)), 2) AS pct_has_non_capim_remote_tx,
    ROUND(100 * AVG(IFF(saas_has_multi_pos_source_anchor_month, 1, 0)), 2) AS pct_has_multi_pos_source_remote,
    APPROX_PERCENTILE(saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx
  FROM derived
  WHERE tag_has_ever_source_any
  GROUP BY 1,2,3,4
),

agg_tag_ever_due AS (
  SELECT
    'tag_ever'::TEXT AS section,
    anchor_month,
    'due_date'::TEXT AS axis,
    bucket_last_due_any AS bucket,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * AVG(IFF(saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(saas_has_non_capim_pos_registry_active, 1, 0)), 2) AS pct_has_non_capim_pos_registry,
    ROUND(100 * AVG(IFF(saas_has_non_capim_remote_tx_anchor_month, 1, 0)), 2) AS pct_has_non_capim_remote_tx,
    ROUND(100 * AVG(IFF(saas_has_multi_pos_source_anchor_month, 1, 0)), 2) AS pct_has_multi_pos_source_remote,
    APPROX_PERCENTILE(saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx
  FROM derived
  WHERE tag_has_ever_source_any
  GROUP BY 1,2,3,4
),

agg_tag_only_outside_settlement AS (
  SELECT
    'tag_only_outside_settlement'::TEXT AS section,
    anchor_month,
    'settlement_date'::TEXT AS axis,
    bucket_last_settlement_any AS bucket,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * AVG(IFF(saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(saas_has_non_capim_pos_registry_active, 1, 0)), 2) AS pct_has_non_capim_pos_registry,
    ROUND(100 * AVG(IFF(saas_has_non_capim_remote_tx_anchor_month, 1, 0)), 2) AS pct_has_non_capim_remote_tx,
    ROUND(100 * AVG(IFF(saas_has_multi_pos_source_anchor_month, 1, 0)), 2) AS pct_has_multi_pos_source_remote,
    APPROX_PERCENTILE(saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx
  FROM derived
  WHERE tag_not_in_month_by_settlement
  GROUP BY 1,2,3,4
),

agg_tag_only_outside_due AS (
  SELECT
    'tag_only_outside_due'::TEXT AS section,
    anchor_month,
    'due_date'::TEXT AS axis,
    bucket_last_due_any AS bucket,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * AVG(IFF(saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(saas_has_non_capim_pos_registry_active, 1, 0)), 2) AS pct_has_non_capim_pos_registry,
    ROUND(100 * AVG(IFF(saas_has_non_capim_remote_tx_anchor_month, 1, 0)), 2) AS pct_has_non_capim_remote_tx,
    ROUND(100 * AVG(IFF(saas_has_multi_pos_source_anchor_month, 1, 0)), 2) AS pct_has_multi_pos_source_remote,
    APPROX_PERCENTILE(saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import,
    APPROX_PERCENTILE(payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx
  FROM derived
  WHERE tag_not_in_month_by_due
  GROUP BY 1,2,3,4
),

/* ----------------------------- drilldown (top 20 por bucket) -------------- */
drilldown AS (
  SELECT
    'drilldown_tag_only_outside_settlement'::TEXT AS section,
    d.anchor_month,
    d.bucket_last_settlement_any AS bucket,
    d.clinic_id,
    d.payfac_tx_cnt_anchor_month,
    d.payfac_amount_sum_anchor_month,
    d.saas_alive_anchor_month,
    d.saas_appointments_cnt_anchor_month,
    d.saas_patients_created_non_import_cnt_anchor_month,
    d.pos_registry_active_cnt,
    d.pos_registry_active_cnt_non_capim,
    d.saas_remote_tx_cnt_anchor_month,
    d.saas_remote_distinct_pos_sources_anchor_month,
    d.saas_remote_tx_cnt_non_capim_source_anchor_month,
    d.tag_rows_total,
    d.tag_rows_total_amount_gt0,
    d.tag_last_settlement_date_any,
    d.tag_last_due_date_any
  FROM derived d
  WHERE d.tag_not_in_month_by_settlement
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY d.bucket_last_settlement_any
    ORDER BY d.payfac_tx_cnt_anchor_month DESC, d.payfac_amount_sum_anchor_month DESC, d.clinic_id ASC
  ) <= 20
),

out AS (
  SELECT * FROM agg_template
  UNION ALL
  SELECT * FROM agg_tag_ever_settlement
  UNION ALL
  SELECT * FROM agg_tag_ever_due
  UNION ALL
  SELECT * FROM agg_tag_only_outside_settlement
  UNION ALL
  SELECT * FROM agg_tag_only_outside_due
)

SELECT
  section,
  anchor_month,
  axis,
  bucket,
  clinics,
  pct_saas_alive,
  pct_has_non_capim_pos_registry,
  pct_has_non_capim_remote_tx,
  pct_has_multi_pos_source_remote,
  p50_appointments,
  p50_patients_non_import,
  p50_payfac_tx,
  NULL::NUMBER AS clinic_id,
  NULL::NUMBER AS payfac_tx_cnt_anchor_month,
  NULL::NUMBER AS payfac_amount_sum_anchor_month,
  NULL::BOOLEAN AS saas_alive_anchor_month,
  NULL::NUMBER AS saas_appointments_cnt_anchor_month,
  NULL::NUMBER AS saas_patients_created_non_import_cnt_anchor_month,
  NULL::NUMBER AS pos_registry_active_cnt,
  NULL::NUMBER AS pos_registry_active_cnt_non_capim,
  NULL::NUMBER AS saas_remote_tx_cnt_anchor_month,
  NULL::NUMBER AS saas_remote_distinct_pos_sources_anchor_month,
  NULL::NUMBER AS saas_remote_tx_cnt_non_capim_source_anchor_month,
  NULL::NUMBER AS tag_rows_total,
  NULL::NUMBER AS tag_rows_total_amount_gt0,
  NULL::DATE AS tag_last_settlement_date_any,
  NULL::DATE AS tag_last_due_date_any
FROM out

UNION ALL

SELECT
  section,
  anchor_month,
  'settlement_date'::TEXT AS axis,
  bucket,
  NULL::NUMBER AS clinics,
  NULL::FLOAT AS pct_saas_alive,
  NULL::FLOAT AS pct_has_non_capim_pos_registry,
  NULL::FLOAT AS pct_has_non_capim_remote_tx,
  NULL::FLOAT AS pct_has_multi_pos_source_remote,
  NULL::FLOAT AS p50_appointments,
  NULL::FLOAT AS p50_patients_non_import,
  NULL::FLOAT AS p50_payfac_tx,
  clinic_id,
  payfac_tx_cnt_anchor_month,
  payfac_amount_sum_anchor_month,
  saas_alive_anchor_month,
  saas_appointments_cnt_anchor_month,
  saas_patients_created_non_import_cnt_anchor_month,
  pos_registry_active_cnt,
  pos_registry_active_cnt_non_capim,
  saas_remote_tx_cnt_anchor_month,
  saas_remote_distinct_pos_sources_anchor_month,
  saas_remote_tx_cnt_non_capim_source_anchor_month,
  tag_rows_total,
  tag_rows_total_amount_gt0,
  tag_last_settlement_date_any,
  tag_last_due_date_any
FROM drilldown

ORDER BY
  section,
  axis,
  bucket,
  clinics DESC NULLS LAST,
  clinic_id;

-- END_EDA_TAG_BUCKETS_CROSS_SAAS_OPERATIONAL_V1

/* ========================================================================== */
/* ===== Buckets × anticipation_type × SaaS (operacional) — v1 =============== */
/* ========================================================================== */
-- BEGIN_EDA_TAG_BUCKETS_BY_ANTICIPATION_CROSS_SAAS_OPERATIONAL_V1
/*
Objetivo:
  - Para o mês ancorado (parcial; CURRENT_DATE + LAST_DAY), universo Payfac-ativo (processed),
    quebrar por `anticipation_type` (CAPIM_ANALYTICS.CAPIM_POS) e buckets TAG:
      - subgrupo A: tag_only_outside_settlement (sem settled no mês; TAG ever)
      - subgrupo B: tag_only_outside_due (sem due no mês; TAG ever)
  - Cruzar com sinais SaaS (operacional + POS) como no bloco anterior.
*/

WITH params AS (
  SELECT
    DATE_TRUNC('month', CURRENT_DATE())::DATE AS anchor_month,
    LAST_DAY(CURRENT_DATE())::DATE AS anchor_month_end
),

/* Payfac (mês) */
payfac_dedup AS (
  SELECT
    p.payfac_transaction_id,
    p.clinic_id,
    p.payfac_transaction_created_at,
    p.payfac_transaction_date,
    p.transaction_amount,
    p.installments,
    p.status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS p
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY p.payfac_transaction_id
    ORDER BY p.payfac_transaction_created_at DESC
  ) = 1
),
payfac_active_anchor_month AS (
  SELECT
    p.clinic_id,
    COUNT(*)::NUMBER AS payfac_tx_cnt_anchor_month,
    SUM(p.transaction_amount)::NUMBER AS payfac_amount_sum_anchor_month
  FROM payfac_dedup p
  CROSS JOIN params par
  WHERE p.clinic_id IS NOT NULL
    AND p.payfac_transaction_date IS NOT NULL
    AND p.status = 'processed'
    AND DATE_TRUNC('month', p.payfac_transaction_date)::DATE = par.anchor_month
  GROUP BY 1
),

/* TAG ever */
tag_ever_source_any AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS
  WHERE clinic_id IS NOT NULL
),

/* TAG snapshot metrics */
tag_restricted_metrics AS (
  SELECT
    t.clinic_id,
    MAX(IFF(t.status = 'settled'
            AND t.settlement_date IS NOT NULL
            AND DATE_TRUNC('month', t.settlement_date)::DATE = (SELECT anchor_month FROM params),
            1, 0))::NUMBER AS tag_has_settled_in_anchor_month_any,
    MAX(IFF(t.due_date IS NOT NULL
            AND DATE_TRUNC('month', t.due_date)::DATE = (SELECT anchor_month FROM params),
            1, 0))::NUMBER AS tag_has_due_in_anchor_month_any,
    MAX(IFF(t.status = 'settled', t.settlement_date, NULL))::DATE AS tag_last_settlement_date_any,
    MAX(t.due_date)::DATE AS tag_last_due_date_any
  FROM CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS t
  WHERE t.clinic_id IS NOT NULL
  GROUP BY 1
),

/* CAPIM_POS: anticipation_type */
capim_pos_by_clinic AS (
  SELECT
    clinic_id,
    CASE
      WHEN COUNT(DISTINCT anticipation_type) = 0 THEN '<null>'::TEXT
      WHEN COUNT(DISTINCT anticipation_type) = 1 THEN COALESCE(MIN(anticipation_type)::TEXT, '<null>'::TEXT)
      ELSE 'multiple'::TEXT
    END AS anticipation_type
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),

/* SaaS operacional */
time_slots_month AS (
  SELECT
    t.clinic_id,
    COUNT_IF(t.event_kind = 'appointment')::NUMBER AS saas_appointments_cnt_anchor_month
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
  JOIN payfac_active_anchor_month p
    ON p.clinic_id = t.clinic_id
  CROSS JOIN params par
  WHERE t.clinic_id IS NOT NULL
    AND t.start_date IS NOT NULL
    AND DATE_TRUNC('month', DATEADD('hour', -3, t.start_date))::DATE = par.anchor_month
  GROUP BY 1
),
patients_month AS (
  SELECT
    p.clinic_id,
    COUNT_IF(p.creation_source <> 'csv_upload' OR p.creation_source IS NULL)::NUMBER AS saas_patients_created_non_import_cnt_anchor_month
  FROM CAPIM_DATA.DASH_PRODUCTION.PATIENTS p
  JOIN payfac_active_anchor_month u
    ON u.clinic_id = p.clinic_id
  CROSS JOIN params par
  WHERE p.clinic_id IS NOT NULL
    AND p.created_at IS NOT NULL
    AND DATE_TRUNC('month', DATEADD('hour', -3, p.created_at))::DATE = par.anchor_month
  GROUP BY 1
),

/* SaaS POS signals */
pos_registry AS (
  SELECT
    pos.clinic_id,
    COUNT_IF(pos.discarded_at IS NULL AND pos.source <> 'capim')::NUMBER AS pos_registry_active_cnt_non_capim
  FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
  JOIN payfac_active_anchor_month p
    ON p.clinic_id = pos.clinic_id
  WHERE pos.clinic_id IS NOT NULL
  GROUP BY 1
),
remote_tx_month AS (
  SELECT
    r.clinic_id,
    COUNT_IF(pos.source <> 'capim')::NUMBER AS saas_remote_tx_cnt_non_capim_source_anchor_month
  FROM CAPIM_DATA.DASH_PRODUCTION.REMOTE_TRANSACTIONS r
  JOIN payfac_active_anchor_month p
    ON p.clinic_id = r.clinic_id
  LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
    ON pos.id = r.point_of_sale_id
  CROSS JOIN params par
  WHERE r.clinic_id IS NOT NULL
    AND r.created_at IS NOT NULL
    AND DATE_TRUNC('month', DATEADD('hour', -3, r.created_at))::DATE = par.anchor_month
    AND r.status = 'approved'
    AND r.point_of_sale_id IS NOT NULL
  GROUP BY 1
),

base AS (
  SELECT
    p.clinic_id,
    p.payfac_tx_cnt_anchor_month,
    IFF(te.clinic_id IS NOT NULL, TRUE, FALSE) AS tag_has_ever_source_any,
    tm.tag_has_settled_in_anchor_month_any,
    tm.tag_has_due_in_anchor_month_any,
    tm.tag_last_settlement_date_any,
    tm.tag_last_due_date_any,
    COALESCE(cp.anticipation_type, '<null>') AS anticipation_type,
    COALESCE(ts.saas_appointments_cnt_anchor_month, 0) AS saas_appointments_cnt_anchor_month,
    COALESCE(pa.saas_patients_created_non_import_cnt_anchor_month, 0) AS saas_patients_created_non_import_cnt_anchor_month,
    COALESCE(pr.pos_registry_active_cnt_non_capim, 0) AS pos_registry_active_cnt_non_capim,
    COALESCE(rt.saas_remote_tx_cnt_non_capim_source_anchor_month, 0) AS saas_remote_tx_cnt_non_capim_source_anchor_month
  FROM payfac_active_anchor_month p
  LEFT JOIN tag_ever_source_any te
    ON te.clinic_id = p.clinic_id
  LEFT JOIN tag_restricted_metrics tm
    ON tm.clinic_id = p.clinic_id
  LEFT JOIN capim_pos_by_clinic cp
    ON cp.clinic_id = p.clinic_id
  LEFT JOIN time_slots_month ts
    ON ts.clinic_id = p.clinic_id
  LEFT JOIN patients_month pa
    ON pa.clinic_id = p.clinic_id
  LEFT JOIN pos_registry pr
    ON pr.clinic_id = p.clinic_id
  LEFT JOIN remote_tx_month rt
    ON rt.clinic_id = p.clinic_id
),

derived AS (
  SELECT
    b.*,
    IFF(b.saas_appointments_cnt_anchor_month > 0 OR b.saas_patients_created_non_import_cnt_anchor_month > 0, TRUE, FALSE) AS saas_alive_anchor_month,
    IFF(b.pos_registry_active_cnt_non_capim > 0, TRUE, FALSE) AS saas_has_non_capim_pos_registry_active,
    IFF(b.saas_remote_tx_cnt_non_capim_source_anchor_month > 0, TRUE, FALSE) AS saas_has_non_capim_remote_tx_anchor_month,

    CASE
      WHEN b.tag_last_settlement_date_any IS NULL THEN 'sem data'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) < 0 THEN '<0m (futuro)'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 0 AND 1 THEN '0-1m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 2 AND 3 THEN '2-3m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 4 AND 6 THEN '4-6m'
      WHEN DATEDIFF('month', b.tag_last_settlement_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 7 AND 12 THEN '7-12m'
      ELSE '13m+'
    END AS bucket_last_settlement_any,

    CASE
      WHEN b.tag_last_due_date_any IS NULL THEN 'sem data'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) < 0 THEN '<0m (futuro)'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 0 AND 1 THEN '0-1m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 2 AND 3 THEN '2-3m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 4 AND 6 THEN '4-6m'
      WHEN DATEDIFF('month', b.tag_last_due_date_any, (SELECT anchor_month_end FROM params)) BETWEEN 7 AND 12 THEN '7-12m'
      ELSE '13m+'
    END AS bucket_last_due_any,

    IFF(b.tag_has_ever_source_any AND COALESCE(b.tag_has_settled_in_anchor_month_any, 0) = 0, TRUE, FALSE) AS tag_not_in_month_by_settlement,
    IFF(b.tag_has_ever_source_any AND COALESCE(b.tag_has_due_in_anchor_month_any, 0) = 0, TRUE, FALSE) AS tag_not_in_month_by_due
  FROM base b
),

agg_settlement AS (
  SELECT
    'tag_only_outside_settlement'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    'settlement_date'::TEXT AS axis,
    bucket_last_settlement_any AS bucket,
    anticipation_type,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * AVG(IFF(saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(saas_has_non_capim_pos_registry_active, 1, 0)), 2) AS pct_has_non_capim_pos_registry,
    ROUND(100 * AVG(IFF(saas_has_non_capim_remote_tx_anchor_month, 1, 0)), 2) AS pct_has_non_capim_remote_tx,
    APPROX_PERCENTILE(payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import
  FROM derived
  WHERE tag_not_in_month_by_settlement
  GROUP BY 1,2,3,4,5
),

agg_due AS (
  SELECT
    'tag_only_outside_due'::TEXT AS section,
    (SELECT anchor_month FROM params) AS anchor_month,
    'due_date'::TEXT AS axis,
    bucket_last_due_any AS bucket,
    anticipation_type,
    COUNT(*)::NUMBER AS clinics,
    ROUND(100 * AVG(IFF(saas_alive_anchor_month, 1, 0)), 2) AS pct_saas_alive,
    ROUND(100 * AVG(IFF(saas_has_non_capim_pos_registry_active, 1, 0)), 2) AS pct_has_non_capim_pos_registry,
    ROUND(100 * AVG(IFF(saas_has_non_capim_remote_tx_anchor_month, 1, 0)), 2) AS pct_has_non_capim_remote_tx,
    APPROX_PERCENTILE(payfac_tx_cnt_anchor_month, 0.50) AS p50_payfac_tx,
    APPROX_PERCENTILE(saas_appointments_cnt_anchor_month, 0.50) AS p50_appointments,
    APPROX_PERCENTILE(saas_patients_created_non_import_cnt_anchor_month, 0.50) AS p50_patients_non_import
  FROM derived
  WHERE tag_not_in_month_by_due
  GROUP BY 1,2,3,4,5
)

SELECT * FROM agg_settlement
UNION ALL
SELECT * FROM agg_due
ORDER BY section, axis, bucket, anticipation_type;

-- END_EDA_TAG_BUCKETS_BY_ANTICIPATION_CROSS_SAAS_OPERATIONAL_V1

/* ========================================================================== */
/* ===== Buckets TAG ever × SaaS + SAFRAS + assinatura + FINREG POS — v1 ===== */
/* ========================================================================== */
/*
PROMOVIDO (2026-01):
  - queries/studies/tag_payfac_pos/04__tag_buckets_class_map_anchor_month_v1.sql
  - queries/studies/tag_payfac_pos/05__tag_buckets_drilldown_anchor_month_v1.sql
*/

/* ========================================================================== */
/* ===== Capininha — Passo 1 (v1): âncoras por clínica (BI-friendly) ========= */
/* ========================================================================== */
-- BEGIN_EDA_CAPININHA_STEP1_ANCHORS_V1
/*
Objetivo:
  Derivar âncoras úteis para painel/monitoramento (1 linha por clínica):
    - vínculo snapshot (CLINICS.has_capim_pos)
    - pedido POS order (CLINICS.first_pos_order_created_at)
    - “pedido credenciamento POS” (proxy v1): MIN(SOURCE_FINANCE_ACCREDITATIONS.finance_accreditation_created_at) com is_pos_accreditation=TRUE
    - “pedido credenciamento (fluxo único)” (geral): MIN(CLINIC_ACCREDITATIONS.accreditation_requested_at)
    - primeira / última transação Capininha: MIN/MAX(PAYFAC_TRANSACTIONS.payfac_transaction_date) com status='processed' (dedupe por payfac_transaction_id)

Nota importante (evidence-based):
  - `IS_POS_ACCREDITATION` existe em SOURCE_STAGING.SOURCE_FINANCE_ACCREDITATIONS.
  - `ACCREDITATION_REQUESTED_AT` existe em CAPIM_ANALYTICS.CLINIC_ACCREDITATIONS.
  - Eles não estão na mesma tabela, então o “pedido credenciamento POS” acima é um proxy v1 via `FINANCE_ACCREDITATION_CREATED_AT`.
    Mantemos também `MIN(ACCREDITATION_REQUESTED_AT)` como âncora do fluxo único para calibração.
*/

WITH params AS (
  SELECT
    CURRENT_DATE()::DATE AS asof_date
),

clinics AS (
  SELECT
    clinic_id,
    COALESCE(has_capim_pos, FALSE) AS has_capim_pos,
    first_pos_order_created_at,
    has_partnership_pos,
    partnership_pos_acquired_at
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
  WHERE clinic_id IS NOT NULL
),

/* Payfac (Capininha-only) — dedupe + recortes */
payfac_dedup AS (
  SELECT
    payfac_transaction_id,
    clinic_id,
    payfac_transaction_created_at,
    payfac_transaction_date,
    transaction_amount,
    status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY payfac_transaction_id
    ORDER BY payfac_transaction_created_at DESC
  ) = 1
),
payfac_by_clinic AS (
  SELECT
    clinic_id,
    MIN(IFF(status = 'processed', payfac_transaction_date, NULL)) AS first_payfac_tx_date_processed,
    MAX(IFF(status = 'processed', payfac_transaction_date, NULL)) AS last_payfac_tx_date_processed,
    MIN(IFF(status = 'processed', payfac_transaction_created_at, NULL)) AS first_payfac_tx_created_at_processed,
    MAX(IFF(status = 'processed', payfac_transaction_created_at, NULL)) AS last_payfac_tx_created_at_processed
  FROM payfac_dedup
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),

/* Credenciamento (fluxo único) — tabela analítica */
clinic_accreditations_by_clinic AS (
  SELECT
    clinic_id,
    MIN(accreditation_requested_at) AS first_accreditation_requested_at_any,
    MIN(accreditation_approved_at) AS first_accreditation_approved_at_any
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINIC_ACCREDITATIONS
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),

/* Credenciamento POS (proxy v1) — staging com flag is_pos_accreditation */
finance_accreditations_pos_by_clinic AS (
  SELECT
    clinic_id,
    MIN(IFF(is_pos_accreditation = TRUE, finance_accreditation_created_at, NULL)) AS first_pos_finance_accreditation_created_at,
    MIN(IFF(is_pos_accreditation = TRUE, terms_of_use_accepted_at, NULL)) AS first_pos_terms_of_use_accepted_at
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_FINANCE_ACCREDITATIONS
  WHERE clinic_id IS NOT NULL
  GROUP BY 1
),

anchors AS (
  SELECT
    c.clinic_id,
    c.has_capim_pos,
    c.first_pos_order_created_at,
    /* manter como opcional (sem semântica documentada ainda) */
    c.has_partnership_pos,
    c.partnership_pos_acquired_at,

    /* credenciamento */
    fa.first_pos_finance_accreditation_created_at AS pos_accreditation_requested_at_v1,
    fa.first_pos_terms_of_use_accepted_at AS pos_terms_of_use_accepted_at_v1,
    ca.first_accreditation_requested_at_any AS accreditation_requested_at_any,
    ca.first_accreditation_approved_at_any AS accreditation_approved_at_any,

    /* transação */
    p.first_payfac_tx_date_processed,
    p.last_payfac_tx_date_processed,
    p.first_payfac_tx_created_at_processed,
    p.last_payfac_tx_created_at_processed
  FROM clinics c
  LEFT JOIN finance_accreditations_pos_by_clinic fa
    ON fa.clinic_id = c.clinic_id
  LEFT JOIN clinic_accreditations_by_clinic ca
    ON ca.clinic_id = c.clinic_id
  LEFT JOIN payfac_by_clinic p
    ON p.clinic_id = c.clinic_id
),

coverage AS (
  SELECT
    'coverage' AS section,
    COUNT(*)::NUMBER AS n_clinics,
    COUNT_IF(has_capim_pos)::NUMBER AS n_has_capim_pos_true,
    COUNT_IF(first_pos_order_created_at IS NOT NULL)::NUMBER AS n_first_pos_order_created_at_not_null,
    COUNT_IF(pos_accreditation_requested_at_v1 IS NOT NULL)::NUMBER AS n_pos_accreditation_requested_at_v1_not_null,
    COUNT_IF(accreditation_requested_at_any IS NOT NULL)::NUMBER AS n_accreditation_requested_at_any_not_null,
    COUNT_IF(first_payfac_tx_date_processed IS NOT NULL)::NUMBER AS n_first_payfac_tx_date_processed_not_null,
    COUNT_IF(last_payfac_tx_date_processed IS NOT NULL)::NUMBER AS n_last_payfac_tx_date_processed_not_null,
    COUNT_IF(first_payfac_tx_date_processed IS NOT NULL AND has_capim_pos = FALSE)::NUMBER AS n_payfac_active_but_has_capim_pos_false,
    COUNT_IF(has_capim_pos = TRUE AND first_payfac_tx_date_processed IS NULL)::NUMBER AS n_has_capim_pos_true_but_no_payfac_ever
  FROM anchors
),
sample AS (
  SELECT
    'sample' AS section,
    *
  FROM anchors
  WHERE first_payfac_tx_date_processed IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (ORDER BY last_payfac_tx_date_processed DESC) <= 25
)

SELECT * FROM coverage
UNION ALL
SELECT
  section,
  NULL::NUMBER AS n_clinics,
  NULL::NUMBER AS n_has_capim_pos_true,
  NULL::NUMBER AS n_first_pos_order_created_at_not_null,
  NULL::NUMBER AS n_pos_accreditation_requested_at_v1_not_null,
  NULL::NUMBER AS n_accreditation_requested_at_any_not_null,
  NULL::NUMBER AS n_first_payfac_tx_date_processed_not_null,
  NULL::NUMBER AS n_last_payfac_tx_date_processed_not_null,
  NULL::NUMBER AS n_payfac_active_but_has_capim_pos_false,
  NULL::NUMBER AS n_has_capim_pos_true_but_no_payfac_ever
FROM sample
ORDER BY section;

-- END_EDA_CAPININHA_STEP1_ANCHORS_V1

/* ========================================================================== */
/* ===== Capininha × TAG — Coverage gap (v1): ativas sem TAG ================= */
/* ========================================================================== */
-- BEGIN_EDA_CAPININHA_TAG_COVERAGE_GAP_V1
/*
Objetivo:
  Dataset BI-friendly (1 linha por clínica) para montar painéis no Metabase,
  focado no gap: clínicas com Capininha ativa (Payfac) mas sem agenda TAG.

Definições v1 (recência rolling; evita “mês corrente” parcial):
  - Capininha ativa em Nd (N=7/15/30): existe Payfac transaction `status='processed'`
    com `payfac_transaction_date` no intervalo [CURRENT_DATE-(N-1), CURRENT_DATE].
  - TAG disponível (histórico): clínica aparece em `SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS` (qualquer linha).
  - TAG disponível (snapshot): clínica aparece em `RESTRICTED.TAG_RECEIVABLES_AGENDAS` (fatia mais recente).
  - “Sem dados TAG” (v1): NÃO aparece no histórico (mais forte) ou NÃO aparece no snapshot (mais fraco).

Saída:
  - flags `is_payfac_active_{7,15,30}d`
  - flags `has_tag_history`, `has_tag_snapshot`
  - datas âncora Payfac (first/last processed)
  - flags “gap” prontas para filtros no Metabase
*/

WITH params AS (
  SELECT
    CURRENT_DATE()::DATE AS asof_date,
    7::NUMBER AS win_7d,
    15::NUMBER AS win_15d,
    30::NUMBER AS win_30d
),

/* Payfac (Capininha-only) — dedupe */
payfac_dedup AS (
  SELECT
    payfac_transaction_id,
    clinic_id,
    payfac_transaction_created_at,
    payfac_transaction_date,
    transaction_amount,
    status
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY payfac_transaction_id
    ORDER BY payfac_transaction_created_at DESC
  ) = 1
),
payfac_processed AS (
  SELECT
    clinic_id,
    payfac_transaction_date,
    payfac_transaction_created_at,
    transaction_amount
  FROM payfac_dedup
  WHERE status = 'processed'
    AND clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
),
payfac_by_clinic AS (
  SELECT
    clinic_id,
    MIN(payfac_transaction_date) AS first_payfac_tx_date_processed,
    MAX(payfac_transaction_date) AS last_payfac_tx_date_processed,
    MIN(payfac_transaction_created_at) AS first_payfac_tx_created_at_processed,
    MAX(payfac_transaction_created_at) AS last_payfac_tx_created_at_processed,
    COUNT(*)::NUMBER AS payfac_tx_processed_all_time
  FROM payfac_processed
  GROUP BY 1
),
payfac_activity_windows AS (
  SELECT
    pbc.*,
    IFF(
      last_payfac_tx_date_processed >= DATEADD('day', -((SELECT win_7d FROM params) - 1), (SELECT asof_date FROM params)),
      TRUE,
      FALSE
    ) AS is_payfac_active_7d,
    IFF(
      last_payfac_tx_date_processed >= DATEADD('day', -((SELECT win_15d FROM params) - 1), (SELECT asof_date FROM params)),
      TRUE,
      FALSE
    ) AS is_payfac_active_15d,
    IFF(
      last_payfac_tx_date_processed >= DATEADD('day', -((SELECT win_30d FROM params) - 1), (SELECT asof_date FROM params)),
      TRUE,
      FALSE
    ) AS is_payfac_active_30d
  FROM payfac_by_clinic pbc
),

/* CLINICS snapshot (vínculo) */
clinics AS (
  SELECT
    clinic_id,
    COALESCE(has_capim_pos, FALSE) AS has_capim_pos,
    first_pos_order_created_at
  FROM CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
  WHERE clinic_id IS NOT NULL
),

/* TAG coverage */
tag_history_clinics AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS
  WHERE clinic_id IS NOT NULL
),
tag_snapshot_clinics AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS
  WHERE clinic_id IS NOT NULL
),

dataset AS (
  SELECT
    c.clinic_id,
    c.has_capim_pos,
    c.first_pos_order_created_at,

    /* Payfac anchors */
    p.first_payfac_tx_date_processed,
    p.last_payfac_tx_date_processed,
    p.first_payfac_tx_created_at_processed,
    p.last_payfac_tx_created_at_processed,
    p.payfac_tx_processed_all_time,

    /* Payfac activity windows */
    COALESCE(p.is_payfac_active_7d, FALSE) AS is_payfac_active_7d,
    COALESCE(p.is_payfac_active_15d, FALSE) AS is_payfac_active_15d,
    COALESCE(p.is_payfac_active_30d, FALSE) AS is_payfac_active_30d,

    /* TAG presence */
    IFF(th.clinic_id IS NOT NULL, TRUE, FALSE) AS has_tag_history,
    IFF(ts.clinic_id IS NOT NULL, TRUE, FALSE) AS has_tag_snapshot,

    /* Gaps (prontos para filtros) */
    IFF(COALESCE(p.is_payfac_active_30d, FALSE) = TRUE AND th.clinic_id IS NULL, TRUE, FALSE) AS gap_active30d_no_tag_history,
    IFF(COALESCE(p.is_payfac_active_30d, FALSE) = TRUE AND ts.clinic_id IS NULL, TRUE, FALSE) AS gap_active30d_no_tag_snapshot,
    IFF(COALESCE(p.is_payfac_active_15d, FALSE) = TRUE AND th.clinic_id IS NULL, TRUE, FALSE) AS gap_active15d_no_tag_history,
    IFF(COALESCE(p.is_payfac_active_7d, FALSE) = TRUE AND th.clinic_id IS NULL, TRUE, FALSE) AS gap_active7d_no_tag_history
  FROM clinics c
  LEFT JOIN payfac_activity_windows p
    ON p.clinic_id = c.clinic_id
  LEFT JOIN tag_history_clinics th
    ON th.clinic_id = c.clinic_id
  LEFT JOIN tag_snapshot_clinics ts
    ON ts.clinic_id = c.clinic_id
)

SELECT *
FROM dataset
/* universo recomendado para painel: clínicas com vínculo OU com atividade (para capturar inconsistências) */
WHERE has_capim_pos = TRUE
   OR payfac_tx_processed_all_time IS NOT NULL
;

-- END_EDA_CAPININHA_TAG_COVERAGE_GAP_V1


/* ========================================================================== */
/* ===== TAG: settlement_date vs due_date (lag) — microinvestigação ========= */
/* ========================================================================== */
-- BEGIN_EDA_TAG_SETTLED_LAG_DUE_DATE_V1
/* Objetivo:
   - Testar a hipótese: existe massa relevante em que `due_date` (vencimento) é bem antigo
     mas `settlement_date` (liquidação) ocorre muito depois?
   - Em particular: existe evidência de `due_date` "distant" liquidado "recentemente"?

   Notas:
   - Restrição para `status='settled'` (confirmado) e cálculo do lag:
       lag_days = settlement_date - due_date
   - Lags negativos são compatíveis com antecipação (liquidação antes do vencimento).
   - Evita datas sentinela (filtra due_date >= 2018-01-01).
*/

WITH sources AS (
  SELECT
    'restricted'::TEXT AS src,
    t.clinic_id,
    t.payment_scheme,
    t.debtor,
    t.is_capim_pos,
    t.amount,
    t.due_date,
    t.settlement_date,
    t.optin_request_timestamp
  FROM CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS t
  WHERE t.status = 'settled'
    AND t.clinic_id IS NOT NULL
    AND t.due_date IS NOT NULL
    AND t.settlement_date IS NOT NULL
    AND t.due_date >= '2018-01-01'::DATE

  UNION ALL

  SELECT
    'source_staging'::TEXT AS src,
    t.clinic_id,
    t.payment_scheme,
    t.debtor,
    t.is_capim_pos,
    t.amount,
    t.due_date,
    t.settlement_date,
    t.optin_request_timestamp
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS t
  WHERE t.status = 'settled'
    AND t.clinic_id IS NOT NULL
    AND t.due_date IS NOT NULL
    AND t.settlement_date IS NOT NULL
    AND t.due_date >= '2018-01-01'::DATE
),
dedup AS (
  SELECT DISTINCT * FROM sources
),
lagged AS (
  SELECT
    s.*,
    DATEDIFF('day', s.due_date, s.settlement_date)::NUMBER AS lag_days
  FROM dedup s
),

summary AS (
  SELECT
    'summary'::TEXT AS section,
    src,
    NULL::TEXT AS bucket,
    COUNT(*)::NUMBER AS rows_cnt,
    COUNT(DISTINCT clinic_id)::NUMBER AS clinics_cnt,
    NULL::FLOAT AS rows_pct,

    APPROX_PERCENTILE(lag_days, 0.50) AS p50_lag_days,
    APPROX_PERCENTILE(lag_days, 0.90) AS p90_lag_days,
    APPROX_PERCENTILE(lag_days, 0.99) AS p99_lag_days,
    MAX(lag_days)::NUMBER AS max_lag_days,

    ROUND(100 * COUNT_IF(lag_days < 0) / NULLIF(COUNT(*),0), 4) AS pct_lag_lt0,
    ROUND(100 * COUNT_IF(lag_days > 30) / NULLIF(COUNT(*),0), 4) AS pct_lag_gt30,
    ROUND(100 * COUNT_IF(lag_days > 90) / NULLIF(COUNT(*),0), 4) AS pct_lag_gt90,
    ROUND(100 * COUNT_IF(lag_days > 180) / NULLIF(COUNT(*),0), 4) AS pct_lag_gt180,

    NULL::DATE AS min_due_date,
    NULL::DATE AS max_settlement_date,

    NULL::NUMBER AS clinic_id,
    NULL::TEXT AS payment_scheme,
    NULL::TEXT AS debtor,
    NULL::BOOLEAN AS is_capim_pos,
    NULL::NUMBER AS amount,
    NULL::DATE AS due_date,
    NULL::DATE AS settlement_date,
    NULL::NUMBER AS lag_days,
    NULL::TIMESTAMP_NTZ AS optin_request_timestamp
  FROM lagged
  GROUP BY 1,2
),

lag_bucket AS (
  SELECT
    'lag_bucket'::TEXT AS section,
    src,
    CASE
      WHEN lag_days < 0 THEN '<0 (antecipação?)'
      WHEN lag_days = 0 THEN '=0'
      WHEN lag_days BETWEEN 1 AND 7 THEN '1-7d'
      WHEN lag_days BETWEEN 8 AND 30 THEN '8-30d'
      WHEN lag_days BETWEEN 31 AND 90 THEN '31-90d'
      WHEN lag_days BETWEEN 91 AND 180 THEN '91-180d'
      WHEN lag_days BETWEEN 181 AND 365 THEN '181-365d'
      ELSE '366d+'
    END AS bucket,
    COUNT(*)::NUMBER AS rows_cnt,
    COUNT(DISTINCT clinic_id)::NUMBER AS clinics_cnt,
    ROUND(100 * COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (PARTITION BY src),0), 4) AS rows_pct,

    NULL::FLOAT AS p50_lag_days,
    NULL::FLOAT AS p90_lag_days,
    NULL::FLOAT AS p99_lag_days,
    NULL::NUMBER AS max_lag_days,

    NULL::FLOAT AS pct_lag_lt0,
    NULL::FLOAT AS pct_lag_gt30,
    NULL::FLOAT AS pct_lag_gt90,
    NULL::FLOAT AS pct_lag_gt180,

    NULL::DATE AS min_due_date,
    NULL::DATE AS max_settlement_date,

    NULL::NUMBER AS clinic_id,
    NULL::TEXT AS payment_scheme,
    NULL::TEXT AS debtor,
    NULL::BOOLEAN AS is_capim_pos,
    NULL::NUMBER AS amount,
    NULL::DATE AS due_date,
    NULL::DATE AS settlement_date,
    NULL::NUMBER AS lag_days,
    NULL::TIMESTAMP_NTZ AS optin_request_timestamp
  FROM lagged
  GROUP BY 1,2,3
),

evidence_due_old_settled_recent AS (
  SELECT
    'evidence_due_old_settled_recent'::TEXT AS section,
    src,
    NULL::TEXT AS bucket,
    COUNT(*)::NUMBER AS rows_cnt,
    COUNT(DISTINCT clinic_id)::NUMBER AS clinics_cnt,
    NULL::FLOAT AS rows_pct,

    NULL::FLOAT AS p50_lag_days,
    NULL::FLOAT AS p90_lag_days,
    NULL::FLOAT AS p99_lag_days,
    MAX(lag_days)::NUMBER AS max_lag_days,

    NULL::FLOAT AS pct_lag_lt0,
    NULL::FLOAT AS pct_lag_gt30,
    NULL::FLOAT AS pct_lag_gt90,
    NULL::FLOAT AS pct_lag_gt180,

    MIN(due_date)::DATE AS min_due_date,
    MAX(settlement_date)::DATE AS max_settlement_date,

    NULL::NUMBER AS clinic_id,
    NULL::TEXT AS payment_scheme,
    NULL::TEXT AS debtor,
    NULL::BOOLEAN AS is_capim_pos,
    NULL::NUMBER AS amount,
    NULL::DATE AS due_date,
    NULL::DATE AS settlement_date,
    NULL::NUMBER AS lag_days,
    NULL::TIMESTAMP_NTZ AS optin_request_timestamp
  FROM lagged
  WHERE due_date <= DATEADD('month', -13, CURRENT_DATE())::DATE
    AND settlement_date >= DATEADD('month', -4, CURRENT_DATE())::DATE
  GROUP BY 1,2
),

examples_extreme_positive_lag AS (
  SELECT
    'examples_extreme_positive_lag'::TEXT AS section,
    src,
    NULL::TEXT AS bucket,
    NULL::NUMBER AS rows_cnt,
    NULL::NUMBER AS clinics_cnt,
    NULL::FLOAT AS rows_pct,

    NULL::FLOAT AS p50_lag_days,
    NULL::FLOAT AS p90_lag_days,
    NULL::FLOAT AS p99_lag_days,
    NULL::NUMBER AS max_lag_days,

    NULL::FLOAT AS pct_lag_lt0,
    NULL::FLOAT AS pct_lag_gt30,
    NULL::FLOAT AS pct_lag_gt90,
    NULL::FLOAT AS pct_lag_gt180,

    NULL::DATE AS min_due_date,
    NULL::DATE AS max_settlement_date,

    clinic_id,
    payment_scheme,
    debtor,
    is_capim_pos,
    amount,
    due_date,
    settlement_date,
    lag_days,
    optin_request_timestamp
  FROM lagged
  WHERE lag_days >= 90
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY src
    ORDER BY lag_days DESC, settlement_date DESC, due_date ASC, clinic_id ASC
  ) <= 50
),

out AS (
  SELECT * FROM summary
  UNION ALL
  SELECT * FROM lag_bucket
  UNION ALL
  SELECT * FROM evidence_due_old_settled_recent
  UNION ALL
  SELECT * FROM examples_extreme_positive_lag
)
SELECT *
FROM out
ORDER BY
  section,
  src,
  rows_cnt DESC NULLS LAST,
  bucket,
  lag_days DESC NULLS LAST,
  settlement_date DESC NULLS LAST
;

-- END_EDA_TAG_SETTLED_LAG_DUE_DATE_V1

