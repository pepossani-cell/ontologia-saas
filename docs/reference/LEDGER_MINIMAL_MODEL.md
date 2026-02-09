# Modelo contábil mínimo (ledger)

Objetivo: definir um modelo mínimo de livro‑razão usando apenas as tabelas já mapeadas, permitindo visão por **competência** e por **caixa** sem duplicar fatos. Aprovação de orçamento é **intenção** (não gera lançamento contábil).

Queries canônicas (views DDL):
- `queries/views/financial_ops/create_view_ledger_event_v1.sql`
- `queries/views/financial_ops/create_view_ledger_entry_v1.sql`

## Visao geral
- status de populacao: **nao aplicavel** (modelo/DDL; sem data maxima propria). Para analises historicas, usar as datas maximas das tabelas base.

## Modelo mínimo (entidades)

### 1) `ledger_event_v1` (evento canônico)
Baseado em `financial_registries` e enriquecido por `financial_operations` e `payment_statements` (com `receipts` apenas como fallback).
- Um evento só nasce quando existe **fato econômico/operacional** (ex.: registry/operation), não na aprovação.
- Um registro por `financial_registry_id`.
- Guarda datas de competência (`event_date`/`competency_date`) e de caixa (`cash_date`).
- Concentra chaves de negócio: `budget_id`, `procedure_id`, `clinic_id`, `payment_mean_id`, `remote_transaction_id`.

### 2) `ledger_entry_v1` (lançamentos)
Baseado em `financial_operations` e `payment_statements` (com `receipts` apenas como fallback).
- Gera partidas dobradas (débito/crédito).
- Permite relatórios por regime (competência ou caixa) via filtro de `entry_source`.

## Diagrama (Mermaid)
```mermaid
flowchart TD
    financial_registries --> ledger_event_v1
    financial_operations --> ledger_event_v1
    payment_statements --> ledger_event_v1
    receipts --> ledger_event_v1

    financial_operations --> ledger_entry_v1
    payment_statements --> ledger_entry_v1
    receipts --> ledger_entry_v1

    budgets --> ledger_event_v1
    procedures --> ledger_event_v1
    points_of_sale --> ledger_event_v1
```

## Regras de lançamento (mínimo viável)

### Competência (base: `financial_operations`)
Para cada operação (`financial_operations.amount`):
- **Contas a Receber** (DEBIT) × **Receita** (CREDIT) quando `amount >= 0`
- **Receita** (DEBIT) × **Contas a Receber** (CREDIT) quando `amount < 0`

Para taxa (`financial_operations.fee` quando não nulo/zero):
- **Despesa com Taxas** (DEBIT) × **Contas a Receber** (CREDIT)

### Caixa (base: `payment_statements`)
Para cada pagamento confirmado (`payment_statements.payment_date`):
- **Caixa** (DEBIT) × **Contas a Receber** (CREDIT)

### Caixa (fallback: `receipts`)
Quando `payment_statements` não existir e `receipts` estiver presente:
- **Caixa** (DEBIT) × **Contas a Receber** (CREDIT)

## Assunções explícitas
- `financial_registries` é o **evento canônico** (fato econômico).
- `financial_operations.amount` é a melhor aproximação de valor operacional do evento.
- `payment_statements` é o melhor proxy de **fluxo de caixa** (alta cobertura e `payment_date` quase sempre preenchida).
- `receipts` é **fallback** (cobertura muito baixa).
- Valores estão em **centavos** (raw) e são normalizados /100 para reais.

## Projecao (intencao do SaaS, sem lancamento contábil)
Para representar o valor "combinado" com o paciente, use uma **camada de projecao** separada do ledger.

### `projection_approved_budgets_v1` (exemplo conceitual)
- Base: `budgets` (status que representa "aprovado" na experiencia do usuario).
- Medida: `total_amount` (ou soma de `metadata.procedures.amount` via view tratada).
- Objetivo: comparar **projecao** vs **cobranca** (operations) vs **liquidacao** (payment_statements).

Indicadores sugeridos:
- `approved_amount_reais` (projecao)
- `charged_amount_reais` (somatorio de `financial_operations.amount`)
- `settled_amount_reais` (somatorio de `payment_statements.amount`)

## Views SQL (paths)
- `queries/views/financial_ops/create_view_ledger_event_v1.sql`
- `queries/views/financial_ops/create_view_ledger_entry_v1.sql`
