# Referência — `CLINIC_DIM_V1` (grão `clinic`)

Query canônica (view DDL): `queries/views/financial_ops/create_view_clinic_dim_v1.sql`

## O que é
`CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_DIM_V1` é uma **view de consumo** no grão **1 linha por `clinic_id`**, com um conjunto **enxuto** de atributos de clínica para:
- estratificação (independente vs rede, segmentação, UF/cidade);
- cortes operacionais (SaaS “hoje”, elegibilidade BNPL “hoje”);
- contexto mínimo em análises BNPL sem carregar dezenas de variáveis.

> Importante: esta view é **SNAPSHOT** (estado atual). Ela **não** é temporalizada.

## Visao geral
- status de populacao: **nao aplicavel** (view snapshot, sem data maxima; usar data de materializacao).

## Fonte e linhagem
- **Fonte principal**: `CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_MOST_RELEVANT_INFO` (MRI).
- **Doc da MRI**: `docs/reference/CLINIC_MOST_RELEVANT_INFO.md` (explica upstreams e guardrails).

Upstreams (via MRI; quando for necessário “descer um nível”):
- `CAPIM_DATA.CAPIM_ANALYTICS.CLINICS`
- `CAPIM_DATA.CAPIM_ANALYTICS.CLINIC_ONBOARDING_PROFILES`
- `CAPIM_DATA.CAPIM_ANALYTICS.CLINIC_ACQUISITION_DETAILS`
- `CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_QTY_USERS`
- `CAPIM_DATA.RESTRICTED.CLINICS_SENSITIVE_INFORMATION` (PII; não expor no `CLINIC_DIM_V1`)

## Política de PII
- `CLINIC_DIM_V1` **não** expõe campos de endereço/CEP (vindos de `CAPIM_DATA.RESTRICTED.CLINICS_SENSITIVE_INFORMATION`).
- Geografia “não sensível” (UF/cidade) é mantida.

## Colunas (por camada semântica)
### 1) `clinic_static_like` (quase-imutável; ainda assim vem de snapshot)
Use para cortes estruturais e segmentações:
- `clinic_creation_date`
- `clinic_is_independent_clinic`
- `clinic_business_segmentation`
- `clinic_interest_category`
- `clinic_uf`, `clinic_city`
- `clinic_signup_lead_type`
- `clinic_type`
- `clinic_management_system_type`
- `clinic_employee_count_description`
- `clinic_chair_count`

### 2) `clinic_snapshot_now` (estado atual; não usar como histórico)
Use para filtros de “estado agora” e estratificações de monitoramento:
- `clinic_is_subscriber`, `clinic_was_subscriber`, `clinic_is_ex_subscriber`, `clinic_saas_bucket`
- `clinic_current_subscription_plan_type`
- `clinic_most_recent_subscription_start_date`, `clinic_most_recent_subscription_end_date` (spell mais recente)
- `clinic_most_recent_subscription_current_period_started_at`, `clinic_most_recent_subscription_current_period_ends_at` (período corrente de cobrança)
- `clinic_most_recent_subscription_status`, `clinic_subscription_cycle_status`
- `clinic_has_requested_cancellation`, `clinic_cancellation_requested_on_capim_dash_at`, `clinic_cancellation_reason_reported_on_capim_dash`
- `clinic_most_recent_subscription_canceled_at`, `clinic_most_recent_subscription_cancellation_reason`, `clinic_most_recent_subscription_number`
- `clinic_is_bnpl_eligible`
- `clinic_last_bnpl_activity_at`
- `clinic_group_id`, `clinic_group`
- `clinic_snapshot_asof_date`

### 3) BNPL (snapshot, com guardrails)
- `clinic_has_signed_contract`: proxy operacional de “já teve contrato BNPL assinado”; **não** usar como proxy de SaaS.
- `clinic_credit_score`: score/risco de clínica como **snapshot** (sem “as-of time”).

## Atributos temporais (“as-of time”) — regra canônica
Alguns atributos **mudam no tempo** e, quando a pergunta é “no tempo do evento” (ex.: explicar conversões por clínica), precisam ser resolvidos com regra **as-of**:

### Score dinâmico de clínica
Fonte recomendada: `CAPIM_DATA.CAPIM_ANALYTICS.CLINIC_SCORE_LOGS`.

Regra (canônica no repo, já aplicada em C1/C2):
- para cada evento (C1 ou C2), escolher o **último** score com `clinic_score_changed_at <= event_ts`.
- quando não houver match, o campo fica `NULL` e o `match_stage` deve sinalizar `no_match`.

Exemplo (padrão de join “as-of”):

```sql
WITH events AS (
  SELECT
    clinic_id,
    event_ts
  FROM some_event_table
),
ranked AS (
  SELECT
    e.clinic_id,
    e.event_ts,
    l.clinic_score_changed_at,
    l.clinic_credit_score,
    ROW_NUMBER() OVER (
      PARTITION BY e.clinic_id, e.event_ts
      ORDER BY l.clinic_score_changed_at DESC
    ) AS rn
  FROM events e
  LEFT JOIN CAPIM_DATA.CAPIM_ANALYTICS.CLINIC_SCORE_LOGS l
    ON l.clinic_id = e.clinic_id
   AND l.clinic_score_changed_at <= e.event_ts
)
SELECT
  clinic_id,
  event_ts,
  clinic_credit_score AS clinic_credit_score_at_event,
  clinic_score_changed_at AS clinic_credit_score_changed_at_matched
FROM ranked
WHERE rn = 1;
```

## Checks mínimos (sanidade)
- **Grão**: 1 linha por `clinic_id`.
- **Nulos esperados**: `clinic_city/clinic_uf` podem ter alto missing no universo amplo.
- **Guardrail SaaS vs BNPL**: `clinic_has_signed_contract` não é proxy de SaaS.

## Nota importante — “períodos SaaS” (spells)
`CLINIC_DIM_V1` já expõe campos do **primeiro** e do **spell mais recente** via `CAPIM_DATA.CAPIM_ANALYTICS.CLINICS` (ex.: `clinic_most_recent_subscription_start_date/end_date`).  
Isso ajuda a modelar “janelas” de assinatura, mas **não substitui** um histórico completo de spells se a pergunta exigir (ex.: múltiplas reassinaturas ao longo do tempo).

## Arquivos no repo (fonte da verdade)
- View (DDL): `queries/views/create_view_clinic_dim_v1.sql`
- Catálogo de colunas: `queries/catalog/clinic_dim_v1_columns_documented.sql`

## Fora do escopo (fase posterior)
Nesta fase evitamos discutir/enriquecer `clinic-month`. Ficam para depois:
- `CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_FEATURES_SNAPSHOT_V1` (snapshot mais amplo para consumo)
- `CAPIM_DATA_DEV.POSSANI_SANDBOX.CLINIC_ACTIVITY_MONTHLY_V1` (atividade SaaS mensal)
- painéis `clinic-month` (funil ao longo do tempo, shares de rejeição, perfil de pacientes por mês)
