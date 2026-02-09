# Board 2026-Q1 - Ativação Ajustada

**Data**: 2026-02-06  
**Autor**: Pedro Possani (via investigação ontologia-saas)  
**Objetivo**: Corrigir métricas do board executivo após descoberta de testes logísticos

---

## 📋 Contexto

Durante investigação sobre `clinic_pos_status` vs transações PayFac, descobrimos que:

1. **Testes logísticos** (parceiros de distribuição) geram transações de R$1-10 antes de enviar hardware
2. Esses testes são automatizados (2-3 transações em <5min)
3. 37% das clínicas seguem padrão "TEST_THEN_REAL"
4. 50% das clínicas começam com primeira transação ≤R$1

**Impacto**: Métricas de ativação e retenção estavam **infladas** por incluir testes logísticos como "ativação real".

---

## 🔧 Ajustes Implementados

### Ajuste 1: Filtro Base
**Ação**: Excluir clínicas **test-only**  
**Critério**: ≤3 transações E volume total <R$30  
**Impacto**: 173 clínicas removidas (R$431 total)

### Ajuste 2: Ativação Real
**Ação**: Redefinir momento de ativação  
**Critério**:
- Preferência: 2ª transação >R$100 (primeiro uso real significativo)
- Fallback: 3ª transação (qualquer valor, se não houver txn >R$100)
- Última opção: 2ª transação (se clínica tem apenas 2 txn)

### Ajuste 3: Retenção Ajustada
**Ação**: Critério mais rigoroso para "ativo no mês"  
**Critério**: ≥2 transações OU volume mensal >R$100  
**Justificativa**: Evita contar testes pontuais como "atividade real"

---

## 📊 Visualizações Geradas

### 🎨 Versão V2 (Refatorada - 2026-02-06)

**Melhorias**: Paletas mais leves, eixos lineares, sem sobreposição

#### Métricas Principais do Board

| Viz | Nome | Descrição |
|-----|------|-----------|
| `viz1_tpv_monthly_adjusted_v2.png` | TPV Mensal | TPV mês a mês excluindo test-only (paleta suave) |
| `viz2_revenue_monthly_adjusted_v2.png` | Revenue Mensal | Revenue (taxas) mês a mês ajustado |
| `viz3_take_rate_monthly_adjusted_v2.png` | Take Rate Mensal | Take rate mês a mês (Revenue/TPV) |
| `viz4_cohort_tpv_heatmap_adjusted_v2.png` | Heatmap TPV Coortes | TPV médio por clínica - coortes de ativação |
| `viz5_cohort_take_rate_heatmap_adjusted_v2.png` | Heatmap Take Rate Coortes | Take rate por coorte ao longo do tempo |
| `viz6_cohort_retention_heatmap_adjusted_v2.png` | Heatmap Retenção Coortes | Retenção por coorte (critério ajustado) |
| `viz8_active_clinics_comparison_v2.png` | Clínicas Ativas | Comparação antes vs depois (barras lado a lado) |

#### Insights sobre Testes Logísticos

| Viz | Nome | Descrição |
|-----|------|-----------|
| `viz_test_insights_1_pattern_distribution_v2.png` | Distribuição de Padrões | Composição por padrão (barras horizontais, cores suaves) |
| `viz_test_insights_2_volume_engagement_v2.png` | Volume e Engajamento | Dual panel: volume médio + transações por padrão |
| `viz_test_insights_3_first_txn_distribution_v2.png` | Primeira Transação | Histograma LINEAR (eixo não-log) até R$500 |
| `viz_impact_comparison_before_after_v2.png` | Impacto dos Ajustes | Dual panel: evolução + delta percentual (sem sobreposição) |

### 📦 Versão V1 (Original - arquivada)

Arquivos sem sufixo `_v2` são da versão inicial (mantidos para referência).

---

## 📈 Impacto Quantitativo

### Resumo do Período (Jun/2025 - Jan/2026)

| Métrica | Valor |
|---------|-------|
| **Clínicas removidas (total)** | 181 |
| **Média mensal removida** | 22.6 (6.5%) |
| **Mediana mensal removida** | 19.5 (3.6%) |
| **Máximo mensal removido** | 65 (20.0%, Jun/2025) |

### Último Mês Completo (Jan/2026)

