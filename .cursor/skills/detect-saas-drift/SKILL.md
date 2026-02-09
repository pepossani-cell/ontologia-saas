---
name: Detect SAAS Drift
description: Detect INTRA-DOMAIN drift in SAAS entities (clinic activity, budgets, procedures, subscriptions). Use when (1) validating SAAS-specific data quality, (2) clinic activity patterns change unexpectedly, (3) budget/procedure metrics drift, (4) subscription states inconsistent, (5) user mentions "drift SAAS", "qualidade dados SAAS", "inconsistência orçamentos". Domain-specific thresholds. For CROSS-domain drift, use Tier 2 @detect-drift.
version: 1.0
auto_invoke: silent
tier: 3
domain: saas
composes: [investigate-entity]
scope: intra-domain
---

# Detect SAAS Drift Skill

Detecta drift **INTRA-DOMÍNIO** em entidades SAAS: clínicas, orçamentos, procedimentos, subscriptions.

## Escopo

### Esta Skill Cobre (Intra-SAAS)

- Drift em métricas de **atividade de clínica** (volume, frequência)
- Inconsistências em **orçamentos** (valores, status)
- Anomalias em **procedimentos** (distribuição, preços)
- Estados de **subscription** inconsistentes
- Qualidade de dados SAAS

### NÃO Cobre (Use Tier 2)

- Drift **cross-domain** (SAAS ↔ FINTECH)
- Validação de entidades compartilhadas
- Consistência de clinic_id entre domínios

**Para drift cross-domain**: use `@detect-drift` (Tier 2)

---

## Quando Usar

Invoque esta skill quando:
- Validação periódica de qualidade SAAS
- Métricas de clínica mudam sem explicação
- Distribuição de orçamentos parece anormal
- Estados de subscription inconsistentes
- Após mudanças em pipelines SAAS

**Invocação**: `@detect-saas-drift` ou menção natural ("verificar qualidade SAAS", "drift em orçamentos")

---

## Tipos de Drift SAAS

### 1. Activity Drift

**Sintoma**: Padrão de atividade de clínicas muda significativamente.

```sql
-- Comparar atividade mês atual vs média histórica
WITH current_month AS (
    SELECT 
        clinic_id,
        COUNT(*) as budget_count
    FROM BUDGETS
    WHERE created_at >= DATE_TRUNC('month', CURRENT_DATE)
    GROUP BY 1
),
historical_avg AS (
    SELECT 
        clinic_id,
        AVG(monthly_count) as avg_count,
        STDDEV(monthly_count) as std_count
    FROM (
        SELECT 
            clinic_id,
            DATE_TRUNC('month', created_at) as month,
            COUNT(*) as monthly_count
        FROM BUDGETS
        WHERE created_at >= DATEADD(month, -6, CURRENT_DATE)
          AND created_at < DATE_TRUNC('month', CURRENT_DATE)
        GROUP BY 1, 2
    )
    GROUP BY 1
)
SELECT 
    c.clinic_id,
    c.budget_count as current,
    h.avg_count as historical_avg,
    (c.budget_count - h.avg_count) / NULLIF(h.std_count, 0) as z_score
FROM current_month c
JOIN historical_avg h ON c.clinic_id = h.clinic_id
WHERE ABS((c.budget_count - h.avg_count) / NULLIF(h.std_count, 0)) > 2;

-- z_score > 2 ou < -2: investigar
```

**Severidade**: 🟡 Média (pode ter explicação sazonal)

---

### 2. Value Distribution Drift

**Sintoma**: Distribuição de valores de orçamento muda.

```sql
-- Comparar percentis de valor
WITH current_dist AS (
    SELECT 
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY total_value) as p50,
        PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY total_value) as p90
    FROM BUDGETS
    WHERE created_at >= DATE_TRUNC('month', CURRENT_DATE)
),
historical_dist AS (
    SELECT 
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY total_value) as p50,
        PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY total_value) as p90
    FROM BUDGETS
    WHERE created_at BETWEEN DATEADD(month, -3, CURRENT_DATE) 
          AND DATE_TRUNC('month', CURRENT_DATE)
)
SELECT 
    'p50' as metric,
    c.p50 as current,
    h.p50 as historical,
    (c.p50 - h.p50) / NULLIF(h.p50, 0) * 100 as pct_change
FROM current_dist c, historical_dist h
UNION ALL
SELECT 
    'p90' as metric,
    c.p90 as current,
    h.p90 as historical,
    (c.p90 - h.p90) / NULLIF(h.p90, 0) * 100 as pct_change
FROM current_dist c, historical_dist h;

-- pct_change > 20%: investigar
```

**Severidade**: 🟡 Média

---

### 3. Status Consistency Drift

**Sintoma**: Estados de subscription não fazem sentido.

```sql
-- Subscriptions com estados inconsistentes
SELECT 
    id,
    status,
    cancelled_at,
    CASE 
        WHEN status = 'cancelled' AND cancelled_at IS NULL THEN 'MISSING_CANCELLED_AT'
        WHEN status = 'active' AND cancelled_at IS NOT NULL THEN 'ACTIVE_WITH_CANCELLED_AT'
        WHEN status = 'past_due' AND days_overdue <= 0 THEN 'PAST_DUE_NOT_OVERDUE'
        ELSE 'OK'
    END as consistency_check
FROM SUBSCRIPTIONS
WHERE consistency_check != 'OK';

-- Qualquer row: DRIFT DETECTADO
```

**Severidade**: 🔴 Alta (inconsistência de dados)

