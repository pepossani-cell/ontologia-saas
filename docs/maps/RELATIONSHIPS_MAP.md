# Mapa de relacionamentos (core + hipoteses)
> Fonte: `ontologia-cf/queries/origin/*` e checks no Snowflake. Objetivo: ser um **atalho de navegacao** para humanos e agentes.

Como ler:
- **Confirmada (core)**: relacao com evidencias (match rate e/ou cobertura) e cardinalidade coerente.
- **Inferida (heuristica)**: nao existe FK; regra de match e explicitada e marcada como inferida.
- **Hipotese**: candidato sem evidencia suficiente ou com aderencia baixa.

Legenda de cardinalidade:
- `1:N` = uma linha na origem para muitas no destino
- `N:1` = muitas linhas na origem para uma no destino
- `N:N?` = hipotese (nao validada)

## Diagramas (Mermaid)

### Core (relacoes confirmadas)
```mermaid
flowchart TD
    %% Jornada (agenda -> tratamento -> negociacao -> financeiro)
    patients[patients] -->|"1:N (patient_id)"| time_slots[time_slots]
    users[users] -->|"1:N (user_id)"| time_slots
    time_slots -->|"1:N (time_slot_id)"| procedures[procedures]
    patients -->|"1:N (patient_id)"| procedures
    patients -->|"1:N (patient_id)"| budgets[budgets]

    %% Financeiro (operacional)
    budgets -->|"1:N (budget_id)"| financial_registries[financial_registries]
    financial_registries -->|"1:N (financial_registry_id)"| financial_operations[financial_operations]
    financial_registries -->|"N:1 (remote_transaction_id)"| remote_transactions[remote_transactions]
    financial_registries -->|"N:1 (procedure_id)"| procedures
    budgets -->|"1:N (budget_id)"| budgeted_procedures[budgeted_procedures]
    budgeted_procedures -->|"N:1 (procedure_id)"| procedures
    budgets -->|"1:N (budget_id)"| commissions[commissions]
    budgets -->|"N:1 (revenue_id)"| revenues[revenues]
    budgets -->|"1:N (budget_id)"| budget_checkouts[budget_checkouts]
    budget_checkouts -->|"N:1 (financial_registry_id)"| financial_registries
    budget_checkouts -->|"N:1 (point_of_sale_id)"| points_of_sale[points_of_sale]
    remote_transactions -->|"N:1 (point_of_sale_id)"| points_of_sale
    card_brand_fees[card_brand_fees] -->|"N:1 (point_of_sale_id)"| points_of_sale
    transactions[transactions] -->|"N:1 (financial_operation_id)"| financial_operations
    transactions -->|"N:1 (installment_id)"| installments[installments]
    registries[registries] -->|"N:1 (transaction_id)"| transactions
    fees[fees] -->|"N:1 (transaction_id)"| transactions
    payment_means[payment_means] -->|"N:1 (financial_operation_id)"| financial_operations
    payment_statements[payment_statements] -->|"N:1 (financial_operation_id)"| financial_operations
    payment_statements -->|"N:1 (budget_id)"| budgets
    payment_statements -->|"N:1 (procedure_id)"| procedures
    procedure_checkouts[procedure_checkouts] -->|"N:1 (procedure_id)"| procedures
    procedure_checkouts -->|"N:1 (point_of_sale_id)"| points_of_sale
    procedure_checkouts -->|"N:1 (financial_registry_id)"| financial_registries
    receipts[receipts] -->|"N:1 (financial_registry_id)"| financial_registries
    receipts -->|"N:1 (financial_operation_id)"| financial_operations
    orders[orders] -->|"N:1 (budget_id)"| budgets
    credits[credits] -->|"N:1 (budget_id)"| budgets
    new_bank_slips[new_bank_slips] -->|"N:1 (payment_mean_id)"| payment_means
    new_credits[new_credits] -->|"N:1 (payment_mean_id)"| payment_means
    installments -->|"N:1 (installmentable_id) [type=PaymentBook]"| payment_books[payment_books]

    %% Agenda (disponibilidade)
    users -->|"1:N (user_id)"| availabilities[availabilities]
    availabilities -->|"1:N (availability_id)"| working_intervals[working_intervals]

    %% Prescricoes
    patients -->|"1:N (patient_id)"| prescriptions[prescriptions]
    users -->|"1:N (user_id)"| prescriptions
    prescriptions -->|"1:N (prescription_id)"| prescription_medicines[prescription_medicines]
    medicine_types[medicine_types] -->|"1:N (medicine_type_id)"| prescription_medicines

    %% Documentos (assinatura)
    documents[documents] -->|"1:N (document_id)"| signed_documents[signed_documents]
    signed_documents -->|"1:N (signed_document_id)"| document_signers[document_signers]
```

