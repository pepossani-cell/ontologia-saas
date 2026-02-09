---
name: Formalize SAAS Finding
description: Transform exploratory findings into stable artifacts in SAAS domain. Use when (1) promoting scratchpad queries to production queries, (2) converting insights into microtests or semantic docs, (3) creating ADRs from structural decisions, (4) stabilizing EDA outputs into contracts, (5) user says "formalize", "promote finding", "make this stable", "create microtest", (6) transitioning from tateante to calibração state. Implements progressive formalization pattern.
version: 1.0
auto_invoke: ask_first
migrated_from: docs/how_to/PROGRESSIVE_FORMALIZATION.md
---

# Formalize SAAS Finding Skill

Transforma findings exploratórios em artefatos estáveis no domínio SAAS, seguindo o padrão de **formalização progressiva** (tateante → calibração → estável).

## Quando Usar

Invoque esta skill quando:
- Promover queries de scratchpad para queries de produção
- Converter insights em microtests ou documentação semântica
- Criar ADRs a partir de decisões estruturais
- Estabilizar outputs de EDA em contratos
- Transicionar um finding do estado "tateante" para "calibração" ou "estável"

**Invocação**: `@formalize-saas-finding` ou menção natural ("formalizar", "promover finding")

---

## Conceitos Fundamentais

### Estados do Trabalho

| Estado | Onde Mora | Meta |
|--------|-----------|------|
| **Tateante** | `eda/<estudo>/scratchpad.sql` + README.md | Derrubar hipóteses erradas rápido |
| **Calibração** | `queries/audit/` + `docs/reference/` | Transformar achados em afirmações estáveis |
| **Estável** | `queries/studies/` + `eda/<estudo>/*CONTRATO*.md` | Produto analítico consumível sem ambiguidade |

### O Que Deve Estabilizar

**Não é o caminho investigativo** (que é iterativo por natureza), mas sim:
- ✅ **Invariantes verificáveis** (microtests)
- ✅ **Contratos de saída** (grão, chaves, classes/eixos)
- ✅ **Decisões de semântica** (quando a interpretação muda)

---

## Processo de Execução

### Passo 1: Identificar Tipo de Finding

**Pergunta ao usuário**:
```
Qual tipo de finding você quer formalizar?

A. Query/análise que será reutilizada (→ queries/audit ou queries/studies)
B. Invariante/sanidade que deve sempre passar (→ microtest)
C. Semântica de entidade descoberta (→ docs/reference)
D. Decisão que altera interpretação (→ ADR ou contract)
E. Output de EDA completo (→ contrato de estudo)
```

---

### Passo 2: Verificar Critérios de Promoção

**Promover quando**:
- ✅ Vai ser reutilizado (reexecutado por você/outros)
- ✅ Virou argumento/afirmação estável no estudo
- ✅ Define invariante que deve sempre passar

**NÃO promover quando**:
- ❌ É variação temporária de filtro/segmentação ("só para ver")
- ❌ É tentativa intermediária sem valor reexecutável
- ❌ Hipótese ainda não validada

**Invoke `@debate`** se incerto sobre promover ou não

---

### Passo 3: Executar Formalização por Tipo

#### Tipo A: Query Reutilizável

**Destino**: 
- `queries/audit/<dominio>/` se for validação/guardrail
- `queries/studies/<estudo>/` se for análise de consumo

**Ações**:
1. Limpar query (remover comentários temporários, formatar)
2. Adicionar header com metadata:
   ```sql
   /*
   Name: <nome_descritivo>
   Purpose: <o que valida/calcula>
   Grain: <1 linha por...>
   Dependencies: <tabelas usadas>
   Created: YYYY-MM-DD
   Author: <nome>
   */
   ```
3. Mover para pasta apropriada
4. Atualizar README do estudo com link

**Validação Snowflake-first**:
```sql
-- Executar query e verificar que retorna dados
-- Verificar que tabelas existem
-- Confirmar grain declarado
```

---

#### Tipo B: Microtest (Invariante)

