# ADR-0001: Source of Truth Hierarchy

## Status
Accepted

## Context
The project involves data from multiple schemas and sources (`CAPIM_DATA.CAPIM_PRODUCTION`, `CAPIM_DATA.DASH_PRODUCTION`, `CAPIM_ANALYTICS`, `SOURCE_STAGING`). There is often overlap between these sources (e.g., raw tables vs. enriched views). Without a clear hierarchy, downstream consumers (analytics, agents, developers) may rely on unstable or raw data when a cleaner, more performant version exists.

## Decision
We establish the following hierarchy for the "Source of Truth" when defining Entities in the Ontology:

1.  **Primary:** `CAPIM_DATA.DASH_PRODUCTION`. This schema contains optimized, clearer views of the underlying production data. It should be the default choice for any Entity.
2.  **Secondary (Analytical/Derived):** `CAPIM_ANALYTICS`. Use this for pre-aggregated metrics, complex joins not present in production, or data enriched by data science models (e.g., `ENRICHED_REQUESTS`).
3.  **Tertiary (Raw Source):** `CAPIM_DATA.CAPIM_PRODUCTION` (or specific Source schemas like `SOURCE_FINANCE`). Use this **only** if:
    *   The data is not available in `DASH_PRODUCTION`.
    *   Real-time transactional integrity is required (though `DASH` is usually close enough).
    *   Specific raw fields were dropped in the `DASH` transformation but are needed for a specific use case.

## Consequences
*   **Positive:**
    *   **Consistency:** All consumers look at the standardized `DASH_PRODUCTION` views.
    *   **Performance:** `DASH_PRODUCTION` views are often optimized for querying.
    *   **Abstraction:** Changes to the underlying raw tables can be shielded from consumers by updating the `DASH` view definition.
*   **Negative:**
    *   **Latency:** `DASH_PRODUCTION` might have a slight replication lag compared to raw tables (usually negligible).
    *   **coverage:** Not all raw tables have a corresponding `DASH` view.
*   **Risks:**
    *   If `DASH_PRODUCTION` pipelines fail, data might be stale.

## Compliance
*   When documenting a new Entity, the author must check `DASH_PRODUCTION` first.
*   Codebase Search tools for Agents should prioritize `DASH_PRODUCTION` matches.