### Hipoteses / heuristicas (nao-FK ou baixa aderencia)
```mermaid
flowchart TD
    %% Inferido via regra (sem FK)
    working_intervals[working_intervals] -.->|"inferido: overlap por user/clinic/weekday/hora"| time_slots[time_slots]

    %% Polimorfico (sem FK unica)
    documents[documents] -.->|"polimorfico: documentable_type+id"| budgets[budgets]
    documents -.->|"polimorfico: documentable_type+id"| prescriptions[prescriptions]
    documents -.->|"polimorfico: documentable_type+id"| evolutions[evolutions]

    %% Hipoteses fracas / a validar
    remote_transactions[remote_transactions] -.->|"baixa aderencia: procedure_id ~ budgeted_procedures.procedure_id"| budgeted_procedures[budgeted_procedures]
    procedure_commissions[procedure_commissions] -.->|"N:N? (procedure_type_id)"| budgeted_procedures
    procedure_commissions -.->|"N:N? (procedure_type_id)"| procedures[procedures]
```

## 1) Janelas temporais (CREATED_AT)
- `patients`: 2022-07-28 → 2026-01-21
- `time_slots`: 2022-07-28 → 2026-01-20
- `procedures`: 2022-08-05 → 2026-01-15
- `availabilities`: 2023-01-06 → 2026-01-21
- `working_intervals`: 2023-01-06 → 2026-01-21
- `prescriptions`: 2023-09-12 → 2026-01-21
- `prescription_medicines`: 2023-09-20 → 2026-01-21
- `medicine_types`: 2023-09-18 → 2026-01-21
- `documents`: 2022-08-05 → 2026-01-21
- `signed_documents`: 2023-05-08 → 2026-01-21
- `document_signers`: 2023-05-08 → 2026-01-21
- `budgets`: 2022-08-05 → 2026-01-15
- `financial_registries`: 2022-11-11 → 2026-01-15
- `financial_operations`: 2022-09-14 → 2026-01-15
- `budgeted_procedures`: 2022-09-16 → 2026-01-15
- `commissions`: 2023-11-10 → 2026-01-14
- `revenues`: 2022-11-22 → 2024-03-26
- `installments`: 2022-09-14 → 2024-03-26
- `transactions`: 2023-02-03 → 2026-01-15
- `registries`: 2023-02-03 → 2026-01-14
- `remote_transactions`: 2024-03-20 → 2026-01-15
- `points_of_sale`: 2023-10-20 → 2026-01-14
- `card_brand_fees`: 2023-10-20 → 2026-01-13
- `payment_methods`: 2024-08-16 → 2026-01-15
- `payment_means`: 2024-01-30 → 2026-01-14
- `payment_statements`: 2024-10-07 → 2026-01-15
- `procedure_checkouts`: 2024-09-30 → 2026-01-15
- `receipts`: 2024-08-29 → 2026-01-15
- `orders`: 2023-09-27 → 2026-01-14
- `credits`: 2023-03-04 → 2024-01-29
- `new_bank_slips`: 2022-11-11 → 2026-01-15
- `new_credits`: 2023-07-03 → 2026-01-15
- `budget_checkouts`: 2024-02-22 → 2026-01-15
- `payment_books`: 2022-11-09 → 2024-01-29
- `procedure_commissions`: 2023-11-29 → 2026-01-14
- `fees`: 2023-02-03 → 2026-01-14

---

## 2) Relacoes diretas (coverage)

