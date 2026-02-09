# Changelog V2 - Refatoração Visual

**Data**: 2026-02-06  
**Solicitação**: Refazer todos os gráficos com melhorias estéticas e técnicas

---

## 🎨 Mudanças Implementadas

### 1. Paleta de Cores Mais Leve

**Antes (V1)**:
- Cores saturadas padrão matplotlib/seaborn
- `#3498db` (azul forte), `#e74c3c` (vermelho forte), `#27ae60` (verde escuro)

**Depois (V2)**:
- Paleta pastel personalizada
- `#7FCDCD` (turquesa claro), `#FFB3C1` (rosa claro), `#A8E6CF` (verde água)
- `#FFD4A3` (laranja claro), `#B4E7CE` (menta), `#D4D4D4` (cinza claro)

**Benefícios**:
- Mais suave para os olhos
- Melhor para impressão
- Aspecto mais premium/moderno

---

### 2. Eixos Lineares (Não Logarítmicos)

**Antes (V1)**:
- `viz_test_insights_3_first_txn_distribution.png` usava `ax.set_xscale('log')`
- Bins: `[0.1, 1, 10, 100, 500, 1000, 5000, 10000, 50000]` (escalas variáveis)

**Depois (V2)**:
- Eixo X linear: `bins = np.arange(0, 1000, 10)` (bins uniformes de R$10)
- Foco na região de interesse: `ax.set_xlim(0, 500)`

**Benefícios**:
- Mais intuitivo para stakeholders não-técnicos
- Facilita comparação direta de valores
- Evita distorção visual da escala log

---

### 3. Eliminação de Sobreposição de Elementos

#### **Problema V1**: Anotações sobrepunham gráficos

**Exemplo 1** - Distribuição de Padrões (barras horizontais):
```python
# V1: Texto posicionado imediatamente após barra
ax.text(val + 20, i, f'{int(val):,} ({pct:.1f}%)', ...)

# V2: Margem proporcional + xlim expandido
ax.text(val + df_plot['N_CLINICS'].max()*0.02, i, ...)
ax.set_xlim(0, df_plot['N_CLINICS'].max() * 1.15)  # +15% margem
```

**Exemplo 2** - Primeira Transação (estatísticas):
```python
# V1: Caixa de texto no canto superior esquerdo (sobrepunha histograma)
ax.text(0.02, 0.98, textstr, transform=ax.transAxes, ...)

# V2: Canto superior direito + alinhamento ajustado
ax.text(0.98, 0.97, textstr, transform=ax.transAxes,
        verticalalignment='top', horizontalalignment='right', ...)
```

**Exemplo 3** - Impacto Comparativo (dual panel):
```python
# V1: Painéis muito próximos, anotações colidiam
fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(14, 10))

# V2: Figura maior, espaçamento generoso
fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(16, 11))
plt.tight_layout(rect=[0, 0.05, 1, 0.98])  # Mais margem
```

---

### 4. Reprodução de Todos os Heatmaps

**Board Original** (`board_2026q1/`):
- `viz4_cohort_tpv_heatmap.png`
- `viz5_cohort_take_rate_heatmap.png`
- `viz6_cohort_retention_heatmap.png`

**Board Ajustado V2** (`board_2026q1_activation_adjusted/`):
- ✅ `viz4_cohort_tpv_heatmap_adjusted_v2.png` (TPV médio por clínica)
- ✅ `viz5_cohort_take_rate_heatmap_adjusted_v2.png` (Take rate por coorte)
- ✅ `viz6_cohort_retention_heatmap_adjusted_v2.png` (Retenção por coorte)

**Mudanças**:
- Paleta suave: `YlGnBu` (amarelo-verde-azul) e `RdYlGn` (vermelho-amarelo-verde)
- `linewidths=0.5, linecolor='white'` para separação visual
- Títulos mais descritivos
- Fontes maiores (12pt labels, 14pt titles)

---

### 5. Elementos Visuais Refinados

#### **Barras com Borda Branca**
```python
# V2
bars = ax.bar(..., edgecolor='white', linewidth=0.5)
```
**Benefício**: Separação visual entre barras adjacentes

#### **Markers com Borda Branca**
```python
# V2
ax.plot(..., markeredgecolor='white', markeredgewidth=1.5)
```
**Benefício**: Destaque dos pontos sobre linhas

#### **Spines Removidos**
```python
# V2
ax.spines['top'].set_visible(False)
ax.spines['right'].set_visible(False)
```
**Benefício**: Visual mais limpo, foco nos dados

