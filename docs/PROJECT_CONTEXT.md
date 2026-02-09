## Contexto do projeto (AI-first) — Ontologia do SaaS (Capim)
> Público-alvo: agentes de IA e pessoas técnicas.  
> Comece por: `docs/START_HERE.md`.

### Propósito deste arquivo
Este documento posiciona o repositório `ontologia-cf` como **fonte de contexto do SaaS como um todo** (não apenas financial_ops).

Ele serve para:
- **mapear entidades canônicas** (Snowflake) e suas relações;
- registrar **guardrails** (tipos, nulos, drifts, armadilhas de modelagem);
- orientar exploração **Snowflake-first** e navegação do repo (AI-first).

---

### Escopo (SaaS inteiro)
O repo cobre o SaaS da Capim como um **sistema de entidades conectadas** (clínicas, pacientes, agenda, procedimentos, orçamentos, pagamentos, crédito, conciliação/financeiro, integrações).

> Observação: `financial_ops` continua sendo um “capítulo” profundo (ver `docs/reference/FINANCIAL_OPS_CORE.md`), mas o objetivo agora é conectar esse capítulo ao resto do SaaS.

---

### Contexto de negócio (SaaS odontológico)
- O SaaS é o “sistema operacional” de clínicas/dentistas, e também **canal orgânico** de distribuição de produtos financeiros da Capim (BNPL e POS/Capininha).
- `clinic_id` nasce no **signup** e **não é desativado**; após o trial, a clínica precisa assinar um plano para usar o sistema.
- “Clínica” é **heterogênea**: desde dentistas prestadores/autônomos até redes franqueadas (segmentação via `business_segmentation` na MRI).

---

### Jornada (modelo abstrato)
Funil conceitual: **captação → agenda → negociação → tratamento → financeiro**.
- A ordem entre **captação** e **agenda** pode se inverter (paciente pode nascer junto do agendamento).
- **Negociação e tratamento** podem se fundir em casos simples (ex.: profilaxia realizada no mesmo atendimento).
- O SaaS historicamente tem engajamento mais forte em **Agenda** e **Tratamento**.

---

### Definições operacionais (primeiras versões)
- **Captação**:
  - `patient_id` criado **sem sinais de importação em massa**.
  - **Primeiro agendamento** da vida do paciente na clínica (event_kind `appointment`), com comparecimento observado ou inferido.
- **Lead**:
  - paciente criado **sem registros associados** (especialmente `time_slots` e `procedures`) e **sem evidência de migração**.
- **Tratamento**:
  - não há “fim” explícito; proxy: **data do procedimento mais recente** do paciente.
- **Negociação**:
  - proxy padrão: `budgets.status='finished'`.
  - fallback: existência de procedimentos associados criados **após** o budget.

---

### Migrações (guardrail crítico)
- Migrações de sistemas legados existem e podem gerar **criações em massa**.
- Fontes canônicas de migração:
  - `CAPIM_DATA.DASH_PRODUCTION.MIGRATION_SOLICITATIONS`
  - `CAPIM_DATA.DASH_PRODUCTION.MIGRATION_SOLICITATION_FILES`
  - `CAPIM_DATA.CAPIM_ANALYTICS.CLINICS`
- Além das tabelas de migração, validar **picos outliers** por clínica/entidade.

---

### Agenda e comparecimento
- `time_slots.attended` é confiável quando preenchido, mas é **esparso**.
- Regra de inferência: comparar `time_slots` com registros próximos no tempo (ex.: `procedures`) para o mesmo `patient_id`.
- `event_kind` a descartar: `blocked`, `birthday`.

---

### Tratamento: textos e documentos
- **Observations**: texto livre associado a paciente (tabela histórica; possível descontinuação).
- **Annotations**: texto livre associado a paciente (substituta provável).
- **Evolutions**: texto livre “definitivo” (tende a não ser editável; validar).
- **Documents**: arquivos ou documentos redigidos para tratamento/negociação.
- **Prescriptions**: receitas médicas.

