# Referência — `CLINIC_MOST_RELEVANT_INFO` (MRI)

Fonte: `CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_MOST_RELEVANT_INFO` (Dynamic Table; **snapshot**)

## O que é
Uma tabela “resumo” no grão **1 linha por clínica** (`clinic_id`) com atributos atuais de:
- cadastro/segmentação (ex.: `business_segmentation`, UF/cidade)
- estado SaaS (ex.: `is_subscriber`, `was_subscriber`)
- sinais BNPL/POS (ex.: `is_bnpl_eligible`, `has_capim_pos`)
- contagens de usuários (colunas `qty_*`)

> Importante: é **SNAPSHOT** (estado atual). Não é “as-of” por período; para análises temporais, prefira fontes históricas (ex.: `CAPIM_ANALYTICS.CLINICS`, logs).

## Semântica (negócio ↔ técnico)
- **Grão**: 1 linha por `clinic_id` (sem duplicatas observadas).
- **Uso recomendado**: estratificação, filtros e enriquecimento “estado atual” em análises.
- **Guardrail (anti-leakage)**:
  - `has_signed_contract` **não** é proxy de SaaS; é sinal de contrato BNPL/C2 assinado (ver `docs/PROJECT_CONTEXT.md`).
- **Campos de endereço**:
  - `cep`, `address`, `address_number`, `neighborhood` existem na MRI e **não** são expostos no `CLINIC_DIM_V1`.
- **Segmentação**:
  - `business_segmentation`: classificação interna (Rede, Independente, Independente - Legado). Independentes **nao** sao redes; “Legado” pode usar SaaS sem plano pago.
  - `interest_category`: categoria de interesse declarada no signup.
  - `clinic_group`/`clinic_group_id`: identificadores de redes/franquias (grupos multi-unidade), tipicamente mais engajadas com BNPL.

## Upstream / Downstream

### Upstream (fontes que alimentam a MRI)
> No repo, o melhor “proxy” de linhagem documentada é o `CLINIC_DIM_V1`, que declara a MRI como fonte principal e lista upstreams. (ver `docs/reference/CLINIC_DIM_V1.md`).

Fontes típicas (alto nível):
- `CAPIM_DATA.CAPIM_ANALYTICS.CLINICS` (cadastro, segmentação e sinais SaaS/BNPL “atuais”)
- `CAPIM_DATA.CAPIM_ANALYTICS.CLINIC_ONBOARDING_PROFILES` (porte, sistema, onboarding)
- `CAPIM_DATA.CAPIM_ANALYTICS.CLINIC_ACQUISITION_DETAILS` (aquisição/POS/acreditação)
- `CAPIM_DATA.RESTRICTED.CLINICS_SENSITIVE_INFORMATION` (endereços)
- `CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_QTY_USERS` (contagens `qty_*`)

### Downstream (consumo no repo)
- **View de consumo (dim, sem endereço)**: `CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_DIM_V1`  
  - Doc: `docs/reference/CLINIC_DIM_V1.md`
  - DDL: `queries/views/financial_ops/create_view_clinic_dim_v1.sql`
- **Auditorias / estudos** (snapshot):
  - `queries/audit/financial_ops/*has_capim_pos*` (usa `has_capim_pos` como snapshot)

## Colunas (por camada semântica)
### 1) `clinic_identity`
- `clinic_id`, `clinic_name`, `clinic_document_type`, `clinic_creation_date`

### 2) `clinic_segmentation`
- `is_independent_clinic`, `business_segmentation`, `interest_category`
- `clinic_group`, `clinic_group_id`
- `clinic_uf`, `clinic_city`

### 3) `clinic_address`
- `cep`, `address`, `address_number`, `neighborhood`

### 4) `clinic_acquisition_onboarding`
- `signup_lead_type`, `clinic_type`, `management_system_type`, `previous_software`
- `clinic_employee_number`, `employee_count_description`, `chair_count`, `has_receptionist`
- `finance_interest_reasons`, `user_roles`, `deal_loss_reason`

### 5) `saas_snapshot_now`
- `is_subscriber`, `was_subscriber`, `current_subscription_plan_type`, `most_recent_subscription_number`
- `has_requested_cancellation`, `cancellation_reason_reported_on_capim_dash`, `most_recent_subscription_cancellation_reason`
- Derivados úteis:
  - **ex-assinante**: `was_subscriber = TRUE AND is_subscriber = FALSE`
  - Consistencia esperada: `is_subscriber = TRUE` implica `was_subscriber = TRUE` (4 casos fora do esperado, tratar como bug).
  - `has_requested_cancellation = TRUE` indica cancelamento solicitado/pendente; `cancellation_reason_reported_on_capim_dash` guarda o motivo informado na solicitacao.
  - `most_recent_subscription_cancellation_reason` parece refletir o estado do cancelamento mais recente (dominios: `cancellation_requested`, `payment_failed`).
  - **Datas canônicas (nível clínica)**:
    - **Solicitação**: `CANCELLATION_REQUESTED_ON_CAPIM_DASH_AT`.
    - **Cancelamento efetivo**: usar `MOST_RECENT_SUBSCRIPTION_CURRENT_PERIOD_ENDS_AT` quando `IS_MOST_RECENT_SUBSCRIPTION_CANCELED = TRUE`.

