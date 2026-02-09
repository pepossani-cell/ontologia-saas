-- diagnostics__payfac_observability_pct_by_load__subgroups_v2.sql
-- Categoria: diagnostics
-- Descrição: % de clínicas Payfac observáveis na TAG por load, com subgrupos (v2)
--
-- Subgrupos (universo Payfac), ancorados na data do load:
-- - payfac_active_7d: >=1 transação Payfac processed nos 7 dias anteriores (inclui dia do load)
-- - payfac_active_30d: >=1 transação Payfac processed nos 30 dias anteriores (inclui dia do load)
-- - payfac_active_30d_k3: >=3 transações Payfac processed nos 30 dias anteriores
--
-- Definição de “observável na TAG” (sinal forte, v2):
-- - clínica com liquidação NÃO rejeitada > 0 no load
-- - associada a credenciadora/devedor != Capim (debtor != '40634135000123')
--
-- Métricas reportadas (por load × subgrupo):
-- - observável na TAG: clínica aparece no load (qualquer linha)
-- - observável na TAG dividindo balcão: sinal forte não‑Capim (definição acima)
--
-- Fonte TAG: CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 (loads confiáveis)
-- Fonte Payfac: CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS (status='processed')
--
-- Guardrails:
-- - TAG é observação parcial; ausência não implica ausência do fenômeno.
-- - Este gráfico mede “observável no recorte do load”, não cobertura total no mundo.

WITH
params AS (
  SELECT '40634135000123'::TEXT AS capim_debtor
),

loads AS (
  SELECT
    load_inserted_at,
    CAST(load_inserted_at AS DATE) AS load_date
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  GROUP BY 1
),

payfac_tx AS (
  SELECT
    clinic_id,
    CAST(payfac_transaction_date AS DATE) AS tx_date
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  WHERE clinic_id IS NOT NULL
    AND payfac_transaction_date IS NOT NULL
    AND status = 'processed'
),

payfac_counts_7d AS (
  SELECT
    l.load_inserted_at,
    t.clinic_id,
    COUNT(*)::NUMBER AS n_transacoes
  FROM loads l
  JOIN payfac_tx t
    ON t.tx_date BETWEEN DATEADD('day', -6, l.load_date) AND l.load_date
  GROUP BY 1,2
),

payfac_counts_30d AS (
  SELECT
    l.load_inserted_at,
    t.clinic_id,
    COUNT(*)::NUMBER AS n_transacoes
  FROM loads l
  JOIN payfac_tx t
    ON t.tx_date BETWEEN DATEADD('day', -29, l.load_date) AND l.load_date
  GROUP BY 1,2
),

universes AS (
  SELECT load_inserted_at, 'payfac_active_7d'::TEXT AS payfac_universe, clinic_id
  FROM payfac_counts_7d
  WHERE n_transacoes >= 1

  UNION ALL

  SELECT load_inserted_at, 'payfac_active_30d'::TEXT AS payfac_universe, clinic_id
  FROM payfac_counts_30d
  WHERE n_transacoes >= 1

  UNION ALL

  SELECT load_inserted_at, 'payfac_active_30d_k3'::TEXT AS payfac_universe, clinic_id
  FROM payfac_counts_30d
  WHERE n_transacoes >= 3
),

tag_strong_non_capim AS (
  SELECT
    load_inserted_at,
    clinic_id
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE clinic_id IS NOT NULL
    AND COALESCE(settlement_amount_sum_non_rejected, 0) > 0
    AND debtor::TEXT <> (SELECT capim_debtor FROM params)
  GROUP BY 1,2
),

tag_any_presence AS (
  SELECT
    load_inserted_at,
    clinic_id
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1
  WHERE clinic_id IS NOT NULL
  GROUP BY 1,2
),

by_load_universe AS (
  SELECT
    'by_load_universe'::TEXT AS section,
    l.load_inserted_at,
    l.load_date,
    u.payfac_universe,
    COUNT(DISTINCT u.clinic_id)::NUMBER AS payfac_clinics_cnt,
    COUNT(DISTINCT IFF(a.clinic_id IS NOT NULL, u.clinic_id, NULL))::NUMBER AS observable_any_cnt,
    COUNT(DISTINCT IFF(s.clinic_id IS NOT NULL, u.clinic_id, NULL))::NUMBER AS observable_strong_non_capim_cnt,
    ROUND(100 * observable_any_cnt / NULLIF(payfac_clinics_cnt, 0), 4) AS pct_observable_any,
    ROUND(100 * observable_strong_non_capim_cnt / NULLIF(payfac_clinics_cnt, 0), 4) AS pct_observable_strong_non_capim
  FROM loads l
  JOIN universes u
    ON u.load_inserted_at = l.load_inserted_at
  LEFT JOIN tag_any_presence a
    ON a.load_inserted_at = l.load_inserted_at
   AND a.clinic_id = u.clinic_id
  LEFT JOIN tag_strong_non_capim s
    ON s.load_inserted_at = l.load_inserted_at
   AND s.clinic_id = u.clinic_id
  GROUP BY 1,2,3,4
),

out AS (
  SELECT *
  FROM by_load_universe
)

SELECT *
FROM out
ORDER BY load_inserted_at, payfac_universe
;

