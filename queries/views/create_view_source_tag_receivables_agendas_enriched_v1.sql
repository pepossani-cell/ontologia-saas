/*
  SOURCE_TAG_RECEIVABLES_AGENDAS_ENRICHED_V1

  Objetivo:
    - Expor um consumo "enriquecido" da agenda de recebiveis (TAG) com:
      - `debtor_name_enriched` (nome da credenciadora/adquirente/subcred)
      - `is_latest_snapshot` (marca a fatia mais recente por optin_request_timestamp)

  Fonte:
    - CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS (historico; particionado por optin_request_timestamp)
    - CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS (dicionario debtor CNPJ -> nome)

  Observacao (sensibilidade):
    - Esta view herda PII/sensiveis do dataset (ex.: bank_account, doc_recipient).
*/

CREATE OR REPLACE VIEW CAPIM_DATA_DEV.POSSANI_SANDBOX.SOURCE_TAG_RECEIVABLES_AGENDAS_ENRICHED_V1 AS
WITH
max_snapshot AS (
  SELECT
    MAX(optin_request_timestamp) AS max_optin_request_timestamp
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS
),
debtor_dict AS (
  SELECT
    LPAD(REGEXP_REPLACE(cnpj, '[^0-9]', ''), 14, '0') AS debtor_cnpj,
    MAX(debtor_name) AS debtor_name
  FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS
  GROUP BY 1
)
SELECT
  s.*,
  IFF(s.optin_request_timestamp = ms.max_optin_request_timestamp, TRUE, FALSE) AS is_latest_snapshot,
  COALESCE(
    d.debtor_name,
    IFF(s.debtor = '40634135000123', 'CAPIM TECNOLOGIA E SERVICOS LTDA', NULL)
  ) AS debtor_name_enriched
FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS s
CROSS JOIN max_snapshot ms
LEFT JOIN debtor_dict d
  ON d.debtor_cnpj = s.debtor
;

