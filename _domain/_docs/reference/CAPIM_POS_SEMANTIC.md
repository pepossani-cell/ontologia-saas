# CAPIM_POS — Semantic Documentation

> **Domain**: SAAS  
> **Related Reference**: [CAPIM_POS.md](../../../docs/reference/CAPIM_POS.md)  
> **Entity**: `CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS`  
> **Layer**: DERIVED (CAPIM_ANALYTICS schema)  
> **Owner**: Data Engineering  
> **Last Updated**: 2026-02-05  
> **Status**: ✅ Production

---

## 1. Purpose

Tabela analítica consolidada que agrega métricas do **ciclo de vida completo do POS** por clínica:
- Pedidos de maquininha (orders)
- Credenciamento (accreditation)
- Transações PayFac
- Settlements TAG (recebíveis)
- Flags de interesse comercial e scoring

**Uso principal**: Dashboards de acompanhamento do produto POS, análise de ativação, retenção e cross-sell.

---

## 2. Grain

**Primary Key**: `clinic_id` (✅ validado: 2.223 clínicas únicas = 2.223 rows)

**Granularity**: Uma linha por clínica que já interagiu com o produto POS (criou pelo menos 1 order).

---

## 3. Schema Overview

| Column Group | Fill Rate | Columns | Purpose |
|:---|:---|:---|:---|
| **Identidade** | 100% | `clinic_id`, `clinic_name`, `clinic_document_type` | Identificação da clínica |
| **Interesse Comercial** | 100% | `interest_category`, `has_interest_*` flags | Segmentação comercial (BNPL, SaaS, POS, AI) |
| **Status POS** | 100% | `clinic_pos_status`, `n_pos_orders`, `n_pos_orders_delivered`, `n_pos_orders_canceled` | Estado do pedido de maquininha |
| **Timeline Orders** | 85-100% | `first_pos_order_created_at`, `first_pos_order_delivered_at`, datas de envio/entrega | Ciclo logístico do POS |
| **Credenciamento** | 73% | `first_accreditation_requested_at`, `first_accreditation_approved_at` | Processo de credenciamento PayFac |
| **Transações PayFac** | 67-77% | `first_pos_transaction_at`, `pos_activation_transaction_at`, `total_transacted_amount` | Ativação e volume transacionado |
| **Settlements TAG** | 49-54% | `most_recent_tag_settlement_date_in_capim_pos`, `transacted_tag_amount_*` | Recebíveis na TAG (Capim vs não-Capim) |
| **Timing Metrics** | 65% | `days_from_delivery_to_activate`, `days_since_last_transaction` | Métricas de latência e churn |
| **Scoring** | 100% | `capim_score`, `monthly_billing`, `clinic_income_range` | Segmentação por faturamento e risco |

---

## 4. Key Columns (Semantic)

### 4.1. Status do POS

```sql
clinic_pos_status TEXT NOT NULL
```

**Domínio**:
- `active` (58.6%): POS entregue e transacionando
- `sent` (16.4%): Pedido enviado, aguardando entrega
- `delivered` (16.0%): Entregue, mas ainda não ativou
- `created` (8.9%): Pedido criado, não enviado
- `canceled` (0.2%): Pedido cancelado

**Semântica**:
- Status reflete o estado **mais avançado** do pedido
- Não há flag explícito de "churn" — inferir via `days_since_last_transaction`

---

### 4.2. Timestamps (Timeline)

| Event | Column | Fill | Semântica |
|:---|:---|:---|:---|
| **Contrato aceito** | `pos_contract_accepted_at` | 87% | Cliente aceitou termos do POS |
| **1º pedido criado** | `first_pos_order_created_at` | **100%** | Entrada no funil POS |
| **1º pedido enviado** | `first_pos_order_sent_at` | 82% | Logística iniciada |
| **1º pedido entregue** | `first_pos_order_delivered_at` | 85% | Maquininha chegou na clínica |
| **Credenciamento aprovado (geral)** | `first_accreditation_approved_at` | 73% | Credenciamento BNPL (pode não ter se clínica pediu POS antes de BNPL) |
| **Credenciamento POS** | `first_pos_accreditation_approved_at` | 100% | Credenciamento específico do POS (sempre presente) |
| **1ª transação PayFac** | `first_pos_transaction_at` | 77% | Primeira tentativa de transação |
| **Ativação (2ª tx)** | `pos_activation_transaction_at` | 68% | **Milestone de ativação** (2ª tx processada) |

