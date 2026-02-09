-- diagnostics__orders_kind_sanity_v1.sql
-- Categoria: diagnostics
-- Descrição: Sanidade — distribuição de ORDERS por kind/status e comparação POS (orders vs points_of_sale)

WITH
by_kind AS (
  SELECT
    COALESCE(kind::TEXT, '<NULL>') AS kind,
    COUNT(*)::NUMBER AS cnt
  FROM CAPIM_DATA.DASH_PRODUCTION.ORDERS
  GROUP BY 1
),
out AS (
  SELECT
    'orders_by_kind'::TEXT AS section,
    kind,
    cnt,
    NULL::TEXT AS status,
    NULL::NUMBER AS clinics_orders_pos_kind_cnt,
    NULL::NUMBER AS clinics_pos_capim_cnt
  FROM by_kind

  UNION ALL

  SELECT
    'orders_pos_kind_vs_pos_registry'::TEXT AS section,
    'point_of_sale'::TEXT AS kind,
    NULL::NUMBER AS cnt,
    NULL::TEXT AS status,
    (SELECT COUNT(DISTINCT clinic_id) FROM CAPIM_DATA.DASH_PRODUCTION.ORDERS WHERE kind::TEXT='point_of_sale')::NUMBER
      AS clinics_orders_pos_kind_cnt,
    (SELECT COUNT(DISTINCT clinic_id) FROM CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE WHERE source='capim')::NUMBER
      AS clinics_pos_capim_cnt
)

SELECT *
FROM out
ORDER BY section, cnt DESC NULLS LAST
;

