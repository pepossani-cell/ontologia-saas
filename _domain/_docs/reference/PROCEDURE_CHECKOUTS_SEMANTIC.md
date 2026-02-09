---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: PROCEDURE_CHECKOUTS
domain: EXECUÇÃO
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2024-09-30"
  end: "2026-01-29"
  status: ACTIVE
total_records: 238430

direct_dependencies:
  - PROCEDURES         # procedure_id
  - FINANCIAL_REGISTRIES # financial_registry_id
  - POINTS_OF_SALE     # point_of_sale_id
  - CLINICS            # clinic_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - inconsistent_card_brand  # Baixa cobertura (92% NULL) e grafias inconsistentes (MASTERCARD vs mastercard)
  - retry_multiplicity       # Casos raros com até 4 checkouts por procedure (provável ajuste/venda parcelada manual)
  - early_history_gap        # 2024-09 a 2024-12 tem 0% de ligação com financeira (pipeline legado)
  - soft_delete_non_fin      # discarded_at não implica reversão financeira automática (validar no registry!)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/PROCEDURE_CHECKOUTS.md"
drill_down_triggers:
  - "matriz de POS vs Meios de Pagamento"
  - "análise de latência entre checkout e liquidação (PAYMENT_STATEMENTS)"
  - "investigação de múltiplos checkouts por procedimento"
---

# PROCEDURE_CHECKOUTS

> **Checkout de Procedimentos Avulsos.** Representa o evento de cobrança e processamento (via POS ou manual) de procedimentos únicos.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `procedure_checkouts` |
| Query canônica | `queries/origin/dash_production_procedure_checkouts.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por evento de checkout.
- **Propósito**: Registrar se um procedimento técnico foi faturado, qual canal foi usado (Terminal de cartão/POS ou lançamento direto) e gerar os fatos financeiros correspondentes.
- **Relacionamento**: Bridge técnica entre `PROCEDURES` (Clínico) e `FINANCIAL_REGISTRIES` (Financeiro).

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `procedure_id` | NUMBER | Y | 0% | FK para o procedimento técnico (Match 100%) |
| `financial_registry_id` | NUMBER | Y | 9.0% | FK para o registro financeiro gerado (Match 100%) |
| `point_of_sale_id` | NUMBER | Y | **90.5%** | FK para o terminal POS utilizado |
| `card_brand` | TEXT | Y | 92.1% | Bandeira de cartão informada |

---

## Armadilhas / Guardrails

> [!WARNING]
> **Buraco Histórico (Fim de 2024):**
> Entre Setembro e Dezembro de 2024, a ligação com as tabelas financeiras é **nula** em 100% dos casos. Tratar como período de transição/pipeline incompleto.

> [!NOTE]
> **Checkout ≠ Pagamento:**
> Um checkout pode existir e gerar um `financial_registry` que permanece como `pending`. O status de liquidação real deve ser buscado via `PAYMENT_STATEMENTS`.

> [!CAUTION]
> **Multiplicidade (Multi-Checkout):**
> Embora raro (<100 casos), um procedimento pode ter múltiplos checkouts. Isso geralmente indica ajustes ou splits manuais.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de Checkouts | ~238K |
| Janela Temporal | Set/2024 → Jan/2026 |
| Ligação Financeira (Total) | ~91% |
| Ligação POS | ~9.5% |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação de 2025 confirma que 100% dos checkouts a partir de Fevereiro possuem ligação financeira (`FINANCIAL_*`). |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [PROCEDURE_CHECKOUTS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/PROCEDURE_CHECKOUTS.md).

Consulte o original se você precisar:
- [ ] **Tabela completa de `card_brand`**: 16 variações de bandeiras mapeadas.
- [ ] **Análise de latência**: tempo médio entre múltiplos checkouts (retry).
- [ ] **Queries de auditoria**: SQL para verificar `card_brand` sem POS.
