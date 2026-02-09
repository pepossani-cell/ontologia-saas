# Árvore de decisão — “Clínica com Capininha” (vínculo × atividade × divide balcão)

## Contexto e restrições
- Objetivo: definir **conceitos, fontes e guardrails** para inferir:
  - clínicas que **têm/ tiveram** Capininha (vínculo)
  - clínicas **ativas** na Capininha (atividade)
  - dentro delas, evidências de **divide balcão** e *como* dividem
- Nota: as evidências **não são mutuamente exclusivas** (TAG e SaaS podem coexistir).
- Guardrail estrutural: **TAG não é o mercado inteiro** (existem outras registradoras/IMFs). Logo, “não vi na TAG” não prova “não existe”.

## Conceitos (separar para não confundir)
- **Vínculo com Capininha (snapshot)**: a clínica “tem/teve Capininha” (flag). Não implica atividade recente.
- **Atividade Capininha (em janela)**: a clínica transacionou via Capininha em um período (ex.: mês).
- **Divide balcão (em janela)**: dentro de clínicas com Capininha ativa, há evidência de **outros adquirentes/credenciadoras** transacionando em paralelo.

---

## Plano (Seção A/B) — o que medimos e por quê

### A) Universo: vínculo + atividade (distinguir “nunca ativou” vs “já ativou”)
- **Universo U1 (vínculo)**: `CLINICS.has_capim_pos = TRUE` (tem/teve).
- **Universo U2 (atividade)**: `PAYFAC_TRANSACTIONS` na janela (ex.: 7/15/30d) e/ou mês ancorado.

Tipologia mínima (por clínica):
- **Tem vínculo e está ativa**: `has_capim_pos=TRUE` e `payfac_active_window=TRUE`
- **Tem vínculo e está inativa**: `has_capim_pos=TRUE` e `payfac_active_window=FALSE`
- **Anomalia operacional**: `has_capim_pos=FALSE` e `payfac_active_window=TRUE`
- **Ativação Payfac (critério recomendado / mais fidedigno)**: `payfac_activated_at = data da 2ª transação Payfac (status='processed')` (dedup por `payfac_transaction_id`).
  - Racional: a **1ª transação pode ser um teste** antes da entrega/instalação efetiva da maquininha; a 2ª transação reduz falso-positivo de “ativou”.
- **“Nunca ativou”**: `has_capim_pos=TRUE` e `payfac_activated_at IS NULL`
- **“Já ativou, mas parou”**: `payfac_activated_at IS NOT NULL` e `payfac_active_window=FALSE`

### B) Evidências (multi-label) vs classe final (single-label opcional)
- **Evidências**: conjunto de flags/contagens que podem coexistir (TAG e SaaS ao mesmo tempo).
- **Classe final (opcional)**: um resumo operacional “pelo melhor sinal”, sem perder as flags detalhadas.

Além de “TAG no mês/janela”, manter explicitamente:
- **TAG fora do mês** (miopia/temporalidade): `TAG ever`, buckets de delta de `due_date`, agenda futura, etc.

---

## Mês âncora (mês corrente parcial) — mapa de classes (TAG vs SaaS)

Objetivo: para **clínicas Payfac‑ativas no mês corrente** (mês parcial; usar `LAST_DAY` como fim do mês), separar:
- o que é **presença confirmada** (realizado/liquidado),
- o que é **agenda/leading signal**,
- e o que é **ausência/miopia** (TAG não observou, ou clínica nunca teve TAG).

### Dois eixos (manter ambos; não misturar)
1) **Eixo “realizado” (settlement_date)**:
- “TAG no mês (settled)” quando existe `status='settled'` com `settlement_date` no mês.
- “TAG só fora (settlement)” quando TAG existe (ever) mas **não** aparece como `settled` no mês; bucket por recência/futuro/sem data.

2) **Eixo “agenda” (due_date)**:
- “TAG no mês (due)” quando existe `due_date` no mês (inclui `status='total'` como agenda).
- “TAG só fora (due)” quando TAG existe (ever) mas **não** tem `due_date` no mês; bucket por recência/futuro/sem data.

### Classe explícita adicional
- **“TAG ausente (ever=0)”**: clínica Payfac‑ativa no mês, mas **não** aparece no histórico TAG (ever=false).

### Leitura operacional (heurística)
Para clínicas Payfac‑ativas no mês:
- **Evidência forte** (TAG observável):
  - TAG aparece **no mês** (em settlement ou due). Aqui a “ausência” não é problema de cobertura.
