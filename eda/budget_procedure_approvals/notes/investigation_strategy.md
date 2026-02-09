# Estratégias de Investigação: Budgets Finished sem FINREG

## Contexto
- **Problema**: Budgets `finished` não geram `FINANCIAL_REGISTRIES` (aumento de <1% para ~18% desde set/2025)
- **Volume**: ~1.292 budgets/mês sem finreg (média últimos 6 meses)
- **Características conhecidas**: Valores/procedures normais, 47% das clínicas sem POS, concentração em algumas clínicas

## Estratégias de Investigação

### 1. **Comparação direta: Budgets COM vs SEM finreg**
**Objetivo**: Identificar diferenças sistemáticas entre os dois grupos

**Análises sugeridas**:
- Comparar distribuições de `total_amount`, `procedures_cnt`, `created_at`, `finished_at`
- Verificar diferenças em campos de `metadata` (ex: `metadata:payment_method`, `metadata:checkout_type`)
- Comparar distribuição por `clinic_id` (há clínicas que sempre geram finreg vs nunca?)
- Verificar se há diferenças em outros campos de `BUDGETS` (ex: `discarded_at`, campos de status intermediários)

**Query sugerida**: Comparação estatística (p25/p50/p75/p90) de múltiplas dimensões lado a lado.

---

### 2. **Análise de BUDGET_CHECKOUTS**
**Objetivo**: Verificar se budgets sem finreg têm comportamento diferente em checkout

**Análises sugeridas**:
- % de budgets COM finreg que têm `BUDGET_CHECKOUTS` vs % de budgets SEM finreg
- Para budgets sem finreg: têm `BUDGET_CHECKOUTS`? Se sim, `financial_registry_id` está NULL?
- Comparar `BUDGET_CHECKOUTS.created_at` vs `BUDGETS.finished_at` (timing)
- Verificar se há diferenças em campos de `BUDGET_CHECKOUTS` (ex: `point_of_sale_id`, `payment_method`)

**Hipótese**: Budgets sem finreg podem não ter passado pelo fluxo de checkout, ou checkout falhou.

---

### 3. **Análise temporal detalhada**
**Objetivo**: Entender o timing e sequência de eventos

**Análises sugeridas**:
- Lag entre `BUDGETS.finished_at` e `FINANCIAL_REGISTRIES.created_at` (para budgets com finreg)
- Para budgets sem finreg: quanto tempo desde `finished_at`? (pode ser delay, não falha)
- Verificar se há finregs criados ANTES do período analisado (budgets antigos que não geraram finreg no período, mas podem ter gerado antes)
- Análise de janela: budgets finalizados em set/2025 vs finregs criados em set/2025 (pode haver lag)

**Hipótese**: Pode ser um problema de timing/lag, não de falha completa.

---

### 4. **Análise por tipo de procedimento/pagamento**
**Objetivo**: Verificar se há padrão por características do budget

**Análises sugeridas**:
- Distribuição de `metadata:procedures` (tipos de procedimentos) em budgets COM vs SEM finreg
- Verificar se há diferenças em `metadata:payment_method` ou outros campos de metadata
- Comparar distribuição de valores (`total_amount`) por faixas
- Verificar se budgets com múltiplos procedimentos têm comportamento diferente

**Hipótese**: Certos tipos de procedimentos ou formas de pagamento podem não gerar finreg.

---

### 5. **Análise de FINANCIAL_REGISTRIES órfãos/potenciais**
**Objetivo**: Verificar se há finregs que poderiam estar linkados mas não estão

**Análises sugeridas**:
- Finregs com `budget_id IS NULL` criados no período (podem ser budgets que não foram linkados)
- Finregs com `source != 'budget'` mas que poderiam ser de budgets
- Verificar se há finregs criados próximo ao `finished_at` de budgets sem finreg (mesmo clinic_id, valores similares)

**Hipótese**: Finregs podem estar sendo criados mas não linkados corretamente.

---

### 6. **Análise por clínica (deep dive)**
**Objetivo**: Entender por que algumas clínicas são mais afetadas

