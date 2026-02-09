/*
  CLINIC_DIM_V1

  Objetivo:
    - Expor um “dim” canônico no grão de clínica (1 linha por clinic_id),
      com um subconjunto enxuto de atributos úteis para estratificação e análise BNPL.

  Fonte:
    - CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_MOST_RELEVANT_INFO (Dynamic Table; snapshot)

  Guardrails:
    - Este dim é SNAPSHOT (estado atual). Não interpretar como histórico.
    - Exclui PII de endereço (CEP/logradouro/número/bairro).
*/

CREATE OR REPLACE VIEW CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_DIM_V1 AS
SELECT
  /* ===== chaves ===== */
  mri.clinic_id,

  /* ===== identidade / estrutura (quase-imutável; ainda assim é snapshot na fonte) ===== */
  mri.clinic_name,
  mri.clinic_creation_date,
  mri.is_independent_clinic AS clinic_is_independent_clinic,
  mri.business_segmentation AS clinic_business_segmentation,
  mri.interest_category AS clinic_interest_category,
  mri.clinic_uf,
  mri.clinic_city,
  mri.signup_lead_type AS clinic_signup_lead_type,
  mri.clinic_type,
  mri.management_system_type AS clinic_management_system_type,
  mri.employee_count_description AS clinic_employee_count_description,
  mri.chair_count AS clinic_chair_count,

  /* ===== SaaS (snapshot) ===== */
  mri.is_subscriber AS clinic_is_subscriber,
  mri.was_subscriber AS clinic_was_subscriber,
  IFF(
    COALESCE(mri.was_subscriber, FALSE) = TRUE
    AND COALESCE(mri.is_subscriber, FALSE) = FALSE,
    TRUE,
    FALSE
  ) AS clinic_is_ex_subscriber,
  IFF(
    COALESCE(mri.is_subscriber, FALSE) = TRUE,
    'current_subscriber',
    IFF(COALESCE(mri.was_subscriber, FALSE) = TRUE, 'ex_subscriber', 'never_subscribed')
  )::TEXT AS clinic_saas_bucket,
  mri.current_subscription_plan_type AS clinic_current_subscription_plan_type,
  /* spell atual/mais recente (início) — fonte canônica em CAPIM_ANALYTICS.CLINICS */
  ca.most_recent_subscription_start_date AS clinic_most_recent_subscription_start_date,
  ca.most_recent_subscription_end_date AS clinic_most_recent_subscription_end_date,
  ca.most_recent_subscription_status AS clinic_most_recent_subscription_status,
  ca.most_recent_subscription_current_period_started_at AS clinic_most_recent_subscription_current_period_started_at,
  ca.most_recent_subscription_current_period_ends_at AS clinic_most_recent_subscription_current_period_ends_at,
  ca.is_most_recent_subscription_canceled AS clinic_is_most_recent_subscription_canceled,
  ca.is_most_recent_subscription_canceled_at_the_period_end AS clinic_is_most_recent_subscription_canceled_at_the_period_end,
  ca.subscription_cycle_status AS clinic_subscription_cycle_status,
  ca.first_subscription_start_date AS clinic_first_subscription_start_date,
  ca.first_subscription_end_date AS clinic_first_subscription_end_date,
  ca.is_first_subscription_active AS clinic_is_first_subscription_active,
  ca.is_first_subscription_canceled AS clinic_is_first_subscription_canceled,
  /* cancelamento (snapshot) */
  COALESCE(mri.has_requested_cancellation, ca.has_requested_cancellation) AS clinic_has_requested_cancellation,
  ca.cancellation_requested_on_capim_dash_at AS clinic_cancellation_requested_on_capim_dash_at,
  COALESCE(mri.cancellation_reason_reported_on_capim_dash, ca.cancellation_reason_reported_on_capim_dash) AS clinic_cancellation_reason_reported_on_capim_dash,
  /* MRI não expõe most_recent_subscription_canceled_at; usamos a camada canônica (CLINICS) como fallback */
  IFF(
    ca.is_most_recent_subscription_canceled = TRUE,
    ca.most_recent_subscription_current_period_ends_at,
    NULL
  ) AS clinic_most_recent_subscription_canceled_at,
  COALESCE(mri.most_recent_subscription_cancellation_reason, ca.most_recent_subscription_cancellation_reason) AS clinic_most_recent_subscription_cancellation_reason,
  COALESCE(mri.most_recent_subscription_number, ca.most_recent_subscription_number) AS clinic_most_recent_subscription_number,

  /* ===== BNPL / risco clínica (snapshot) ===== */
  mri.is_bnpl_eligible AS clinic_is_bnpl_eligible,
  mri.clinic_credit_score,
  mri.has_signed_contract AS clinic_has_signed_contract,

  /* ===== engajamento (snapshot) ===== */
  mri.last_bnpl_activity_at AS clinic_last_bnpl_activity_at,

  /* ===== grupos (snapshot) ===== */
  COALESCE(mri.clinic_group_id, ca.clinic_group_id) AS clinic_group_id,
  COALESCE(mri.clinic_group, ca.clinic_group) AS clinic_group,

  /* ===== meta ===== */
  CURRENT_DATE() AS clinic_snapshot_asof_date
FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_MOST_RELEVANT_INFO mri
LEFT JOIN CAPIM_DATA.CAPIM_ANALYTICS.CLINICS ca
  ON ca.clinic_id = mri.clinic_id
;

