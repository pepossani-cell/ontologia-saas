---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: PROCEDURE_TYPES
domain: CLÍNICO
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2022-08-05"
  end: "2026-01-29"
  status: ACTIVE
total_records: 17290059

direct_dependencies:
  - CLINICS           # clinic_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents:
  - PROCEDURES        # via procedure_type_id

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - base_value_sparse       # base_value ~96.6% NULL
  - base_value_consistency  # base_value não garante valor real em PROCEDURES
  - code_non_unique         # code pode repetir dentro da clínica

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/PROCEDURE_TYPES.md"
drill_down_triggers:
  - "perfil de amounts base_value"
  - "mapeamento de campos da query canônica"
---

# PROCEDURE_TYPES

> **Catálogo de tipos de procedimentos.** Define nomes, códigos e valores base por clínica.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `procedure_types` |
| Query canônica | `queries/origin/source_dash_procedure_types.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por `id`
- **Exclusão Lógica**: Verificar `discarded_at`.
- **`base_value`**: Preço padrão sugerido. **96.6% NULL**. Não usar como fonte única de verdade para precificação real.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `name` | TEXT | Y | 0% | Nome do tipo de procedimento |
| `code` | TEXT | Y | 5.13% | Código interno da clínica |
| `base_value` | NUMBER | Y | **96.64%** | Valor base em centavos (esparso) |
| `clinic_id` | NUMBER | Y | 0% | FK para clínica |

---

## Armadilhas / Guardrails

> [!WARNING]
> **Base Value é muito esparso:**
> Quase 97% dos tipos de procedimento não possuem `base_value` cadastrado.

> [!WARNING]
> **Inconsistência de Preço:**
> O `base_value` é apenas uma sugestão. O valor real cobrado está na tabela `PROCEDURES`.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de registros | ~17.3M |
| Clínicas distintas | ~46.3K |
| Período | 2022-08-05 → 2026-01-29 |
| Descartados (`discarded_at` IS NOT NULL) | 1.79% |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação inicial via Snowflake. Janelas temporais e stats confirmados. |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [PROCEDURE_TYPES.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/PROCEDURE_TYPES.md).

Consulte o original se você precisar:
- [ ] **Perfil de amounts (base_value)**: centis detalhados
- [ ] **Queries de auditoria (SQL inline)**: para reproduzir as análises
