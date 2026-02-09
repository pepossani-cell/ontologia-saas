# ADR-0003: Legacy Data Archival Strategy

## Status
Accepted

## Context
The codebase contains references to effectively dead or superseded tables.
Examples:
*   `NEW_BANK_SLIPS` (superseded by `FINANCIAL_OPERATIONS` or newer billing modules).
*   `WORKING_INTERVALS` (low adoption, potentially being replaced).
*   Old `v1` tables.

Keeping these in the active Ontology creates noise for LLMs (who might retrieve `NEW_BANK_SLIPS` instead of the correct table) and confuses developers.

## Decision
We adopt a "Soft Archive" strategy for the Ontology Documentation:

1.  **Mark as Deprecated:** In the Entity Markdown file, add a `> **DEPRECATED**` warning block at the very top.
2.  **Exclude from Primary Index:** Ideally, remove these from `ENTITY_INDEX.yaml` OR move them to a generic `ARCHIVE` domain so they are not indexed by default Agents unless specifically requested.
3.  **Pointer to Successor:** The documentation MUST link to the replacement Entity (e.g., "Use `FINANCIAL_OPERATIONS` instead").

For the current refactor phase, we are moving these files to `docs/reference/archive/` (if folder structure permits) or simply tagging them metadata-wise.

## Consequences
*   **Positive:**
    *   Reduces cognitive load for Agents and Developers.
    *   Prevents new features from being built on dying tables.
*   **Negative:**
    *   Historical analysis might still need these tables, so we cannot "delete" the knowledge entirely.

## Compliance
*   Periodic review of table usage stats (using Snowflake `ACCESS_HISTORY`). If a table has 0 writes in X months, it is a candidate for Deprecation.