**Semântica dos Credenciamentos** (confirmado via investigação):
- `first_accreditation_approved_at`: Credenciamento BNPL (anterior ou paralelo ao POS)
  - 73% fill = clínicas que se credenciaram no BNPL
  - Pode ser ANTES do lançamento oficial da Capininha
- `first_pos_accreditation_approved_at`: Credenciamento específico do POS (sempre 100%)

**Timing BNPL vs POS** (investigado 2026-02-06):

**Lógica da análise**:
```sql
-- Base: 1.781 clínicas com AMBOS credenciamentos preenchidos
-- Métrica: DATEDIFF('day', bnpl_accred_at, pos_accred_at)
--   > 0 = BNPL antes de POS
--   < 0 = POS antes de BNPL
--   = 0 = Mesmo dia (timestamp pode divergir, mas DATE() igual)
```

**Resultados**:
- **70% processados no mesmo dia** (1.245/1.781) — pipeline automático simultâneo
- **85% BNPL antes de POS** (1.517/1.781) quando consideramos TIMESTAMP (não DATE)
  - Inclui os 1.245 do mesmo dia (BNPL geralmente algumas horas antes no mesmo dia)
  - Hipótese confirmada ✅
- **15% POS antes de BNPL** (264/1.781) — anomalia recente
  - Concentrado em jan/fev 2026 (ver `days_bnpl_to_pos` negativo: -20 a -1 dias)
  - Possível mudança de processo: clínicas pedindo POS sem BNPL ativo?
  
**Query**: `eda/pos_investigations/investigate_accreditation_timing_v1.sql`

**Caveats**:
- `pos_activation_transaction_at` pode ser NULL se clínica fez apenas 1 tx (estado: delivered_not_activated)
- Ordem esperada: `created → sent → delivered → first_tx → activation`
- Gaps temporais indicam atritos no funil
- **TODO**: Definir SLAs para cada etapa (alerta operacional)

---

### 4.3. TAG Settlements (Divide Balcão)

```sql
most_recent_tag_settlement_date_in_capim_pos     DATE  (54% fill)
most_recent_tag_settlement_date_not_in_capim_pos DATE  (49% fill)
```

**Semântica**:
- `*_in_capim_pos`: Settlements da TAG onde o debtor é Capim (CNPJ 40634135000123)
- `*_not_in_capim_pos`: Settlements de **outras credenciadoras** (divide balcão)
- Colunas de volume: `transacted_tag_amount_*_month_*` (atual, anterior, 2 meses, 3 meses)

**Definição de "Divide Balcão"** (2 critérios):

1. **Critério estrito** (flag binário):
   ```sql
   divide_balcao_strict = (transacted_tag_amount_*_not_in_capim_pos > 0)
   ```
   
2. **Critério leniente** (presença de evidência):
   ```sql
   divide_balcao_evidence = (most_recent_tag_settlement_date_not_in_capim_pos IS NOT NULL)
   ```
   - Mesmo que valor atual seja 0, houve atividade não-Capim no passado
   - Útil para histórico e padrões de comportamento

**Uso**: Identificar clínicas que dividem volume entre Capim e concorrentes.

---

### 4.4. Métricas de Latência

```sql
days_from_delivery_to_activate  FLOAT  (65% fill)
```

**Definição**: Dias entre `first_pos_order_delivered_at` e `pos_activation_transaction_at`

**Interpretação**:
- Mediana: ~X dias (rodar query para preencher)
- Valores altos indicam clínicas que receberam POS mas demoraram para ativar
- NULL se não ativou ainda

---

### 4.5. Scoring e Segmentação

```sql
anticipation_type  TEXT  -- automatic (80%), manual (9%), NULL (7%), no_anticipation (4%)
interest_category  TEXT  -- "BNPL, SaaS e Maquininha" (32%), "BNPL e SaaS" (20%), etc.
capim_score        TEXT  -- Score de risco/qualidade da clínica
```

