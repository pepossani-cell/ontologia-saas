---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: CLINIC_DIM_V1
domain: BASE
grain: clinic_id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "SNAPSHOT"
  end: "2026-01-29"
  status: ACTIVE
total_records: 19632 # Aproximado baseado em PATIENTS

direct_dependencies:
  - CLINIC_MOST_RELEVANT_INFO # Fonte principal

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
# Esta é uma VIEW de consumo, logo ela é dependente de outras.
# Mas outras entidades usam clinic_id dela.
native_dependents:
  - USERS
  - PATIENTS
  - BUDGETS
  - PROCEDURES
  - FINANCIAL_REGISTRIES

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - snapshot_only            # Não contém histórico; reflete o "estado agora"
  - as_of_mismatch           # Se usada para explicar eventos passados, pode causar viés de sobrevivência
  - high_geo_missingness    # UF/Cidade podem ter nulos no universo amplo
  - contract_vs_saas_proxy   # has_signed_contract NÃO é proxy de SaaS ativo

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/CLINIC_DIM_V1.md"
drill_down_triggers:
  - "segmentação por tipo de sistema (management_system_type)"
  - "elegibilidade BNPL (is_bnpl_eligible)"
  - "status de assinatura (saas_bucket)"
---

# CLINIC_DIM_V1

> **Dimensão Mestra de Clínicas.** View consolidada com os atributos mais relevantes para estratificação e segmentação de clínicas.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA_DEV` |
| Schema | `POSSANI_SANDBOX` |
| View | `CLINIC_DIM_V1` |
| Query canônica | `queries/views/financial_ops/create_view_clinic_dim_v1.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por `clinic_id`.
- **Propósito**: Facilitar o corte de dados por UF, tamanho de clínica, segmentação de negócio e elegibilidade BNPL.
- **Natureza**: **SNAPSHOT**. Reflete a última foto conhecida da clínica.

---

## Atributos Estruturais (Quase-Imutáveis)

- `clinic_is_independent_clinic`: Indica se é rede ou solo.
- `clinic_uf`, `clinic_city`: Localização geográfica.
- `clinic_type`: Tipo de estabelecimento.
- `clinic_chair_count`: Número de cadeiras (proxy de tamanho).

---

## Campos de Estado (Snapshot Agora)

| Campo | Descrição |
|-------|-----------|
| `clinic_is_subscriber` | Status atual de assinante SaaS |
| `clinic_saas_bucket` | Segmentação por tempo de casa/plano |
| `clinic_is_bnpl_eligible`| Elegibilidade para crédito BNPL |
| `clinic_credit_score` | Score de crédito (Snapshot) |

---

## Armadilhas / Guardrails

> [!DANGER]
> **Viés de Sobrevivência (Survivorship Bias):**
> Como a view é snapshot, usá-la para analisar eventos de 1 ano atrás pode ser perigoso (ex: filtrar por `clinic_is_subscriber=true` hoje para explicar churn do ano passado). Para análises históricas rigorosas, use `CLINIC_SCORE_LOGS` ou similar.

> [!CAUTION]
> **SaaS vs Contrato BNPL:**
> `clinic_has_signed_contract` indica que a clínica assinou um contrato de crédito em algum momento, mas **não garante** que ela seja uma assinante SaaS ativa hoje.

---

## Regra de Join "As-Of" (Score Dinâmico)

Se precisar do score da clínica no **exato momento de um evento**, não use esta view. Use este padrão SQL:

```sql
SELECT ...
FROM events e
LEFT JOIN CAPIM_DATA.CAPIM_ANALYTICS.CLINIC_SCORE_LOGS l
  ON l.clinic_id = e.clinic_id
 AND l.clinic_score_changed_at <= e.event_ts
QUALIFY ROW_NUMBER() OVER (PARTITION BY e.clinic_id, e.event_ts ORDER BY l.clinic_score_changed_at DESC) = 1
```

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [CLINIC_DIM_V1.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/CLINIC_DIM_V1.md).

Consulte o original se você precisar:
- [ ] **Linhagem Completa**: entender todos os upstreams (MRI, Onboarding, etc.)
- [ ] **Dicionário de Planos**: `current_subscription_plan_type`
- [ ] **Campos de Cancelamento**: motivos e datas de solicitação de churn
- [ ] **Estatísticas de Geografia**: cobertura de UF/Cidade
