# Queries para Metabase — TAG × Payfac × POS (Capininha)

Esta pasta contém queries **BI‑safe** (sem `CAPIM_DATA_DEV.POSSANI_SANDBOX`) para copiar/colar no Metabase.

## Arquivos (Estudos / Agregados)

### 1. Cobertura básica
- `01__clinic_capininha_activity_tag_coverage_gap_v1.sql`
  - Dataset “1 linha por clínica”, com âncoras Payfac e flags rolling 7/15/30d.
- `02__summary_capininha_tag_coverage_gap_v1.sql`
  - Resumo executivo com contagens (ativos 7/15/30d e gaps vs TAG).

### 2. Mês corrente (Mês âncora) — Mapa de Classes e Freshness
- `03__tag_only_outside_freshness_anchor_month_v1.sql`
  - Caracterização de "TAG só fora" usando dois eixos: **realizado** (`settled`) vs **agenda** (`due_date`).
  - Classifica subgrupos: futuro (<0m), recente (0-3m), distante (13m+), sem data (nunca liquidou).
- `04__tag_buckets_class_map_anchor_month_v1.sql` **(CORE)**
  - O dataset principal para o painel de "Divide Balcão".
  - Mapa de classes: TAG no mês (realizado/agenda) vs TAG só fora vs TAG ausente.
  - Enriquecido com:
    - Sinais SaaS: cadastro POS (snapshot), operacional (agenda/pacientes), transacional (FinReg).
    - Safras: criação da clínica, 1ª assinatura, 1º POS order, 1º Payfac processed.
    - Status assinatura: `current`, `ex`, `never`.
- `05__tag_buckets_drilldown_anchor_month_v1.sql`
  - Drilldown detalhado (top N por bucket) para exploração qualitativa.
- `06__tag_only_outside_counts_anchor_month_v1.sql`
  - KPI simples de funil para quantificar o gap "Payfac ativo vs TAG".

## Notas
- Se você quiser parametrizar “as-of date” no Metabase, substitua `CURRENT_DATE()` por um filtro/variável.
- Para Payfac, aplicamos dedupe por `payfac_transaction_id` (regra do doc `PAYFAC_TRANSACTIONS`).
- Para TAG, não expomos campos sensíveis (ex.: `bank_account`, `doc_recipient`).