### Patients ↔ Time Slots
- `time_slots.patient_id` → `patients.id`
  - not null: **15.626.495**
  - matched: **15.571.561**
  - null: **1.076.279**
  - cardinalidade: **1:N** (media **3,42** time_slots por patient; p50 **2**, p90 **6**)
  - match rate (patient_id nao nulo): **99,65%**

### Users ↔ Time Slots
- `time_slots.user_id` → `users.id`
  - not null: **9.413.232**
  - matched: **9.413.232**
  - null: **7.289.542**
  - match rate (user_id nao nulo): **100,00%**

### Time Slots ↔ Procedures
- `procedures.time_slot_id` → `time_slots.id`
  - not null: **177.619**
  - matched: **177.618**
  - null: **7.421.180**
  - match rate (time_slot_id nao nulo): ~**100%** (1 id sem pai)

### Patients ↔ Procedures
- `procedures.patient_id` → `patients.id`
  - not null: **7.598.783**
  - matched: **7.581.028**
  - null: **16**
  - match rate (patient_id nao nulo): **99,77%**

### Patients ↔ Budgets
- `budgets.patient_id` → `patients.id`
  - not null: **458.618**
  - matched: **458.602**
  - null: **0**
  - match rate (patient_id nao nulo): ~**100%** (16 ids sem pai)

### Prescriptions ↔ Prescription Medicines
- `prescription_medicines.prescription_id` → `prescriptions.id`
  - not null: **231.574**
  - matched: **231.574**
  - match rate (prescription_id nao nulo): **100,00%**

### Medicine Types ↔ Prescription Medicines
- `prescription_medicines.medicine_type_id` → `medicine_types.id`
  - not null: **231.574**
  - matched: **231.574**
  - match rate (medicine_type_id nao nulo): **100,00%**

### Documents ↔ Signed Documents
- `signed_documents.document_id` → `documents.id`
  - not null: **119.258**
  - matched: **117.956**
  - match rate (document_id nao nulo): **98,91%**

### Signed Documents ↔ Document Signers
- `document_signers.signed_document_id` → `signed_documents.id`
  - not null: **141.460**
  - matched: **141.460**
  - match rate (signed_document_id nao nulo): **100,00%**

### Availabilities ↔ Working Intervals
- `working_intervals.availability_id` → `availabilities.id`
  - availabilities com ao menos 1 intervalo: **5.782** (de **72.128**) → **8,02%**

### Budgets ↔ Financial Registries
- `financial_registries.budget_id` → `budgets.id`
  - `budget_id` not null: **296.095**
  - matched: **296.095** (match total dos nao nulos)
  - `budget_id` null: **5.649.670**
  - cardinalidade: **1:N** (media **1,18** registros por budget)
  - match rate (budgets com registro): **55,41%**

### Financial Registries ↔ Financial Operations
- `financial_operations.financial_registry_id` → `financial_registries.id`
  - not null: **6.398.056**
  - matched: **6.358.542** (parcial)
  - null: **0**
  - cardinalidade: **1:N** (media **1,07** operacoes por registro)
  - alerta: `financial_registry_id` distintos em `financial_operations` > total de `financial_registries` (indica ids sem pai)

### Financial Registries ↔ Remote Transactions
- `financial_registries.remote_transaction_id` → `remote_transactions.id`
  - not null: **74.589**
  - matched: **74.233** (parcial)
  - null: **5.871.176**

### Financial Registries ↔ Procedures
- `financial_registries.procedure_id` → `procedures.id`
  - not null: **262.347**
  - distinct `procedure_id`: **231.693**
  - matched (distintos): **231.693**
  - cardinalidade: **N:1** (media **1,13** registries por procedure)
  - match rate (procedures referenciados): **3,08%**

### Budgets ↔ Commissions
- `commissions.budget_id` → `budgets.id`
  - not null: **25.605**
  - matched: **25.605**
  - null: **19.607**
  - cardinalidade: **1:N** (media **1,01** comissoes por budget)
  - match rate (budgets com comissao): **5,59%**

