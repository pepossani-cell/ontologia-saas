# SAAS Domain Skills

> **Domain**: SAAS (Clinic Operations)  
> **Project**: ontologia-saas  
> **Status**: STRUCTURE_CREATED (skills not yet implemented)  
> **Last Updated**: 2026-02-04

---

## 📋 Planned Skills (Tier 3 - Domain-Specific)

### 1. `@validate-saas-contracts`

**Priority**: P1 (implement first)  
**Status**: Not implemented  
**Purpose**: Validate budget/procedure contracts for semantic consistency

**Migrate from**: `docs/how_to/CONTRACTS_AND_DECISIONS.md`

**Structure**:
```
validate-saas-contracts/
├── SKILL.md
├── scripts/
│   └── validate_contracts.py
└── references/
    ├── CONTRACT_SCHEMAS.md
    └── SEMANTIC_RULES.md
```

**Effort**: 2-3 days  
**Target**: 2026-02-08

---

### 2. `@formalize-saas-finding`

**Priority**: P2  
**Status**: Not implemented  
**Purpose**: Progressive formalization of EDA findings specific to SAAS

**Migrate from**: `docs/how_to/PROGRESSIVE_FORMALIZATION.md`

**Composes**: `@debate` (Tier 1)

**Structure**:
```
formalize-saas-finding/
├── SKILL.md
└── references/
    ├── FORMALIZATION_CRITERIA.md
    └── SAAS_AUDIT_PATTERNS.md
```

**Effort**: 3-4 days  
**Target**: 2026-02-12

---

### 3. `@analyze-financial-ops`

**Priority**: P4 (specialized)  
**Status**: Not implemented  
**Purpose**: Deep dive analysis of financial operations

**Structure**:
```
analyze-financial-ops/
├── SKILL.md
├── scripts/
│   └── analyze_financial_ops.py
├── references/
│   └── FINANCIAL_OPS_METRICS.md
└── assets/
    └── financial_ops_template.py
```

**Effort**: 3-5 days  
**Target**: 2026-02-25

---

### 4. `@detect-saas-drift`

**Priority**: P3  
**Status**: Not implemented  
**Purpose**: Detect drift in SAAS entities (clinic activity, budgets, procedures)

**Migrate from**: `docs/how_to/DETECT_DRIFT.md` (SAAS-specific thresholds)

**Extends**: Future `@detect-drift` (Tier 2)

**Structure**:
```
detect-saas-drift/
├── SKILL.md
├── scripts/
│   └── detect_drift.py
└── references/
    ├── SAAS_DRIFT_THRESHOLDS.yaml
    └── SAAS_DRIFT_PATTERNS.md
```

**Effort**: 2-3 days  
**Target**: 2026-02-20

---

## 🔗 Relationship to Global Skills

**Uses from Tier 1 (Core)**:
- `@session-start`, `@session-end`, `@debate`, `@curate-memory`

**Uses from Tier 2 (Shared)**:
- `@investigate-entity`, `@validate-axioms`
- `@eda-workflow` (planned)
- `@detect-drift` (planned)

**Composition Pattern**:
- `@formalize-saas-finding` → composes `@debate` for decision-making
- `@detect-saas-drift` → extends `@detect-drift` with SAAS thresholds

---

## 📚 References

- **Architecture**: `capim-meta-ontology/ARCHITECTURE_PRINCIPLES.md`
- **Skills Playbook**: `capim-meta-ontology/SKILLS_PLAYBOOK.md`
- **Skill Registry**: `capim-meta-ontology/SKILL_REGISTRY.yaml`
- **Analysis**: `capim-meta-ontology/DOMAIN_SKILLS_ANALYSIS.md`

---

## 🚀 Implementation Guide

When ready to implement a skill:

1. **Create skill folder**: `mkdir <skill-name>`
2. **Create SKILL.md** with frontmatter:
   ```yaml
   ---
   name: Skill Name
   description: ... (with triggers)
   version: 1.0
   auto_invoke: ask_first | silent | explicit_only
   ---
   ```
3. **Bundle resources**: Add scripts/, references/, assets/ as needed
4. **Update `.cursorrules`**: Add skill to domain skill listing
5. **Test invocation**: Verify skill discovery and execution
6. **Update SKILL_REGISTRY.yaml**: Change status from "planned" to "active"

---

**Next action**: Implement `@validate-saas-contracts` (P1)