- **Provável divide balcão (via SaaS)**:
  - TAG está ausente/só fora, **mas** há sinais SaaS de “capacidade/uso POS” que sugerem coexistência de não‑Capim, como:
    - cadastro ativo de POS **não‑Capim** no SaaS (especialmente multi‑source / \(>=2\) ativos), e/ou
    - evento POS no mês via lançamentos de maquininha (FinReg).
- **Inconclusivo por miopia**:
  - TAG ausente/só fora **e** os sinais SaaS/POS são fracos/ausentes (ou a clínica não está “viva” no SaaS). Aqui a conclusão correta é “não observável via TAG-only”.

SQL (BI‑safe) que materializa o mapa e drilldowns:
- `queries/studies/tag_payfac_pos/04__tag_buckets_class_map_anchor_month_v1.sql`
- `queries/studies/tag_payfac_pos/05__tag_buckets_drilldown_anchor_month_v1.sql`

## Fontes canônicas (BI‑safe) — prioridade

### A) “Vínculo (snapshot)”
**Canônico:**
- `CAPIM_DATA.CAPIM_ANALYTICS.CLINICS.has_capim_pos`

**Uso recomendado:**
- universo “tem Capininha” (estado atual), segmentações e cortes estáticos.

**Guardrail:**
- é **snapshot**, não “as‑of time”.

---

### B) “Atividade Capininha (em janela)”
**Canônico (por definição de negócio):**
- `CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS`

Por alinhamento desta thread: **esta tabela contém apenas transações da Capininha** (Capim como subcredenciadora), então:
- `PAYFAC_TRANSACTIONS` ≈ “atividade Capininha” (por `clinic_id` e `payfac_transaction_date`).

**Guardrails do repo (docs):**
- deduplicar por `payfac_transaction_id` (há duplicatas exatas).
- usar `status='processed'` para contar atividade (e tratar `denied/canceled/undone` conforme métrica).
- `transaction_amount` pode ter frações; não assumir “centavos” sem teste (no repo há hipótese de escala em joins exploratórios).

**Fallback (quando Payfac faltar / para cross-check):**
- `CAPIM_DATA.DASH_PRODUCTION.REMOTE_TRANSACTIONS` (ex.: `status='approved'`)
- `CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE` (usar `source='capim'`)

> Observação: Remote/POS é determinístico para “atividade em POS Capim” no mundo SaaS, mas nesta thread ele é fallback porque Payfac já é Capininha-only.

---

### C) “Divide balcão (em janela)”

**Canônico (TAG-first, quando disponível):**
- Histórico: `CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS`
- Snapshot: `CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS` (fatia mais recente por `optin_request_timestamp`)

**Sinal de “outro adquirente/credenciadora”:**
- `debtor` (CNPJ do devedor do recebível; proxy de credenciadora/adquirente)
- enriquecer via `CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS` (CNPJ → nome)

**Como definir “divide balcão” (TAG-first, v1):**
- Dentro do conjunto de clínicas com **atividade Capininha** (Payfac) em uma janela,
- olhar recebíveis TAG no mesmo período (base `settlement_date`, `status='settled'`)
- marcar “divide balcão” se existir **volume** com `debtor` diferente do “debtor Capim”.

**Guardrails do repo (docs TAG):**
- `is_capim_pos` é sinal **por recebível/arranjo**, não por clínica.
- Em `TAG_RECEIVABLES_AGENDAS` (snapshot observado), `is_capim_pos=TRUE` aparece com `debtor='40634135000123'` (debtor Capim).
- `STATUS='total'` é um “modo” diferente (frequentemente `amount=0`); para dividir balcão use `STATUS='settled'`.
- `amount` tem forte evidência de **centavos** (inteiro; `MOD(amount,100)` raramente 0 em `settled`).
- Campos sensíveis (`bank_account`, `doc_recipient`) não devem ser expostos em BI.

**Guardrail estrutural (miopia por registradora/anuência):**
- Uma consulta exclusiva à TAG pode ignorar faturamento/gravames em outras registradoras (ex.: CERC/Nuclea/B3).
- Portanto, “sem TAG no mês” deve ser classificado como **“não observável via TAG-only”** (e não como “sem recebíveis”).

---

## Seção C — Definições mínimas (tempo, presença, thresholds)

O contrato detalhado do output `window__divide_balcao__wide_summary__v1` (grão, janelas, K, convenções, colunas mínimas e definições formais) está em:
- `WIDE_SUMMARY__CONTRATO.md`

---

## Seção D — “Como dividem balcão?” (caracterização do mix)
Objetivo: quando houver evidência de “divide balcão”, caracterizar **intensidade**, **mix** e **persistência**.

