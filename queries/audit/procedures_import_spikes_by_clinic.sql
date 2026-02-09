/*
  PROCEDURES — detecção de picos de criação por clínica (importação em massa)

  Hipótese:
  - Importações/migrações por clínica geram dias com volume de `created_at` muito acima do baseline
    daquela clínica, frequentemente com `status='existed'` e/ou `done_at` no passado.

  Método (robusto, por clinic_id):
  - Grão: clinic_id × created_day
  - Baseline: mediana diária e MAD (mediana do desvio absoluto) por clínica
  - Score: robust_z = 0.6745 * (cnt - median_cnt) / mad_cnt (quando mad_cnt>0)
  - Filtro de spike:
      cnt >= 50
      AND (robust_z >= 10 OR (cnt / GREATEST(median_cnt,1)) >= 20)

  Output:
  - 1 linha por (clinic_id, created_day) classificada por (robust_z, cnt).
  - Inclui sinais de importação: `share_existed`, `share_done_at_before_created` (procedimentos
    realizados antes de serem criados, típico de migração).

  Observação:
  - Query single-statement (compatível com pandas.read_sql).
  - Para uso em análises, sempre segmentar dados importados vs naturais (ver `docs/reference/PROCEDURES.md`).
*/

WITH daily AS (
  SELECT
    clinic_id,
    DATE_TRUNC('day', created_at)::DATE AS created_day,
    COUNT(*)::NUMBER AS cnt,
    COUNT(DISTINCT patient_id)::NUMBER AS patients,
    DIV0(COUNT_IF(status = 'existed'), COUNT(*)) AS share_existed,
    DIV0(COUNT_IF(status = 'pending'), COUNT(*)) AS share_pending,
    DIV0(COUNT_IF(status = 'done'), COUNT(*)) AS share_done,
    /* sinal de migração: done_at válido no passado relativo ao created_at */
    DIV0(
      COUNT_IF(done_at IS NOT NULL AND done_at >= '2000-01-01'::TIMESTAMP_NTZ AND done_at < created_at),
      COUNT(*)
    ) AS share_done_at_before_created
  FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURES
  WHERE created_at IS NOT NULL
    AND clinic_id IS NOT NULL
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
  share_existed,
  share_pending,
  share_done,
  share_done_at_before_created
FROM spikes
ORDER BY
  robust_z DESC NULLS LAST,
  ratio_to_baseline DESC,
  cnt DESC,
  clinic_id,
  created_day;

