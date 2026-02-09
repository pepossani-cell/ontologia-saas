# ADR-0002: Handling Polymorphic Entities

## Status
Accepted

## Context
Several core tables in the system are designed polymorphically.
*   `DOCUMENTS` has `documentable_type` (Patient, User, Clinic, etc.).
*   `DOCUMENT_SIGNERS` has `signer_type`.
*   `MIGRATION_SOLICITATIONS` often refers to "Account" which can be a Clinic or User.

Simply mapping these as simple Foreign Keys in the Ontology Graph (`ENTITY_GRAPH.yaml`) is insufficient because the target table changes based on the `*_type` string column.

## Decision
We handle polymorphic relationships in the Ontology by:

1.  **Explicit Documentation:** The Entity Markdown file (`reference/*.md`) must explicitly list the supported polymorphic types in the "Relationships" section.
2.  **Conditional Graph Edges:** In `ENTITY_GRAPH.yaml`, we define the relationship with a note on the conditional column. (Currently, our YAML schema supports listing multiple targets or simple comments, but we formally adopt listing *all* potential targets as dependencies).
3.  **Join Logic Standardization:** When writing SQL or Python to join these tables, we enforce the pattern:
    ```sql
    LEFT JOIN target_table_a ON source.id = target_table_a.id AND source.type = 'TargetTableA'
    LEFT JOIN target_table_b ON source.id = target_table_b.id AND source.type = 'TargetTableB'
    ```
    OR using `COALESCE` strategies if merging fields.

## Consequences
*   **Positive:**
    *   prevents incorrect joins (e.g., joining a `User` ID to the `Patient` table).
    *   Clarifies the complexity of the data model to Agents.
*   **Negative:**
    *   Increases the complexity of `ENTITY_GRAPH.yaml` as one "relationship" becomes many.
    *   SQL queries become more verbose.

## Compliance
*   Linting scripts (future) should check that any join on a polymorphic ID column also includes a filter on the corresponding Type column.