Princípio: separar sempre o que é:
- **TAG-first (debtors/arranjos)** = “outro adquirente/credenciadora” (quando observável)
- **SaaS (POS sources)** = “multi-POS/source no SaaS” (proxy; pode coexistir)

### D1) TAG — Mix por `debtor` (no mês/janela)
Para clínica×mês (preferir `status='settled'` + `settlement_date`):
- **Intensidade (volume/valor)**:
  - `tag_settled_amount_total`
  - `tag_settled_txn_cnt` (ou “linhas” deduplicadas)
- **Mix “Capim vs outros”**:
  - `tag_settled_amount_capim` (linhas `is_capim_pos=TRUE`)
  - `tag_settled_amount_other` (linhas `is_capim_pos=FALSE`)
  - `tag_settled_pct_other = other/total`
  - `tag_settled_n_other_debtors`
- **Top-N “outros”** (para explicar *como*):
  - `tag_top_other_debtor_1` / `tag_top_other_debtor_1_pct`
  - (opcional) top 3 debtors + pct (melhor em tabela “long” do que colunas)
- **Concentração do mix** (opcional, mas útil):
  - `tag_hhi_debtor` (HHI sobre shares por debtor; alto = concentrado em 1, baixo = fragmentado)

> Guardrail: se usar `debtor` para “Capim vs outros”, preferir `is_capim_pos` como chave e derivar `capim_debtor_in_month` apenas para explicação.

### D2) TAG — Persistência e transições (longitudinal)
Para clínica ao longo do tempo (por mês):
- **Persistência do divide balcão**:
  - `n_months_with_other_debtor` em janela de 6/12 meses
  - `streak_months_with_other_debtor` (sequência atual)
- **Mudança de mix**:
  - `delta_pct_other_mom` (variação mês a mês)
  - “troca de top debtor” (mudou o maior debtor não‑Capim?)
- **Sinais de “sumiu na TAG”** (miopia/temporalidade):
  - `months_since_last_tag_settled`
  - bucket do `nearest_due_month_delta` quando “TAG ever, mas não no mês”

### D3) SaaS — Sinais por `POINTS_OF_SALE.source` (na janela)
Como calibrado, quebramos SaaS em blocos complementares, com prioridade de evidência:

**D3.a) Mix de cadastro (POINTS_OF_SALE; capacidade instalada)**
- Métricas:
  - `pos_registry_active_cnt`, `pos_registry_distinct_sources_active`
  - separar **Capim vs não‑Capim**: `pos_registry_active_cnt_non_capim`, `pos_registry_has_non_capim_active`

**D3.b) Atividade operacional (TIME_SLOTS/PATIENTS; “clínica viva”)**
- Métricas:
  - `saas_time_slots_appointments_cnt_window`, `saas_patients_created_cnt_window` (e import separado)
  - `saas_alive_window`

**D3.c) Eventos POS e sinais financeiros (mais forte que remote)**
- Checkouts: `PROCEDURE_CHECKOUTS` + `BUDGET_CHECKOUTS` com `point_of_sale_id`
- FinReg: `FINANCIAL_REGISTRIES` com `registry_type='point_of_sale'`
- FinOps: `FINANCIAL_OPERATIONS` com `payment_method='point_of_sale'`

**D3.d) Mix transacional (REMOTE_TRANSACTIONS; menos prioritário)**
- Base: `REMOTE_TRANSACTIONS` `status='approved'` + join em `POINTS_OF_SALE.source`
- Métricas:
  - `saas_tx_cnt_window`, `saas_distinct_pos_sources_window`, `saas_has_multi_source_window`
  - top source: `saas_top_source_1` / `saas_top_source_1_pct_tx`
- Threshold anti-ruído (recomendado):
  - contar uma source como “ativa” só se `tx_cnt_source_window >= K` (ex.: 3).

### D4) Consolidação (TAG + SaaS coexistentes)
Recomendação: produzir *duas camadas* de output:

1) **Wide (clínica×mês/janela)** com métricas de alto nível:
- `tag_settled_pct_other`, `tag_settled_n_other_debtors`, `tag_top_other_debtor_1`, etc.
- `saas_distinct_pos_sources_window`, `saas_top_source_1`, etc.
- `tag_visibility_class` para contextualizar ausência de TAG

2) **Long (detalhe)** para drill-down:
- `clinic_month_tag_debtor_mix` (clinic_id, month, debtor, debtor_name, amount, pct)
- `clinic_window_saas_source_mix` (clinic_id, window_end, source, tx_cnt, pct)

Isso evita explodir colunas com “top N” e mantém explicabilidade.

---

## Árvore de decisão (operacional)