### 6) `pos_snapshot_now`
- `has_capim_pos`, `clinic_pos_status`, `has_asked_for_accreditation`

### 7) `bnpl_snapshot_now`
- `is_bnpl_eligible`, `clinic_credit_score`, `has_signed_contract`
  - `clinic_credit_score` usa escala **0-9** (menor = menor risco); `NULL` significa sem score (ainda nao avaliado).
  - `has_signed_contract = TRUE` **nao** implica `is_bnpl_eligible = TRUE`: existem **960** clinicas com contrato assinado e elegibilidade atual `FALSE` (provavel perda de elegibilidade).

### 8) `engagement_snapshot_now`
- `last_activity_at`, `last_dash_activity_at`, `last_bnpl_activity_at`

### 9) `users_qty_snapshot_now`
- `qty_current_users`, `qty_discarded_users`, `qty_current_admin_users`
- `qty_dentist_current`, `qty_dentist_discarded`, `qty_staff_current`, `qty_staff_discarded`
- `qty_historic_users`

## Visão geral
- linhas: **45.099** (clínicas distintas: **45.099**; duplicatas por `clinic_id`: **0**)
- `clinic_uf`/`clinic_city`: **3,37%** nulo
- `clinic_pos_status`: **96,35%** nulo (esperado; poucas clínicas têm POS)
- `clinic_credit_score`: **1,15%** nulo
- `last_activity_at`: **31,10%** nulo

## Domínios (principais)
### INTEREST_CATEGORY
| VALUE | CNT |
|---|---:|
| Apenas BNPL | 14.380 |
| BNPL e SaaS | 9.498 |
| Apenas SaaS | 9.429 |
| Desconhecido | 6.300 |
| BNPL, SaaS e Maquininha | 4.008 |
| Apenas Maquininha | 657 |
| BNPL e Maquininha | 520 |
| SaaS e Maquininha | 307 |

### BUSINESS_SEGMENTATION
| VALUE | CNT |
|---|---:|
| Independente | 41.070 |
| Rede Homologada | 3.325 |
| Independente - Legado | 704 |

### SaaS (IS_SUBSCRIBER × WAS_SUBSCRIBER)
| IS_SUBSCRIBER | WAS_SUBSCRIBER | CNT |
|---|---|---:|
| false | false | 33.100 |
| false | true | 6.523 |
| true | true | 5.472 |
| true | false | 4 |

### HAS_CAPIM_POS
| VALUE | CNT |
|---|---:|
| false | 43.455 |
| true | 1.644 |

### FINANCE_INTEREST_REASONS (catalogo, multi-selecao)
Campo aparece como lista serializada (ex.: `["revenue_growth", "need_financing"]`). Top valores:
| VALUE | CNT |
|---|---:|
| <NULL> | 31.267 |
| [] | 9.374 |
| ["revenue_growth"] | 1.179 |
| ["revenue_growth", "need_financing", "new_financing"] | 459 |
| ["new_financing"] | 441 |
| ["others"] | 434 |

### USER_ROLES (catalogo, multi-selecao)
Também aparece como lista serializada. Top valores:
| VALUE | CNT |
|---|---:|
| <NULL> | 31.267 |
| [] | 6.372 |
| ["dentist"] | 1.565 |
| ["owner"] | 1.533 |
| ["owner", "dentist"] | 1.472 |
| ["owner", "dentist", "admin"] | 655 |

### DEAL_LOSS_REASON (catalogo)
Alta cardinalidade com combinacoes (ex.: `"... , Sem contato"`). Top valores:
| VALUE | CNT |
|---|---:|
| "" | 10.290 |
| <NULL> | 8.315 |
| Sem contato | 2.546 |
| Cadencia de contato finalizada e sem resposta | 2.089 |
| Sem contato, Sem contato | 2.041 |
| Sumiu | 1.627 |
| Parou de responder | 1.368 |

## Drift temporal (suspeita em cancelamentos)
Usando `last_dash_activity_at` (fallback `last_activity_at`) como proxy de tempo:
- `cancellation_reason_reported_on_capim_dash` cresce a partir de 2024-11 e segue alto em 2025.
- `most_recent_subscription_cancellation_reason` fica dominado por `cancellation_requested` e `payment_failed`, com **salto em 2026-01** (provavel mudanca de pipeline ou atualizacao em massa).

> Observacao: a MRI e snapshot. Estes sinais sao **proxy temporal** (nao “as-of”). Se precisarmos de drift real, investigar a origem em `CAPIM_ANALYTICS.CLINICS`/logs de cancelamento.

## Convergência — CLINICS vs SUBSCRIPTION_CANCELLATION_REQUESTS
Comparacao da data de solicitacao de cancelamento (nivel clinica):
- `CLINICS.cancellation_requested_on_capim_dash_at` cobre **3.032** clinicas.
- `SUBSCRIPTION_CANCELLATION_REQUESTS` cobre **1.059** clinicas (com `clinic_id`).
- Overlap: **757** clinicas (apenas **22,71%** das clinicas com algum registro em uma das fontes).
- Quando ambas existem, **750/757** casos tem **delta 0 dia**; **7** casos com delta > 30 dias.

