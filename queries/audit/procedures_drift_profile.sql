/*
  PROCEDURES — drift temporal (volume e distribuição de valores)

  Objetivo:
  - Perfil mensal no grão de criação (`created_at`):
    - volume (linhas)
    - clínicas distintas
    - pacientes distintos
    - percentis de amount (p50/p90)
    - percentil de outstanding_balance (p50)

  Observação:
  - Query single-statement (compatível com runners baseados em pandas.read_sql).
*/

WITH base AS (
  SELECT
    DATE_TRUNC('month', created_at)::DATE AS month,
    clinic_id,
    patient_id,
    amount,
    outstanding_balance
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURES
  WHERE created_at IS NOT NULL
)
SELECT
  month,
  COUNT(*)::NUMBER AS cnt,
  COUNT(DISTINCT clinic_id)::NUMBER AS clinics,
  COUNT(DISTINCT patient_id)::NUMBER AS patients,
  APPROX_PERCENTILE(amount, 0.50)::FLOAT AS amount_p50,
  APPROX_PERCENTILE(amount, 0.90)::FLOAT AS amount_p90,
  APPROX_PERCENTILE(outstanding_balance, 0.50)::FLOAT AS ob_p50
FROM base
GROUP BY 1
ORDER BY 1;

