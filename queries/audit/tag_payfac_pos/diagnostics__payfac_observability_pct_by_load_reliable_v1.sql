-- diagnostics__payfac_observability_pct_by_load_reliable_v1.sql
-- Categoria: diagnostics
-- Descrição: % de clínicas Payfac “observáveis” na TAG por load (janela confiável; view enriquecida)
--
-- Definições operacionais:
-- - Universo Payfac: clínicas com pelo menos 1 transação Payfac `status='processed'` (ever).
-- - Observável na TAG (por load): clínica que aparece em pelo menos 1 linha do load na
--   view `CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1`.
--
-- Guardrails:
-- - A view é filtrada para loads confiáveis (nov/2025+). Isso é intencional.
-- - TAG é observação parcial; ausência não implica ausência do fenômeno.

WITH
payfac_clinics_ever AS (
  SELECT DISTINCT clinic_id
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
),

payfac_total AS (
  SELECT COUNT(*)::NUMBER AS payfac_clinics_total_cnt
  FROM payfac_clinics_ever
),

tag_panel AS (
  SELECT
    load_inserted_at,
    clinic_id
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE clinic_id IS NOT NULL
),

tag_payfac_by_load AS (
  SELECT
    load_inserted_at,
    COUNT(DISTINCT clinic_id)::NUMBER AS tag_clinics_cnt,
    COUNT(DISTINCT IFF(clinic_id IN (SELECT clinic_id FROM payfac_clinics_ever), clinic_id, NULL))::NUMBER
      AS tag_payfac_clinics_cnt
  FROM tag_panel
  GROUP BY 1
),

out AS (
  SELECT
    'by_load'::TEXT AS section,
    b.load_inserted_at,
    p.payfac_clinics_total_cnt,
    b.tag_clinics_cnt,
    b.tag_payfac_clinics_cnt,
    ROUND(100 * b.tag_payfac_clinics_cnt / NULLIF(p.payfac_clinics_total_cnt, 0), 4) AS pct_payfac_observable_in_tag
  FROM tag_payfac_by_load b
  CROSS JOIN payfac_total p
)

SELECT *
FROM out
ORDER BY load_inserted_at
;

