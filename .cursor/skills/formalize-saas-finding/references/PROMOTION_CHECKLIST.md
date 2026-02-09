# Promotion Checklist — Formalização de Findings

> **Purpose**: Checklist detalhado por tipo de formalização  
> **Use**: Verificar antes de promover qualquer artefato

---

## Checklist por Tipo

### Tipo A: Query Reutilizável

**Antes de promover**:
- [ ] Query foi executada com sucesso no Snowflake?
- [ ] Resultado faz sentido (não está vazio sem motivo)?
- [ ] Já existe query similar em `queries/`? (evitar duplicação)
- [ ] É realmente reutilizável ou é one-off?

**Durante promoção**:
- [ ] Header com metadata adicionado (Name, Purpose, Grain, etc.)
- [ ] Query formatada e comentada
- [ ] Movida para pasta correta (`audit/` ou `studies/`)
- [ ] Naming seguindo convenção (`audit_<nome>.sql` ou `<estudo>_<nome>.sql`)

**Após promoção**:
- [ ] Link adicionado no README do estudo
- [ ] Removida do scratchpad (ou marcada como promovida)
- [ ] Testada novamente no novo local

---

### Tipo B: Microtest (Invariante)

**Antes de promover**:
- [ ] Invariante é realmente estável (não vai mudar)?
- [ ] Query retorna 0 violações no estado atual?
- [ ] Invariante está documentado em linguagem clara?
- [ ] Já existe microtest similar?

**Durante promoção**:
- [ ] Header com metadata de microtest
- [ ] Query retorna VIOLAÇÕES (não sucessos)
- [ ] Expected: 0 rows documentado
- [ ] Salvo em `queries/audit/<dominio>/`

**Após promoção**:
- [ ] Executado via `validate_axiom()` e passou
- [ ] Registrado no README do audit
- [ ] Considerado para execução periódica (CI/CD)

---

### Tipo C: Semântica de Entidade

**Antes de promover**:
- [ ] Grão verificado no Snowflake (sem duplicatas)?
- [ ] Chaves identificadas (PK, FKs)?
- [ ] Armadilhas conhecidas documentadas?
- [ ] Fonte de dados confirmada?

**Durante promoção**:
- [ ] Doc criado em `docs/reference/<ENTIDADE>.md`
- [ ] Todas as seções obrigatórias preenchidas
- [ ] Queries de validação incluídas
- [ ] Exemplos concretos (não genéricos)

**Após promoção**:
- [ ] Link adicionado no INDEX.md
- [ ] Cross-references com entidades relacionadas
- [ ] `@validate-saas-contracts` executado (se aplicável)

---

### Tipo D: Decisão (ADR)

**Antes de promover**:
- [ ] Decisão é estrutural (impacta múltiplos estudos/entidades)?
- [ ] Alternativas foram consideradas?
- [ ] Consequências são conhecidas?
- [ ] Stakeholders alinhados (se necessário)?

**Durante promoção**:
- [ ] ADR número atribuído sequencialmente
- [ ] Todas as seções do template preenchidas
- [ ] Status definido (Proposed/Accepted)
- [ ] Query de validação incluída

**Após promoção**:
- [ ] Link no README do estudo relacionado
- [ ] Outras docs atualizadas para consistência
- [ ] Comunicado aos afetados (se necessário)

---

### Tipo E: Contrato de Estudo

**Antes de promover**:
- [ ] EDA chegou a conclusões estáveis?
- [ ] Output é consumível por outros?
- [ ] Todos os 6 elementos definidos?
- [ ] Limitações conhecidas e documentadas?

**Durante promoção**:
- [ ] Arquivo `*CONTRATO*.md` criado
- [ ] `@validate-saas-contracts` executado e passou
- [ ] Queries de produção em `queries/studies/`
- [ ] DECISION_TREE.md atualizado (se existir)

**Após promoção**:
- [ ] README do estudo atualizado
- [ ] Consumers notificados (dashboards, outros estudos)
- [ ] Versão/data documentada

---

## Queries de Validação Padrão

### Validar Grain

```sql
-- Deve retornar 0 rows se grain está correto
SELECT <grain_columns>, COUNT(*) as cnt
FROM <tabela>
GROUP BY <grain_columns>
HAVING COUNT(*) > 1
LIMIT 10;
```

### Validar Não-Nulos

```sql
-- Campos críticos devem ser não-nulos
SELECT COUNT(*) as null_count
FROM <tabela>
WHERE <campo_critico> IS NULL;
```

### Validar Domínio

```sql
-- Verificar valores inesperados
SELECT DISTINCT <campo_categorico>
FROM <tabela>
ORDER BY 1;
```

### Validar Cobertura Temporal

```sql
-- Verificar gaps temporais
SELECT DATE_TRUNC('month', <timestamp_column>) as month, COUNT(*)
FROM <tabela>
GROUP BY month
ORDER BY month;
```

---

## Anti-Exemplos

### ❌ Promoção Ruim: Query One-Off

```sql
-- scratchpad.sql
-- Isso NÃO deve ser promovido (query específica para debug)
SELECT * FROM clinics WHERE id = 12345;
```

### ❌ Promoção Ruim: Microtest que Falha

```sql
-- NÃO promova microtest que retorna violações!
-- Primeiro corrija os dados ou ajuste a expectativa
```

### ❌ Promoção Ruim: Semântica Incompleta

```markdown
# ENTIDADE

Grão: clinic_id  <!-- SÓ ISSO NÃO É SUFICIENTE -->
```

---

## Boas Promoções

### ✅ Boa: Microtest Claro

```sql
/*
Microtest: clinic_subscription_consistency
Invariant: Active clinics must have active subscription
Expected: 0 rows (violations)
*/
SELECT c.id, c.name, cs.status as subscription_status
FROM clinics c
LEFT JOIN clinic_subscriptions cs ON c.id = cs.clinic_id
WHERE c.status = 'active'
  AND (cs.status IS NULL OR cs.status != 'active');
```

### ✅ Boa: Semântica Completa

```markdown
# CLINICS

## Grão
1 linha por `clinic_id` (único no sistema)

## Chaves
- PK: `id`
- FK: `owner_id` → `users.id`

## Armadilhas
- `status='active'` inclui clinics em onboarding
- `created_at` é data de cadastro, NÃO de primeiro uso

## Drifts Conhecidos
- Antes de 2023-06: campo `category` não existia
```

---

**Reference**: Based on `docs/how_to/PROGRESSIVE_FORMALIZATION.md`
