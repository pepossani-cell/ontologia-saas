---
# === AGENT CONTEXT ===
document_type: OPERATIONAL_GUIDE
domain: SAAS
purpose: "How to execute queries and interact with Snowflake data"
complement: "_domain/START_HERE.md (semantic navigation)"
last_updated: 2026-02-01

behavioral_directives:
  - PREFER Snowflake Worksheet for query execution
  - AVOID moving large datasets to local machine
  - USE the correct scratchpad for ad-hoc work (do not create temporary SQLs)
  - VALIDATE results against docs/reference/ before reporting

tech_stack:
  warehouse: Snowflake
  database: CAPIM_DATA
  schemas: [DASH_PRODUCTION, CAPIM_PRODUCTION, CAPIM_ANALYTICS]
  local_execution: Python (optional, for orchestration only)
---

# SAAS Operational Guide

> **Tipo**: Guia Operacional (execução de queries, princípios de uso)
> **Complemento Semântico**: [`_domain/START_HERE.md`](../_domain/START_HERE.md)

---

## 1. Context (30-second summary)

| Attribute | Value |
| :--- | :--- |
| **Scope** | SaaS entities: clinics, patients, schedules, budgets, payments |
| **Primary Key** | `clinic_id` (created at signup, never deactivated) |
| **Heterogeneity** | Clinics range from solo dentists to large networks |
| **Segmentation** | Use `MRI` for clinic classification |
| **Financial Focus** | `financial_ops` track (operations, registries, budgets) |

---

## 2. Execution Contract

### ALWAYS
- Execute queries in **Snowflake Worksheet** (pushdown)
- In EDA, use `eda/<dominio>/scratchpad.sql` for exploratory work (scratchpad per EDA)
- Outside EDA, use `queries/audit/scratchpad.sql` (global scratchpad)
- Reference `docs/reference/*.md` for data dictionary
- Validate temporal windows before reporting (check `failure_modes`)

### NEVER
- Create temporary SQL files (use scratchpad only)
- Move heavy data to local machine for EDA
- Trust raw tables without checking `docs/reference/` for failure modes
- Execute in local Python unless for orchestration/materialization

### ASK BEFORE
- Creating new views in SANDBOX
- Modifying any production schema
- Running queries that may be expensive (large date ranges, no filters)

---

## 3. Quick Actions

| Intent | Command/File |
| :--- | :--- |
| **Audit patients** | `queries/origin/source_dash_patients.sql` |
| **Audit time slots** | `queries/origin/source_dash_time_slots.sql` |
| **Audit procedures** | `queries/origin/dash_production_procedures.sql` |
| **Audit budgets** | `queries/origin/dash_production_budgets.sql` |
| **Audit financial ops** | `queries/origin/dash_production_financial_operations.sql` |
| **Audit financial registries** | `queries/origin/dash_production_financial_registries.sql` |
| **Connect via Python** | `src/utils/snowflake_connection.py` |
| **EDA scratchpad** | `eda/<dominio>/scratchpad.sql` |
| **Global scratchpad (non-EDA)** | `queries/audit/scratchpad.sql` |

---

## 4. Documentation Map

| Resource | Path | Purpose |
| :--- | :--- | :--- |
| **Project Context** | `docs/PROJECT_CONTEXT.md` | High-level SaaS ontology |
| **Financial Ops Core** | `docs/reference/FINANCIAL_OPS_CORE.md` | Deep dive on financial_ops |
| **Entity Catalog** | `docs/reference/INDEX.md` | Hub for all entities |
| **Relationships Map** | `docs/maps/RELATIONSHIPS_MAP.md` | Entity relationships |
| **EDA Hub** | `eda/README.md` | Exploratory data analysis |
| **Executions Log** | `docs/reference/EXECUTIONS_FINANCIAL_OPS.md` | Query results summary |

### Specific Entity References
| Entity | Data Dictionary |
| :--- | :--- |
| BUDGET_CHECKOUTS | `docs/reference/BUDGET_CHECKOUTS.md` |
| BUDGETS_METADATA | `docs/reference/BUDGETS_METADATA_CHECKOUTS_V1.md` |
| PAYFAC_TRANSACTIONS | `docs/reference/PAYFAC_TRANSACTIONS.md` |
| SOURCE_PAYFAC | `docs/reference/SOURCE_PAYFAC_TRANSACTIONS.md` |
| PAYFAC_LINKAGE | `docs/reference/PAYFAC_REMOTE_LINKAGE_REPORT.md` |

---

## 5. Funnel Model (Abstraction)

```
Captação → Agenda → Negociação → Tratamento → Financeiro
   │          │          │            │            │
patient_id  time_slot   budget    procedure  financial_registry
```

| Stage | Key Entity | Notes |
| :--- | :--- | :--- |
| **Captação** | `PATIENTS` | First `patient_id` + first `appointment` |
| **Lead** | `PATIENTS` | Patient created without associated records |
| **Migration** | `MIGRATION_SOLICITATIONS` | Check for import spikes (outliers) |
| **Agenda** | `TIME_SLOTS` | Appointments, cancellations, no-shows |
| **Negociação** | `BUDGETS` | Quotes, approvals, rejections |
| **Tratamento** | `PROCEDURES` | Services rendered |
| **Financeiro** | `FINANCIAL_REGISTRIES` | Payments, receivables |

---

## 6. Local Execution (Optional)

```bash
# Connect to Snowflake via Python
python -c "from src.utils.snowflake_connection import get_connection; print(get_connection())"

# Run a specific SQL file
python -m src.cli.run_sql_file --file queries/<file>.sql
```

> ⚠️ **Note**: Local execution is for orchestration/materialization only. Prefer Snowflake Worksheet for EDA.

---

## 7. Cross-References

| Need | Go To |
| :--- | :--- |
| Understand entity relationships | [`_domain/_docs/ENTITY_GRAPH.yaml`](../_domain/_docs/ENTITY_GRAPH.yaml) |
| Find entity metadata | [`_domain/_docs/ENTITY_INDEX.yaml`](../_domain/_docs/ENTITY_INDEX.yaml) |
| Business context / failure modes | [`_domain/_docs/reference/*_SEMANTIC.md`](../_domain/_docs/reference/) |
| Governance / Memory Architecture | [`_domain/_governance/MEMORY_ARCHITECTURE_CONSTITUTION.md`](../_domain/_governance/MEMORY_ARCHITECTURE_CONSTITUTION.md) |
