---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: USERS
domain: BASE
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2022-07-21"
  end: "2026-01-29"
  status: ACTIVE
total_records: 74119

direct_dependencies:
  - CLINICS           # clinic_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents:
  - BUDGETS           # via user_id e dentist_id
  - PROCEDURES        # via user_id e dentist_id
  - TIME_SLOTS        # via user_id
  - EVOLUTIONS        # via user_id
  - ANNOTATIONS       # via user_id
  - FINANCIAL_REGISTRIES # via dentist_id e user_id

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - pii_sensitivity          # Campos sensíveis (email, phone, cpf) mascarados ou sensíveis
  - role_homogenization      # 85% são 'dentist'; staff é 14%
  - created_by_nulls         # Legacy records (Nov/2022 e anterior) têm created_by nulo
  - professional_registry_raw # Campos de registro (CRO) são preenchimento livre/sujo (34% fill)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/USERS.md"
drill_down_triggers:
  - "distribuição de cargos (ROLE)"
  - "análise de permissões (ADMIN)"
  - "estratificação por data de criação (drift temporal)"
---

# USERS

> **Operadores da Plataforma.** Representa tanto profissionais de saúde (dentistas) quanto equipe administrativa (staff).

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `users` |
| Query canônica | `queries/origin/dash_production_users.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por `id`.
- **Papel Ontológico**: Agente executor de ações no sistema. Quase toda ação clínica ou financeira é carimbada com um `user_id`.
- **ROLE**: Diferencia produtores diretos (`dentist`) de suporte (`staff`).
- **ADMIN**: Indica se o usuário possui poderes de gestão na clínica.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `clinic_id` | NUMBER | Y | 0% | FK para clínica |
| `name` | TEXT | Y | 0% | Nome completo (PII) |
| `role` | TEXT | Y | 0.01% | `dentist` ou `staff` |
| `admin` | BOOLEAN | Y | 0.95% | Flag de administrador |
| `discarded_at` | TIMESTAMP | Y | 87.9% | Exclusão lógica (usuário inativado) |

---

## Armadilhas / Guardrails

> [!WARNING]
> **Dados Sensíveis (PII):**
> Esta entidade contém informações sensíveis. Em ambientes de teste/analíticos, os campos `email`, `phone` e `cpf` podem estar mascarados ou devem ser tratados com sigilo.

> [!CAUTION]
> **Registro Profissional Sujo:**
> `professional_registry` (CRO) não possui máscara de entrada rigorosa. Espere encontrar valores como "12345" ou "00000".



> [!NOTE]
> **Janela Histórica:**
> A partir de Dezembro/2022, o campo `created_by` passou a ser preenchido de forma consistente. Antes disso, é majoritariamente nulo.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de Usuários | ~74K |
| Clínicas Alcançadas | ~46K |
| Taxa de Descarte | ~12% |
| Share Dentistas | ~85% |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação inicial. Stats de roles e janelas temporais confirmados. |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [USERS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/USERS.md).

Consulte o original se você precisar:
- [ ] **Análise de Login**: `sign_in_count` e `last_sign_in_at`
- [ ] **Linhagem de Criação**: `created_by` detalhado por período
- [ ] **Estado de Registro**: logs de IPs e tokens de confirmação