**Domínios**:
- `anticipation_type`: Tipo de antecipação de recebíveis configurado
  - **NULL (7%)**: **CONFIRMADO como abandono precoce** ✅
    - 100% nunca ativaram (0 transações)
    - **Breakdown por status**:
      - 76% `created` → `abandoned_before_shipping` (143 clínicas)
      - 14% `sent` → `abandoned_after_shipping` (27 clínicas)
      - 9% `delivered` → `abandoned_after_delivery` (17 clínicas)
      - 1% `canceled` → `canceled_before_configuration` (2 clínicas)
    - **Ação**: Criar coluna derivada `abandonment_stage` baseada em status quando `anticipation_type IS NULL`
- `interest_category`: Combinação de produtos de interesse comercial (7 variações)
- `capim_score`: Faixas de score (domínio não documentado aqui, ver dados)

---

## 5. Known Issues & Caveats

### 5.1. Fill Rates Variáveis

- **TAG settlements**: 49-54% fill → Nem todas clínicas têm TAG integrada
- **Ativação (2ª tx)**: 68% fill → ~32% das clínicas entregues não ativaram ainda
- **Credenciamento**: 73% fill → Algumas clínicas saltam credenciamento? (investigar)

### 5.2. Estados e Definições

**Status "delivered" sem ativação**:
- Estado intermediário: `delivered_not_activated`
- Clínica recebeu POS mas não completou 2ª transação
- ~32% das clínicas entregues (1 - 68% activation rate)
- **Investigar**: Threshold para considerar churn potencial

**Definição de "Ativo"**:
- `clinic_pos_status = 'active'` ≠ transacionou recentemente
- Para identificar churn, usar `days_since_last_transaction`

**Definição de Ativação via PayFac** (engenharia reversa 2026-02-06) ✅

**Problema identificado**: 
- `clinic_pos_status = 'active'` está **desatualizado** (398 clínicas transacionam mas flag diz "inativo")
- Necessário calcular ativação a partir de transações PayFac

**Threshold via análise de gap natural**:
- **LENIENT**: ≥ **2 transações** PayFac (processadas)
  - Captura 74% das clínicas com alguma transação
  - Taxa "active" pula de 8.7% (1 txn) para 72.5% (2-5 txn) — **gap de 64 p.p.**
  - Uso: Análises inclusivas, funil de ativação

- **STRICT**: ≥ **5 transações** PayFac (processadas)
  - Alinha com flag do sistema (56% vs 58%)
  - Usuários com engajamento consolidado (avg 19 dias span, R$ 3.6K volume)
  - Uso: Análises de retenção, usuários "reais"

**Distribuição de engajamento**:
- 26% (593): Nunca transacionaram na PayFac
- 8% (183): 1 transação (testes)
- 13% (298): 2-5 transações (iniciantes)
- 53% (1.241): 6+ transações (usuários consolidados)

**Query**: `eda/pos_investigations/investigate_activation_threshold_payfac_v1.sql`

---

**Threshold de churn**: **NÃO APLICÁVEL POR INATIVIDADE** ⚠️
- Análise de sobrevivência (via `days_since_last_transaction`) mostrou que **inatividade NÃO prediz churn**
- Clínicas 150+ dias inativas: 100% reativaram
- **Interpretação**: Sazonalidade (férias, obras), POS é infraestrutura persistente
- **Ação**: Não usar `days_since_last_transaction` isolado; considerar tendência de volume/frequência

### 5.3. Colunas de Volume TAG

- Agregações mensais (`transacted_tag_amount_current_month`, etc.)
- **Atenção**: "current_month" é relativo à data de processamento da view (não atualizável em tempo real)
- Para análises históricas, preferir `DLT_TAG_RECEIVABLES_ENRICHED_V1` raw

---

## 6. Relationships

### 6.1. Join Keys

