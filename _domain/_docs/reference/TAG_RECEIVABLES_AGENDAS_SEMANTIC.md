---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: TAG_RECEIVABLES_AGENDAS
domain: FINANCEIRO
grain: "(clinic_id, due_date, payment_scheme, status, debtor)"
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2021-06-29"
  end: "2026-01-09"
  status: ACTIVE_SNAPSHOT
total_records: 86287

direct_dependencies:
  - CLINICS           # clinic_id (via CLINIC_DIM_V1)

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents:
  - SOURCE_TAG_RECEIVABLES_AGENDAS_ENRICHED_V1 # View com nomes de devedores

failure_modes:
  - amount_zero_grid         # status='total' com amount=0 costuma ser apenas "grade de estrutura" sem valor real
  - duplicate_exact_lines    # Existem 139 grupos de duplicatas exatas na tabela tabular
  - status_not_equivalent    # status='total' (agenda) NÃO é 1:1 com status='settled' (confirmação)
  - snapshot_only            # Esta tabela reflete apenas o último snapshot sincronizado

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/TAG_RECEIVABLES_AGENDAS.md"
drill_down_triggers:
  - "visão de agenda de recebíveis futura (due_date > hoje)"
  - "conciliação de liquidações confirmadas (settled)"
  - "identificação de multi-credenciamento (vários debtors por clínica)"
---

# TAG_RECEIVABLES_AGENDAS

> **Agenda Registrada (TAG).** Central de ativos e obrigações de cartões capturados pelo sistema de registro (TAG). Representa o "contas a receber" externo da clínica.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `RESTRICTED` |
| Table | `tag_receivables_agendas` |
| Query canônica | `queries/origin/restricted_tag_receivables_agendas.sql` |

---

## Semântica de Negócio

- **Grão**: SNAPSHOT agregado por Clínica, Vencimento, Arranjo, Status e Devedor.
- **TAG**: É a registradora autorizada pelo Banco Central. Os dados aqui são a "verdade do mercado" sobre o que a clínica tem a receber.
- **Eixos Temporais**:
  - `due_date`: Vencimento original do recebível (Agenda).
  - `settlement_date`: Data da liquidação efetiva (Realizado).

---

## Diferenciação de STATUS

| Status | Interpretação | Guardrail |
|--------|---------------|-----------|
| `settled` | **Confirmado**. O dinheiro já caiu ou foi liquidado. | Use com `settlement_date`. |
| `total` | **Agenda Aberta**. Previsão de estoque de recebíveis. | Amount=0 é comum (grade de estrutura). |
| `rejected`| Rejeitado. Houve uma falha na liquidação do ativo. | Raro. |

---

## Dicionário de Devedores (`debtor`)

O campo `debtor` é o CNPJ da adquirente que deve o valor. 
- `18727053000174`: PAGAR.ME
- `16501555000157`: STONE
- `40634135000123`: **CAPIM** (Identificado via CNPJ público)

---

## Armadilhas / Guardrails

> [!DANGER]
> **TABULAR vs DLT:**
> Esta tabela é um snapshot tabular simplificado. Para análises de mutação no tempo (mudança de datas, reassociação de obrigações), use o log temporal em `DLT_DATA.TAG.*`.

> [!WARNING]
> **Sinal Fraco de Agenda:**
> Linhas com `status='total'` e `amount=0` representam apenas que a TAG retornou a existência daquela "chave" de agenda, mas não há valor constituído nela. Não conte como receita.

> [!IMPORTANT]
> **Privacidade (Restricted):**
> Esta tabela contém `bank_account` e `doc_recipient`. O acesso é restrito e estes campos nunca devem ser expostos em relatórios públicos.

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [TAG_RECEIVABLES_AGENDAS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/TAG_RECEIVABLES_AGENDAS.md).

Consulte o original se você precisar:
- [ ] **Lista Completa de Payment Schemes**: MCC, VCC, MCD, etc.
- [ ] **Análise de Antecipação**: comparativo `settlement_date` vs `due_date`.
- [ ] **Evidências DLT**: detalhes técnicos de como a agenda evolui entre cargas.
