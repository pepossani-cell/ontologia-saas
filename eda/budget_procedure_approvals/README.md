## EDA — Budget/Procedure approvals → `FINANCIAL_REGISTRIES` / `FINANCIAL_OPERATIONS`

### Objetivo
Entender **de que modo**:
- **Budgets “aprovados”** e
- **Procedures (via checkout)**  
produzem `FINANCIAL_REGISTRIES` (evento) e `FINANCIAL_OPERATIONS` (linhas/parcelas), segmentando por:
- **data** (mês),
- **kind** (`revenue`/`expense`) e
- **método de pagamento** (`payment_method` / `pay_mean`).

### Fontes e chaves (o “como ligar”)
- **Budget**: `CAPIM_DATA.DASH_PRODUCTION.BUDGETS` (`id`, `status`)
- **Budget checkout (execução)**: `...BUDGET_CHECKOUTS` (`budget_id`, `financial_registry_id`)
- **Procedure checkout (execução)**: `...PROCEDURE_CHECKOUTS` (`procedure_id`, `financial_registry_id`, `point_of_sale_id`)
- **Evento financeiro**: `...FINANCIAL_REGISTRIES` (`id`, `budget_id`, `procedure_id`, `kind`, `source`, `registry_type`, `created_at`)
- **Operação financeira**: `...FINANCIAL_OPERATIONS` (`financial_registry_id`, `payment_method`, `pay_mean`)

### Definições (usadas nesta EDA)
- **Budget “aprovado” (proxy canônico)**: `BUDGETS.status = 'finished'`
  - Motivação: nos dados, é o status que explica a conversão para `FINANCIAL_*` (ver também `docs/reference/BUDGETS_METADATA_CHECKOUTS_V1.md`).
- **Data do evento**: `DATE_TRUNC('month', FINANCIAL_REGISTRIES.created_at)`.
- **Método de pagamento**: `FINANCIAL_OPERATIONS.payment_method` + `FINANCIAL_OPERATIONS.pay_mean`.
- **Kind**: `FINANCIAL_REGISTRIES.kind` (esperado: `revenue`/`expense`).

### Como reproduzir
- As queries estão no `eda/budget_procedure_approvals/scratchpad.sql`, seção marcada por:
  - `BEGIN_EDA_PROC_BUDGET_TO_FINOPS` / `END_EDA_PROC_BUDGET_TO_FINOPS`
- Rodar no Snowflake via conector local (mesmo padrão já usado no repo).

### Gráfico temporal (budget ↔ financial_registry)
Arquivo: `budget_finreg_timeseries.png`

O gráfico mostra, mês a mês e por `payment_method`:
- **barras (eixo esquerdo)**: quantidade de **budgets** (distintos) que aparecem associados a ao menos um `financial_registry_id`.
- **linhas/áreas (eixo direito)**: quantis do `FINANCIAL_REGISTRIES.amount` em **reais** \((/100)\) para os registries desse método:
  - linha sólida: **p50**
  - faixa: **p25–p75**
  - linha tracejada: **p90**

![Budget x financial_registry (timeseries)](plots/budget_finreg_timeseries.png)

### Gráfico temporal (procedure ↔ financial_registry)
Arquivo: `procedure_finreg_timeseries.png`

O gráfico mostra, mês a mês e por `payment_method`:
- **barras (eixo esquerdo)**: quantidade de **procedures** (distintos) com `PROCEDURE_CHECKOUTS.financial_registry_id` preenchido.
- **linhas/áreas (eixo direito)**: quantis do `FINANCIAL_REGISTRIES.amount` em **reais** \((/100)\) para os registries desses procedimentos:
  - linha sólida: **p50**
  - faixa: **p25–p75**
  - linha tracejada: **p90**

![Procedure x financial_registry (timeseries)](plots/procedure_finreg_timeseries.png)

### Gráfico comparativo (budgets vs procedures)
Arquivo: `budget_vs_procedure_comparison.png`

O gráfico é **segmentado por `payment_method`** (facetas em grid 3 colunas), mostrando em cada faceta:
- **Eixo esquerdo (linhas)**: volume mensal de:
  - budgets finalizados que geraram `FINANCIAL_REGISTRIES` (linha azul)
  - procedures com checkout que geraram `FINANCIAL_REGISTRIES` (linha laranja)
- **Eixo direito (linhas/áreas)**: distribuição do valor em **reais** \((/100)\) para budgets e procedures:
  - linha sólida: **p50**
  - faixa: **p25–p75**
  - linha tracejada: **p90**
- **Meio (série temporal)**: distribuição temporal de procedures por budget (quantis p25/p50/p75/p90) ao longo dos meses.
- **Base (histograma)**: distribuição global do número de procedimentos por budget (usando `BUDGETS.metadata:procedures`) com bins: **1, 2, 3, 4+** (não segmentado por método).

Os métodos são ordenados por representatividade histórica (percentual no título de cada faceta). A primeira faceta inclui uma legenda explicando as curvas de volume e valores.

![Budget vs procedure comparison](plots/budget_vs_procedure_comparison.png)