#### **Grid Suavizado**
```python
# V2
ax.grid(axis='y', alpha=0.2, linestyle='--', color='gray')
```
**Benefício**: Grade sutil que não compete com dados

---

## 📊 Arquivos Gerados (V2)

### Board Principal
1. `viz1_tpv_monthly_adjusted_v2.png` (158.5 KB)
2. `viz2_revenue_monthly_adjusted_v2.png` (135 KB) - **NOVO**
3. `viz3_take_rate_monthly_adjusted_v2.png` (160.7 KB) - **NOVO**
4. `viz4_cohort_tpv_heatmap_adjusted_v2.png` (380.8 KB)
5. `viz5_cohort_take_rate_heatmap_adjusted_v2.png` (352.3 KB)
6. `viz6_cohort_retention_heatmap_adjusted_v2.png` (264.8 KB)
7. `viz8_active_clinics_comparison_v2.png` (140.4 KB)

### Insights
8. `viz_test_insights_1_pattern_distribution_v2.png` (186 KB)
9. `viz_test_insights_2_volume_engagement_v2.png` (274.8 KB)
10. `viz_test_insights_3_first_txn_distribution_v2.png` (162.1 KB)
11. `viz_impact_comparison_before_after_v2.png` (303.5 KB)

**Total**: 11 visualizações V2 (2.5 MB)

---

## 🔧 Scripts Criados

### Scripts Consolidados (V2)
- **`generate_board_v2_complete.py`**: Gera todas as 7 visualizações do board em um script
- **`generate_insights_v2_complete.py`**: Gera todas as 4 visualizações de insights em um script

**Vantagens**:
- Execução mais rápida (carrega dados uma vez)
- Código DRY (paleta e configurações centralizadas)
- Manutenção simplificada

### Scripts Modulares (V1 - mantidos)
- `generate_board_v2_activation_adjusted.py` (datasets base)
- `generate_logistics_test_insights_viz.py`
- `generate_board_v2_metrics.py`
- `generate_board_v2_cohorts.py`
- `generate_impact_comparison_viz.py`

---

## 📐 Especificações Técnicas

### Figsize Padrão
- **Barras/Linhas simples**: 14x7 ou 14x8
- **Dual panel horizontal**: 18x8
- **Dual panel vertical**: 16x11
- **Heatmaps**: 16x9

### Fontes
- **Labels**: 12pt, bold, color='#555'
- **Titles**: 14pt, bold, color='#333'
- **Suptitles**: 15pt, bold
- **Anotações**: 10-11pt

### Margens
- `tight_layout(rect=[0, 0.05, 1, 0.98])` para dual panels
- `tight_layout(rect=[0, 0.08, 1, 1])` para figuras simples
- `tight_layout(rect=[0, 0.06, 1, 1])` para heatmaps

### Paleta Personalizada
```python
COLORS_LIGHT = {
    'primary': '#7FCDCD',     # Azul turquesa claro
    'secondary': '#FFB6A3',   # Coral claro
    'accent': '#B4E7CE',      # Verde menta
    'warning': '#FFD4A3',     # Laranja claro
    'danger': '#FFB3C1',      # Rosa claro
    'neutral': '#D4D4D4',     # Cinza claro
    'success': '#A8E6CF',     # Verde água
}
```

---

## ✅ Checklist de Qualidade

- [x] Paleta suave (pastéis personalizados)
- [x] Eixos lineares (sem log scale)
- [x] Todos os 3 heatmaps reproduzidos
- [x] Sem sobreposição de elementos
- [x] Margens adequadas em todas as figuras
- [x] Bordas brancas em barras/markers
- [x] Grid suavizado (alpha=0.2)
- [x] Spines superiores/direitos removidos
- [x] Fontes consistentes (12pt labels, 14pt titles)
- [x] Footers atualizados
- [x] README documentado
- [x] Scripts consolidados criados

---

## 🎯 Próximos Passos (Opcionais)

1. **Exportar para PDF**: Criar versão multi-página para apresentação
2. **Dashboard interativo**: Streamlit/Plotly para exploração dinâmica
3. **Animação temporal**: GIF mostrando evolução mês a mês
4. **Comparação lado-a-lado**: V1 vs V2 em mesma figura para documentação

---

**Versão**: V2.0  
**Status**: ✅ Completo  
**Aprovado**: 2026-02-06
