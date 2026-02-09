---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: PAYMENT_STATEMENTS
domain: FINANCEIRO
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2024-10-07"
  end: "2026-01-29"
  status: ACTIVE
total_records: 829148

direct_dependencies:
  - CLINICS               # clinic_id
  - FINANCIAL_OPERATIONS  # financial_operation_id (Obrigatória/Confiável)
  - BUDGETS               # budget_id
  - PROCEDURES            # procedure_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - sentinel_payment_date   # Datas 0202-... e 8202-... em payment_date
  - sparse_procedure_id     # 76% NULL; use financial_operation_id para joins
  - fee_materialization     # Fee (taxa) está aqui (fee_amount), não no FO
  - inconsistent_card_brand # Baixa cobertura e variações de grafia (MASTERCARD vs mastercard)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/PAYMENT_STATEMENTS.md"
drill_down_triggers:
  - "proxy de fluxo de caixa via payment_date"
  - "validação de taxas (fee_amount) vs CARD_BRAND_FEES"
  - "latência created_at -> payment_date"
---

# PAYMENT_STATEMENTS

> **Baixas e Pagamentos Efetivos.** Representa o evento de liquidação (fluxo de caixa) de uma operação financeira.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `payment_statements` |
| Query canônica | `queries/origin/dash_production_payment_statements.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por evento de baixa de uma `FINANCIAL_OPERATION`.
- **Papel Ontológico**: É o **proxy mais confiável para Fluxo de Caixa**. A `payment_date` aqui reflete quando o dinheiro efetivamente se "moveu" ou foi baixado.
- **Fees**: As taxas de cartão são materializadas aqui no campo `fee_amount`.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `financial_operation_id` | NUMBER | N | 0% | FK principal (ligação com operações) |
| `amount` | NUMBER | N | 0% | Valor baixado em centavos |
| `payment_date` | TIMESTAMP | Y | 0.3% | Data do pagamento (ver sentinelas) |
| `fee_amount` | NUMBER | Y | **92.3%** | Taxa retida (presente quando há card_brand) |
| `payment_method` | TEXT | Y | 0.2% | Método de pagamento |

---

## Armadilhas / Guardrails

> [!TIP]
> **Proxy de Fluxo de Caixa:**
> Use `payment_date` SOMENTE deste arquivo para análises de competência de caixa.

> [!WARNING]
> **Join Confiável:**
> Sempre prefira o join via `financial_operation_id`. O `procedure_id` é esparso (76% NULL) e menos confiável operacionalmente.

> [!CAUTION]
> **Datas Sentinela:**
> `payment_date` possui outliers (ano 0202 e 8202). Filtrar por janelas plausíveis (ex: 2015-2030).

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de registros | ~829K |
| Período | 2024-10-07 → 2026-01-29 |
| Preenchimento `payment_date` | 99.7% |
| Match rate com `FINANCIAL_OPERATIONS` | 99.99% |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação inicial via Snowflake. Janelas temporais e stats confirmados. |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [PAYMENT_STATEMENTS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/PAYMENT_STATEMENTS.md).

Consulte o original se você precisar:
- [ ] **Análise de latência**: distribuição P50/P90 de `created_at` vs `payment_date`
- [ ] **Mapeamento de Card Brand**: variações de nomes de bandeiras de cartão
- [ ] **Queries de auditoria (SQL inline)**: para reproduzir as análises
