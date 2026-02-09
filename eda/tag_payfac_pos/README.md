# EDA — TAG × Payfac × POS (Capininha)

## Objetivo
Investigar **interseção e discrepâncias** entre:
- **TAG** (registradora de recebíveis) — sinal de adquirência/credenciadora via `debtor` e flag `is_capim_pos`
- **Payfac** — transações **Capininha-only** (Capim como subcredenciadora)
- **SaaS / POS** — múltiplos eixos (cadastro + eventos POS + transacional no SaaS)


Foco: monitorar **clínicas com Capininha ativa** e, dentro delas, identificar/quantificar quem **divide balcão**.

## Fontes e guardrails (não inferir sem evidência)
- **Vínculo (snapshot)**:
  - `CAPIM_DATA.CAPIM_ANALYTICS.CLINICS.has_capim_pos` (confirmado por validação via Snowflake)
- **Atividade Capininha (canônica)**:
  - `CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS` (transações Capininha-only; por `clinic_id` + `date`)
- **TAG-first (prioritário)**:
  - Histórico: `CAPIM_DATA.SOURCE_STAGING.SOURCE_TAG_RECEIVABLES_AGENDAS`
  - Snapshot: `CAPIM_DATA.RESTRICTED.TAG_RECEIVABLES_AGENDAS`
  - Enriquecimento debtor: `CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS`
  - Observação: `is_capim_pos` é sinal **por recebível/arranjo**, não “por clínica”.
- **Guardrail novo (miopia temporal assimétrica por opt-in)**:
  - Além da **miopia estrutural** (TAG ≠ mercado inteiro), existe um componente **temporal** de observabilidade:
    - ao alinhar por **mês do 1º opt-in** (DLT), a TAG tende a exibir passado **pré‑opt‑in** de forma **assimétrica**: Stone/PagarMe aparecem com histórico pré‑opt‑in com muito mais frequência do que “Outros”.
  - Implicação prática: “não vi no mês / não vi antes de M” pode ser **censura por opt‑in**, não ausência do fenômeno.
  - Para coortes/“antes vs depois do opt‑in”, use o opt-in canônico:
    - `DLT_DATA.TAG.OPTIN_REQUESTS` com `first_optin_at = MIN(optin_response:createdAt)` por `clinic_id`.
  - Diagnóstico reexecutável: `queries/audit/tag_payfac_pos/diagnostics__tag_optin_temporal_myopia_cohort_offset_v1.sql` (ver figura correspondente em `notes/.../images/`).
- **SaaS/POS (fallback quando TAG ausente/incompleta; priorizar eixos)**:
  - **1) Cadastro/capacidade**: `DASH_PRODUCTION.POINTS_OF_SALE` (usar `POINTS_OF_SALE.source`)
  - **2) Eventos POS e sinais financeiros (mais forte que remote)**:
    - Checkouts: `PROCEDURE_CHECKOUTS` + `BUDGET_CHECKOUTS` com `point_of_sale_id`
    - FinReg: `FINANCIAL_REGISTRIES` com `registry_type='point_of_sale'`
    - FinOps: `FINANCIAL_OPERATIONS` com `payment_method='point_of_sale'`
  - **3) Transacional no SaaS (menos prioritário)**:
    - `DASH_PRODUCTION.REMOTE_TRANSACTIONS.point_of_sale_id -> DASH_PRODUCTION.POINTS_OF_SALE.id` (usar `POINTS_OF_SALE.source`)
- **Guardrail explícito (POS registry ≠ tempo)**:
  - `DASH_PRODUCTION.POINTS_OF_SALE` mede **cadastro/capacidade instalada** no SaaS (ex.: `source <> 'capim'` sugere chance de “dividir balcão”).
  - `POINTS_OF_SALE.created_at` **não é tempo do fenômeno** (não prova “uso”), mas é um **proxy útil de recência de capacidade**.
    - Usar como sinal auxiliar (ex.: “POS não‑Capim ativo criado recentemente”) para priorização/triagem.
    - Não usar como substituto de evidência transacional (TAG settlements / eventos SaaS).
- **Payfac ↔ SaaS (opcional; não determinístico)**:
  - Só é necessário se você quiser “amarrar” Payfac em `point_of_sale_id`.
  - Evitar dependência em `POSSANI_SANDBOX` para BI/Metabase; quando inevitável, aplicar guardrails (ver doc de linkage).

## Onde está o SQL desta thread
Este estudo tem duas “trilhas” principais:

## Diretriz de nomenclatura (importante)
- **Evitar a sigla `tx`** para “transação”: em pt-BR, `tx` tende a ser lido como **taxa**.
- **Preferir termos explícitos**:
  - **Contagem**: `n_transacoes`, `transacoes_cnt`, `transaction_count`
  - **Valor**: `valor_transacionado`, `amount_sum`, `transaction_amount_sum`
  - **Sufixos de janela**: `_janela`, `_window`, `_<7d|15d|30d>` (ex.: `n_transacoes_30d`)
- **Onde aplicar**:
  - nomes de colunas em outputs de EDA (CSV/BI)
  - nomes de CTEs/variáveis em SQL/Python
  - textos em docs (README/DECISION_TREE/CONTRATO)