```sql
-- Join com CLINICS (SAAS domain)
JOIN CAPIM_DATA.CAPIM_ANALYTICS.CLINICS c
  ON c.clinic_id = cp.clinic_id

-- Join com PAYFAC_TRANSACTIONS (transações detalhadas)
JOIN CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS pt
  ON pt.clinic_id = cp.clinic_id
 AND pt.payfac_transaction_date >= cp.first_pos_transaction_at

-- Join com TAG (settlements detalhados)
JOIN CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1 tag
  ON tag.clinic_id = cp.clinic_id
```

### 6.2. Upstream Dependencies (Data Lineage)

```
1. POS_ORDERS (SOURCE)
   ↓ [enrich + timestamps]
2. CAPIM_POS_ORDERS (DERIVED, per-order)
   ↓ [aggregate by clinic_id]
3. CAPIM_POS (DERIVED, per-clinic) ← ESTA TABELA

+ JOIN com:
  - PAYFAC_TRANSACTIONS (tx metrics)
  - DLT_TAG_RECEIVABLES_* (settlements)
  - CLINICS (scoring, metadata)
```

**Fontes confirmadas**:
- `CAPIM_DATA.CAPIM_PRODUCTION.POS_ORDERS` — Pedidos de maquininha (source)
- `CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS_ORDERS` — Pedidos enriquecidos (per-order level)
- `CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS` — Transações PayFac
- `CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1` — Settlements TAG
- `CAPIM_DATA.CAPIM_ANALYTICS.CLINICS` — Metadata de clínica

---

## 7. Usage Patterns

### 7.1. Análise de Ativação (Funil POS)

```sql
SELECT
    DATEDIFF('day', first_pos_order_delivered_at, pos_activation_transaction_at) AS days_to_activate,
    COUNT(*) AS clinics
FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
WHERE pos_activation_transaction_at IS NOT NULL
GROUP BY 1
ORDER BY 1;
```

### 7.2. Identificar Divide Balcão

```sql
SELECT
    clinic_id,
    total_transacted_amount AS payfac_amount,
    transacted_tag_amount_current_month_in_capim_pos AS tag_capim_amount,
    transacted_tag_amount_current_month_not_in_capim_pos AS tag_other_amount,
    IFF(tag_other_amount > 0, 'DIVIDE_BALCAO', 'CAPIM_ONLY') AS divide_flag
FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
WHERE total_transacted_amount IS NOT NULL;
```

### 7.3. Coortes de Ativação

```sql
SELECT
    DATE_TRUNC('month', pos_activation_transaction_at)::DATE AS activation_cohort,
    COUNT(*) AS activated_clinics,
    AVG(days_from_delivery_to_activate) AS avg_days_to_activate
FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
WHERE pos_activation_transaction_at IS NOT NULL
GROUP BY 1
ORDER BY 1;
```

---

## 8. Quality Checks

### 8.1. Grain Validation

```sql
-- ✅ PASS: clinic_id is unique
SELECT COUNT(*) = COUNT(DISTINCT clinic_id) AS grain_ok
FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS;
-- Expected: TRUE
```

### 8.2. Temporal Consistency

```sql
-- Check: delivered_at should be <= first_transaction_at
SELECT COUNT(*) AS violations
FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
WHERE first_pos_order_delivered_at > first_pos_transaction_at;
-- Expected: 0
```

### 8.3. Fill Rate Monitoring

```sql
SELECT
    (COUNT(pos_activation_transaction_at)::FLOAT / COUNT(*)) AS activation_rate,
    (COUNT(total_transacted_amount)::FLOAT / COUNT(*)) AS transaction_coverage
FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS;
-- Track over time to detect pipeline issues
```

---

## 9. Changelog

| Date | Change | Author |
|:---|:---|:---|
| 2026-02-05 | Initial semantic documentation | Agent (profiling via Snowflake) |

---

## 10. Investigações Concluídas & Next Steps

### Investigações Concluídas (2026-02-06)

✅ **anticipation_type = NULL** (7% das clínicas)
- **Achado**: 100% nunca ativaram (0 transações)
- **Conclusão**: Bug/abandono precoce, não é estado válido
- **Status breakdown**: 76% em `created`, 14% em `sent`, 9% em `delivered`
- **Ação**: Tratar como `not_configured` ou `abandoned_early` em análises