**Análises sugeridas**:
- Para top 10 clínicas com mais budgets sem finreg:
  - Taxa de sucesso (budgets com finreg / total budgets finished)
  - Características das clínicas (POS, tipo, etc.)
  - Timeline: quando começou o problema para cada clínica?
- Comparar clínicas com 100% de sucesso vs clínicas com 0% de sucesso
- Verificar se há padrão geográfico ou por tipo de clínica

**Hipótese**: Pode ser um problema específico de configuração/onboarding de certas clínicas.

---

### 7. **Análise de drift/regressão**
**Objetivo**: Identificar o ponto exato de mudança

**Análises sugeridas**:
- Análise dia-a-dia (não apenas mensal) em set/2025 para identificar o dia exato do "break"
- Comparar budgets finalizados na mesma semana/mês: alguns geram finreg, outros não?
- Verificar se há correlação com deploys/mudanças conhecidas no sistema
- Análise de "cohort": budgets criados antes vs depois de uma data específica

**Hipótese**: Pode haver uma mudança específica (deploy, feature flag, regra de negócio) que causou o problema.

---

### 8. **Análise de casos extremos/outliers**
**Objetivo**: Identificar padrões em casos específicos

**Análises sugeridas**:
- Budgets sem finreg com valores muito altos/baixos
- Budgets sem finreg com muitos/poucos procedimentos
- Budgets sem finreg de clínicas que normalmente geram finreg (anomalias)
- Budgets que mudaram de status múltiplas vezes antes de `finished`

**Hipótese**: Casos extremos podem revelar condições de borda que quebram o fluxo.

---

### 9. **Verificação de integridade de dados**
**Objetivo**: Verificar se há problemas de qualidade de dados

**Análises sugeridas**:
- Budgets sem finreg com `total_amount = 0` ou NULL
- Budgets sem finreg com `metadata:procedures` vazio ou NULL
- Budgets sem finreg com `finished_at` NULL ou inconsistente
- Verificar se há budgets `finished` que depois foram `discarded` (timing)

**Hipótese**: Dados inválidos podem impedir a geração de finreg.

---

### 10. **Análise de correlação com outras entidades**
**Objetivo**: Verificar se há relação com outras tabelas

**Análises sugeridas**:
- Budgets sem finreg têm `PROCEDURE_CHECKOUTS`? (mesmo que não tenham finreg de budget)
- Budgets sem finreg têm `PAYMENT_STATEMENTS`?
- Verificar se há relação com `REMOTE_TRANSACTIONS` ou outras entidades financeiras
- Comparar com histórico: budgets similares (mesma clínica, valor, procedures) geraram finreg antes?

**Hipótese**: Pode haver um fluxo alternativo que não passa por `FINANCIAL_REGISTRIES` com `source='budget'`.

---

## Priorização Sugerida

### Alta Prioridade (investigar primeiro):
1. **#2 - Análise de BUDGET_CHECKOUTS** (mais direto, pode revelar o problema)
2. **#1 - Comparação direta COM vs SEM finreg** (dados já disponíveis, análise rápida)
3. **#3 - Análise temporal detalhada** (pode ser lag, não falha)

### Média Prioridade:
4. **#6 - Análise por clínica** (já temos top clinics, aprofundar)
5. **#7 - Análise de drift/regressão** (identificar causa raiz)
6. **#4 - Análise por tipo de procedimento/pagamento**

### Baixa Prioridade (se outras não revelarem):
7. **#5 - Finregs órfãos**
8. **#8 - Casos extremos**
9. **#9 - Integridade de dados**
10. **#10 - Correlação com outras entidades**

---

## Próximos Passos Recomendados

1. **Criar queries de comparação direta** (#1) - mais rápido de executar
2. **Investigar BUDGET_CHECKOUTS** (#2) - pode ser a causa raiz
3. **Análise temporal granular** (#3) - entender se é lag ou falha
4. **Deep dive nas top clínicas** (#6) - padrões específicos
