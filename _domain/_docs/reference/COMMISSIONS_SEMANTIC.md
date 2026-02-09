---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: COMMISSIONS
domain: FINANCEIRO
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2023-11-10"
  end: "2026-01-29"
  status: ACTIVE
total_records: 45235

direct_dependencies:
  - BUDGETS           # budget_id
  - USERS             # user_id
  - CLINICS           # clinic_id
  - PROCEDURES        # procedure_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents:
  - COMMISSIONS_METADATA_PROCEDURE_COMMISSIONS_V1 # Exploração detalhada do JSON metadata

failure_modes:
  - metadata_discrepancy     # Amount no metadata (item) vs Amount na raiz (agregado) nem sempre batem
  - sparse_procedure_link    # budget_id e procedure_id são nulos em ~43% e ~57% das linhas respectivamente
  - centavos_inteiros        # Valores em centavos (inteiros), sem decimais na fonte

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/COMMISSIONS.md"
drill_down_triggers:
  - "extração de comissões por item via metadata"
  - "análise de rentabilidade por dentista (user_id)"
  - "reconciliação de comissão vs orçamentos"
---

# COMMISSIONS

> **Comissões de Profissionais.** Registra os valores devidos ou pagos a dentistas e staff por procedimentos ou orçamentos aprovados.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `commissions` |
| Query canônica | `queries/origin/dash_production_commissions.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por registro de comissão.
- **Natureza**: Pode ser uma comissão agregada (pelo orçamento todo) ou específica (por procedimento). 
- **Beneficiário**: Sempre lincado a um `user_id`.
- **Valores**: Armazenados em centavos.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `amount` | NUMBER | Y | 0% | Valor da comissão (centavos) |
| `user_id` | NUMBER | Y | 0% | Beneficiário (Dentista/Staff) |
| `budget_id` | NUMBER | Y | 43.4% | Orçamento de origem |
| `procedure_id` | NUMBER | Y | 56.6% | Procedimento específico (se aplicável) |
| `metadata` | VARIANT | Y | 0% | Detalhamento (JSON) |

---

## Detalhamento via Metadata

O campo `metadata` contém um array `procedure_commissions` com o detalhamento por item. 

> [!IMPORTANT]
> **Diferença de Valores:**
> Em apenas ~46% dos casos o valor somado no metadata bate com o `amount` da raiz. A raiz costuma ser o valor final a pagar, enquanto o metadata guarda o cálculo base.

---

## Armadilhas / Guardrails

> [!WARNING]
> **Campos Nulos:**
> Como a comissão pode ser lançada de formas diferentes (por orçamento ou por procedimento), o `budget_id` ou `procedure_id` podem estar vazios dependendo da origem do lançamento.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de Comissões | ~45K |
| Beneficiários Únicos | Ver USERS |
| Janela Temporal | Nov/2023 → Jan/2026 |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [COMMISSIONS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/COMMISSIONS.md).

Consulte o original se você precisar:
- [ ] **Exemplo de JSON de Metadata**: estrutura completa para extração
- [ ] **Métricas de Drift Temporal**: evolução por mês e P50 de valores
- [ ] **DDL da View Enriquecida**: `COMMISSIONS_METADATA_PROCEDURE_COMMISSIONS_V1`
