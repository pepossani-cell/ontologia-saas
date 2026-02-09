# Plots — TAG × Payfac × POS

Diretório centralizado de **plots finais** da EDA `tag_payfac_pos`, promovidos após validação iterativa nas pastas `notes/`.

---

## Estrutura e rastreabilidade

Cada plot nesta pasta foi:
1. **Gerado iterativamente** em `notes/<data>__<tema>/` durante investigação
2. **Validado e refinado** com feedback do usuário
3. **Promovido** para cá com **nome descritivo** (sem prefixos `imgNN__` ou `v1/v2/...`)
4. **Script correspondente** movido para `../scripts/` com nome alinhado

---

## Inventário de plots e scripts

### TAG — Miopia temporal e divisão de balcão

| Plot | Script | Query SQL | Dataset | Descrição |
|------|--------|-----------|---------|-----------|
| `tag__miopia_temporal_por_credenciadora__coortes_optin.png` | `plot_tag__miopia_temporal_por_credenciadora__coortes_optin.py` | `queries/audit/tag_payfac_pos/diagnostics__tag_optin_temporal_myopia_cohort_offset_v1.sql` | `data__tag_optin_temporal_myopia_cohort_offset_v2.csv` | Miopia temporal TAG por credenciadora em coortes de opt-in |
| `tag__divide_balcao_pos_vs_pre_optin__segmentos_payfac.png` | `plot_tag__divide_balcao_pos_vs_pre_optin__segmentos_payfac.py` | `queries/audit/tag_payfac_pos/diagnostics__divide_balcao_post_optin_vs_any__payfac_segments_v1.sql` | `data__divide_balcao_post_optin_vs_any_v1.csv` | Evidência de divisão de balcão (pós vs pré opt-in) por segmentos Payfac |

### Payfac — Retenção (coortes mensais)

| Plot | Script | Query SQL | Dataset | Descrição |
|------|--------|-----------|---------|-----------|
| `payfac__retencao_semanal__coortes_mensais.png` | `plot_payfac__retencao_semanal__coortes_mensais.py` | `queries/audit/tag_payfac_pos/diagnostics__ceo__payfac_weekly_retention_monthly_cohorts_all_history_v4.sql` | `data__ceo__payfac_weekly_retention_monthly_cohorts_all_history_v4.csv` | Heatmap de retenção semanal (W0..W34) por coortes mensais de ativação Payfac |
| `payfac__retencao_mensal__coortes_mensais.png` | `plot_payfac__retencao_mensal__coortes_mensais.py` | `queries/audit/tag_payfac_pos/diagnostics__ceo__payfac_monthly_retention_monthly_cohorts_all_history_v1.sql` | `data__ceo__payfac_monthly_retention_monthly_cohorts_all_history_v1.csv` | Heatmap de retenção mensal (M0..Mn) por coortes mensais de ativação Payfac |

### Payfac — Distribuições com TAG "outros" (coortes mensais, 4 painéis)

| Plot | Script | Query SQL | Dataset | Descrição |
|------|--------|-----------|---------|-----------|
| `payfac__distribuicoes_semanais_com_tag_outros__coortes_mensais.png` | `plot_payfac__distribuicoes_semanais_com_tag_outros__coortes_mensais.py` | `queries/audit/tag_payfac_pos/diagnostics__ceo__payfac_weekly_distributions__monthly_cohorts_tag_other_settled_v1.sql` | `data__ceo__payfac_weekly_distributions__monthly_cohorts_tag_other_settled_v1.csv` | 4 painéis: (1) volume tx/clínica, (2) valor total/clínica, (3) valor/clínica com TAG outros, (4) % desengajadas com TAG outros — granularidade semanal |
| `payfac__distribuicoes_mensais_com_tag_outros__coortes_mensais.png` | `plot_payfac__distribuicoes_mensais_com_tag_outros__coortes_mensais.py` | `queries/audit/tag_payfac_pos/diagnostics__ceo__payfac_monthly_distributions__monthly_cohorts_tag_other_settled_v1.sql` | `data__ceo__payfac_monthly_distributions__monthly_cohorts_tag_other_settled_v1.csv` | 4 painéis: (1) volume tx/clínica, (2) valor total/clínica, (3) valor/clínica com TAG outros, (4) % desengajadas com TAG outros — granularidade mensal |

### TAG — Top 2 credenciadoras (share de URs por coorte Payfac)

