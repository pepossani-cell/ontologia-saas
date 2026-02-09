# Contrato do dataset — `window__divide_balcao__wide_summary__v1`

Este documento define o **contrato estável** do output “wide” usado no monitoramento de **TAG × Payfac × POS (Capininha)**, com foco em:
- grão e parâmetros (janelas móveis 7/15/30d)
- convenções de nulos/zeros
- colunas mínimas e semântica dos principais flags
- definições de tempo (mês ancorado vs janela móvel)
- notas de “divide balcão” (TAG-first + SaaS + sinais POS via checkouts/finreg/finops)

> Objetivo prático: quando o SQL mudar, ajustar **este contrato** e evitar espalhar a semântica em múltiplos lugares.

---

## C0) Grão, parâmetros e convenções

### C0.1) Grão e parâmetros
- **Grão**: 1 linha por `clinic_id × window_end × window_days`.
- **Janelas padrão**: `window_days ∈ {7, 15, 30}` com `window_end = CURRENT_DATE()` (por padrão).
- **Parâmetro**: `saas_min_tx_per_source = K` (anti-ruído para SaaS via `REMOTE_TRANSACTIONS`).

### C0.2) Convenções de nulos/zeros
- **Counts/amounts**: quando a fonte não tem evidência no período, **COALESCE para 0**.
- **Percentuais (shares)**: podem ser **NULL** quando o denominador é 0 (evita “0%” enganoso).
- **Flags**: derivadas a partir de counts/amounts (ex.: `> 0`) e retornadas como boolean.

### C0.3) Colunas mínimas (v1)
Identificação:
- `clinic_id`, `window_end`, `window_days`

Vínculo + atividade Capininha (Payfac):
- `has_capim_pos_snapshot`
- `payfac_first_tx_at`, `payfac_last_tx_at`
- `payfac_active_window`, `payfac_tx_cnt_window`, `payfac_amount_sum_window`

TAG (janela + contexto):
- `tag_visibility_class_window` (`tag_contemporary_settled` | `tag_only_outside_window` | `tag_absent`)
- `tag_has_ever`, `tag_has_capimpos_ever`
- `tag_last_seen_settlement_date`, `tag_last_seen_due_date`
- `tag_has_settled_in_window`
- `tag_settled_amount_total`, `tag_settled_amount_capim`, `tag_settled_amount_other`, `tag_settled_pct_other`
- `tag_has_other_debtor_settled_in_window`, `tag_settled_n_other_debtors`
- `tag_top_other_debtor_1`, `tag_top_other_debtor_1_name`, `tag_top_other_debtor_1_pct_within_other`

SaaS (cadastro de POS; “capacidade instalada”):
- `pos_registry_total_cnt`, `pos_registry_active_cnt`
- `pos_registry_distinct_sources_total`, `pos_registry_distinct_sources_active`, `pos_registry_has_multi_source_active`
- `pos_registry_active_cnt_capim`, `pos_registry_active_cnt_non_capim`, `pos_registry_has_non_capim_active`
- `pos_created_cnt_window`, `pos_created_distinct_sources_window`
- `pos_created_cnt_window_capim`, `pos_created_cnt_window_non_capim`, `pos_created_distinct_sources_window_non_capim`

SaaS (operacional; proxy “clínica viva”):
- `saas_time_slots_appointments_cnt_window`, `saas_time_slots_distinct_patients_cnt_window`
- `saas_patients_created_cnt_window`, `saas_patients_created_import_cnt_window`
- `saas_alive_window`

SaaS (transacional; proxy via remote):
- `saas_tx_cnt_window`, `saas_amount_sum_window`, `saas_distinct_pos_sources_window`, `saas_has_multi_source_window`
- `saas_top_source_1`, `saas_top_source_1_pct_tx`

---