### Hipótese: mais procedures aprovados → mais agendas pós
Arquivo: `procedures_post_time_slots_hypothesis.png`

O gráfico compara a mediana (p50) e cauda (p90) de agendas **pós-budget** por
`clinic_id + patient_id`, segmentado pelo número de procedures aprovados (bins)
e status do budget (aprovado vs não aprovado), **apenas com dados naturais**.

![Procedures vs time slots (hipótese)](plots/procedures_post_time_slots_hypothesis.png)

---

## Achados (observado nos dados)

### 1) Budgets por `status`: conversão para `FINANCIAL_*`
Budget-level usando `FINANCIAL_REGISTRIES.budget_id` (e finops via `financial_registry_id`):

| status | budgets | % com finreg | % com finop | p50 finregs/budget | p90 finregs/budget | p50 finops/budget | p90 finops/budget |
|---|---:|---:|---:|---:|---:|---:|---:|
| finished | 245.704 | 96,98% | 95,83% | 1 | 2 | 1 | 3 |
| analyzing | 274 | 54,01% | 54,01% | 1 | 1 | 1 | 1 |
| pending | 58.019 | 1,17% | 1,17% | 0 | 0 | 0 | 0 |
| created | 40.155 | 0,65% | 0,64% | 0 | 0 | 0 | 0 |
| draft | 62.329 | 0,13% | 0,10% | 0 | 0 | 0 | 0 |
| NULL | 2.902 | 0,03% | 0,03% | 0 | 0 | 0 | 0 |

Leitura: **`finished` é o gatilho dominante** para geração de finreg/finop.

### 2) Budgets finished: “modo” de produção (via `BUDGET_CHECKOUTS` vs link direto)
Para budgets `finished`:
- **56,77%** têm ao menos 1 linha em `BUDGET_CHECKOUTS`.
- **28,10%** têm `BUDGET_CHECKOUTS.financial_registry_id` preenchido (checkout “linkado” ao registry).
- **96,98%** têm finreg via **`FINANCIAL_REGISTRIES.budget_id`**.

Leitura: a produção de finreg/finop para budgets finished aparece majoritariamente **via `FINANCIAL_REGISTRIES.budget_id`**, e **não necessariamente** via FK preenchida em `BUDGET_CHECKOUTS.financial_registry_id`.

### 3) Budgets finished: `kind × payment_method × pay_mean` (distribuição global; grão finop)
Top combinações por volume de **finops**:
- **revenue**
  - `credit_card` + `manual`: **112.981**
  - `cash` + `manual`: **73.537**
  - `pix` + `manual`: **71.772**
  - `wire_transfer` + `manual`: **41.218**
  - `others` + `manual`: **36.387**
  - `bank_slip` + `bank_slip`: **34.514**
- **expense**
  - `payment_method = NULL` + `pay_mean = none`: **22.445**
  - `credit_card` + `none`: **10.200**

Leitura: budgets finished geram **revenue** (pagamentos do tratamento) e também um bloco relevante de **expense** (ex.: fees/commission), com padrão de `pay_mean = none` nas despesas.

---

## Achados (procedures via `PROCEDURE_CHECKOUTS`)

### 4) Procedures: drift temporal do “output” para `FINANCIAL_*`
Por mês de `PROCEDURE_CHECKOUTS.created_at`:
- **2024-10 a 2024-12**: 100% dos checkouts estão como `__NO_FINREG__` (sem `financial_registry_id`).
- **2025-01**: mês misto (ainda há volume grande sem finreg, mas já existe geração com finreg/finop).
- **2025-02 em diante**: geração passa a ser consistente, com `FINANCIAL_REGISTRIES.source = 'procedure'`, `registry_type = 'manual'` e `kind = 'revenue'` dominando.

Exemplo de mudança (contagens aproximadas):
- 2024-10: **3.579** checkouts sem finreg.
- 2025-02: **10.339** (procedure/manual/revenue) + **75** (procedure/point_of_sale/revenue) com finreg.

### 5) Procedures: `kind × payment_method × pay_mean` (distribuição global; grão checkout com finreg)
Padrão observado:
- `kind` é **praticamente 100% `revenue`**.
- `pay_mean` é majoritariamente **`manual`**.

Top combinações (procedure_checkouts com finreg):
- `pix` + `manual`: **82.257**
- `credit_card` + `manual`: **64.423**
- `cash` + `manual`: **45.089**
- `others` + `manual`: **19.362**
- `debit_card` + `manual`: **17.018**

Sinal de POS (por amostras mensais): POS aparece principalmente com métodos de cartão (ex.: `credit_card`, `debit_card`), enquanto `pix/cash` tendem a não ter POS.

---

## Hipóteses (a confirmar)
- **Por que 2025-02 é o “ponto de virada”** para procedures (rollout/pipeline novo, backfill ou mudança de fluxo na UI).
- **Por que** `BUDGET_CHECKOUTS.financial_registry_id` tem baixa cobertura mesmo com budgets `finished` quase sempre gerando finregs (possível execução parcial, ou FK não preenchida em certos caminhos).