✅ **Timing BNPL vs POS credenciamento**
- **Achado**: 70% no mesmo dia (pipeline automático), 85% BNPL antes quando há gap
- **Conclusão**: Hipótese confirmada — BNPL geralmente precede POS
- **Anomalia**: 15% POS antes de BNPL (jan/fev 2026) — mudança de processo?
- **Ação**: Investigar clínicas recentes que pediram POS sem BNPL ativo

✅ **Threshold de churn (sobrevivência)**
- **Achado contra-intuitivo**: Inatividade NÃO prediz churn
  - 60-90 dias inativo: 87.5% ainda ativo (melhor que baseline 86.7%)
  - 150+ dias: 100% reativaram
- **Conclusão**: Churn por inatividade não aplicável
- **Interpretação**: Sazonalidade (férias, reformas), POS é infraestrutura persistente
- **Ação**: Não usar `days_since_last_transaction` isolado; considerar tendência de volume/frequência

✅ **System vs PayFac "mismatch"** (225 clínicas reinvestigadas 2026-02-06)

**Root Cause FINAL** (premissas corrigidas):
- `clinic_pos_status` → Status **logístico do hardware POS físico** (pedido/envio/entrega/ativação)
- `PAYFAC_TRANSACTIONS` → Transações na **infraestrutura de pagamento**
- **Clínicas transacionam SEM ter hardware físico recebido** ⚠️

**Teste de Hipótese — Teste Logístico dos Parceiros** (REFINADA com análise da query canônica):

**Análise inicial (volume total)**: REJEITADA ❌
- Baseada em volume/transações TOTAIS (não primeira transação)
- Resultado: Apenas 4% pareciam testes (volume <R$500, ≤3 txn)

**Análise refinada (primeira transação)**: **CONFIRMADA** ✅
- Investigação da lógica canônica DBT revelou:
  - `clinic_pos_status = 'active'` quando `is_activation_transaction IS NOT NULL`
  - `is_activation_transaction` **NÃO filtra testes logísticos**

**Evidências empíricas (primeira transação)**:
- **Mediana R$ 1** para clínicas "active" e "sent" (50% das clínicas começam com ≤R$1)
- **68% das clínicas "active" têm primeira txn <R$100** (avg R$ 4.50)
- **84-86% têm primeira txn <R$500**
- **Primeira txn ≠ Transação de ativação** em 76% dos casos

**Perfil de teste logístico identificado** (análise das 3 primeiras transações):
- **Valores**: R$ 0.94 a R$ 1.58 (padrão: **R$ 1**)
- **Quantidade**: **2-3 transações baixas seguidas** (não apenas 1!)
  - 209 clínicas (20%): 2+ testes <R$10
  - 45 clínicas (3%): exatamente 3 testes <R$10
  - 122 clínicas fazem 2 testes em **<5 minutos** (automatizado)
- **Timing**: Executadas **antes ou logo após envio**, geralmente **<5 min entre testes**
- **Padrão dominante** (37%): Teste (R$1) → Real (R$1.046) → Real (R$993)
- Sistema **marca como "active" mesmo sendo teste** (flag `is_activation_transaction` aceita testes)

**Clínicas "sent" com transações NÃO são testes**:
- Avg 27 transações, R$ 438 primeira txn
- Maioria transaciona **7+ dias APÓS envio** (não é teste pré-envio)
- São **transações reais** enquanto hardware está em trânsito

**Conclusão FINAL**:
- **`clinic_pos_status` está CORRETO** — reflete status logístico + flag `is_activation_transaction`
- **Testes logísticos EXISTEM e fazem múltiplas transações** (2-3 txn de R$1 em <5min)
  - 209 clínicas (20%) fazem 2+ testes
  - 45 clínicas (3%) fazem exatamente 3 testes
  - 122 clínicas fazem testes automatizados (<5 min entre txn)
- **Sistema aceita testes como "ativação"** — flag `is_activation_transaction` não filtra valores baixos
- **Clínicas "sent" transacionam de verdade** (não são testes logísticos):
  - Transações ocorrem dias **APÓS** envio (não pré-envio)
  - Volume e quantidade significativos (avg 27 txn, R$ 438 primeira txn pós-teste)

