/*
  PROCEDURES — qualidade/escala de amount (auditoria)

  Objetivo:
  - Quantificar:
    - nulos
    - zeros
    - negativos (ruído/ajuste/bug)
  - Dar sinais sobre escala (indícios):
    - proporção de valores múltiplos de 100 / 10 (padrões de precificação)
    - percentis por status

  Observação:
  - Não “prova” unidade (centavos vs reais), mas ajuda a orientar.
  - Query single-statement (compatível com pandas.read_sql).
*/

WITH base AS (
  SELECT
    status,
    amount,
    outstanding_balance
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURES
  WHERE created_at IS NOT NULL
),
flagged AS (
  SELECT
    status,
    amount,
    amount IS NULL AS is_amount_null,
    amount = 0 AS is_amount_zero,
    amount < 0 AS is_amount_negative,
    (amount IS NOT NULL AND MOD(amount, 100) = 0) AS is_amount_multiple_of_100,
    (amount IS NOT NULL AND MOD(amount, 10) = 0) AS is_amount_multiple_of_10
  FROM base
),
by_status AS (
  SELECT
    status,
    COUNT(*)::NUMBER AS n_rows,
    DIV0(COUNT_IF(is_amount_null), COUNT(*)) AS share_amount_null,
    DIV0(COUNT_IF(is_amount_zero), COUNT_IF(NOT is_amount_null)) AS share_amount_zero_among_non_null,
    DIV0(COUNT_IF(is_amount_negative), COUNT_IF(NOT is_amount_null)) AS share_amount_negative_among_non_null,
    DIV0(COUNT_IF(is_amount_multiple_of_100), COUNT_IF(NOT is_amount_null)) AS share_amount_multiple_of_100_among_non_null,
    DIV0(COUNT_IF(is_amount_multiple_of_10), COUNT_IF(NOT is_amount_null)) AS share_amount_multiple_of_10_among_non_null,
    APPROX_PERCENTILE(amount, 0.50)::FLOAT AS amount_p50,
    APPROX_PERCENTILE(amount, 0.90)::FLOAT AS amount_p90,
    APPROX_PERCENTILE(amount, 0.99)::FLOAT AS amount_p99
  FROM flagged
  GROUP BY 1
),
overall AS (
  SELECT
    '__ALL__'::TEXT AS status,
    COUNT(*)::NUMBER AS n_rows,
    DIV0(COUNT_IF(is_amount_null), COUNT(*)) AS share_amount_null,
    DIV0(COUNT_IF(is_amount_zero), COUNT_IF(NOT is_amount_null)) AS share_amount_zero_among_non_null,
    DIV0(COUNT_IF(is_amount_negative), COUNT_IF(NOT is_amount_null)) AS share_amount_negative_among_non_null,
    DIV0(COUNT_IF(is_amount_multiple_of_100), COUNT_IF(NOT is_amount_null)) AS share_amount_multiple_of_100_among_non_null,
    DIV0(COUNT_IF(is_amount_multiple_of_10), COUNT_IF(NOT is_amount_null)) AS share_amount_multiple_of_10_among_non_null,
    APPROX_PERCENTILE(amount, 0.50)::FLOAT AS amount_p50,
    APPROX_PERCENTILE(amount, 0.90)::FLOAT AS amount_p90,
    APPROX_PERCENTILE(amount, 0.99)::FLOAT AS amount_p99
  FROM flagged
)
SELECT * FROM overall
UNION ALL
SELECT * FROM by_status
ORDER BY
  CASE status
    WHEN '__ALL__' THEN 0
    WHEN 'done' THEN 1
    WHEN 'pending' THEN 2
    WHEN 'existed' THEN 3
    ELSE 9
  END;

