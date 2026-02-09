/*
  SOURCE_DASH_CANCELLATION_REQUESTS_CORRECTED_V1

  Regra de correcao (confirmada):
    - Ate 2025-09-02, o motivo "other" foi registrado como "price".
    - Corrigir "price"/"preco" -> "other" antes de 2025-09-03.
*/

CREATE OR REPLACE VIEW CAPIM_DATA_DEV.POSSANI_SANDBOX.SOURCE_DASH_CANCELLATION_REQUESTS_CORRECTED_V1 AS
SELECT
  *,
  IFF(
    cancellation_created_at < '2025-09-03'::TIMESTAMP_NTZ
    AND (cancellation_reasons ILIKE '%\"price\"%' OR cancellation_reasons ILIKE '%\"preco\"%'),
    TRUE,
    FALSE
  ) AS cancellation_reason_fix_applied,
  IFF(
    cancellation_created_at < '2025-09-03'::TIMESTAMP_NTZ,
    REGEXP_REPLACE(
      REGEXP_REPLACE(cancellation_reasons, '\"preco\"', '\"other\"'),
      '\"price\"',
      '\"other\"'
    ),
    cancellation_reasons
  ) AS cancellation_reasons_corrected
FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_DASH_CANCELLATION_REQUESTS
;