### Trilha A) Mês âncora (mês corrente parcial; LAST_DAY)
Objetivo: medir, **no mês corrente** (ainda em andamento), onde a TAG “enxerga” (ou não) a clínica Payfac‑ativa e como isso se cruza com sinais SaaS/POS.

SQL (BI‑safe; pronto para Metabase):
- `queries/studies/tag_payfac_pos/03__tag_only_outside_freshness_anchor_month_v1.sql` (frescor de “TAG só fora” por 2 eixos: settlement vs due)
- `queries/studies/tag_payfac_pos/06__tag_only_outside_counts_anchor_month_v1.sql` (KPIs de presença/ausência no mês + “never settled” vs grid)
- `queries/studies/tag_payfac_pos/04__tag_buckets_class_map_anchor_month_v1.sql` (mapa de classes com volumes/% + enriquecimentos SaaS/POS)
- `queries/studies/tag_payfac_pos/05__tag_buckets_drilldown_anchor_month_v1.sql` (drilldown dos buckets críticos)

Micro‑testes de semântica (auditoria):
- `queries/audit/tag_payfac_pos/01__tag_total_grid_amount_zero_microtest_v1.sql`
- `queries/audit/tag_payfac_pos/02__tag_settlement_date_depuration_v1.sql`

### Trilha B) Janela móvel (recência) — “divide balcão” (v1)
Objetivo: monitorar recência (7/15/30d) e “divide balcão” em janela móvel.

## Janela móvel (base principal) — “divide balcão” (v1)
Queries em `eda/tag_payfac_pos/sql/`:
- **Resumo wide (U1 ∪ U2)**: `sql/window__divide_balcao__wide_summary__v1.sql`
- **TAG (mix por debtor)**: `sql/window__tag_debtor_mix__v1.sql`
- **SaaS (mix por POS source)**: `sql/window__saas_pos_source_mix__v1.sql`
- **SaaS (proxy operacional via agenda/pacientes)**: `sql/window__saas_operational_activity__v1.sql`
- **SaaS (cadastro de POS; independente de remote/finops)**: `sql/window__saas_pos_registry__v1.sql`

Padrões atuais (v1):
- janelas: **7d, 15d e 30d** (coluna `window_days`)
- `K` (SaaS): mínimo de transações aprovadas por `POINTS_OF_SALE.source` na janela para contar a source como “ativa” (anti-ruído). Default: `K=3`.
  - para “sem threshold”: usar `K=1`.

Runner (para gerar CSVs em `eda/tag_payfac_pos/outputs/`):
- `eda/tag_payfac_pos/scripts/run_window__divide_balcao__v1.py`
  - suporta `--saas-min-tx-per-source <K>` e salva arquivos com sufixo `_k<K>.csv`.

Interseção wide × sinais POS (checkouts / finreg / finops):
- **Script**: `eda/tag_payfac_pos/scripts/run_intersection_pos_checkouts_finreg_finops.py`
- **O que faz**: executa no Snowflake a query de interseção entre `window__divide_balcao__wide_summary__v1` e sinais de **POS/maquininha** em:
  - **Checkouts**: `PROCEDURE_CHECKOUTS` + `BUDGET_CHECKOUTS` com `point_of_sale_id` preenchido (eventos na janela)
  - **FinReg**: `FINANCIAL_REGISTRIES` com `registry_type = 'point_of_sale'`
  - **FinOps**: `FINANCIAL_OPERATIONS` com `payment_method = 'point_of_sale'`
- Imprime contagens por `window_days` (7/15/30) e por K: `n_clinics`, `n_payfac_active`, `n_pos_checkout`, `n_finreg_pos`, `n_finops_pos`, e interseções (ex.: `n_payfac_and_checkout`, `n_payfac_and_finreg_pos`, `n_payfac_and_finops_pos`).
- **Uso**: `python eda/tag_payfac_pos/scripts/run_intersection_pos_checkouts_finreg_finops.py`; opcional `--k 1 3` (default: K=1 e K=3).

## Árvore de decisão
- Definições operacionais e prioridade de fontes: `DECISION_TREE.md`
- Contrato do output wide (grão, janelas, K, colunas mínimas e métricas recomendadas): `WIDE_SUMMARY__CONTRATO.md`

## Arquivo histórico (legado da investigação “gap no último mês”)
Ao longo da investigação, fizemos um ciclo “last_full_month” (plots/exports e SQLs focados em gap e miopia temporal).
Para higienizar a pasta principal, esse material foi movido para:
- `eda/tag_payfac_pos/archive/legacy__last_full_month_gap_diagnosis/`

> Observação: `plots/` e `outputs/` são artefatos geráveis e podem ser recriados pelos scripts/queries quando necessário.

## Como salvar artefatos
- **SQL**: iterar no `eda/tag_payfac_pos/scratchpad.sql` até estabilizar.
- **Notas/figuras/scripts locais**: colocar nesta pasta (subpastas sugeridas: `notes/`, `plots/`, `scripts/`).
- Quando virar “core”, migrar para `queries/audit/<dominio>/...` e/ou `docs/reference/...`.

## Notion (páginas e anexos)
- Índice das páginas desta investigação: `notion/README.md`
- Como anexar imagens no Notion (upload privado): `docs/how_to/NOTION_PRIVATE_IMAGE_UPLOAD.md`