**Destino**: `queries/audit/<dominio>/audit_<nome>.sql`

**Estrutura de microtest**:
```sql
/*
Microtest: <nome>
Invariant: <descrição do que deve sempre ser verdade>
Expected: 0 rows (violations)
Created: YYYY-MM-DD
*/

-- Query que retorna VIOLAÇÕES (0 = pass, >0 = fail)
SELECT 
    <campos para identificar violação>,
    '<descrição da violação>' as violation_type
FROM <tabela>
WHERE <condição que identifica violação>
;
```

**Validação Snowflake-first**:
```python
# Executar microtest
from src.utils.snowflake_connection import validate_axiom
result = validate_axiom("MICROTEST-001", query)
# result.status deve ser "PASS" (0 violations)
```

---

#### Tipo C: Semântica de Entidade

**Destino**: `docs/reference/<ENTIDADE>.md`

**Seções obrigatórias**:
1. **Grão**: 1 linha por quê?
2. **Chaves**: PK e FKs
3. **Campos importantes**: com semântica
4. **Armadilhas**: gotchas conhecidas
5. **Drifts conhecidos**: mudanças históricas

**Validação Snowflake-first**:
```sql
-- Confirmar grão
SELECT <grain_columns>, COUNT(*) as cnt
FROM <tabela>
GROUP BY <grain_columns>
HAVING COUNT(*) > 1
LIMIT 10;
-- Deve retornar 0 rows se grão está correto
```

**Invoke `@validate-saas-contracts`** para validar completude

---

#### Tipo D: Decisão (ADR ou Contract Update)

**Destino**:
- `docs/adr/` se decisão é estrutural e reutilizável
- `eda/<estudo>/README.md` se impacto é local ao estudo

**Quando criar ADR**:
- Redefine classe/bucket/eixo ("TAG só fora", "ever", "no mês")
- Troca fonte/sinal de um eixo (ex.: substituir proxy operacional)
- Muda regra de timestamp/âncora (evento vs cadastro/snapshot)

**Template ADR**:
```markdown
# ADR-NNNN: <Título>

## Status
Accepted | Proposed | Deprecated

## Context
<Por que essa decisão foi necessária?>

## Decision
<O que foi decidido?>

## Consequences
<Impactos positivos e negativos>

## Validation
<Como verificar que está funcionando?>
```

---

#### Tipo E: Contrato de Estudo (EDA Output)

**Destino**: `eda/<estudo>/WIDE_SUMMARY__CONTRATO.md` ou similar

**Invoke `@validate-saas-contracts`** para garantir os 6 elementos:
1. Grão
2. Chaves
3. Universo/População
4. Período/Âncora
5. Classes/Eixos
6. Limitações/Miopias

**Validação Snowflake-first**:
```sql
-- Verificar população
SELECT COUNT(*) FROM <output_table>;

-- Verificar grain uniqueness
SELECT <grain_columns>, COUNT(*)
FROM <output_table>
GROUP BY <grain_columns>
HAVING COUNT(*) > 1;

-- Verificar class coverage
SELECT <class_column>, COUNT(*), COUNT(*) * 100.0 / SUM(COUNT(*)) OVER() as pct
FROM <output_table>
GROUP BY <class_column>;
```

---

### Passo 4: Atualizar Referências

**Após formalização**:
1. Atualizar `eda/<estudo>/README.md` com links para artefatos promovidos
2. Se criou microtest, registrar em `queries/audit/README.md`
3. Se criou/atualizou docs/reference, verificar INDEX.md

**Evitar drift entre docs e queries**:
- Um fato deve ter UMA "casa" (fonte de verdade)
- Use links canônicos, não duplicação

---

### Passo 5: Verificar Anti-Inchaço

**Checklist final**:
- [ ] Query promovida é realmente reutilizável?
- [ ] Não duplica lógica que já existe em outro lugar?
- [ ] Artefatos temporários (CSV/PNG) não estão no repo?
- [ ] Links atualizados nos READMEs?

