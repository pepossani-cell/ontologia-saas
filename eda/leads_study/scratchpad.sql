-- Scratchpad da EDA: leads_study
--
-- Regra de conduta:
-- - Ao atuar nesta EDA, use ESTE scratchpad (e não `queries/audit/scratchpad.sql`).
-- - Este arquivo é transitório. Antes de commitar, migre o que estabilizar para:
--   - `queries/audit/leads_study/...` (sanidade, invariantes, drift)
--   - `queries/studies/leads_study/...` (análises reexecutáveis)
--   - `docs/reference/...` (semântica/contratos)
--
-- Convenção de blocos (runner):
--   python -m src.cli.run_scratchpad_block --scratchpad eda/leads_study/scratchpad.sql --block <NOME>
--
-- Formato:
--   -- BEGIN_<NOME_DO_BLOCO>
--   <SQL>
--   -- END_<NOME_DO_BLOCO>
--
-- Blocos atuais (migrados do scratchpad global histórico):
-- - `BEGIN_EDA_LEADS_STUDY_V1`
-- - `BEGIN_EDA_LEADS_STUDY_V2_PATIENT_CREATED_TO_APPOINTMENT`
-- - `BEGIN_EDA_LEADS_STUDY_V2_BREAKDOWN_BY_CREATION_CHANNEL`
-- - `BEGIN_EDA_LEADS_STUDY_V3_ORGANIC_ONLY_PATIENTS_TO_APPOINTMENT`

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

