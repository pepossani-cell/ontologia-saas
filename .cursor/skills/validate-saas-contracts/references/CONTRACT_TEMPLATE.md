# Contract Template — SAAS Domain

> **Purpose**: Template completo para especificação de contratos de estudos e entidades  
> **Use**: Copy-paste sections e preencher com dados específicos

---

## Study Contract Template

Para outputs de EDA (`eda/<estudo>/WIDE_SUMMARY__CONTRATO.md`):

```markdown
# Contrato: <Nome do Estudo/Output>

> **Created**: YYYY-MM-DD  
> **Owner**: <Nome/Team>  
> **Consumers**: <Dashboards, Reports, Other Studies>  
> **Status**: Draft | Active | Deprecated

---

## 1. Grão (Grain)

**1 linha por**: `(<column1>, <column2>, ...)`

**Exemplo**: 1 linha por `(clinic_id, mes_ativo, payment_method)`

**Business meaning**: Cada linha representa [explicação em linguagem de negócio]

---

## 2. Chaves (Keys)

**Primary key**: `(<column1>, <column2>, ...)`

**Uniqueness**: Estas colunas identificam uniquely cada linha

**Validation query**:
```sql
SELECT COUNT(*), COUNT(DISTINCT <key_columns>)
FROM <output_table>
-- Should match if grain is correct
```

---

## 3. Universo/População (Universe)

**Included**: [Quem/o quê está incluído]

**Excluded**: [Quem/o quê está explicitamente excluído]

**Filters applied**:
```sql
WHERE status = 'active'
  AND created_at >= '2024-01-01'
  AND ...
```

**Total population**: ~N linhas (order of magnitude)

---

## 4. Período/Âncora (Period)

**Start**: YYYY-MM-DD  
**End**: YYYY-MM-DD  
**Completeness**: Complete months | Mês parcial até DD/MM

**Temporal logic**:
- Event-based: `created_at BETWEEN start AND end`
- Snapshot-based: `AS OF end_date`
- Mixed: [explicar]

**Historical cutoff**: Dados available desde YYYY-MM

---

## 5. Classes/Eixos (Classes)

### Axis 1: <Nome do Eixo>

**Definition**: [O que este eixo representa]

**Values**:
- `value1`: [Definição]
- `value2`: [Definição]
- `other`: [Catch-all ou exclusão]

**Logic**:
```sql
CASE
    WHEN condition1 THEN 'value1'
    WHEN condition2 THEN 'value2'
    ELSE 'other'
END
```

### Axis 2: <Outro Eixo> (if applicable)

[Repeat structure]

---

## 6. Limitações/Miopias (Limitations)

**This data CANNOT answer**:
- [Pergunta 1 que parece respondível mas não é]
- [Pergunta 2]

**Known gaps**:
- [Gap 1: ex. "Cancelled budgets excluded"]
- [Gap 2: ex. "POS data is snapshot, not historical"]

**Data quality caveats**:
- [Caveat 1: ex. "clinic_id null for 2% of rows (B2C tickets)"]
- [Caveat 2]

**Temporal caveats**:
- [Temporal issue: ex. "Data before 2024-01 is unreliable due to migration"]

---

## 7. Source & Confirmation

**Source tables**:
- `SCHEMA.TABLE1` (via query: `path/to/query.sql`)
- `SCHEMA.TABLE2` (via query: `path/to/query.sql`)

**Confirmation level**:
- ✅ **High**: Validated with domain expert + data profiling
- ⚠️ **Medium**: Inferred from data, not confirmed by expert
- ❌ **Low**: Assumed, needs validation

**Validated by**: <Nome> on YYYY-MM-DD

---

## 8. Changes Log (for drift tracking)

| Date | Change | Impact | ADR |
|------|--------|--------|-----|
| YYYY-MM-DD | Initial version | - | - |
| YYYY-MM-DD | Changed grain from X to Y | Breaking (queries need update) | ADR-00XX |
```

---

## Entity Contract Template

Para entidades (`docs/reference/<ENTIDADE>.md`):

```markdown
# Entity: <ENTITY_NAME>

> **Domain**: SAAS  
> **Source**: <System/API>  
> **Status**: Active | Deprecated  
> **Last Updated**: YYYY-MM-DD

---

## 1. Grão (Grain)

**1 linha por**: `<entity_id ou composite key>`

**Example**: 1 linha por `budget_id` (unique across all time)

---

## 2. Chaves (Keys)

**Primary key**: `<column>`  
**Foreign keys**: 
- `clinic_id` → `CLINICS.clinic_id`
- `patient_id` → `PATIENTS.patient_id`

**Cardinality**:
- 1 clinic : many budgets
- 1 patient : many budgets

---

## 3. Universo/População (Universe)

**Scope**: All <entities> ever created (no temporal filter)

**Excluded**: [If any exclusions apply]

---

## 4. Período/Âncora (N/A for entities)

**Temporal coverage**: Data available desde YYYY-MM

**Rollout dates**: [If entity had phased rollout]

---

## 5. Classes/Eixos (Domain Values)

### Column: `status`

**Values**:
- `pending`: Budget created, not yet finished
- `finished`: Budget completed (procedures executed)
- `cancelled`: Budget cancelled before completion

**Transition logic**:
```
pending → finished (normal flow)
pending → cancelled (cancellation)
finished → [terminal state]
```

### Column: `<other_categorical_column>`

[Repeat for other important categorical columns]

---

## 6. Limitações/Miopias (Limitations)

**This entity CANNOT tell you**:
- [Limitation 1]
- [Limitation 2]

**Known gaps**:
- [Gap 1]

**Common mistakes**:
- ❌ Treating `status='finished'` as "paid" (it's not, just executed)
- ❌ Assuming `created_at` is when budget was planned (it's when registered in system)

---

## 7. Source & Confirmation

**Source system**: <System name>  
**ETL**: <Pipeline description>  
**Refresh frequency**: Real-time | Daily | Weekly

**Confirmation level**: High | Medium | Low

**Validated by**: <Nome> on YYYY-MM-DD
```

---

## Quick Checklist

Before finalizing contract, verify:

- [ ] All 6 elements present (grain, keys, universe, period, classes, limitations)
- [ ] Grain matches keys (validation query confirms uniqueness)
- [ ] Universe is unambiguous (no "active" without defining when)
- [ ] Classes cover 100% of universe (or exclusions documented)
- [ ] Limitations warn about common mistakes
- [ ] Confirmation level stated (High/Medium/Low)
- [ ] Changes log started (even if just initial version)

---

**Reference**: Based on `docs/how_to/CONTRACTS_AND_DECISIONS.md`
