---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: TRANSACTIONS
domain: FINANCEIRO
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2023-02-03"
  end: "2026-01-29"
  status: ACTIVE
total_records: 65470

direct_dependencies:
  - CLINICS               # clinic_id
  - FINANCIAL_OPERATIONS  # financial_operation_id
  - INSTALLMENTS          # installment_id (Legado)

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents:
  - REGISTRIES            # via transaction_id (N:1 para REGISTRIES?)

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - amounts_in_centavos     # Valor em centavos; 100% inteiros
  - high_null_external_id   # 75% NULL (transações sem integração externa direta)
  - sparse_installment_id   # 91% NULL (entidade em migração)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/TRANSACTIONS.md"
drill_down_triggers:
  - "matriz de KIND (incoming vs outgoing)"
  - "distribuição por STATUS"
---

# TRANSACTIONS

> **Transações de Fluxo de Caixa.** Registra entradas e saídas reais associadas a contas de depósito.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `transactions` |
| Query canônica | `queries/origin/dash_production_transactions.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por `id`
- **KIND**:
  - `incoming`: Entrada de dinheiro.
  - `outgoing`: Saída de dinheiro.
- **Relacionamento**: Liga o fato financeiro a uma conta (`deposit_account_id`) e opcionalmente a uma operação (`financial_operation_id`).

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `kind` | TEXT | Y | 0% | `incoming` ou `outgoing` |
| `amount` | NUMBER | Y | 0% | Valor em centavos |
| `status` | TEXT | Y | 0% | `confirmed`, `pending`, `rejected` |
| `clinic_id` | NUMBER | Y | 0% | FK para clínica |
| `financial_operation_id` | NUMBER | Y | **25.9%** | FK para operação financeira |
| `installment_id` | NUMBER | Y | 91.3% | FK para parcela (legado) |

---

## Armadilhas / Guardrails

> [!WARNING]
> **Integração Externa Incompleta:**
> `external_id` e `external_status` possuem >75% de nulidade. Não use como fonte primária de reconciliação para todas as transações.

> [!NOTE]
> **Amounts em Centavos:**
> Todos os valores são inteiros. Dividir por 100 para converter para a moeda corrente.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de registros | ~65K |
| Período | 2023-02-03 → 2026-01-29 |
| Status 'confirmed' | ~99% |
| Kind 'incoming' | ~75% |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação inicial via Snowflake. Janelas temporais e stats confirmados. |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [TRANSACTIONS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/TRANSACTIONS.md).

Consulte o original se você precisar:
- [ ] **Título e Descrição**: análise de campos de texto livre
- [ ] **Stats por Mês**: drift do volume de operações vinculadas
- [ ] **Queries de auditoria (SQL inline)**: para reproduzir as análises
