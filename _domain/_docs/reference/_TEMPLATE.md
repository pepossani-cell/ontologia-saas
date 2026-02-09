# _TEMPLATE.md — Template de Entidade com Frontmatter

> Use este template para criar docs de referência com metadados estruturados.

---

```yaml
---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: NOME_DA_ENTIDADE           # Nome canônico da entidade
domain: MÓDULO                     # Ex: NEGOCIAÇÃO, FINANCEIRO, AGENDA
grain: campo_id                    # Ex: budget_id, patient_id
trust_level: CANONICAL             # CANONICAL | HYPOTHESIS | DEPRECATED
last_verified: 2026-01-29          # Data da última validação via Snowflake
temporal_window:
  start: "2022-01-01"              # Primeiro registro observado
  end: "2026-01-29"                # Último registro observado (ou "present")
  status: ACTIVE                   # ACTIVE | DEPRECATED_AFTER_END
direct_dependencies:               # Entidades que esta depende (FK outgoing)
  - ENTIDADE_PAI_1
  - ENTIDADE_PAI_2

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents:
  - ENTIDADE_FILHA_NATIVA_1

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
# IMPORTANTE: marcar explicitamente para não confundir com fontes canônicas
derived_dependents:
  - VIEW_DERIVADA_1   # Schema onde foi criada
failure_modes:                     # Armadilhas conhecidas
  - drift_temporal
  - null_semantics

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/NOME_ENTIDADE.md"
drill_down_triggers:
  - "paths do METADATA (VARIANT)"
  - "drift temporal por mês"
  - "valores top-N por coluna TEXT"
---
```

---

## Descrição

Breve descrição da entidade e seu propósito no domínio.

---

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `NOME_DA_TABELA` |
| Espelho local | `queries/origin/nome_da_tabela.sql` |

---

## Campos Críticos

| Campo | Tipo | Nullable | Descrição |
|-------|------|----------|-----------|
| `id` | NUMBER | N | PK |
| `campo_fk` | NUMBER | Y | FK para ENTIDADE_X |
| `created_at` | TIMESTAMP_NTZ | N | Data de criação |

---

## Armadilhas / Guardrails

> [!WARNING]
> Descreva armadilhas conhecidas, semânticas não-óbvias, drifts temporais, etc.

---

## Métricas de Cobertura (última validação)

| Métrica | Valor |
|---------|-------|
| Total de registros | X |
| Match rate (campo_fk) | Y% |
| Nulls em campo_crítico | Z% |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação inicial |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte o arquivo referenciado em `full_reference`.

Consulte o original se você precisar:
- [ ] **Detalhe específico 1**: descrição
- [ ] **Detalhe específico 2**: descrição
- [ ] **Queries de auditoria (SQL inline)**: para reproduzir análises
