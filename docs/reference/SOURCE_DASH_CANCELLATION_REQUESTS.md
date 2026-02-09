# Referencia — `SOURCE_DASH_CANCELLATION_REQUESTS`

Fonte: `CAPIM_DATA.SOURCE_STAGING.SOURCE_DASH_CANCELLATION_REQUESTS`
Query canonica: `queries/origin/source_staging_source_dash_cancellation_requests.sql`

## O que e
Tabela **raw** de solicitacoes de cancelamento feitas no Dash (SaaS), com status e motivos.

## Semantica (negocio ↔ tecnico)
- **Grao**: 1 linha por `cancellation_id` (solicitacao).
- **user_id**: usuario que abriu a solicitacao.
- **clinic_id**: clinica associada a solicitacao.
- **cancellation_status**: estado da solicitacao (na amostra atual, apenas `PENDING`).
- **cancellation_reasons**: lista serializada de motivos (ex.: `["price","other"]`).
- **cancellation_comment**: comentario livre (quando presente).

## Visao geral
- linhas: **2.508**
- ids distintos (`cancellation_id`): **2.508**
- clinicas distintas (`clinic_id`): **1.320**
- status de populacao: **ativa** (max `cancellation_updated_at`: **2026-01-21**)

## Nulos (campos principais)
- `cancellation_id`: **0**
- `clinic_id`: **0**
- `cancellation_created_at`: **0**
- `cancellation_updated_at`: **0**
- `cancellation_status`: **0**
- `cancellation_reasons`: **0**
- `cancellation_comment`: **0** (mas **46%** sao string vazia)

## cancellation_comment (aprofundamento)
- preenchimento: **0% nulo**, porem **1.153** linhas com string vazia.
- cardinalidade: **1.183** comentarios distintos.
- tamanho medio: **~54** caracteres (mediana **15**, p90 **149**).
- exemplos (mais frequentes): pedidos de cancelamento/estorno, reclamacoes de suporte e falta de uso.

## Dominios (principais)
### CANCELLATION_STATUS
| VALUE | CNT |
|---|---:|
| PENDING | 2.508 |

### CANCELLATION_REASONS
Campo aparece como lista serializada. Top valores:
| VALUE | CNT |
|---|---:|
| ["other"] | 1.009 |
| ["price"] | 521 |
| ["nao_tenho_clinica"] | 147 |
| ["approval_rate_bnpl"] | 95 |
| ["bad_support"] | 63 |
| ["bad_support","other"] | 46 |
| ["migracao_dados"] | 43 |
| ["price","other"] | 35 |

## Janelas temporais
- `cancellation_created_at`: **2025-06-03** → **2026-01-21**
- `cancellation_updated_at`: **2025-06-03** → **2026-01-21**

## Anomalia — motivo `price`
Houve um periodo com pico anormal de `price`, coerente com erro de registro de `other`:
- **2025-06 → 2025-08** (pico em **2025-07**).
- Shares mensais de `price`:
  - 2025-06: **42,24%**
  - 2025-07: **64,22%**
  - 2025-08: **41,35%**
  - 2025-09 em diante: ~**13–19%** (retorno ao patamar).

## Regra de correcao (certeza)
Confirmado: durante o periodo anomalo, `other` foi registrado como `price`.
- **Data de correcao no ar**: **2025-09-03** (primeiro dia com 7 dias consecutivos de regime estavel: `price` baixo e `other` alto).
- **Regra**: para `cancellation_created_at` **< 2025-09-03**, substituir `"price"` (e `"preco"`) por `"other"` em `cancellation_reasons`.
- View corrigida: `CAPIM_DATA_DEV.POSSANI_SANDBOX.SOURCE_DASH_CANCELLATION_REQUESTS_CORRECTED_V1` (ver doc abaixo).

## Schema (completo)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---:|
| CANCELLATION_ID | NUMBER | NO | 1 |
| USER_ID | NUMBER | YES | 2 |
| CLINIC_ID | NUMBER | YES | 3 |
| CANCELLATION_CREATED_AT | TIMESTAMP_NTZ | YES | 4 |
| CANCELLATION_UPDATED_AT | TIMESTAMP_NTZ | YES | 5 |
| CANCELLATION_STATUS | TEXT | YES | 6 |
| CANCELLATION_REASONS | TEXT | YES | 7 |
| CANCELLATION_COMMENT | TEXT | YES | 8 |
| IS_MOST_RECENT_CANCELLATION_REQUEST_REPORTED_ON_CAPIM_DASH | BOOLEAN | YES | 9 |

## Observacoes
- Esta tabela e **mais recente** que `CAPIM_ANALYTICS.SUBSCRIPTION_CANCELLATION_REQUESTS`.
- Os motivos aparecem com sinonimos (`price` vs `preco`, `other` vs `outros`), sugerindo padronizacao.
