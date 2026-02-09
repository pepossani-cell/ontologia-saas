# Audit — TAG × Payfac × POS (Capininha)

Esta pasta contém queries de auditoria, sanidade e **microtests de semântica** para o monitoramento de "divide balcão" e análise do pipeline DLT TAG.

---

## Convenção de nomenclatura

```
<categoria>__<descrição>_v<versão>.sql
```

| Categoria | Uso |
|---|---|
| `healthcheck` | Monitoramento, sanidade básica do pipeline |
| `grain` | Validação de grão e unicidade |
| `semantics` | Definições e semântica de campos |
| `diagnostics` | Métricas de qualidade (Jaccard, missing, etc.) |
| `reference` | Mapeamentos e dicionários |
| `fingerprint` | Lógica de identificação de entidades |

---

## Healthcheck (Pipeline)

- `healthcheck__dlt_pipeline_v1.sql`
  - Catálogo de tabelas DLT_DATA.TAG, identificação de `_DLT_LOAD_ID`, e healthcheck de falhas operacionais.

## Grain (Grão e Identidade)

- `grain__agenda_unique_id_v1.sql`
  - Validação do grão de RECEIVABLES_AGENDA e estabilidade do `unique_id` entre loads.
- `grain__key_vs_unique_id_temporal_v1.sql`
  - Diagnóstico de `key` vs `unique_id` e comportamento temporal. Mostra que `unique_id → key` é estável (~0% multi-mapping) enquanto `key → unique_id` "drifta" (~20%).

## Semantics (Semântica)

- `semantics__temporal_axes_v1.sql`
  - Validação empírica dos eixos temporais (`due_date`, `expected_settlement_date`, `settlement_date`) via DLT. Evidência de antecipação.
- `semantics__obligation_type_v1.sql`
  - Definição empírica de `Free` vs `Committed` baseada em `committed_amount` e `uncommitted_amount`.

## Diagnostics (Qualidade)

- `diagnostics__load_jaccard_payfac_v1.sql`
  - Métrica Jaccard de sobreposição entre loads consecutivos (recorte Payfac). Mede estabilidade vs mudança de escopo.
- `diagnostics__buckets_missing_by_load_v1.sql`
  - Buckets "missing_in_latest" e "some_e_volta" por load, para `clinic_id` e `unique_id`.
- `diagnostics__payfac_coverage_by_load_v1.sql`
  - Cobertura Payfac por load (total vs Payfac). Mostra evolução do escopo do pipeline.
- `diagnostics__divide_balcao_strong_signal_settlements_v1.sql`
  - Sinal forte de “divide balcão” via TAG usando liquidações **não rejeitadas** (latest; recorte Payfac).
- `diagnostics__tag_optin_temporal_myopia_cohort_offset_v1.sql`
  - Diagnóstico de **miopia temporal assimétrica**: alinha clínicas pelo **mês do 1º opt-in** e mede a composição de liquidações em \(M\pm X\) por grupo de `debtor` (Capim vs Stone/PagarMe vs Outros).

## Reference (Mapeamentos)

- `reference__debtor_mapping_v1.sql`
  - Mapeamento de debtors (CNPJs) em todos os loads. Cobertura do dicionário interno.
- `reference__debtor_concentration_payfac_v1.sql`
  - Concentração de debtors no latest load (recorte Payfac). Top 4 = ~87%.
- `reference__debtor_concentration_payfac_non_capim_v1.sql`
  - Concentração/ranking de debtors **não‑Capim** no latest load (recorte Payfac) para “concorrentes observáveis”.

## Fingerprint (Identificação)

- `fingerprint__obligation_structural_v1.sql`
  - Fingerprint estrutural de obrigações (`clinic_id | scheme | debtor | type | due_date`) e padrão de substituição de `unique_id`.

---

## Legado (Microtests e Sanity Checks)

- `01__tag_total_grid_amount_zero_microtest_v1.sql`
  - Prova que `status='total'` com `amount=0` é um padrão de "grid" (agenda vazia/placeholder).
- `02__tag_settlement_date_depuration_v1.sql`
  - Valida que `settlement_date` só é confiável quando `status='settled'`.
- `window__divide_balcao__wide_summary__v1__sanity_checks.sql`
  - Validação rápida das flags e janelas (7/15/30d) do dataset wide.

---

## Referência

Documentação consolidada: `eda/tag_payfac_pos/notes/2026-01-29__DLT_TAG__consolidado.md`