Conclusao: **CLINICS** permanece como fonte recomendada para “última solicitação por clínica”.  
`SUBSCRIPTION_CANCELLATION_REQUESTS` deve ser documentada e usada como **histórico de eventos** (com baixa cobertura por clínica).

## Janelas de atividade (timestamps)
- `last_activity_at`: **2022-08-15** → **2026-01-21** (31,10% nulo)
- `last_dash_activity_at`: **2022-08-15** → **2026-01-21**
- `last_bnpl_activity_at`: **2021-09-06** → **2026-01-21**

## Schema (completo)
> Observação: como é Dynamic Table, o schema pode evoluir; manter este doc atualizado quando novos campos forem adicionados.

| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---:|
| CLINIC_ID | NUMBER | YES | 1 |
| CLINIC_NAME | TEXT | YES | 2 |
| CLINIC_DOCUMENT_TYPE | TEXT | YES | 3 |
| CLINIC_CREATION_DATE | DATE | YES | 4 |
| IS_INDEPENDENT_CLINIC | BOOLEAN | YES | 5 |
| BUSINESS_SEGMENTATION | TEXT | YES | 6 |
| CLINIC_GROUP | TEXT | YES | 7 |
| CLINIC_GROUP_ID | NUMBER | YES | 8 |
| CLINIC_UF | TEXT | YES | 9 |
| CLINIC_CITY | TEXT | YES | 10 |
| CEP | TEXT | YES | 11 |
| ADDRESS | TEXT | YES | 12 |
| ADDRESS_NUMBER | TEXT | YES | 13 |
| NEIGHBORHOOD | TEXT | YES | 14 |
| SIGNUP_LEAD_TYPE | TEXT | YES | 15 |
| CLINIC_TYPE | TEXT | YES | 16 |
| MANAGEMENT_SYSTEM_TYPE | TEXT | YES | 17 |
| PREVIOUS_SOFTWARE | TEXT | YES | 18 |
| CLINIC_EMPLOYEE_NUMBER | NUMBER | YES | 19 |
| EMPLOYEE_COUNT_DESCRIPTION | TEXT | YES | 20 |
| CHAIR_COUNT | NUMBER | YES | 21 |
| HAS_RECEPTIONIST | BOOLEAN | YES | 22 |
| FINANCE_INTEREST_REASONS | TEXT | YES | 23 |
| USER_ROLES | TEXT | YES | 24 |
| DEAL_LOSS_REASON | TEXT | YES | 25 |
| INTEREST_CATEGORY | TEXT | YES | 26 |
| IS_SUBSCRIBER | BOOLEAN | YES | 27 |
| WAS_SUBSCRIBER | BOOLEAN | YES | 28 |
| CURRENT_SUBSCRIPTION_PLAN_TYPE | TEXT | YES | 29 |
| MOST_RECENT_SUBSCRIPTION_NUMBER | NUMBER | YES | 30 |
| HAS_CAPIM_POS | BOOLEAN | YES | 31 |
| CLINIC_POS_STATUS | TEXT | YES | 32 |
| HAS_ASKED_FOR_ACCREDITATION | BOOLEAN | YES | 33 |
| IS_BNPL_ELIGIBLE | BOOLEAN | YES | 34 |
| CLINIC_CREDIT_SCORE | NUMBER | YES | 35 |
| HAS_SIGNED_CONTRACT | BOOLEAN | YES | 36 |
| LAST_ACTIVITY_AT | TIMESTAMP_NTZ | YES | 37 |
| LAST_DASH_ACTIVITY_AT | TIMESTAMP_NTZ | YES | 38 |
| LAST_BNPL_ACTIVITY_AT | TIMESTAMP_NTZ | YES | 39 |
| HAS_REQUESTED_CANCELLATION | BOOLEAN | YES | 40 |
| CANCELLATION_REASON_REPORTED_ON_CAPIM_DASH | TEXT | YES | 41 |
| MOST_RECENT_SUBSCRIPTION_CANCELLATION_REASON | TEXT | YES | 42 |
| QTY_CURRENT_USERS | NUMBER | YES | 43 |
| QTY_DISCARDED_USERS | NUMBER | YES | 44 |
| QTY_CURRENT_ADMIN_USERS | NUMBER | YES | 45 |
| QTY_DENTIST_DISCARDED | NUMBER | YES | 46 |
| QTY_DENTIST_CURRENT | NUMBER | YES | 47 |
| QTY_STAFF_DISCARDED | NUMBER | YES | 48 |
| QTY_STAFF_CURRENT | NUMBER | YES | 49 |
| QTY_HISTORIC_USERS | NUMBER | YES | 50 |

## Arquivos relacionados no repo
- View de consumo (sem PII): `docs/reference/CLINIC_DIM_V1.md` e `queries/views/financial_ops/create_view_clinic_dim_v1.sql`

