---
name: Validate SAAS Contracts
description: Validate budget/procedure contracts and study specifications for semantic consistency in SAAS domain. Use when (1) documenting a new study or entity, (2) reviewing contract completeness before publication, (3) detecting semantic drift in existing contracts, (4) validating EDA outputs for consumption, (5) user asks "validate contract", "check completeness", or "review specification". Ensures contracts have required elements (grain, keys, universe, period, classes, limitations).
version: 1.0
auto_invoke: ask_first
migrated_from: docs/how_to/CONTRACTS_AND_DECISIONS.md
---

# Validate SAAS Contracts Skill

Valida contratos de estudos e especificações de entidades no domínio SAAS, garantindo completude semântica e prevenindo "drift semântico".

## Quando Usar

Invoque esta skill quando:
- Documentar novo estudo ou entidade
- Revisar contrato antes de publicação/consumption
- Detectar semantic drift em contratos existentes
- Validar outputs de EDA para consumo downstream
- Garantir que specs têm elementos mínimos requeridos

**Invocação**: `@validate-saas-contracts <path_to_contract>` ou menção natural

---

## O Que é "Contrato" no SAAS

**Contrato** é a especificação mínima para alguém reexecutar/consumir um output sem "adivinhar":

**Elementos obrigatórios**:
1. **Grão**: 1 linha por quê?
2. **Chaves**: Identificadores únicos
3. **Universo/População**: Quem está incluído/excluído
4. **Período/Âncora**: Janela temporal (inclui "mês parcial" se aplicável)
5. **Classes/Eixos**: Definições de categorização
6. **Limitações/Miopias**: O que o dado NÃO enxerga

---

## Processo de Execução

### Passo 1: Identificar Tipo de Contrato

Determine o tipo de contrato a validar:

**Tipo A: Study Contract**
- **Location**: `eda/<estudo>/WIDE_SUMMARY__CONTRATO.md` ou similar
- **Purpose**: Especificar output de EDA para consumo
- **Consumers**: Dashboards, relatórios, outros estudos

**Tipo B: Entity Contract**
- **Location**: `docs/reference/<ENTIDADE>.md`
- **Purpose**: Documentar semântica e armadilhas de entidade
- **Consumers**: Queries, views, enrichments

**Pergunta ao usuário** (se não especificado):
```
Qual tipo de contrato validar?
A. Study contract (EDA output)
B. Entity contract (entidade/view)
C. Ambos (validar múltiplos contratos)
```

---

### Passo 2: Validar Elementos Obrigatórios

Para cada contrato, verificar presença dos **6 elementos obrigatórios**:

#### Checklist de Validação

```yaml
contract_validation:
  - element: grain
    present: true/false
    quality: [clear | ambiguous | missing]
    example: "1 linha por (clinic_id, mes_ativo)"
    
  - element: keys
    present: true/false
    quality: [clear | ambiguous | missing]
    example: "(clinic_id, mes_ativo) uniquely identifies row"
    
  - element: universe
    present: true/false
    quality: [clear | ambiguous | missing]
    example: "All active clinics (status='active') in period"
    
  - element: period
    present: true/false
    quality: [clear | ambiguous | missing]
    example: "2024-01 to 2024-12 (mês parcial: 2024-12 até dia 15)"
    
  - element: classes
    present: true/false
    quality: [clear | ambiguous | missing]
    example: "Tiers: bottom90, middle9, top1 (by origination volume)"
    
  - element: limitations
    present: true/false
    quality: [clear | ambiguous | missing]
    example: "Does NOT include cancelled budgets; POS data is snapshot (not historical)"
```

**Output**: Lista de elementos faltantes ou ambíguos

---

### Passo 3: Verificar Consistência Semântica

Validar consistência entre elementos do contrato:

**Consistency Checks**:

1. **Grain vs Keys**: Keys devem identificar uniquely o grão declarado
   ```sql
   -- Exemplo de validação
   SELECT grain_columns, COUNT(*), COUNT(DISTINCT grain_columns)
   FROM entity
   GROUP BY grain_columns
   HAVING COUNT(*) <> COUNT(DISTINCT grain_columns)
   ```

2. **Universe vs Period**: População deve estar consistente com âncora temporal
   - Se "active clinics", definir "active quando?" (snapshot or event-based?)

3. **Classes vs Universe**: Classes devem cobrir 100% do universo (ou explicitar exclusões)
   ```sql
   -- Exemplo: verificar coverage
   SELECT 
       SUM(CASE WHEN tier IS NULL THEN 1 ELSE 0 END) as unclassified_count,
       COUNT(*) as total_count
   FROM entity
   ```

4. **Limitations vs Claims**: Limitações devem avisar sobre gaps nos dados
   - Se contrato diz "all budgets", mas limitações dizem "cancelled excluded", há inconsistência

**Output**: Lista de inconsistências detectadas

---

### Passo 4: Detectar Drift Semântico

Se contrato já existe, comparar com versão anterior:

**Drift Indicators**:
- Grain mudou? (ex: clinic → clinic+month)
- Universo mudou? (ex: all → active only)
- Classes redefini das? (ex: thresholds mudaram)
- Período mudou? (ex: mês completo → mês parcial)

**Action**: Se drift detectado, flaggar e sugerir ADR ou update no contrato

---

### Passo 5: Gerar Relatório de Validação

Consolidar findings em report estruturado:

