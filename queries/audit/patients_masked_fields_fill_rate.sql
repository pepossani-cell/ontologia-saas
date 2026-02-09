/*
  PATIENTS — preenchimento (definição operacional) de campos potencialmente mascarados

  Definição operacional (por enquanto):
  - "preenchido" == valor não-nulo e diferente de vazio após TRIM:
      is_filled := (col IS NOT NULL AND TRIM(col) <> '')

  Observação:
  - Esta métrica mede preenchimento do campo na tabela (mesmo que seja máscara/placeholder).
  - Não garante que exista um CPF/email/telefone "real" por trás.

  Output:
  - 1 linha com contagens e shares para campos relevantes de contato/PII.
*/

WITH base AS (
  SELECT
    cpf,
    contact_cpf,
    email,
    phone,
    local_phone,
    notifications_phone,
    contact_phone,
    identity_document,
    external_signer_id
  FROM CAPIM_DATA.DASH_PRODUCTION.PATIENTS
),
agg AS (
  SELECT
    COUNT(*)::NUMBER AS n_rows,

    /* CPF (patient) */
    COUNT_IF(cpf IS NULL)::NUMBER AS cpf_null_cnt,
    COUNT_IF(cpf IS NOT NULL AND TRIM(cpf) = '')::NUMBER AS cpf_empty_cnt,
    COUNT_IF(cpf IS NOT NULL AND TRIM(cpf) <> '')::NUMBER AS cpf_filled_cnt,
    DIV0(COUNT_IF(cpf IS NOT NULL AND TRIM(cpf) <> ''), COUNT(*)) AS cpf_filled_share,
    COUNT_IF(TRIM(cpf) = '*****')::NUMBER AS cpf_placeholder_stars_cnt,
    DIV0(COUNT_IF(TRIM(cpf) = '*****'), COUNT(*)) AS cpf_placeholder_stars_share,

    /* CPF (contact) */
    COUNT_IF(contact_cpf IS NULL)::NUMBER AS contact_cpf_null_cnt,
    COUNT_IF(contact_cpf IS NOT NULL AND TRIM(contact_cpf) = '')::NUMBER AS contact_cpf_empty_cnt,
    COUNT_IF(contact_cpf IS NOT NULL AND TRIM(contact_cpf) <> '')::NUMBER AS contact_cpf_filled_cnt,
    DIV0(COUNT_IF(contact_cpf IS NOT NULL AND TRIM(contact_cpf) <> ''), COUNT(*)) AS contact_cpf_filled_share,

    /* Email */
    COUNT_IF(email IS NULL)::NUMBER AS email_null_cnt,
    COUNT_IF(email IS NOT NULL AND TRIM(email) = '')::NUMBER AS email_empty_cnt,
    COUNT_IF(email IS NOT NULL AND TRIM(email) <> '')::NUMBER AS email_filled_cnt,
    DIV0(COUNT_IF(email IS NOT NULL AND TRIM(email) <> ''), COUNT(*)) AS email_filled_share,

    /* Phone */
    COUNT_IF(phone IS NULL)::NUMBER AS phone_null_cnt,
    COUNT_IF(phone IS NOT NULL AND TRIM(phone) = '')::NUMBER AS phone_empty_cnt,
    COUNT_IF(phone IS NOT NULL AND TRIM(phone) <> '')::NUMBER AS phone_filled_cnt,
    DIV0(COUNT_IF(phone IS NOT NULL AND TRIM(phone) <> ''), COUNT(*)) AS phone_filled_share,

    /* Local phone */
    COUNT_IF(local_phone IS NULL)::NUMBER AS local_phone_null_cnt,
    COUNT_IF(local_phone IS NOT NULL AND TRIM(local_phone) = '')::NUMBER AS local_phone_empty_cnt,
    COUNT_IF(local_phone IS NOT NULL AND TRIM(local_phone) <> '')::NUMBER AS local_phone_filled_cnt,
    DIV0(COUNT_IF(local_phone IS NOT NULL AND TRIM(local_phone) <> ''), COUNT(*)) AS local_phone_filled_share,

    /* Notifications phone */
    COUNT_IF(notifications_phone IS NULL)::NUMBER AS notifications_phone_null_cnt,
    COUNT_IF(notifications_phone IS NOT NULL AND TRIM(notifications_phone) = '')::NUMBER AS notifications_phone_empty_cnt,
    COUNT_IF(notifications_phone IS NOT NULL AND TRIM(notifications_phone) <> '')::NUMBER AS notifications_phone_filled_cnt,
    DIV0(COUNT_IF(notifications_phone IS NOT NULL AND TRIM(notifications_phone) <> ''), COUNT(*)) AS notifications_phone_filled_share,

    /* Contact phone */
    COUNT_IF(contact_phone IS NULL)::NUMBER AS contact_phone_null_cnt,
    COUNT_IF(contact_phone IS NOT NULL AND TRIM(contact_phone) = '')::NUMBER AS contact_phone_empty_cnt,
    COUNT_IF(contact_phone IS NOT NULL AND TRIM(contact_phone) <> '')::NUMBER AS contact_phone_filled_cnt,
    DIV0(COUNT_IF(contact_phone IS NOT NULL AND TRIM(contact_phone) <> ''), COUNT(*)) AS contact_phone_filled_share,

    /* Identity document */
    COUNT_IF(identity_document IS NULL)::NUMBER AS identity_document_null_cnt,
    COUNT_IF(identity_document IS NOT NULL AND TRIM(identity_document) = '')::NUMBER AS identity_document_empty_cnt,
    COUNT_IF(identity_document IS NOT NULL AND TRIM(identity_document) <> '')::NUMBER AS identity_document_filled_cnt,
    DIV0(COUNT_IF(identity_document IS NOT NULL AND TRIM(identity_document) <> ''), COUNT(*)) AS identity_document_filled_share,

    /* External signer id (ex.: integrações/assinaturas) */
    COUNT_IF(external_signer_id IS NULL)::NUMBER AS external_signer_id_null_cnt,
    COUNT_IF(external_signer_id IS NOT NULL AND TRIM(external_signer_id) = '')::NUMBER AS external_signer_id_empty_cnt,
    COUNT_IF(external_signer_id IS NOT NULL AND TRIM(external_signer_id) <> '')::NUMBER AS external_signer_id_filled_cnt,
    DIV0(COUNT_IF(external_signer_id IS NOT NULL AND TRIM(external_signer_id) <> ''), COUNT(*)) AS external_signer_id_filled_share
  FROM base
)
SELECT *
FROM agg;