## C1) Tempo: mês ancorado vs janela móvel
Usaremos duas noções, em paralelo:
- **Mês ancorado**: `anchor_month = DATE_TRUNC('month', <data>)` (ex.: último mês fechado).
- **Janela móvel (recência)**: últimos `N` dias (ex.: 7/15/30), com `window_end = CURRENT_DATE()` ou outra data de corte.

> Regra prática: tudo que for **“status no mês”** usa `anchor_month`. Tudo que for **“está ativo agora”** usa janela móvel.

## C2) Atividade Capininha (Payfac)
Definição padrão:
- `payfac_active_window_Nd = COUNT(DISTINCT payfac_transaction_id) FILTER (WHERE status='processed' AND payfac_transaction_date >= window_end - N) > 0`
- `payfac_active_anchor_month = COUNT(DISTINCT payfac_transaction_id) FILTER (WHERE status='processed' AND DATE_TRUNC('month', payfac_transaction_date)=anchor_month) > 0`

Âncoras:
- `payfac_first_tx_at = MIN(payfac_transaction_date) FILTER (WHERE status='processed')`
- `payfac_second_tx_at = 2ª menor payfac_transaction_date FILTER (WHERE status='processed')` (dedup por `payfac_transaction_id`)
- `payfac_last_tx_at  = MAX(payfac_transaction_date) FILTER (WHERE status='processed')`

Interpretação (para U1=`has_capim_pos`):
- **Ativação Payfac (critério recomendado / mais fidedigno)**:
  - `payfac_activated_at = payfac_second_tx_at`
  - Racional: a **1ª transação pode ser um teste** (pré‑entrega/instalação da maquininha). Usar a 2ª reduz falso‑positivo de “ativou”.
- **Nunca ativou**: `payfac_activated_at IS NULL`
- **Já ativou**: `payfac_activated_at IS NOT NULL`
- **Ativa**: `payfac_active_window_30d=TRUE` (ou janela escolhida)

## C3) Presença TAG “no mês” (camadas)
Como já discutido na investigação, “presença TAG” é sensível a **data** e **status**.

TL;DR (o mais importante):
- **`settled`** = **realizado/liquidado** (confirmação; “já aconteceu”).
- **`total`** = **agenda/posição** (sinal antecipado; “planejado/estoque”, não confirmação).
- Evite misturar: use `settled` como confirmação e `total` como “early/leading signal”.

Guardrail adicional (crítico):
- Em `status='total'`, quando `amount = 0`, interpretar como **grade/placeholder (“grid”)** — isto **não** é valor constituído e não deve ser tratado como “faturamento”.

Definições recomendadas (todas por clínica×mês):

1) **Estrita (confirmado / realizado)**:
- `tag_has_settled_in_month = EXISTS( status='settled' AND DATE_TRUNC('month', settlement_date)=anchor_month )`

2) **Por vencimento (agenda)**:
- `tag_has_due_in_month = EXISTS( DATE_TRUNC('month', due_date)=anchor_month AND status IN ('settled','total') )`
- `tag_has_total_due_in_month  = EXISTS( DATE_TRUNC('month', due_date)=anchor_month AND status='total' )`
- `tag_has_settled_due_in_month = EXISTS( DATE_TRUNC('month', due_date)=anchor_month AND status='settled' )`

> Guardrail: `status='total'` é um **modo** (sinal antecipado/grade), não confirmação de liquidação.

## C4) Evidência TAG “fora do mês” (miopia/temporalidade)
Objetivo: não confundir “sumiu no mês” com “nunca existiu”.

Definições úteis:
- `tag_has_ever = EXISTS( qualquer linha TAG no histórico )`
- `tag_has_capimpos_ever = EXISTS( is_capim_pos=TRUE em qualquer período )`
- `tag_last_seen_due_date = MAX(due_date)`
- `tag_last_seen_settlement_date = MAX(settlement_date)`

Para o caso “TAG ever, mas não no mês”, manter:
- `nearest_due_month` e `delta_months = DATEDIFF('month', anchor_month, nearest_due_month)` (buckets já estudados)