```markdown
## Contract Validation Report

**Contract**: <path>
**Type**: Study | Entity
**Date**: <timestamp>
**Status**: ✅ Valid | ⚠️ Incomplete | ❌ Invalid

### Elements Validation

| Element | Present | Quality | Notes |
|---------|---------|---------|-------|
| Grain | ✅ | Clear | 1 linha por (clinic_id, mes_ativo) |
| Keys | ✅ | Clear | (clinic_id, mes_ativo) |
| Universe | ⚠️ | Ambiguous | "Active clinics" - define "active quando?" |
| Period | ✅ | Clear | 2024-01 to 2024-12 |
| Classes | ❌ | Missing | Tier definitions not specified |
| Limitations | ✅ | Clear | Excludes cancelled, POS is snapshot |

### Consistency Issues

- ⚠️ **Universe ambiguity**: "Active clinics" needs temporal definition
- ❌ **Classes missing**: No tier definitions provided

### Semantic Drift

- 🔄 **Grain changed**: Previous was (clinic_id), now (clinic_id, mes_ativo)
  - **Impact**: Historical queries need update
  - **Action**: Create ADR or update contract

### Recommendations

1. ✅ **Fix universe definition**: Add "active as of month end"
2. ✅ **Add class definitions**: Document tier thresholds
3. ✅ **Document drift**: Create ADR for grain change

### Next Actions

- [ ] Update contract with missing elements
- [ ] Create ADR for grain change (if structural)
- [ ] Re-validate after updates
```

---

### Passo 6: Sugerir Melhorias

Com base na validação, sugerir melhorias concretas:

**Templates disponíveis** em `references/`:
- `CONTRACT_TEMPLATE.md` - Template completo de contrato
- `SEMANTIC_CHECKLIST.md` - Checklist de revisão semântica

**Invoke `@debate`** (if major changes needed):
- Se drift é breaking change
- Se múltiplas opções de fix
- Se decisão afeta múltiplos estudos

---

## Recursos Incluídos

### Scripts

**`scripts/validate_contract.py`** (planned):
```python
# Usage:
# python scripts/validate_contract.py --contract eda/financial_ops/CONTRATO.md
# python scripts/validate_contract.py --entity docs/reference/BUDGETS.md

# Functions:
# - parse_contract(path) -> dict
# - validate_elements(contract) -> ValidationResult
# - check_consistency(contract) -> ConsistencyReport
# - detect_drift(contract, previous_version) -> DriftReport
```

### References

**`references/CONTRACT_TEMPLATE.md`**:
- Template completo com todos os 6 elementos
- Exemplos de cada seção
- Anti-patterns comuns

**`references/SEMANTIC_CHECKLIST.md`**:
- Checklist de revisão pré-publicação
- Perguntas para garantir clareza
- Validation queries padrão

**`references/COMMON_PITFALLS.md`**:
- Ambiguidades frequentes no SAAS
- Como evitar drift semântico
- Exemplos de contratos bons vs ruins

---

## Integração com Outras Skills

**Composes**:
- `@debate` (Tier 1) - Para decisões sobre drift ou fixes
- `@formalize-saas-finding` (Tier 3) - Para formalizar outputs de EDA

**Used by**:
- `@analyze-financial-ops` (Tier 3) - Valida outputs antes de publicação
- EDAs in `eda/` folder - Valida contratos de estudos

---

## Anti-Patterns

❌ **Don't**:
- Validar contrato sem ver dados reais (sempre Snowflake-first)
- Aprovar contrato com elementos ambíguos ("active clinics" sem definir quando)
- Ignorar drift semântico (pode quebrar queries downstream)
- Skip consistency checks (grain vs keys mismatch é comum)

✅ **Do**:
- Validar dados primeiro (run queries to verify grain, keys, universe)
- Exigir definições precisas (timestamps, status values, thresholds)
- Documentar drift explicitamente (ADR ou contract update)
- Use templates e checklists (references/)

---

## Exemplos

### Exemplo 1: Contrato de Estudo (EDA)

**Path**: `eda/financial_ops/WIDE_SUMMARY__CONTRATO.md`

**Validation**:
```
✅ Grain: 1 linha por (clinic_id, mes_ativo, payment_method)
✅ Keys: (clinic_id, mes_ativo, payment_method)
✅ Universe: Active clinics with at least 1 budget in period
✅ Period: 2024-01 to 2024-12 (complete months)
✅ Classes: payment_method IN ('credit_card', 'pix', 'boleto', 'capim_pos')
⚠️ Limitations: Missing - does not mention POS is snapshot data

Recommendation: Add limitation about POS snapshot nature
```

### Exemplo 2: Contrato de Entidade

**Path**: `docs/reference/BUDGETS.md`

**Validation**:
```
✅ Grain: 1 linha por budget_id
✅ Keys: budget_id (unique)
✅ Universe: All budgets ever created (no filters)
❌ Period: Not applicable (entity, not time-bound output)
✅ Classes: status IN ('pending', 'finished', 'cancelled')
✅ Limitations: "finished" status may lag actual completion by days

Status: ✅ Valid (period not required for entity docs)
```

---

## Notas Técnicas

- **Performance**: Validation é read-only (queries contra Snowflake para consistency checks)
- **Snowflake-first**: Sempre validar contra dados reais, não apenas doc
- **Atomic updates**: Se validação falha, NÃO atualizar contrato (fix first, validate again)

---

## Referências

- **Baseado em**: `docs/how_to/CONTRACTS_AND_DECISIONS.md`
- **Rule**: `.cursor/rules/snowflake_data.mdc` (Zero Assumptions)
- **Skill**: `@debate` (para decisões de drift)
- **Skill**: `@formalize-saas-finding` (para formalização)
