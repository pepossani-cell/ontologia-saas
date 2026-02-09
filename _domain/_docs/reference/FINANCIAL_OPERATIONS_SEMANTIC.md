---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: FINANCIAL_OPERATIONS
domain: FINANCEIRO
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2022-09-14"
  end: "2026-01-29"
  status: ACTIVE
total_records: 6397895

direct_dependencies:
  - FINANCIAL_REGISTRIES # financial_registry_id (FK obrigatória, mas com órfãos!)
  - PATIENTS             # patient_id
  - CLINICS              # clinic_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents:
  - PAYMENT_STATEMENTS   # via financial_operation_id (Sempre ligar via STATEMENT!)

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - orphaned_registries     # 39k ops sem pai (Jan-Fev/2024)
  - amounts_in_centavos     # Valor em centavos; tem negativos (estornos)
  - sentinel_timestamps      # finished_at com datas 0001-... e 8202-...
  - reverse_linkage_failure  # payment_statement_id no FO é quase sempre NULL (use o statement como origem!)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/FINANCIAL_OPERATIONS.md"
drill_down_triggers:
  - "matriz de STATUS x PAY_MEAN"
  - "detalhes de órfãos (Jan-Fev/2024)"
  - "queries de auditoria para amounts negativos"
---

# FINANCIAL_OPERATIONS

> **Parcelas e Detalhes de Pagamento.** Representa a execução financeira (itemizada) de um registro.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `financial_operations` |
| Query canônica | `queries/origin/dash_production_financial_operations.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por `id`
- **Relação com Registry**: 1 `Registry` pode ter N `Operations` (ex: parcelas de um tratamento).
- **PAY_MEAN**: Meio de pagamento (ex: `manual`, `bank_slip`, `credit`).
- **PAYMENT_METHOD**: Método detalhado (ex: `credit_card`, `pix`, `cash`).

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `financial_registry_id` | NUMBER | Y | 0% | FK para Registry (ver Órfãos) |
| `status` | TEXT | Y | 0% | `finished`, `pending`, `canceled`, `error` |
| `amount` | NUMBER | Y | 0% | Valor da parcela em centavos |
| `due_date` | DATE | Y | 8.3% | Data de vencimento |
| `pay_mean` | TEXT | Y | 1.3% | Meio de pagamento |
| `payment_method` | TEXT | Y | 0.8% | Método de pagamento |

---

## Armadilhas / Guardrails

> [!CAUTION]
> **O "Buraco" de 2024:**
> 39.5k operações estão órfãs (semRegistry pai), concentradas em Jan/Fev-2024. Isso afeta joins de domínio.

> [!WARNING]
> **Ligação com Statements:**
> NUNCA use `FO.payment_statement_id` (quase 100% NULL). Use sempre a FK presente na tabela `PAYMENT_STATEMENTS`.

> [!NOTE]
> **Amounts Negativos:**
> Existem ~9k registros com valor negativo. Tratar como estornos ou correções operacionais.

---

## Distribuição de Métodos de Pagamento

| Método | Contagem | | Meio | Contagem |
|--------|----------|-|------|----------|
| credit_card | 1.53M | | manual | 5.93M |
| others | 1.50M | | bank_slip | 201K |
| debit_card | 1.21M | | credit | 72K |
| cash | 964K | | | |

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de registros | ~6.4M |
| Clínicas distintas | ~10.5K |
| Período | 2022-09-14 → 2026-01-29 |
| Status 'finished' | ~72.6% |
| Pacientes Nulos | ~54.2% (esperado se não vinculado a atendimento) |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação inicial via Snowflake. Janelas temporais e stats confirmados. |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [FINANCIAL_OPERATIONS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/FINANCIAL_OPERATIONS.md).

Consulte o original se você precisar:
- [ ] **Stats detalhados de órfãos**: janela temporal exata por mês
- [ ] **Escala de Amounts**: análise comparativa (divisão por 100)
- [ ] **Queries de auditoria (SQL inline)**: para reproduzir as análises
