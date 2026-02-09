---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: RECEIPTS
domain: FINANCEIRO
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2024-08-29"
  end: "2026-01-29"
  status: ACTIVE
total_records: 5584

direct_dependencies:
  - CLINICS               # clinic_id
  - PATIENTS              # patient_id
  - USERS                 # dentist_id
  - FINANCIAL_REGISTRIES  # financial_registry_id
  - FINANCIAL_OPERATIONS  # financial_operation_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - extremely_low_coverage  # Cobre apenas ~0.09% dos registros financeiros
  - sentinel_payment_date   # Datas de pagamento impossíveis (1025-...)
  - pending_status_locked   # 100% dos registros estão como 'pending' (ignorar campo status)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/RECEIPTS.md"
drill_down_triggers:
  - "distribuição temporal de emissão"
  - "usar como fallback para payment_date"
---

# RECEIPTS

> **Recibos de Pagamento.** Documento comprobatório de recebimento, usado majoritariamente como fallback.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `receipts` |
| Query canônica | `queries/origin/dash_production_receipts.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por `id`
- **Uso Recomendado**: Tratar como **fallback**. O proxy primário de data de pagamento deve ser `payment_statements.payment_date`.
- **KIND**: Quase 100% `partial`.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `financial_registry_id` | NUMBER | Y | 0% | FK para registro financeiro |
| `financial_operation_id` | NUMBER | Y | 0.09% | FK para operação financeira |
| `amount` | NUMBER | Y | 0% | Valor em centavos |
| `payment_date` | TIMESTAMP | Y | 0% | Data do pagamento (ver sentinelas) |
| `cpf` | TEXT | Y | 0% | CPF do pagador |

---

## Armadilhas / Guardrails

> [!DANGER]
> **Cobertura Irrisória:**
> Esta tabela contém menos de 1% do volume financeiro total. Não a utilize para cálculos de receita total.

> [!WARNING]
> **Status Inútil:**
> 100% dos registros constam como `pending`. Não utilize este campo para filtrar recibos "validados".

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de registros | ~5.5K |
| Período | 2024-08-29 → 2026-01-29 |
| Nulls em `cnpj` | 100% |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação inicial via Snowflake. Janelas temporais e stats confirmados. |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [RECEIPTS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/RECEIPTS.md).

Consulte o original se você precisar:
- [ ] **Amostra de descrições**: texto livre inserido nos recibos
- [ ] **Estatísticas mensais**: variação do P50 de amounts
- [ ] **Queries de auditoria (SQL inline)**: para reproduzir as análises