### Budgets ↔ Budgeted Procedures
- `budgeted_procedures.budget_id` → `budgets.id`
  - not null: **1.158.279**
  - matched: **1.158.279**
  - cardinalidade: **1:N** (media **3,08** procedures por budget)
  - match rate (budgets com procedures): **83,23%**

### Budgeted Procedures ↔ Procedures
- `budgeted_procedures.procedure_id` → `procedures.id`
  - not null: **1.158.293**
  - distinct `procedure_id`: **947.468**
  - matched (distintos): **947.443**
  - unmatched (distintos): **25**
  - cardinalidade: **N:1** (media **1,22** budgeted_procedures por procedure)
  - match rate (procedures referenciados): **12,61%**

### Budgets ↔ Budget Checkouts
- `budget_checkouts.budget_id` → `budgets.id`
  - not null: **151.051**
  - matched: **151.050**
  - null: **0**
  - cardinalidade: **1:N** (media **1,04** checkouts por budget)
  - match rate (budgets com checkout): **32,01%**

Nota operacional (status):
- A conversao de checkout (intencao/metadata) para registros operacionais (`budget_checkouts`, `financial_registries`, `financial_operations`) e **fortemente determinada pelo `status` do budget**.
- `finished` apresenta cobertura ~total; `created/pending/draft` tem cobertura baixa.

### Budget Checkouts ↔ Financial Registries
- `budget_checkouts.financial_registry_id` → `financial_registries.id`
  - not null: **79.748**
  - matched: **79.743**
  - null: **71.303**
  - cardinalidade: **N:1** (media **1,00** checkout por registro)
  - match rate (registries com checkout): **1,34%**

### Budget Checkouts ↔ Points of Sale
- `budget_checkouts.point_of_sale_id` → `points_of_sale.id`
  - not null: **20.577**
  - matched: **20.576**
  - null: **130.474**
  - cardinalidade: **N:1** (media **19,90** checkouts por POS)
  - match rate (POS usados em checkout): **26,32%**

### Budgets ↔ Revenues
- `budgets.revenue_id` → `revenues.id`
  - not null: **186**
  - matched: **117**
  - null: **451.771**
  - **Cobertura baixa** e `revenues` termina em 2024-03.

### Transactions ↔ Financial Operations
- `transactions.financial_operation_id` → `financial_operations.id`
  - not null: **48.471**
  - matched: **48.471**
  - null: **16.960**
  - cardinalidade: **N:1** (media **1,00** transacao por operacao)
  - match rate (operacoes referenciadas): **0,76%**

### Transactions ↔ Installments
- `transactions.installment_id` → `installments.id`
  - not null: **5.670**
  - matched: **5.670**
  - null: **59.761**
  - cardinalidade: **N:1** (media **1,00** transacao por parcela)
  - match rate (installments referenciados): **1,30%**

### Installments ↔ Budgets
- `installments.installmentable_type` (distribuicao): `Revenue`, `Expense`, `PaymentBook`, `Credit`
  - **Nenhum** `installmentable_type` do tipo `Budget` (match = 0)
  - Implica: `installments` **nao aponta para budgets** via `installmentable_id`.

### Installments ↔ Payment Books
- `installments.installmentable_type = PaymentBook` → `payment_books.id`
  - `payment_book` rows: **43.042**
  - matched: **43.042**
  - cardinalidade: **1:N** (media **8,89** installments por payment_book)
  - match rate (payment_books referenciados): **99,24%**

### Payment Means ↔ Financial Operations
- `payment_means.financial_operation_id` → `financial_operations.id`
  - not null: **273.916**
  - matched: **273.916**
  - match rate: **100%**
  - `financial_operations.payment_method` (distribuicao nos matches): `bank_slip` **213.756**, `others` **59.613**, `pix` **170**
  - `payment_method` nulo nos matches: **369**
  - cobertura: **4.217** clinicas

### Payment Statements ↔ Financial Operations
- `payment_statements.financial_operation_id` → `financial_operations.id`
  - not null: **829.148**
  - matched: **829.142**
  - null: **0**
  - cardinalidade: **N:1** (media **1,00** payment_statements por operacao)
  - match rate (financial_operations referenciadas): **12,96%**

