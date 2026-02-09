# How-to — Investigar e documentar uma entidade (Snowflake-first)

Objetivo: maximizar **assertividade** (nao “adivinhar” semantica) e **rastreabilidade** (o que e canonicamente observavel vs inferido).

## Protocolo padrao (ordem)
1) **Leia `docs/reference/<ENTIDADE>.md` (se existir)**  
   - nao inferir sem ler, principalmente: grao, chaves, timestamps, status e escalas.
2) **Confira a query canonica em `queries/origin/`**  
   - a query canonica “espelha” a fonte.
3) **Confira `queries/views/` (se existir)**  
   - views sao “consumo padronizado”; podem substituir raw por qualidade/cobertura.
4) **Confira `queries/audit/`**  
   - validacoes, linkage, drifts e armadilhas ja mapeadas.
5) **Busca ampla no repo** (ultimo recurso)  
   - se doc/view/audit nao responderem.

## Checklist (Snowflake-first) para doc de referencia
Minimo recomendado por entidade:

### 1) Schema e grao
- **Schema** (colunas, tipos, nulabilidade), excluindo `__HEVO__`.
- **Grao**: 1 linha por qual identidade?
- **Chave primaria** (tecnica) e chaves logicas (se existirem).
- **Relacionamentos** (FKs reais ou inferidos) + cardinalidade quando relevante.

### 2) Visao geral
- `row_count`, `distinct_ids`, `distinct_clinics` (quando aplicavel).
- Janela temporal (min/max) de `created_at` e `updated_at` (e outros timestamps relevantes).
- Soft delete (`discarded_at`) quando existir: contagem e share.

### 3) Perfil por coluna
- % nulos por coluna.
- Para TEXT/BOOLEAN: dominios (top N + share).
- Para NUMERIC: min/p50/p90/max + outliers (se houver).

### 4) Drift temporal
Sempre que houver “cara de mudanca” (rollout, descontinuacao, escala, novos status):
- volume por mes (`DATE_TRUNC('month', <timestamp>)`)
- dominios por mes (primeira aparicao de valores; mudancas de mix)
- distribuicao por mes (p50/p90; mudancas de escala)

### 5) Status de populacao
Documentar sempre (mesmo que seja apenas heuristica):
- `status de populacao (heuristica, base <TIMESTAMP>): ativa/provavel descontinuada (max=YYYY-MM-DD)`
- Ver runbook: [`docs/how_to/POPULATION_STATUS.md`](POPULATION_STATUS.md)

### 6) Semantica (negocio ↔ tecnico)
Depois da parte quantitativa, **pergunte** ao dono do dominio para fechar:
- O que e a entidade? (em linguagem de usuario)
- Qual e o grao “de negocio” (regras e invariantes)?
- Quais campos sao obrigatorios “por regra”, mesmo se a UI nao exigir?
- O que significa cada `status`?
- Escalas (centavos vs reais; 0–1 vs 0–100; datas sentinela).
- Quais campos sao PII/sensiveis?

## Rotulagem de certeza (recomendado)
Para reduzir ambiguidades, use termos consistentes nos docs:
- **Confirmado (negocio)**: confirmado pelo time/dono.
- **Observado (dados)**: comprovado por query (distribuicoes, contagens).
- **Inferido**: regra inferida por evidencia indireta (marcar como tal).
- **Hipotese**: explicacao plausivel sem evidencia suficiente.

## Higiene do repo (anti-inchaco)
- Para exploracao ad-hoc:
  - **Em EDA**: use **apenas** `eda/<dominio>/scratchpad.sql`.
  - **Fora de EDA**: use `queries/audit/scratchpad.sql` (scratchpad global).
- Se uma investigacao virar core: migre para `queries/audit/<dominio>/...` ou `docs/reference/...`.
- **Antes de commitar**: reverta mudancas em scratchpads (global ou de EDA) — são transitórios.

## Regra obrigatoria para agentes (anti-inchaco)
**Sempre** que for investigar/EDA:
- **Escreva queries apenas no scratchpad correto**:
  - Em EDA: `eda/<dominio>/scratchpad.sql`
  - Fora de EDA: `queries/audit/scratchpad.sql`
- **Nao crie** novos `.sql` temporarios (ex.: `investigate_*.sql`, `temp_*.sql`, `scratchpad_2.sql`).
- **Somente migre** do scratchpad para `queries/audit/<dominio>/...` quando a investigacao estiver madura e virar “core”.