### Passo 0 — parâmetros padrão (dashboard)
- Janela: mensal (`month = DATE_TRUNC('month', date)`), com opção de “últimos N dias” para recência.
- “Atividade”: base `PAYFAC_TRANSACTIONS.payfac_transaction_date`.

### Passo 1 — universo de clínicas (duas lentes)
- **Lente 1 (snapshot)**: clínicas com `CAPIM_ANALYTICS.CLINICS.has_capim_pos = TRUE`.
- **Lente 2 (atividade)**: clínicas com >=1 `PAYFAC_TRANSACTIONS` em `status='processed'` no período.

> Recomenda-se reportar as duas: elas respondem perguntas diferentes.

### Passo 2 — atividade Capininha (canônica)
Se a pergunta é “quem transacionou Capininha no mês?”:
- usar `PAYFAC_TRANSACTIONS` (deduplicado por `payfac_transaction_id`)
- métricas: `n_tx`, `sum(transaction_amount)`, `n_clinics`

### Passo 3 — TAG coverage (para o universo ativo)
Para clínicas com Payfac ativo no período:
- **TAG tabular disponível (ever)** se a clínica aparece em `SOURCE_TAG_RECEIVABLES_AGENDAS` em algum `optin_request_timestamp`
- **TAG no período** se existe `settled` na janela

> Nota (importante): não confundir `optin_request_timestamp` (fatias de captura/consulta do tabular) com o **opt-in canônico** no DLT.
> Para coortes/diagnósticos temporais (ex.: “antes vs depois do 1º opt-in”), usar:
> - `DLT_DATA.TAG.OPTIN_REQUESTS` com `first_optin_at = MIN(optin_response:createdAt)` por `clinic_id`.
>
> Recomenda-se separar duas leituras:
> - **Observável no DLT (as-of)**: clínica aparece no **latest load** do DLT (`DLT_TAG_RECEIVABLES_ENRICHED_V1.is_latest_load=TRUE`)
> - **Observável no tempo (coorte)**: alinhar por `first_optin_at` e reportar \(M0..M+2\) quando o objetivo for comparabilidade pós‑opt‑in.

### Passo 4 — divide balcão (TAG-first)
Para clínicas com Payfac ativo no período **e** TAG no período:
- compute por clínica-mês:
  - `amount_all_debtors_settled`
  - `amount_capim_debtor_settled` (devedor Capim)
  - `amount_other_debtors_settled`
  - `pct_other = amount_other / amount_all`
  - `n_distinct_other_debtors`
- “divide balcão” (flag) = `amount_other_debtors_settled > 0` (ou `pct_other >= X%` como corte opcional)

### Passo 5 — evidência TAG fora do mês (miopia/temporalidade)
Se TAG estiver ausente no mês (ou sem `settled` na janela) para uma clínica Payfac-ativa:
- medir **TAG ever** e “quão longe” está o `due_month` mais próximo do mês ancorado (buckets já estudados)
- separar explicitamente:
  - **agenda futura** (ex.: \(+1m\)) vs
  - **passado distante** (ex.: \(\le -7m\))
  - **nunca TAG** (nem ever)

### Passo 6 — fallback SaaS (quando TAG é ausente/parcial)
Mesmo com TAG presente, SaaS pode trazer evidência adicional. Quando TAG faltar (ou for inconclusivo):
- usar **três camadas** (não exclusivas):
  - **cadastro de POS (capacidade)**: `POINTS_OF_SALE.source` (inclui capim vs não‑capim)
  - **SaaS vivo (operacional)**: `TIME_SLOTS`/`PATIENTS` para separar subutilização vs inatividade
  - **remote tx (quando existir)**: `REMOTE_TRANSACTIONS` + `POINTS_OF_SALE.source` (proxy “divide balcão” via transação)

---

## Métricas recomendadas (para monitoramento)
O catálogo de métricas recomendadas foi movido para o contrato do wide, para manter este arquivo focado em decisão/guardrails:
- `WIDE_SUMMARY__CONTRATO.md` (seção “Métricas recomendadas (para monitoramento)”)

---

## Notas de implementação (geral)
- Evitar depender de objetos “de dev” (`CAPIM_DATA_DEV.POSSANI_SANDBOX.*`) quando o objetivo for algo durável.
- Não expor colunas sensíveis de TAG (`bank_account`, `doc_recipient`).
- **Interseção wide × checkouts/finreg/finops POS**: usar `run_intersection_pos_checkouts_finreg_finops.py` para validar, no Snowflake, quantas clínicas do wide têm eventos de checkout POS, finreg `registry_type='point_of_sale'` ou finops `payment_method='point_of_sale'` na janela, e as interseções com Payfac ativo (detalhes em `README.md`).