### Payment Statements ↔ Budgets
- `payment_statements.budget_id` → `budgets.id`
  - not null: **193.273**
  - matched: **193.272**
  - null: **635.875**
  - cardinalidade: **N:1** (media **1,44** payment_statements por budget)
  - match rate (budgets com statement): **42,76%**

### Payment Statements ↔ Procedures
- `payment_statements.procedure_id` → `procedures.id`
  - not null: **196.701**
  - matched: **196.699**
  - null: **632.447**
  - cardinalidade: **N:1** (media **1,08** payment_statements por procedure)
  - match rate (procedures referenciados): **2,62%**

### Procedure Checkouts ↔ Procedures
- `procedure_checkouts.procedure_id` → `procedures.id`
  - not null: **232.948**
  - matched: **232.948**
  - null: **0**
  - cardinalidade: **N:1** (media **1,00** checkouts por procedure)
  - match rate (procedures referenciados): **3,10%**

### Procedure Checkouts ↔ Financial Registries
- `procedure_checkouts.financial_registry_id` → `financial_registries.id`
  - not null: **211.374**
  - matched: **211.374**
  - null: **21.574**
  - cardinalidade: **N:1** (media **1,00** checkouts por registry)
  - match rate (registries referenciados): **3,55%**

### Procedure Checkouts ↔ Points of Sale
- `procedure_checkouts.point_of_sale_id` → `points_of_sale.id`
  - not null: **21.922**
  - matched: **21.919**
  - null: **211.026**
  - cardinalidade: **N:1** (media **26,35** checkouts por POS)
  - match rate (POS usados em checkout): **21,18%**

### Receipts ↔ Financial Registries
- `receipts.financial_registry_id` → `financial_registries.id`
  - not null: **5.584**
  - matched: **5.584**
  - null: **0**
  - cardinalidade: **N:1** (media **1,09** receipts por registry)
  - match rate (registries referenciados): **0,09%**

### Receipts ↔ Financial Operations
- `receipts.financial_operation_id` → `financial_operations.id`
  - not null: **5.579**
  - matched: **5.579**
  - null: **5**
  - cardinalidade: **N:1** (media **1,00** receipts por operacao)
  - match rate (financial_operations referenciadas): **0,09%**

### Orders ↔ Budgets
- `orders.budget_id` → `budgets.id`
  - not null: **11**
  - matched: **11**
  - null: **1.017**
  - cardinalidade: **N:1** (media **1,00** orders por budget)
  - match rate (budgets com order): **0,0024%**

### Credits ↔ Budgets
- `credits.budget_id` → `budgets.id`
  - not null: **1.475**
  - matched: **1.475**
  - null: **14.933**
  - cardinalidade: **N:1** (media **1,05** credits por budget)
  - match rate (budgets com credit): **0,31%**

### New Bank Slips ↔ Payment Means
- `new_bank_slips.payment_mean_id` → `payment_means.id`
  - not null: **202.193**
  - matched: **202.088**
  - null: **0**
  - cardinalidade: **N:1** (media **1,00** slips por payment_mean)
  - match rate (payment_means referenciados): **73,76%**

### New Credits ↔ Payment Means
- `new_credits.payment_mean_id` → `payment_means.id`
  - not null: **72.246**
  - matched: **72.246**
  - null: **0**
  - cardinalidade: **N:1** (media **1,00** credits por payment_mean)
  - match rate (payment_means referenciados): **26,38%**

### Registries ↔ Transactions
- `registries.transaction_id` → `transactions.id`
  - not null: **48.468**
  - matched: **48.468**
  - null: **426**
  - cardinalidade: **1:1** (media **1,00** registry por transacao)
  - match rate (transactions referenciadas): **74,08%**

### Remote Transactions ↔ Budgets
- `remote_transactions.budget_id` → `budgets.id`
  - not null: **805**
  - matched: **805**
  - null: **96.703**
  - cardinalidade: **1:N** (media **1,01** remote_tx por budget)
  - match rate (budgets com remote_tx): **0,18%**