**Se gerou CSVs/PNGs**:
- Usar `--out-dir "@temp"` para pasta temporária
- Só manter em `eda/<estudo>/outputs/` se for publicação/referência externa

---

## Recursos Incluídos

### References

**`references/PROMOTION_CHECKLIST.md`**:
- Checklist detalhado por tipo de formalização
- Exemplos de boas promoções vs ruins
- Queries de validação padrão

**`references/ARTIFACT_LOCATIONS.md`**:
- Mapa completo de onde cada tipo de artefato mora
- Convenções de naming
- Exemplos de estrutura de pastas

---

## Integração com Outras Skills

**Composes**:
- `@validate-saas-contracts` (Tier 3) - Para validar contratos de estudo
- `@debate` (Tier 1) - Para decisões sobre promover ou não

**Used by**:
- EDAs in `eda/` folder - Formalização de outputs
- `@investigate-entity` (Tier 2) - Formalização de semântica descoberta

---

## Anti-Patterns

❌ **Não faça**:
- Promover query que "talvez" seja usada de novo (só promova se TEM uso)
- Criar microtest sem executar no Snowflake primeiro
- Duplicar semântica em múltiplos docs (um fato = uma casa)
- Commitar CSVs/PNGs temporários
- Criar ADR para decisão local de estudo

✅ **Faça**:
- Validar Snowflake-first antes de formalizar
- Usar templates apropriados
- Linkar (não duplicar) quando referenciar
- Manter scratchpad limpo (remover queries promovidas)
- Atualizar READMEs com links para artefatos

---

## Exemplos

### Exemplo 1: Promover Query de Audit

**Situação**: Query no scratchpad que verifica se `settlement_date` é confiável

**Antes** (em `scratchpad.sql`):
```sql
-- verificar settlement_date
select * from transactions where settlement_date is null and status = 'settled'
```

**Depois** (em `queries/audit/finance/audit_settlement_date_integrity.sql`):
```sql
/*
Microtest: settlement_date_integrity
Invariant: Transactions with status='settled' must have non-null settlement_date
Expected: 0 rows (violations)
Created: 2026-02-04
*/

SELECT 
    id,
    status,
    settlement_date,
    'Missing settlement_date for settled transaction' as violation_type
FROM CAPIM_DATA.CAPIM_PRODUCTION.TRANSACTIONS
WHERE status = 'settled'
  AND settlement_date IS NULL
;
```

---

### Exemplo 2: Criar ADR de Decisão Semântica

**Situação**: Decidiu que "clínica ativa" significa "teve pelo menos 1 orçamento no mês"

**Arquivo**: `docs/adr/0005-active-clinic-definition.md`

```markdown
# ADR-0005: Definição de Clínica Ativa

## Status
Accepted

## Context
Múltiplas definições de "clínica ativa" existiam no codebase:
- Por login (último acesso)
- Por orçamento (teve orçamento)
- Por assinatura (subscription ativa)

## Decision
"Clínica ativa no mês M" = clínica com pelo menos 1 orçamento criado em M.

## Consequences
- Positivo: Definição objetiva e verificável
- Negativo: Clínicas com subscription mas sem uso não são "ativas"

## Validation
```sql
SELECT clinic_id, COUNT(*) as budgets_in_month
FROM budgets
WHERE DATE_TRUNC('month', created_at) = '2024-01-01'
GROUP BY clinic_id
HAVING COUNT(*) >= 1;
```
```

---

## Notas Técnicas

- **Snowflake-first**: SEMPRE validar queries no Snowflake antes de formalizar
- **Atomic**: Formalizar um artefato por vez, não batches
- **Idempotente**: Re-executar a formalização deve produzir mesmo resultado
- **Rastreável**: Todo artefato promovido deve ter link no README do estudo

---

## Referências

- **Baseado em**: `docs/how_to/PROGRESSIVE_FORMALIZATION.md`
- **Complementa**: `docs/how_to/EDA_PLAYBOOK.md`
- **Skill**: `@validate-saas-contracts` (validação de contratos)
- **Rule**: `.cursor/rules/snowflake_data.mdc` (Zero Assumptions)