**Critério refinado para ativação real** (excluindo testes completos):
```sql
-- Opção 1: Volume mínimo
WHERE payfac_total_volume > 100  -- Garante ao menos 1 transação real

-- Opção 2: Mais de 3 transações (além dos testes)
WHERE payfac_n_transactions >= 4

-- Opção 3: Excluir padrão suspeito
WHERE NOT (payfac_n_transactions <= 3 AND payfac_total_volume < 30)
```

**Implicação para análises**:
- **Status logístico do hardware**: usar `clinic_pos_status`
- **Engajamento real de pagamentos**: usar `payfac_n_transactions >= 2`
- **Ativação funcional**: priorizar PayFac (reflete uso real, independe de hardware físico)

**Queries**: 
- `eda/pos_investigations/investigate_system_payfac_mismatch_v1.sql`
- `eda/pos_investigations/test_logistics_hypothesis.py`

### Documentação Pendente

- [ ] Documentar domínios completos de `capim_score`, `monthly_billing`
- [ ] Definir SLAs operacionais (created → sent → delivered → activation)
- [ ] Investigar anomalia: POS antes de BNPL em jan/fev 2026

### Views Criadas

✅ **CAPIM_POS_ENHANCED_V1** (2026-02-06, atualizada 2026-02-06)
- Localização: `CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1`
- Colunas derivadas:
  - `abandonment_stage`: Categoriza `anticipation_type NULL` por status (1 coluna)
  - `is_active_lenient`: ≥2 txn PayFac (boolean)
  - `is_active_strict`: ≥5 txn PayFac (boolean)
  - `transaction_pattern`: Padrão das 3 primeiras transações (8 categorias)
  - `first_txn_amount`, `second_txn_amount`, `third_txn_amount`: Valores das 3 primeiras txn
  - `payfac_*`: Metadados de engajamento PayFac (6 colunas)
  - `system_payfac_mismatch`: Flag de discordância (para auditoria)
  
**Categorias de `transaction_pattern`**:
- `TEST_PATTERN_1X_LOW`: 1 teste baixo (<R$10), parou (7% das clínicas)
- `TEST_PATTERN_2X_LOW`: 2 testes baixos seguidos (1%)
- `TEST_PATTERN_3X_LOW`: 3 testes baixos seguidos (3%)
- `TEST_THEN_REAL`: Teste inicial + transações reais (37% - **DOMINANTE**)
- `REAL_FROM_START`: Transações reais desde início (31%)
- `LOW_START`: Primeira txn R$10-100
- `NO_TRANSACTIONS`: Sem transações PayFac
- `OTHER`: Outros padrões

**Uso recomendado**:
```sql
-- Análise excluindo testes logísticos completos
WHERE transaction_pattern NOT IN ('TEST_PATTERN_1X_LOW', 'TEST_PATTERN_2X_LOW', 'TEST_PATTERN_3X_LOW')

-- Análise apenas com padrão de uso real
WHERE transaction_pattern IN ('TEST_THEN_REAL', 'REAL_FROM_START')

-- Identificar clínicas que apenas testaram e pararam
WHERE transaction_pattern LIKE 'TEST_PATTERN%'
```

**Performance**: View pesada devido a `ROW_NUMBER()` window function para calcular 3 primeiras transações

- SQL: `queries/views/create_view_capim_pos_enhanced_v1.sql`

### Regras de Negócio Definidas

✅ **Divide Balcão**: 2 critérios (strict: valor > 0, lenient: evidência histórica)  
✅ **Estado delivered_not_activated**: Clínica recebeu mas não ativou (32% das entregas)  
✅ **anticipation_type NULL**: Abandono precoce (100% não ativaram)  
✅ **Credenciamento**: BNPL geralmente antes de POS (85% quando há gap)  
✅ **Ativação**: ≥2 txn (lenient) ou ≥5 txn (strict) via PayFac, não usar flag do sistema  
❌ **Churn por inatividade**: NÃO aplicável (inatividade não prediz churn)
