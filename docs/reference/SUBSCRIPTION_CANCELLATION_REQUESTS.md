# Referência — `SUBSCRIPTION_CANCELLATION_REQUESTS`

Fonte: `CAPIM_DATA.CAPIM_ANALYTICS.SUBSCRIPTION_CANCELLATION_REQUESTS`

## O que é
Registro de **solicitações de cancelamento** do SaaS, com **timestamps** da solicitação e metadados do status/assinatura.

## Semântica (negócio ↔ técnico)
- **Grão**: 1 linha por solicitação (não por clínica).
- **Clinic ID**: pode ser `NULL` (alta nulidade); quando presente, identifica a clínica que solicitou.
- **Uso recomendado**: histórico de solicitações de cancelamento (eventos).

## Visão geral
- linhas: **13.835**
- clínicas distintas (com `clinic_id`): **1.059**
- `clinic_id` nulo: **12.768** (alta nulidade)

## Janelas temporais
- `cancellation_requested_at`: **2023-12-22** → **2025-10-06**

## Recência (observação)
Esta tabela **não** é a mais recente para cancelamentos. A fonte `SOURCE_STAGING.SOURCE_DASH_CANCELLATION_REQUESTS` tem dados até **2026-01-21** (ver abaixo).

## Domínios (principais)
### SUBSCRIPTION_STATUS
| VALUE | CNT |
|---|---:|
| canceled | 8.397 |
| active | 5.197 |
| past_due | 221 |
| pending | 19 |
| trialing | 1 |

### CANCELLATION_REASON
Campo aparece como lista serializada (ex.: `["Outro"]`). Top valores:
| VALUE | CNT |
|---|---:|
| <NULL> | 13.610 |
| ["Outro"] | 61 |
| ["Baixa taxa de aprovação no financiamento capim"] | 48 |
| ["Recusado no credenciamento para financiamento capim"] | 27 |
| ["Falta de funcionalidades importantes no software"] | 23 |
| ["Insatisfação com o atendimento"] | 19 |
| ["Alta taxa de juros no financiamento capim"] | 17 |

## Nulos (campos principais)
- `clinic_id`: **12.768**
- `cancellation_requested_at`: **12.768**
- `cancellation_reason`: **13.610**
- `subscription_started_at`: **702**
- `subscription_ended_at`: **6.099**

## Schema (completo)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---:|
| HS_ID_ACTIVITY_TYPE | NUMBER | YES | 1 |
| HS_MEETING_CREATED_AT | TIMESTAMP_NTZ | YES | 2 |
| PROPERTY_HS_ACTIVITY_TYPE | TEXT | YES | 3 |
| PROPERTY_HS_MEETING_OUTCOME | TEXT | YES | 4 |
| COMPANY_ID | NUMBER | YES | 5 |
| CLINIC_ID | TEXT | YES | 6 |
| CANCELLATION_REQUESTED_AT | TIMESTAMP_NTZ | YES | 7 |
| CANCELLATION_REASON | TEXT | YES | 8 |
| SUBSCRIPTION_STARTED_AT | TIMESTAMP_NTZ | YES | 9 |
| SUBSCRIPTION_ENDED_AT | TIMESTAMP_NTZ | YES | 10 |
| SUBSCRIPTION_STATUS | TEXT | YES | 11 |

## Observações
- A cobertura de clínicas é **baixa** e a coluna `clinic_id` é majoritariamente nula; portanto, esta fonte não substitui `CAPIM_ANALYTICS.CLINICS` para “última solicitação por clínica”.

## Fontes adjacentes (mais recentes)
Recência observada em `CAPIM_DATA`:
- `SOURCE_STAGING.SOURCE_DASH_CANCELLATION_REQUESTS`: `cancellation_created_at`/`updated_at` até **2026-01-21**
- `SOURCE_STAGING.SOURCE_DASH_SUBSCRIPTIONS`: `dash_subscription_updated_at` até **2026-01-21**
- `SANDBOX.SNAPSHOT_CLINIC_SUBSCRIPTIONS`: `subscription_current_period_ends_at` até **2026-10-13**
- `SANDBOX.SNAPSHOT_CLINIC_ACQUISITION_DETAILS_V2`: `most_recent_cancellation_requested_in_dash_at` até **2025-10-14**

