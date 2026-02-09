# Board 2026-Q1 - Ativação Ajustada (V3 FINAL)

**Data**: 2026-02-06  
**Versão**: V3 (FINAL)  
**Autor**: Pedro Possani

---

## 🎯 Melhorias V3

### ✅ 1. Tamanho (N) das Coortes Explícito
- **Todos os heatmaps** agora mostram `n=XX` no eixo Y
- Títulos incluem N total das visualizações agregadas
- Facilita interpretação da representatividade dos dados

### ✅ 2. Validação de Status (NOVIDADE!)
- **Viz NOVA**: `viz_status_validation_heatmap.png`
  - Heatmap dual: absoluto + percentual
  - Cruzamento `clinic_pos_status` × faixas de transação
  - **Escancara erros**: "active" com 0 txn, "sent" com >10 txn

- **Viz NOVA**: `viz_pattern_vs_status_heatmap.png`
  - Como padrões de transação se distribuem por status
  - Identifica inconsistências semânticas

### ✅ 3. Gráficos Antigos Apagados
- ❌ Todos os arquivos V1 e V2 removidos
- ✅ Apenas V3 (versão final) mantida

---

## 📊 Visualizações FINAIS (V3)

### 🚨 Validação de Status (2 visualizações NOVAS)

| Arquivo | Descrição | Insights |
|---------|-----------|----------|
| `viz_status_validation_heatmap.png` | Status × Transações (dual heatmap) | **IDENTIFICA ERROS**: 231 clinicas "sent" com >10 txn, 85 "active" com 0 txn |
| `viz_pattern_vs_status_heatmap.png` | Padrões × Status | Como TEST_THEN_REAL se distribui pelos status |

### 📈 Métricas Principais (com N explícito)

| Arquivo | Descrição | N Explícito |
|---------|-----------|-------------|
| `viz1_tpv_monthly_v3.png` | TPV mensal | ✅ N total no título + n por mês na anotação |
| `viz2_revenue_monthly_v3.png` | Revenue mensal | ✅ N total no título + n no último mês |
| `viz3_take_rate_monthly_v3.png` | Take rate mensal | ✅ N total no título + n no último mês |

### 🔥 Heatmaps de Coorte (com N no eixo Y)

| Arquivo | Descrição | Formato N |
|---------|-----------|-----------|
| `viz4_cohort_tpv_heatmap_v3.png` | TPV médio por coorte | ✅ `2025-06 (n=XX)` em cada linha |
| `viz5_cohort_take_rate_heatmap_v3.png` | Take rate por coorte | ✅ `2025-07 (n=YY)` em cada linha |
| `viz6_cohort_retention_heatmap_v3.png` | Retenção por coorte | ✅ `2025-08 (n=ZZ)` em cada linha |

### 💡 Insights sobre Testes Logísticos

| Arquivo | Descrição | N Explícito |
|---------|-----------|-------------|
| `viz_test_insights_1_pattern_distribution_v3.png` | Distribuição de padrões | ✅ N total no título |
| `viz_test_insights_2_first_txn_distribution_v3.png` | Primeira transação (linear) | ✅ N total + breakdown por faixa |
| `viz_impact_comparison_before_after_v3.png` | Impacto comparativo | ✅ N antes/depois + N removido |

---

## 🚨 Achados Críticos - Validação de Status

### Problema 1: "active" com 0 transações

| Status | Sem txn | % |
|--------|---------|---|
| `active` | 85 clínicas | **5.3%** |

**Interpretação**: Estas clínicas estão marcadas como "active" no sistema, mas **nunca** transacionaram. Possíveis causas:
- Bug no ETL de `clinic_pos_status`
- Hardware ativado mas não usado
- Testes logísticos não capturados

### Problema 2: "sent" e "delivered" com >10 transações

| Status | >10 txn (real) | % |
|--------|----------------|---|
| `sent` | 28 clínicas | **8.9%** |
| `delivered` | 203 clínicas | **24.5%** |

**Interpretação**: Clínicas transacionando MUITO (>10 txn = uso real) mas status indica que hardware ainda não foi ativado. Isto é **semanticamente impossível**.

**Hipóteses**:
1. Status não atualizado após ativação (drift temporal)
2. Clínicas usam infraestrutura PayFac web/mobile antes de ativar POS físico
3. Erro no campo `pos_activation_transaction_at`

### Problema 3: "canceled" e "error" com transações

- 13 clínicas "canceled" têm 1-3 txn (testes antes do cancelamento?)
- 2 clínicas "error" têm transações

---

## 📐 Exemplo de Leitura dos Heatmaps

### Heatmap TPV (viz4):

```
2025-06 (n=120)  |  1000  |  2500  |  3200  |  ...
2025-07 (n=245)  |   800  |  2200  |  3500  |  ...
```