---

### Financeiro (pagar/receber)
- Contas a pagar: usar `EXPENSES` (manual) + `FINANCIAL_*` para o fluxo financeiro.

---

### Como este repo está organizado
- **`queries/origin/`**: *mirrors canônicos* (SQL “fonte do SaaS” no Snowflake).  
  - Padrão: `dash_production_<tabela>.sql` / `source_dash_<entidade>.sql`.  
  - Uso: servir como base para auditoria, perfis, catálogos e views.
- **`queries/audit/`**: queries de sanidade/investigação (perfil, domínios, drift, linkage).
- **`queries/views/`**: views de consumo/normalização (quando necessário).
- **`docs/reference/`**: documentação por entidade (schema, domínios, relações, achados).
- **`docs/figures/generated/`**: figuras geradas por scripts (reprodutíveis; ver `docs/figures/README.md`).

---

### Domínios e entidades canônicas (visão prática)
Abaixo está o “mapa mental” inicial por domínio, com exemplos de mirrors em `queries/origin/`.

#### SaaS core — Clínica, Paciente e Agenda
- **Pacientes**: `DASH_PRODUCTION.PATIENTS` → `queries/origin/source_dash_patients.sql`
- **Observações (prontuário/notas)**: `DASH_PRODUCTION.OBSERVATIONS` → `queries/origin/source_dash_observations.sql`
- **Agenda (slots/eventos)**: `DASH_PRODUCTION.TIME_SLOTS` → `queries/origin/source_dash_time_slots.sql`
- **Catálogo de procedimentos (tipos)**: `DASH_PRODUCTION.PROCEDURE_TYPES` → `queries/origin/source_dash_procedure_types.sql`
- **Procedimentos**: `DASH_PRODUCTION.PROCEDURES` → `queries/origin/dash_production_procedures.sql`

#### Orçamentos e checkouts (intenção vs execução)
- **Orçamentos**: `DASH_PRODUCTION.BUDGETS` → `queries/origin/dash_production_budgets.sql`
- **Checkouts operacionais do orçamento**: `DASH_PRODUCTION.BUDGET_CHECKOUTS` → `queries/origin/dash_production_budget_checkouts.sql`
- **Procedimentos orçados**: `DASH_PRODUCTION.BUDGETED_PROCEDURES` → `queries/origin/dash_production_budgeted_procedures.sql`
- **Checkouts por procedimento**: `DASH_PRODUCTION.PROCEDURE_CHECKOUTS` → `queries/origin/dash_production_procedure_checkouts.sql`

#### Pagamentos, instrumentos e conciliação (camada de execução)
- **Payment books**: `DASH_PRODUCTION.PAYMENT_BOOKS` → `queries/origin/dash_production_payment_books.sql`
- **Parcelas**: `DASH_PRODUCTION.INSTALLMENTS` → `queries/origin/dash_production_installments.sql`
- **Boletos (novo fluxo)**: `DASH_PRODUCTION.NEW_BANK_SLIPS` → `queries/origin/dash_production_new_bank_slips.sql`
- **Meios de pagamento**: `DASH_PRODUCTION.PAYMENT_MEANS` → `queries/origin/dash_production_payment_means.sql`
- **Extratos**: `DASH_PRODUCTION.PAYMENT_STATEMENTS` → `queries/origin/dash_production_payment_statements.sql`
- **Recebíveis / recibos**: `DASH_PRODUCTION.RECEIPTS` → `queries/origin/dash_production_receipts.sql`
- **Transações / remotas**: `DASH_PRODUCTION.TRANSACTIONS`, `DASH_PRODUCTION.REMOTE_TRANSACTIONS` → `queries/origin/dash_production_transactions.sql`, `queries/origin/dash_production_remote_transactions .sql`

