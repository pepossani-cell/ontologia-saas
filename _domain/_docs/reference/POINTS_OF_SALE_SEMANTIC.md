---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: POINTS_OF_SALE
domain: FINANCEIRO
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2023-10-20"
  end: "2026-01-29"
  status: ACTIVE
total_records: 3929

direct_dependencies:
  - CLINICS           # clinic_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents:
  - CARD_BRAND_FEES    # point_of_sale_id
  - PROCEDURE_CHECKOUTS # point_of_sale_id
  - BUDGET_CHECKOUTS    # point_of_sale_id

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - serial_number_missing    # ~42% nulo (dificulta rastreio físico de terminais)
  - anticipation_fee_sparse  # 71% nulo (mesmo para POS com auto_anticipation=TRUE)
  - same_fee_inconsistency   # Em 8.8% dos casos marked 'same_fee=TRUE', as taxas divergem entre bandeiras (Config bug)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/POINTS_OF_SALE.md"
drill_down_triggers:
  - "mapeamento de terminais de cartão físicos/digitais"
  - "investigação de custos de antecipação automática"
  - "distribuição por adquirente (SOURCE)"
---

# POINTS_OF_SALE

> **Terminais de Venda (POS).** Representa as "maquininhas" de cartão ou gateways de pagamento configurados por clínica.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `points_of_sale` |
| Query canônica | `queries/origin/dash_production_points_of_sale.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por terminal cadastrado.
- **Relacionamento**: Centraliza as configurações de taxas e antecipação que serão herdadas por `BUDGET_CHECKOUTS` e `PROCEDURE_CHECKOUTS`.
- **Antecipação**: Define se os recebíveis de crédito são antecipados automaticamente e a qual custo.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `source` | TEXT | Y | 0% | Adquirente (capim, stone, ton, cielo, etc.) |
| `nickname` | TEXT | Y | 45% | Nome amigável do terminal |
| `serial_number` | TEXT | Y | 42% | Número de série físico (PII-lite) |
| `automatic_anticipation` | BOOLEAN | Y | 58.8% | Flag de antecipação automática |
| `anticipation_fee` | NUMBER | Y | 71.4% | Taxa de antecipação (fator 0-1) |
| `discarded_at` | TIMESTAMP | Y | 95.8% | Exclusão lógica |

---

## Domínios de Source (Top Ativos)

- `capim`: Terminais nativos/white-label.
- `saude_service`, `ton`, `infinitepay`: Principais adquirentes terceiras integradas.

---

## Armadilhas / Guardrails

> [!WARNING]
> **Inconsistência de Taxas Únicas:**
> O campo `same_fee_for_brands` nem sempre é respeitado pelo usuário. Verificamos que ~9% dos terminais marcados como "mesma taxa para todos" possuem taxas divergentes cadastradas em `CARD_BRAND_FEES`. Sempre use a tabela de taxas (`CARD_BRAND_FEES`) como fonte final de cálculo.

> [!CAUTION]
> **Dados de Antecipação de POS Capim:**
> Terminais com source `capim` possuem preenchimento quase nulo para campos de antecipação. Estes custos costumam ser geridos em tabelas de backoffice ou Payfac, fora do cadastro manual do SaaS.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de Terminais | ~3.9K |
| Janela Temporal | Out/2023 → Jan/2026 |
| Share Terminais Capim | ~40% |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [POINTS_OF_SALE.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/POINTS_OF_SALE.md).

Consulte o original se você precisar:
- [ ] **Lista completa de Sources**: todas as 19 adquirentes mapeadas
- [ ] **Estatísticas por Adquirente**: taxas de preenchimento de antecipação por marca
- [ ] **Queries de Join Recomendadas**: trilha POS ↔ Integrações ↔ Transações