| Plot | Script | Query SQL | Dataset | Descrição |
|------|--------|-----------|---------|-----------|
| `tag__top2_credenciadoras__share_urs_count__geral.png` | `plot_tag__top2_credenciadoras__coortes_payfac__geral.py` | `queries/audit/tag_payfac_pos/diagnostics__ceo__tag_top2_acquirers_heatmap__payfac_activation_monthly_cohorts_v1.sql` | `data__ceo__tag_top2_acquirers_heatmap__payfac_activation_monthly_cohorts_v1.csv` | Heatmap: Top 2 credenciadoras (não-Capim) por share de URs (count) em coortes mensais Payfac |
| `tag__top2_credenciadoras__share_urs_valor__geral.png` | `plot_tag__top2_credenciadoras__coortes_payfac__geral.py` | `queries/audit/tag_payfac_pos/diagnostics__ceo__tag_top2_acquirers_heatmap__payfac_activation_monthly_cohorts_v1.sql` | `data__ceo__tag_top2_acquirers_heatmap__payfac_activation_monthly_cohorts_v1.csv` | Heatmap: Top 2 credenciadoras (não-Capim) por share de URs (valor) em coortes mensais Payfac |
| `tag__top2_credenciadoras__share_urs_count__recorrentes_vs_desengajadas.png` | `plot_tag__top2_credenciadoras__coortes_payfac__recorrentes_vs_desengajadas.py` | `queries/audit/tag_payfac_pos/diagnostics__ceo__tag_top2_acquirers_heatmap__payfac_activation_monthly_cohorts__subgroups_v1.sql` | `data__ceo__tag_top2_acquirers_heatmap__payfac_activation_monthly_cohorts__subgroups_v1.csv` | Heatmap (2 painéis): Top 2 credenciadoras (não-Capim) por share de URs (count) em (1) recorrentes com TAG outros e (2) desengajadas com TAG outros |
| `tag__top2_credenciadoras__share_urs_valor__recorrentes_vs_desengajadas.png` | `plot_tag__top2_credenciadoras__coortes_payfac__recorrentes_vs_desengajadas.py` | `queries/audit/tag_payfac_pos/diagnostics__ceo__tag_top2_acquirers_heatmap__payfac_activation_monthly_cohorts__subgroups_v1.sql` | `data__ceo__tag_top2_acquirers_heatmap__payfac_activation_monthly_cohorts__subgroups_v1.csv` | Heatmap (2 painéis): Top 2 credenciadoras (não-Capim) por share de URs (valor) em (1) recorrentes com TAG outros e (2) desengajadas com TAG outros |

---

## Reprodutibilidade

### Geração de datasets (CSVs)

Os CSVs não são versionados. Para regenerá-los:

1. **Execute a query SQL** correspondente (coluna "Query SQL" na tabela acima) no Snowflake
2. **Exporte o resultado** como CSV
3. **Salve** em `eda/tag_payfac_pos/data/<nome_do_dataset>.csv`

**Estrutura esperada:**

```
eda/tag_payfac_pos/data/
├── data__tag_optin_temporal_myopia_cohort_offset_v2.csv
├── data__divide_balcao_post_optin_vs_any_v1.csv
├── data__ceo__payfac_weekly_retention_monthly_cohorts_all_history_v4.csv
├── data__ceo__payfac_monthly_retention_monthly_cohorts_all_history_v1.csv
├── data__ceo__payfac_weekly_distributions__monthly_cohorts_tag_other_settled_v1.csv
├── data__ceo__payfac_monthly_distributions__monthly_cohorts_tag_other_settled_v1.csv
├── data__ceo__tag_top2_acquirers_heatmap__payfac_activation_monthly_cohorts_v1.csv
└── data__ceo__tag_top2_acquirers_heatmap__payfac_activation_monthly_cohorts__subgroups_v1.csv
```

### Geração de plots (PNGs)

Para **regenerar qualquer plot** (após gerar os CSVs):

```bash
# Exemplo: retenção semanal
python -m eda.tag_payfac_pos.scripts.plot_payfac__retencao_semanal__coortes_mensais
```

**Pré-requisitos**:
- Dataset CSV correspondente em `eda/tag_payfac_pos/data/`
- Dependências Python: `pandas`, `matplotlib`, `seaborn`, `numpy`

---

## Convenções de nomenclatura

- **Prefixo de domínio**: `tag__`, `payfac__`, `tag_payfac__`
- **Tema**: `retencao`, `distribuicoes`, `miopia_temporal`, `divide_balcao`, `top2_credenciadoras`
- **Granularidade/corte**: `semanal`, `mensal`, `coortes_mensais`, `segmentos_payfac`
- **Qualificadores**: `com_tag_outros`, `recorrentes_vs_desengajadas`, `pos_vs_pre_optin`
- **Métrica (se aplicável)**: `share_urs_count`, `share_urs_valor`

**Padrão geral**: `<dominio>__<tema>__<granularidade>__[qualificadores].png`

---

## Manutenção

- **Adicionar novo plot**: copiar imagem para `plots/`, script para `scripts/`, atualizar paths no script, documentar neste README
- **Deprecar plot**: mover para `plots/deprecated/` e adicionar nota no README
- **Datasets intermediários**: manter CSVs em `notes/.../images/` (rastreabilidade histórica); referenciar path no script