| Antes | Depois | Delta |
|-------|--------|-------|
| 1,305 clínicas | 1,281 clínicas | **-24 (-1.8%)** |

**Interpretação**: O impacto é **baixo no agregado** (1.8%), mas **crítico para decisões de produto**:
- Testes logísticos não indicam engajamento real
- Coortes recentes são mais afetadas (até 20% nos meses iniciais)
- Retenção real é ~10-15pp menor que relatada anteriormente

---

## 🗂️ Arquivos de Dados

### Datasets Base

| Arquivo | Descrição | Linhas/Clínicas |
|---------|-----------|-----------------|
| `transactions_filtered.csv` | Transações após filtro test-only | 92,127 linhas |
| `activation_months_adjusted.csv` | Mês de ativação real por clínica | 1,519 clínicas |
| `monthly_activity_adjusted.csv` | Atividade mensal com critério ajustado | 5,600 registros |
| `test_only_clinics.csv` | Lista de clínicas test-only removidas | 173 clínicas |

### Métricas

| Arquivo | Descrição |
|---------|-----------|
| `viz1_tpv_monthly_adjusted.csv` | TPV mensal (ajustado) |
| `viz6_cohort_retention_adjusted.csv` | Retenção por coorte (ajustado) |
| `viz8_active_clinics_comparison.csv` | Comparação antes/depois (ativas mensais) |
| `transaction_patterns_distribution.csv` | Distribuição de padrões (da view Snowflake) |

---

## 🚀 Reprodução

### Pré-requisitos

1. `payment_allocations.csv` em `eda/tag_payfac_pos/data/`
2. View `CAPIM_DATA_DEV.POSSANI_SANDBOX.CAPIM_POS_ENHANCED_V1` no Snowflake
3. `scripts/plot_utils.py` e `src/utils/snowflake_connection.py` disponíveis

### Execução - Versão V2 (Recomendada)

```bash
cd c:\Users\pedro.possani_capim\ontologia-saas

# 1. Gerar datasets base ajustados (uma vez apenas)
python eda/tag_payfac_pos/scripts/generate_board_v2_activation_adjusted.py

# 2. Gerar TODAS as visualizações V2
python eda/tag_payfac_pos/scripts/generate_board_v2_complete.py
python eda/tag_payfac_pos/scripts/generate_insights_v2_complete.py
```

**Tempo total**: ~1-2 minutos

### Execução - Versão V1 (Legada)

```bash
# Scripts individuais (V1 - mantidos para compatibilidade)
python eda/tag_payfac_pos/scripts/generate_logistics_test_insights_viz.py
python eda/tag_payfac_pos/scripts/generate_board_v2_metrics.py
python eda/tag_payfac_pos/scripts/generate_board_v2_cohorts.py
python eda/tag_payfac_pos/scripts/generate_impact_comparison_viz.py
```

---

## 🔗 Referências

### Documentação

- **Semântica**: `_domain/_docs/reference/CAPIM_POS_SEMANTIC.md`
- **Investigações**: `eda/pos_investigations/` (queries SQL usadas)
- **View Enhanced**: `queries/views/create_view_capim_pos_enhanced_v1.sql`

### Achados-Chave da Investigação

1. **Testes logísticos confirmados**: Transações R$1 x 2-3 em <5min são automação de parceiros
2. **Padrão dominante**: 37% das clínicas seguem "TEST_THEN_REAL"
3. **Sistema antigo impreciso**: `clinic_pos_status` não reflete uso real da infraestrutura PayFac
4. **Ativação real**: Deve considerar valor (>R$100) ou múltiplas transações (>=4)

### Board Anterior

Para comparação, ver:
- `plots/board_2026q1/` (versão sem ajustes)
- Script original: `scripts/board_2026q1_generate_all.py`

---

## ⚠️ Caveats

1. **Dados parciais**: Fev/2026 está incompleto (análise vai até Jan/2026)
2. **Conservadorismo**: Filtro <=3 txn pode remover clínicas reais de baixo engajamento
3. **Threshold R$100**: Valor escolhido empiricamente (mediana txn real), pode precisar ajuste
4. **Histórico**: Análise começa Jun/2025 (limite do CSV disponível)

---

**Última atualização**: 2026-02-06  
**Status**: ✅ Completo e validado