---

### 4. Temporal Pattern Drift

**Sintoma**: Padrões temporais mudam (dia da semana, hora).

```sql
-- Distribuição por dia da semana
WITH current_dist AS (
    SELECT 
        DAYOFWEEK(created_at) as dow,
        COUNT(*) * 1.0 / SUM(COUNT(*)) OVER () as pct
    FROM BUDGETS
    WHERE created_at >= DATE_TRUNC('month', CURRENT_DATE)
    GROUP BY 1
),
historical_dist AS (
    SELECT 
        DAYOFWEEK(created_at) as dow,
        COUNT(*) * 1.0 / SUM(COUNT(*)) OVER () as pct
    FROM BUDGETS
    WHERE created_at BETWEEN DATEADD(month, -3, CURRENT_DATE) 
          AND DATE_TRUNC('month', CURRENT_DATE)
    GROUP BY 1
)
SELECT 
    c.dow,
    c.pct as current_pct,
    h.pct as historical_pct,
    ABS(c.pct - h.pct) as diff
FROM current_dist c
JOIN historical_dist h ON c.dow = h.dow
WHERE ABS(c.pct - h.pct) > 0.05;  -- 5% threshold

-- diff > 5%: pode indicar mudança operacional
```

**Severidade**: 🟢 Baixa (geralmente explicável)

---

## Workflow de Detecção

### Passo 1: Executar Checks Automáticos

```sql
-- Run all drift checks
-- queries/audit/saas/weekly_saas_drift_check.sql

-- 1. Status consistency
SELECT 'status_consistency' as check, COUNT(*) as drift_count
FROM SUBSCRIPTIONS
WHERE (status = 'cancelled' AND cancelled_at IS NULL)
   OR (status = 'active' AND cancelled_at IS NOT NULL);

-- 2. Activity anomalies (z-score > 2)
-- [query acima]

-- 3. Value distribution (pct_change > 20%)
-- [query acima]
```

---

### Passo 2: Classificar Resultados

| Check | Threshold | Severidade |
|-------|-----------|------------|
| Status inconsistency | > 0 | 🔴 Alta |
| Activity z-score | > 2 | 🟡 Média |
| Value pct_change | > 20% | 🟡 Média |
| Temporal diff | > 5% | 🟢 Baixa |

---

### Passo 3: Investigar (se drift)

**Invoke `@investigate-entity`** para profiling detalhado:
- Quando o drift começou?
- Quais clinics são afetadas?
- Correlação com eventos conhecidos?

---

### Passo 4: Documentar

Se drift é significativo, criar audit query permanente:

```sql
-- queries/audit/saas/audit_<drift_type>_v1.sql

/*
=============================================================================
DRIFT AUDIT: <drift_type>
=============================================================================
Detected: <date>
Entity: <BUDGETS/SUBSCRIPTIONS/etc>
Type: <activity/value/status/temporal>
Severity: <HIGH/MEDIUM/LOW>
Threshold: <valor>
=============================================================================
*/

<query>
```

---

## Thresholds SAAS

```yaml
# references/SAAS_DRIFT_THRESHOLDS.yaml

activity:
  z_score_threshold: 2.0
  min_historical_months: 3
  
value_distribution:
  pct_change_threshold: 20%
  percentiles: [50, 90, 99]
  
status_consistency:
  tolerance: 0  # Zero tolerance for inconsistent states
  
temporal:
  dow_diff_threshold: 5%
  hour_diff_threshold: 10%
  
volume:
  daily_change_threshold: 30%
  weekly_change_threshold: 15%
```

---

## Output Format

### Drift Report

```markdown
# SAAS Drift Report — <date>

## Summary

| Check | Status | Count/Value | Severidade |
|-------|--------|-------------|------------|
| Status Consistency | ⚠️ DRIFT | 15 rows | 🔴 Alta |
| Activity Z-Score | ✅ OK | max 1.5 | - |
| Value Distribution | ⚠️ DRIFT | p90 +25% | 🟡 Média |
| Temporal Pattern | ✅ OK | max 3% | - |

## Detalhes

### Status Consistency

**Drift detectado**: 15 subscriptions com estado inconsistente.

**Breakdown**:
| Tipo | Count |
|------|-------|
| MISSING_CANCELLED_AT | 10 |
| ACTIVE_WITH_CANCELLED_AT | 5 |

**Próximos passos**:
- [ ] Investigar origem dos 15 registros
- [ ] Verificar se é bug no pipeline
```

---

## Composição com Outras Skills

| Situação | Skill a Invocar |
|----------|-----------------|
| Profiling detalhado | `@investigate-entity` |
| Drift cross-domain | `@detect-drift` (Tier 2) |
| Validar contrato | `@validate-saas-contracts` |
| Formalizar achado | `@formalize-saas-finding` |

---

## Scheduled Checks

### Semanal (Recomendado)

```sql
-- Run every Monday 9h BRT
-- queries/audit/saas/weekly_saas_drift_check.sql

SELECT 'status_consistency' as check, * FROM audit_subscription_status_v1;
SELECT 'activity_drift' as check, * FROM audit_clinic_activity_drift_v1;
SELECT 'value_drift' as check, * FROM audit_budget_value_drift_v1;
```

---

## Referências

- `references/SAAS_DRIFT_THRESHOLDS.yaml` — Thresholds configuráveis
- `references/SAAS_DRIFT_PATTERNS.md` — Padrões conhecidos
- `@detect-drift` (Tier 2) — Para drift cross-domain
- `@investigate-entity` — Para profiling