**Interpretação**:
- Coorte 2025-06 tem **120 clínicas** (M0)
- No M1, TPV médio = R$ 2.500/clínica
- Coorte 2025-07 tem **245 clínicas** (maior)
- TPV médio cresce com maturidade (M0 → M1 → M2)

### Heatmap Retenção (viz6):

```
2025-06 (n=120)  |  100%  |   85%  |   78%  |  ...
```

**Interpretação**:
- M0: 100% (todas as 120 clínicas estão "ativas" no mês de ativação)
- M1: 85% (102 clínicas ainda ativas, 18 churned)
- M2: 78% (94 clínicas ainda ativas, 26 churned acumulado)

---

## 🔧 Reprodução

```bash
cd c:\Users\pedro.possani_capim\ontologia-saas

# 1. Gerar datasets base (uma vez)
python eda/tag_payfac_pos/scripts/generate_board_v2_activation_adjusted.py

# 2. Gerar TODAS as visualizações V3
python eda/tag_payfac_pos/scripts/generate_board_v3_final.py
python eda/tag_payfac_pos/scripts/generate_insights_v3_final.py
```

**Tempo total**: ~40 segundos

---

## 📁 Arquivos Gerados (13 visualizações)

### Status e Validação (2)
- `viz_status_validation_heatmap.png` (351.8 KB)
- `viz_pattern_vs_status_heatmap.png` (246.3 KB)

### Métricas Principais (3)
- `viz1_tpv_monthly_v3.png` (165 KB)
- `viz2_revenue_monthly_v3.png` (139.4 KB)
- `viz3_take_rate_monthly_v3.png` (165 KB)

### Heatmaps de Coorte (3)
- `viz4_cohort_tpv_heatmap_v3.png` (407 KB)
- `viz5_cohort_take_rate_heatmap_v3.png` (376.1 KB)
- `viz6_cohort_retention_heatmap_v3.png` (292.5 KB)

### Insights (3)
- `viz_test_insights_1_pattern_distribution_v3.png` (196.4 KB)
- `viz_test_insights_2_first_txn_distribution_v3.png` (170.3 KB)
- `viz_impact_comparison_before_after_v3.png` (304.5 KB)

### Dados (CSVs)
- `viz_status_validation_crosstab.csv`
- `viz_pattern_vs_status_crosstab.csv`
- `viz*_with_n.csv` (todas as métricas com N)

**Total**: ~2.9 MB

---

## 🎨 Especificações Estéticas

### Paleta
- **Primary**: `#7FCDCD` (turquesa claro)
- **Danger**: `#FFB3C1` (rosa claro)
- **Success**: `#A8E6CF` (verde água)
- **Warning**: `#FFD4A3` (laranja claro)
- **Test**: `#FFB3C1` (rosa - testes)
- **Test→Real**: `#FFD4A3` (laranja - dominante)

### Layout
- **Figsize**: 14x7 (simples), 16x10 (heatmaps), 16x11 (dual panel)
- **Fontes**: Labels 12pt, Titles 14pt, Suptitles 15pt
- **Bordas**: `edgecolor='white', linewidth=0.5-1.5`
- **Grid**: `alpha=0.2, linestyle='--'`
- **Spines**: Top/right removidos

### Anotações
- **N das coortes**: Sempre no eixo Y dos heatmaps
- **N total**: No título (quando aplicável)
- **N por período**: Em anotações de barras/pontos
- **Posicionamento**: Margem proporcional (evita sobreposição)

---

## ⚠️ Ações Recomendadas

### Curto Prazo
1. **Investigar "active" com 0 txn**: Bug no ETL ou hardware não usado?
2. **Corrigir "sent/delivered" com >10 txn**: Atualizar `clinic_pos_status` ou revisar lógica
3. **Validar casos "canceled" com txn**: Timing do cancelamento vs transações

### Médio Prazo
1. **Criar alerta de drift**: Monitorar discrepâncias status vs transações
2. **Revisar ETL canônico**: `int_def_capim_pos.sql` pode ter lógica desatualizada
3. **Documentar exceções válidas**: Ex: PayFac web/mobile antes de POS físico

### Longo Prazo
1. **Single source of truth**: `CAPIM_POS_ENHANCED_V1` como referência (não `clinic_pos_status`)
2. **Dashboard de qualidade**: Monitoramento contínuo de inconsistências
3. **Deprecar `clinic_pos_status`**: Migrar para flags derivados de transações

---

## 📚 Referências

- **Semântica**: `_domain/_docs/reference/CAPIM_POS_SEMANTIC.md`
- **View Enhanced**: `queries/views/create_view_capim_pos_enhanced_v1.sql`
- **Investigações**: `eda/pos_investigations/*.sql`
- **Changelog**: `CHANGELOG_V2.md` (histórico V1→V2→V3)

---

**Versão**: V3.0 (FINAL)  
**Status**: ✅ Completo e Validado  
**Última atualização**: 2026-02-06 17:10