## C5) “Divide balcão” via TAG (no período)
O que queremos detectar: **coexistência** de Capim + não‑Capim no mesmo período.

Sinais possíveis (usar ambos quando der):

1) **Via `is_capim_pos`** (preferido, quando consistente):
- `tag_has_capimpos_settled_in_month = EXISTS( status='settled' AND DATE_TRUNC('month', settlement_date)=anchor_month AND is_capim_pos=TRUE )`
- `tag_has_non_capimpos_settled_in_month = EXISTS( status='settled' AND DATE_TRUNC('month', settlement_date)=anchor_month AND is_capim_pos=FALSE )`

2) **Via `debtor`** (proxy de credenciadora):
- Para evitar hardcode do “debtor Capim”, a regra robusta é **derivar por clínica×período**:
  - `capim_debtor_in_month` = `debtor` com maior `amount` (ou maior contagem) **entre linhas com `is_capim_pos=TRUE`** no período.
  - `tag_has_other_debtor_settled_in_month = EXISTS( status='settled' no mês AND debtor <> capim_debtor_in_month )`

Métrica de intensidade (recomendado, para “como dividem”):
- `amount_other_debtors_settled`
- `pct_other = amount_other_debtors_settled / NULLIF(amount_all_debtors_settled,0)`
- `n_distinct_other_debtors`

## C6) “Divide balcão” via SaaS (proxy; coexistente)
Como calibrado na investigação, o “módulo de negociação/POS” no SaaS pode ser **subutilizado**.
Então, passamos a decompor SaaS em camadas (todas podem coexistir):

1) **Cadastro de POS (capacidade instalada; NÃO prova uso)**:
- Fonte: `DASH_PRODUCTION.POINTS_OF_SALE`
- Sinais úteis:
  - `pos_registry_active_cnt` / `pos_registry_distinct_sources_active`
  - separar **Capim vs não‑Capim** via `POINTS_OF_SALE.source`:
    - `source='capim'` (Capininha) vs `source<>'capim'` (outras POS)
    - `pos_registry_has_non_capim_active` (flag) é evidência de “divide balcão potencial” (capacidade), não de uso.
 - Guardrail (tempo):
   - **não** tratar `POINTS_OF_SALE.created_at` como âncora de “frescor”/coorte do fenômeno;
   - quando necessário, usar datas apenas como **contexto descritivo** (ex.: primeira/última criação de POS não‑Capim ativa), sem inferir recência de uso.

2) **Atividade operacional no SaaS (proxy “clínica viva”; NÃO prova pagamentos)**:
- Fonte: `DASH_PRODUCTION.TIME_SLOTS` e `DASH_PRODUCTION.PATIENTS`
- Recomendação:
  - agenda: `TIME_SLOTS` com `event_kind='appointment'` e janela por `start_date`
  - pacientes: `PATIENTS` por `created_at`, separando import (`creation_source='csv_upload'`)
- Flag recomendada:
  - `saas_alive_window = (appointments_window>0) OR (patients_created_non_import_window>0)`

3) **Eventos de checkout POS e FinReg/FinOps POS (mais prioritário que remote; complementar)**:
- **Checkouts**: `PROCEDURE_CHECKOUTS` e `BUDGET_CHECKOUTS` com `point_of_sale_id` preenchido — ligação direta a POS; indicam uso de maquininha no fluxo de procedimento/orçamento.
- **FinReg**: `FINANCIAL_REGISTRIES.registry_type = 'point_of_sale'` — lançamentos originados de POS.
- **FinOps**: `FINANCIAL_OPERATIONS.payment_method = 'point_of_sale'` — operações pagas via maquininha.
- Estes sinais **não usam** o threshold K (remote sim); servem como dimensão extra para “divide balcão” e validação de interseção com o wide.
- **Script de interseção**: `eda/tag_payfac_pos/scripts/run_intersection_pos_checkouts_finreg_finops.py` — executa no Snowflake a junção wide × checkouts/finreg/finops e imprime contagens por janela.

