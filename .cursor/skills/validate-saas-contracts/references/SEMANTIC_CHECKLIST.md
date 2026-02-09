# Semantic Validation Checklist — SAAS Domain

> **Purpose**: Pre-publication checklist to ensure contract completeness and semantic clarity  
> **Use**: Review contract against this checklist before marking as "Active"

---

## Phase 1: Completeness Check

### Required Elements

- [ ] **Grain**: Clearly stated (1 linha por ...)
- [ ] **Keys**: Primary key identified
- [ ] **Universe**: Population defined (included + excluded)
- [ ] **Period**: Temporal scope specified (if applicable)
- [ ] **Classes**: All categorical axes defined
- [ ] **Limitations**: Known gaps documented

**If any unchecked**: Contract is INCOMPLETE → Fix before proceeding

---

## Phase 2: Clarity Check

### Ambiguity Detection

**For each element, ask**:

#### Grain
- [ ] Can someone reconstruct the grain from the description without guessing?
- [ ] Example provided (actual key values)?
- [ ] Composite keys have all components listed?

**Red flags**:
- ❌ "One line per clinic" (per clinic WHEN? per month? ever?)
- ❌ "One line per event" (which event? multiple event types?)

---

#### Keys
- [ ] Primary key matches grain declaration?
- [ ] Foreign keys documented with target tables?
- [ ] Uniqueness validation query provided?

**Red flags**:
- ❌ "id" as key (which id? from which table?)
- ❌ No uniqueness validation (assuming, not verifying)

---

#### Universe
- [ ] "Active" defined temporally (active when? at month end? at query time?)
- [ ] Filters are explicit (SQL WHERE clause provided or described precisely)
- [ ] Exclusions documented (ex: "excludes cancelled", "excludes test clinics")
- [ ] Population size stated (order of magnitude: ~1k, ~10k, ~100k)

**Red flags**:
- ❌ "Active clinics" (active when?)
- ❌ "Real users" (what makes a user "real"?)
- ❌ "Recent data" (how recent?)

---

#### Period
- [ ] Start and end dates specified?
- [ ] "Mês parcial" flagged if applicable (até qual dia?)
- [ ] Temporal logic clear (event-based vs snapshot-based)?
- [ ] Historical cutoff documented (data available since when?)

**Red flags**:
- ❌ "Last month" (which month? as of when?)
- ❌ "Recent period" (how recent?)
- ❌ Mixed event/snapshot without clarification

---

#### Classes
- [ ] Each class/value defined (not just listed)?
- [ ] Classification logic provided (CASE WHEN or description)?
- [ ] Edge cases handled (NULL, 'other', catch-all)?
- [ ] Classes cover 100% of universe (or exclusions documented)?

**Red flags**:
- ❌ "Tiers: A, B, C" (what determines tier?)
- ❌ "Categories defined elsewhere" (not self-contained)
- ❌ No catch-all (what happens to unmatched rows?)

---

#### Limitations
- [ ] At least 2 limitations stated?
- [ ] Common mistakes documented?
- [ ] Data quality caveats mentioned (nulls, lags, snapshots)?
- [ ] Questions this data CANNOT answer listed?

**Red flags**:
- ❌ No limitations (every data has gaps!)
- ❌ Generic limitations ("data may have errors")
- ❌ No common mistakes (users WILL misinterpret something)

---

## Phase 3: Consistency Check

### Cross-Element Validation

- [ ] **Grain vs Keys**: Keys uniquely identify grain?
  ```sql
  -- Run this query
  SELECT grain_columns, COUNT(*), COUNT(DISTINCT grain_columns)
  FROM output
  GROUP BY grain_columns
  HAVING COUNT(*) <> COUNT(DISTINCT grain_columns)
  -- Should return 0 rows
  ```

- [ ] **Universe vs Period**: Population makes sense for period?
  - If "active clinics in Jan 2024", is "active" as of Jan 31?

- [ ] **Classes vs Universe**: Classes cover full universe?
  ```sql
  -- Check for NULLs or unclassified
  SELECT 
      COUNT(*) as total,
      COUNT(classification_column) as classified,
      COUNT(*) - COUNT(classification_column) as unclassified
  FROM output
  ```

- [ ] **Limitations vs Claims**: No contradictions?
  - If claim: "all budgets", but limitation: "excludes cancelled" → inconsistency

---

## Phase 4: Drift Check (if contract already exists)

### Compare with Previous Version

- [ ] **Grain changed?**
  - If YES → Breaking change → Create ADR
  
- [ ] **Universe redefined?**
  - If YES → Check impact on historical comparisons
  
- [ ] **Classes redefined?**
  - If YES → Document threshold changes or definition shifts
  
- [ ] **Period logic changed?**
  - If YES → Flag temporal inconsistency

**If any drift detected**:
- [ ] Drift documented in contract (Changes Log section)
- [ ] ADR created (if structural/breaking)
- [ ] Downstream consumers notified

---

## Phase 5: Snowflake-First Validation

### Verify Against Data

**DO NOT approve contract without running these queries**:

1. **Row count sanity check**:
   ```sql
   SELECT COUNT(*) FROM output;
   -- Does it match expected population size?
   ```

2. **Grain validation**:
   ```sql
   SELECT <keys>, COUNT(*)
   FROM output
   GROUP BY <keys>
   HAVING COUNT(*) > 1;
   -- Should return 0 rows (no duplicates)
   ```

3. **Universe coverage**:
   ```sql
   SELECT 
       COUNT(*) as actual_population,
       <count_from_source_universe> as expected_population
   -- Compare actual vs expected
   ```

4. **Class coverage**:
   ```sql
   SELECT 
       <classification_column>,
       COUNT(*),
       COUNT(*) * 100.0 / SUM(COUNT(*)) OVER() as pct
   FROM output
   GROUP BY <classification_column>
   ORDER BY COUNT(*) DESC;
   -- All values present? Any surprises?
   ```

5. **Temporal coverage**:
   ```sql
   SELECT 
       DATE_TRUNC('month', <timestamp_column>) as month,
       COUNT(*)
   FROM output
   GROUP BY month
   ORDER BY month;
   -- Matches declared period? Any gaps?
   ```

**If any query reveals issues**:
- [ ] Update contract to reflect reality
- [ ] Flag data quality issues in Limitations
- [ ] Re-validate after fixes

---

## Phase 6: Final Approval

### Before Marking Contract as "Active"

- [ ] All Phase 1-5 checks passed
- [ ] Contract reviewed by domain expert (not just author)
- [ ] Contract self-contained (no "see elsewhere" for critical info)
- [ ] Examples provided (at least 1 per ambiguous concept)
- [ ] Changes log initialized (even if just "Initial version")
- [ ] Confirmation level stated (High/Medium/Low)
- [ ] Validated date recorded

**Approval signature**:
```
Validated by: <Nome>
Date: YYYY-MM-DD
Confidence: High | Medium | Low
```

---

## Red Flags Summary

**STOP and fix if you see**:
- ❌ "Active" without temporal definition
- ❌ "Recent" without specific dates
- ❌ No grain validation query
- ❌ Classes without definitions
- ❌ No limitations documented
- ❌ Grain changed without ADR
- ❌ Contract not validated against actual data

**GREEN light when**:
- ✅ All 6 elements present and unambiguous
- ✅ Validation queries confirm grain and universe
- ✅ At least 2 limitations stated
- ✅ Domain expert reviewed
- ✅ Snowflake-first validation passed

---

**Reference**: Based on SAAS domain experience and `@investigate-entity` Dual Documentation Protocol
