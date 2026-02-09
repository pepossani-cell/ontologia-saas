-- Janela móvel (7d/15d/30d) — cadastro de POS (registry) via POINTS_OF_SALE (independente de remote/finops)
--
-- Objetivo:
--   Medir "capacidade instalada" (cadastro) de POS no SaaS por clínica:
--   - quantos POS existem (total / ativos)
--   - diversidade de `source` cadastradas (total / ativas)
--   - quantos POS foram cadastrados recentemente (created_at na janela)
--
-- Guardrail:
--   Isso NÃO prova transação/uso de pagamentos; prova apenas que há POS cadastradas.
--
WITH params AS (
  SELECT
    window_end,
    window_days,
    DATEADD('day', -window_days, window_end)::DATE AS window_start
  FROM (
    SELECT * FROM VALUES
      (CURRENT_DATE()::DATE, 7::NUMBER),
      (CURRENT_DATE()::DATE, 15::NUMBER),
      (CURRENT_DATE()::DATE, 30::NUMBER)
  ) v(window_end, window_days)
),

pos_norm AS (
  SELECT
    pos.clinic_id,
    pos.source,
    DATEADD('hour', -3, pos.created_at) AS pos_created_at,
    DATEADD('hour', -3, pos.discarded_at) AS pos_discarded_at
  FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
  WHERE pos.clinic_id IS NOT NULL
    AND pos.source IS NOT NULL
),

pos_snapshot AS (
  SELECT
    clinic_id,
    COUNT(*)::NUMBER AS pos_registry_total_cnt,
    COUNT_IF(pos_discarded_at IS NULL)::NUMBER AS pos_registry_active_cnt,
    COUNT(DISTINCT source)::NUMBER AS pos_registry_distinct_sources_total,
    COUNT(DISTINCT IFF(pos_discarded_at IS NULL, source, NULL))::NUMBER AS pos_registry_distinct_sources_active
    ,
    COUNT_IF(pos_discarded_at IS NULL AND source = 'capim')::NUMBER AS pos_registry_active_cnt_capim,
    COUNT_IF(pos_discarded_at IS NULL AND source <> 'capim')::NUMBER AS pos_registry_active_cnt_non_capim,
    COUNT(DISTINCT IFF(pos_discarded_at IS NULL AND source <> 'capim', source, NULL))::NUMBER AS pos_registry_distinct_sources_active_non_capim
  FROM pos_norm
  GROUP BY 1
),

pos_created_window AS (
  SELECT
    p.window_days,
    pos.clinic_id,
    COUNT(*)::NUMBER AS pos_created_cnt_window,
    COUNT(DISTINCT pos.source)::NUMBER AS pos_created_distinct_sources_window,
    COUNT_IF(pos.source = 'capim')::NUMBER AS pos_created_cnt_window_capim,
    COUNT_IF(pos.source <> 'capim')::NUMBER AS pos_created_cnt_window_non_capim,
    COUNT(DISTINCT IFF(pos.source <> 'capim', pos.source, NULL))::NUMBER AS pos_created_distinct_sources_window_non_capim
  FROM pos_norm pos
  CROSS JOIN params p
  WHERE pos.pos_created_at IS NOT NULL
    AND pos.pos_created_at::DATE BETWEEN p.window_start AND p.window_end
  GROUP BY 1, 2
),

universe AS (
  SELECT clinic_id FROM pos_snapshot
  UNION
  SELECT clinic_id FROM pos_created_window
)

SELECT
  u.clinic_id,
  p.window_end,
  p.window_days,
  COALESCE(ps.pos_registry_total_cnt, 0) AS pos_registry_total_cnt,
  COALESCE(ps.pos_registry_active_cnt, 0) AS pos_registry_active_cnt,
  COALESCE(ps.pos_registry_distinct_sources_total, 0) AS pos_registry_distinct_sources_total,
  COALESCE(ps.pos_registry_distinct_sources_active, 0) AS pos_registry_distinct_sources_active,
  IFF(COALESCE(ps.pos_registry_distinct_sources_active, 0) >= 2, TRUE, FALSE) AS pos_registry_has_multi_source_active,
  COALESCE(ps.pos_registry_active_cnt_capim, 0) AS pos_registry_active_cnt_capim,
  COALESCE(ps.pos_registry_active_cnt_non_capim, 0) AS pos_registry_active_cnt_non_capim,
  COALESCE(ps.pos_registry_distinct_sources_active_non_capim, 0) AS pos_registry_distinct_sources_active_non_capim,
  IFF(COALESCE(ps.pos_registry_active_cnt_non_capim, 0) > 0, TRUE, FALSE) AS pos_registry_has_non_capim_active,
  COALESCE(pc.pos_created_cnt_window, 0) AS pos_created_cnt_window,
  COALESCE(pc.pos_created_distinct_sources_window, 0) AS pos_created_distinct_sources_window
  ,
  COALESCE(pc.pos_created_cnt_window_capim, 0) AS pos_created_cnt_window_capim,
  COALESCE(pc.pos_created_cnt_window_non_capim, 0) AS pos_created_cnt_window_non_capim,
  COALESCE(pc.pos_created_distinct_sources_window_non_capim, 0) AS pos_created_distinct_sources_window_non_capim
FROM universe u
CROSS JOIN params p
LEFT JOIN pos_snapshot ps
  ON ps.clinic_id = u.clinic_id
LEFT JOIN pos_created_window pc
  ON pc.clinic_id = u.clinic_id
 AND pc.window_days = p.window_days
ORDER BY u.clinic_id, p.window_days;