#### Financeiro (financial_ops) — registros e operações
- **Operações financeiras**: `DASH_PRODUCTION.FINANCIAL_OPERATIONS` → `queries/origin/dash_production_financial_operations.sql`
- **Registros financeiros**: `DASH_PRODUCTION.FINANCIAL_REGISTRIES` → `queries/origin/dash_production_financial_registries.sql`
- **Registries (outro grão/entidade)**: `DASH_PRODUCTION.REGISTRIES` → `queries/origin/dash_production_registries.sql`
- **Taxas e comissões**: `DASH_PRODUCTION.FEES`, `DASH_PRODUCTION.COMMISSIONS`, `DASH_PRODUCTION.PROCEDURE_COMMISSIONS` → `queries/origin/dash_production_fees.sql`, `queries/origin/dash_production_commissions.sql`, `queries/origin/dash_production_procedure_commissions.sql`
- **Bandeiras e taxas**: `DASH_PRODUCTION.CARD_BRAND_FEES` → `queries/origin/dash_production_card_brand_fees .sql`
- **Maquininha (POS)**: `DASH_PRODUCTION.POINTS_OF_SALE` → `queries/origin/dash_production_points_of_sale.sql`

#### Crédito e pedidos (quando aplicável)
- **Créditos**: `DASH_PRODUCTION.CREDITS`, `DASH_PRODUCTION.NEW_CREDITS` → `queries/origin/dash_production_credits.sql`, `queries/origin/dash_production_new_credits.sql`
- **Orders**: `DASH_PRODUCTION.ORDERS` → `queries/origin/dash_production_orders.sql`
- **Revenues**: `DASH_PRODUCTION.REVENUES` → `queries/origin/dash_production_revenues.sql`

#### Integrações / Payfac
- **Payfac (analytics)**: `CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS` → `queries/origin/capim_analytics_payfac_transactions.sql`
- **Payfac (staging)**: `SOURCE_STAGING.PAYFAC_TRANSACTIONS` → `queries/origin/source_staging_payfac_transactions.sql`

---

### Chaves e relacionamentos (heurísticas canônicas)
- **`clinic_id`**: chave mais transversal (une grande parte do SaaS).
- **`patient_id`**: une paciente ↔ observações ↔ agenda (e eventualmente procedimentos).
- **`budget_id`**: une orçamento ↔ checkouts ↔ procedimentos orçados ↔ (às vezes) registries.
- **`financial_registry_id`**: prefira via **tabelas operacionais** (ex.: `budget_checkouts.financial_registry_id`) em vez de depender de campos nulos em `budgets`.

> Regras de ouro:
>- Para métricas de tempo, comece por `created_at` e valide se existe “timestamp de negócio” melhor (muitas entidades não têm).
>- Sempre validar cobertura de joins (1:1 vs 1:N vs N:N) antes de concluir causalidade.

---

### Tempo e fuso horário
- O padrão das tabelas é `TIMESTAMP_NTZ` no Snowflake.
- Em extrações “source_*” (como `source_dash_*`), pode haver normalização manual para `America/Sao_Paulo` (ex.: `dateadd('hour', -3, ...)`).  
  **Guardrail:** documentar quando isso ocorrer e manter consistência dentro de um mesmo dataset.

---

### Guardrails (AI-first / Snowflake-first)
- **Snowflake-first**: investigações e validações via SQL no Snowflake (perfils completos, não amostras locais).
- **Drift-aware**: mudanças de comportamento ao longo do tempo devem ser registradas em `docs/reference/` e/ou `queries/audit/`.
- **Documentar “snapshot vs histórico”**: fontes snapshot (ex.: MRI/`CLINIC_MOST_RELEVANT_INFO`) não são “as-of”.

---

### Onde estão os achados canônicos (atalhos)
- **Contexto geral do SaaS (este doc)**: `docs/PROJECT_CONTEXT.md`
- **Capítulo financeiro aprofundado**: `docs/reference/FINANCIAL_OPS_CORE.md`
- **Mapa de relações**: `docs/reference/RELATIONSHIPS_MAP.md`
- **Documentação por entidade**: `docs/reference/*.md`
- **Queries canônicas (mirrors)**: `queries/origin/*.sql`
