/*
  TIME_SLOTS — drift temporal (mix, nulos e qualidade)

  Objetivo:
  - Medir drifts mensais (mix de status/event_kind/created_by)
  - Medir fill-rate (patient_id, user_id, attended, reminder, recorrência)
  - Medir qualidade (datas sentinela, end < start, durações negativas e > 24h)

  Observação:
  - Query single-statement (compatível com runners baseados em pandas.read_sql).
*/

WITH base AS (
  SELECT
    DATE_TRUNC('month', created_at)::DATE AS cohort_month,
    id,
    clinic_id,
    patient_id,
    user_id,
    start_date,
    end_date,
    status,
    all_day,
    created_at,
    updated_at,
    discarded_at,
    event_kind,
    created_by,
    attended,
    should_generate_reminder,
    deal_id,
    self_appointment_link_id,
    recurring_event_id,
    recurrence_metadata,
    DATEDIFF('minute', start_date, end_date) AS duration_minutes
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS
  WHERE created_at IS NOT NULL
),
agg AS (
  SELECT
    cohort_month,
    COUNT(*)::NUMBER AS n_rows,

    /* mix */
    DIV0(COUNT_IF(status = 'confirmed'), COUNT(*)) AS share_status_confirmed,
    DIV0(COUNT_IF(status = 'pending'), COUNT(*)) AS share_status_pending,
    DIV0(COUNT_IF(status = 'canceled'), COUNT(*)) AS share_status_canceled,

    DIV0(COUNT_IF(event_kind = 'appointment'), COUNT(*)) AS share_event_kind_appointment,
    DIV0(COUNT_IF(event_kind = 'birthday'), COUNT(*)) AS share_event_kind_birthday,
    DIV0(COUNT_IF(event_kind = 'blocked'), COUNT(*)) AS share_event_kind_blocked,

    /* creation */
    DIV0(COUNT_IF(created_by = 'dentist'), COUNT(*)) AS share_created_by_dentist,
    DIV0(COUNT_IF(created_by = 'patient'), COUNT(*)) AS share_created_by_patient,
    DIV0(COUNT_IF(created_by = 'artificial_intelligence'), COUNT(*)) AS share_created_by_ai,

    /* fill rate / nulls */
    DIV0(COUNT_IF(patient_id IS NULL), COUNT(*)) AS null_pct_patient_id,
    DIV0(COUNT_IF(user_id IS NULL), COUNT(*)) AS null_pct_user_id,
    DIV0(COUNT_IF(attended IS NULL), COUNT(*)) AS null_pct_attended,
    DIV0(COUNT_IF(should_generate_reminder IS NULL), COUNT(*)) AS null_pct_should_generate_reminder,
    DIV0(COUNT_IF(recurring_event_id IS NULL), COUNT(*)) AS null_pct_recurring_event_id,
    DIV0(COUNT_IF(recurrence_metadata IS NULL), COUNT(*)) AS null_pct_recurrence_metadata,

    /* attended distribution */
    DIV0(COUNT_IF(attended = TRUE), COUNT(*)) AS share_attended_true,
    DIV0(COUNT_IF(attended = FALSE), COUNT(*)) AS share_attended_false,

    /* quality */
    DIV0(COUNT_IF(start_date < '2000-01-01'::TIMESTAMP_NTZ OR start_date > '2100-01-01'::TIMESTAMP_NTZ), COUNT(*)) AS share_invalid_start_date,
    DIV0(COUNT_IF(end_date < '2000-01-01'::TIMESTAMP_NTZ OR end_date > '2100-01-01'::TIMESTAMP_NTZ), COUNT(*)) AS share_invalid_end_date,
    DIV0(COUNT_IF(end_date < start_date), COUNT(*)) AS share_end_before_start,
    DIV0(COUNT_IF(duration_minutes < 0), COUNT(*)) AS share_duration_negative,
    DIV0(COUNT_IF(duration_minutes > 24*60), COUNT(*)) AS share_duration_gt_24h
  FROM base
  GROUP BY 1
)
SELECT
  cohort_month,
  n_rows,
  share_status_confirmed,
  share_status_pending,
  share_status_canceled,
  share_event_kind_appointment,
  share_event_kind_birthday,
  share_event_kind_blocked,
  share_created_by_dentist,
  share_created_by_patient,
  share_created_by_ai,
  null_pct_patient_id,
  null_pct_user_id,
  null_pct_attended,
  null_pct_should_generate_reminder,
  null_pct_recurring_event_id,
  null_pct_recurrence_metadata,
  share_attended_true,
  share_attended_false,
  share_invalid_start_date,
  share_invalid_end_date,
  share_end_before_start,
  share_duration_negative,
  share_duration_gt_24h
FROM agg
ORDER BY cohort_month;

