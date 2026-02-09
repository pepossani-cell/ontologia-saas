/*
  TIME_SLOTS — detecção de picos de criação por clínica (importação em massa)

  Hipótese:
  - Importações/migrações por clínica geram dias com volume de `created_at` muito acima do baseline
    daquela clínica.

  Escopo:
  - Por padrão, foca em `event_kind='appointment'` para evitar sazonalidade de `birthday`
    e crescimento recente de `blocked` distorcerem a detecção.

  Método (robusto, por clinic_id):
  - Grão: clinic_id × created_day
  - Baseline: mediana diária e MAD (mediana do desvio absoluto) por clínica
  - Score: robust_z = 0.6745 * (cnt - median_cnt) / mad_cnt (quando mad_cnt>0)
  - Filtro de spike:
      cnt >= 50
      AND (robust_z >= 10 OR (cnt / GREATEST(median_cnt,1)) >= 20)

  Output:
  - 1 linha por (clinic_id, created_day) classificada por (robust_z, cnt).
  - Inclui sinais adicionais: `min_start_date`, `max_start_date`, percentis de `days_created_to_start`
    (gap entre `created_at` e `start_date`) para caracterizar padrões de importação.

  Observação:
  - Query single-statement (compatível com pandas.read_sql).
  - Para uso em análises, sempre segmentar dados importados vs naturais (ver `docs/reference/TIME_SLOTS.md`).
*/

WITH base AS (
  SELECT
    clinic_id,
    DATE_TRUNC('day', created_at)::DATE AS created_day,
    status,
    created_by,
    patient_id,
    start_date,
    end_date,
    attended,
    /* gap created_at → start_date (sinal de importação) */
    IFF(start_date IS NOT NULL AND created_at IS NOT NULL, DATEDIFF('day', created_at, start_date), NULL) AS days_created_to_start
  FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS
  WHERE created_at IS NOT NULL
    AND clinic_id IS NOT NULL
    AND event_kind = 'appointment'
),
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
    /* sinais de importação: janela temporal dos start_date e gap created_at → start_date */
    MIN(start_date) AS min_start_date,
    MAX(start_date) AS max_start_date,
    APPROX_PERCENTILE(days_created_to_start, 0.50)::FLOAT AS days_created_to_start_p50,
    APPROX_PERCENTILE(days_created_to_start, 0.10)::FLOAT AS days_created_to_start_p10,
    APPROX_PERCENTILE(days_created_to_start, 0.90)::FLOAT AS days_created_to_start_p90
  FROM base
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
spikes AS (
  SELECT
    *
  FROM scored
  WHERE cnt >= 50
    AND (
      (robust_z IS NOT NULL AND robust_z >= 10)
      OR ratio_to_baseline >= 20
    )
)
SELECT
  clinic_id,
  created_day,
  cnt,
  patients,
  median_cnt,
  mad_cnt,
  robust_z,
  ratio_to_baseline,
  share_confirmed,
  share_pending,
  share_canceled,
  share_created_by_patient,
  share_created_by_dentist,
  share_attended_marked,
  min_start_date,
  max_start_date,
  days_created_to_start_p50,
  days_created_to_start_p10,
  days_created_to_start_p90
FROM spikes
ORDER BY
  robust_z DESC NULLS LAST,
  ratio_to_baseline DESC,
  cnt DESC,
  clinic_id,
  created_day;