4) **Uso transacional no SaaS (pagamentos; pode ser raso; menos prioritário)**:
- Fonte: `DASH_PRODUCTION.REMOTE_TRANSACTIONS` + `POINTS_OF_SALE.source`
- Definição base:
  - calcular, por clínica×janela, `n_distinct_pos_source = COUNT(DISTINCT POINTS_OF_SALE.source)` usando `REMOTE_TRANSACTIONS` com `status='approved'`.
  - `saas_has_multi_pos_source_in_window = (n_distinct_pos_source >= 2)`
- Threshold anti-ruído (opcional):
  - exigir `>= K` transações aprovadas na janela **por source** antes de contar a source como “ativa” (ex.: `K=3`).

## C7) Classe de observabilidade TAG (recomendação)
Para explicitar “miopia” vs “ausência real de evidência”:
- `tag_visibility_class`:
  - `tag_contemporary` (TAG aparece no mês por alguma camada)
  - `tag_only_outside_month` (TAG só aparece fora do mês: ever/delta/futuro)
  - `tag_absent` (nem no mês nem no histórico)

---

## Métricas recomendadas (para monitoramento)

### 1) Vínculo (snapshot)
- **`n_clinics_has_capim_pos`**: `COUNT_IF(CLINICS.has_capim_pos)`
- **`pct_clinics_has_capim_pos`**: share no universo do painel (ex.: clínicas ativas no SaaS / todas as clínicas)

### 2) Atividade Capininha (mensal)
- **`n_active_clinics_payfac_month`**: `COUNT(DISTINCT clinic_id)` em Payfac (`processed`) por mês
- **`n_tx_payfac_month`**: volume de transações
- **`amount_payfac_month`**: soma de `transaction_amount` (deixar unidade explícita no painel)

### 3) Cobertura TAG (para clínicas Payfac-ativas)
- **`pct_payfac_active_clinics_with_tag_anytime`**
- **`pct_payfac_active_clinics_with_tag_settled_in_month`**
- **`optin_freshness` (tabular)**: distribuição de `optin_request_timestamp` (útil para entender “fatias/snapshots” do tabular; **não** usar como “primeiro opt-in”).
- **`first_optin_at` (canônico DLT; recomendado)**:
  - fonte: `DLT_DATA.TAG.OPTIN_REQUESTS`
  - definição: `MIN(optin_response:createdAt)` por `clinic_id`
  - uso: coortes/diagnósticos temporais “antes vs depois do opt‑in”.

> Guardrail (novo): existe evidência de **miopia temporal assimétrica** ao alinhar por `first_optin_at` no eixo `settlement`:
> Stone/PagarMe exibem histórico pré‑opt‑in com muito mais frequência do que “Outros”.
> Para comparabilidade em métricas de mix/cobertura, prefira janelas **pós‑opt‑in** (ex.: \(M0..M+2\)) quando o objetivo é “estado após início de observabilidade”.

### 4) Divide balcão (TAG-first)
- **`pct_divide_balcao_tag`**: share de clínicas Payfac-ativas (com TAG no mês) que têm `amount_other_debtors_settled > 0`
- **`p50/p90_pct_other_amount`**: distribuição do share de “outros debtors”
- **Top debtors (não‑Capim)**: ranking por `amount_other_debtors_settled` (com `debtor_name` enriquecido)

### 5) Divide balcão (fallback SaaS)
- **SaaS (cadastro)**:
  - `pct_clinics_with_non_capim_pos_registry`: share de clínicas com POS não‑Capim cadastrada (`POINTS_OF_SALE.source <> 'capim'`).
- **SaaS (operacional)**:
  - `pct_saas_alive_window`: share de clínicas “vivas” por `TIME_SLOTS`/`PATIENTS`.
- **SaaS (transacional; quando houver)**:
  - `pct_divide_balcao_proxy_saas_remote`: share com >=2 `POINTS_OF_SALE.source` em `REMOTE_TRANSACTIONS` (com/sem threshold \(K\)).