### Remote Transactions ↔ Points of Sale
- `remote_transactions.point_of_sale_id` → `points_of_sale.id`
  - not null: **97.508**
  - matched: **97.508** (match total)
  - cardinalidade: **N:1** (media **58,74** remote_tx por POS)
  - match rate (POS usados em remote_tx): **42,26%**

### Card Brand Fees ↔ Points of Sale
- `card_brand_fees.point_of_sale_id` → `points_of_sale.id`
  - `points_of_sale` distintos: **3.928**
  - com fee associado: **2.327**
  - cardinalidade: **1:N** (media **9,17** fees por POS)
  - match rate (POS com fee): **59,32%**

### (Hipotese fraca) Remote Transactions ↔ Budgeted Procedures
- `remote_transactions.procedure_id` → `budgeted_procedures.procedure_id`
  - not null: **1.159**
  - matched: **32**
  - **Baixa aderencia** (provavel chave nao compartilhada).

### Fees ↔ Transactions
- `fees.transaction_id` → `transactions.id`
  - not null: **64.530**
  - matched: **64.529**
  - null: **0**
  - cardinalidade: **1:N** (media **1,32** fees por transacao)
  - match rate (transactions com fee): **74,74%**

### Procedure Commissions (sem FK direta observada)
- `procedure_commissions.procedure_type_id` esta sempre preenchido (**0 nulos**).
- Relacao direta com budgets ainda nao observada nas tabelas origin.

### (Hipotese) Procedure Commissions ↔ Procedures (procedure_type_id)
- `procedure_commissions.procedure_type_id` → `procedures.procedure_type_id`
  - tipos distintos em `procedure_commissions`: **10.293**
  - tipos distintos em `procedures`: **699.038**
  - matched (distintos): **10.286**
  - unmatched (distintos): **7**
  - cardinalidade: **N:N?** (media **1,22** commissions por tipo)
  - match rate (procedure_type em procedures): **1,47%**

---

## 3) Observacoes historicas
- `revenues` e `installments` **param** em 2024-03, enquanto `budgets`, `financial_*` e `remote_transactions` continuam ate 2026.
- `payment_means` inicia em 2024 (nao cobre todo o historico).
- `remote_transactions` inicia em 2024-03 (nao cobre fases iniciais do historico).

## 3.1) Sinais adicionais (payment_means)
- `financial_registries.payment_mean_id` existe como FK candidata (nao validada aqui).
- `new_bank_slips.payment_mean_id` e `new_credits.payment_mean_id` existem como FK candidatas (nao validada aqui).

---

## 4) Novas tabelas candidatas (DASH_PRODUCTION)
Encontradas via `INFORMATION_SCHEMA` com potencial de relacionamento:
- `BUDGET_CHECKOUTS`
- `PAYMENT_BOOKS`
- `PROCEDURE_COMMISSIONS`
- `FEES`
- `INVENTORY_TRANSACTIONS`
- `INVENTORY_ITEMS` (via `INVENTORY_TRANSACTIONS.INVENTORY_ITEM_ID`)
- `NPS_FEEDBACKS` (provavel fora do escopo financeiro direto)

Sugestao: avaliar `BUDGET_CHECKOUTS` e `PAYMENT_BOOKS` primeiro.

---

## 5) Hipoteses de relacao (a validar)
- `transactions` e `registries` parecem formar uma trilha operacional auxiliar (nao ligada diretamente a `budgets`).
- `installments` parece ligar a `Revenue/Expense/PaymentBook/Credit` (nao a `Budget`).
- `working_intervals` ↔ `time_slots` (inferido, sem FK): overlap por `clinic_id`, `user_id`, dia da semana e janela de horario (cobertura ~**11%** de time_slots).
- `documents` tem relacao **polimorfica** (`documentable_type` + `documentable_id`) com entidades como `budgets`, `prescriptions` e `evolutions` (validar match rates por tipo).
- `remote_transactions.procedure_id` → `budgeted_procedures.procedure_id`: **baixa aderencia** (nao usar como FK).
- `procedure_commissions.procedure_type_id` → `procedures.procedure_type_id`: candidato N:N (precisa validacao de semantica e utilidade analitica).