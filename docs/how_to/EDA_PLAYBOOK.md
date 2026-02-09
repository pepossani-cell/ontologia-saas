# How-to — EDA/estudos (playbook enxuto, Snowflake-first)

Este guia existe para **reduzir retrabalho** e evitar “ossificar premissas erradas” durante explorações iterativas.

## Quando usar

Use quando você estiver:
- começando uma **EDA/estudo** (ex.: `eda/<dominio>/...`)
- iterando hipóteses com dados (Snowflake-first)
- montando classes/buckets/eixos e percebendo ambiguidades

> Para “investigar uma entidade” (grão/chaves/drift), use também `docs/how_to/INVESTIGATE_ENTITY.md`.

## Onde cada coisa mora (artefatos)

- **Tateante (rápido, transitório, iterativo)**
  - Queries (EDA): `eda/<estudo>/scratchpad.sql`
  - Queries (fora de EDA / global): `queries/audit/scratchpad.sql`
  - Registro leve de incertezas do estudo: `eda/<estudo>/README.md` (seção “Incertezas / Perguntas abertas”)

- **Calibração (estabilizando semântica / invariantes)**
  - Microtests: `queries/audit/<dominio>/...` (sanidade, invariantes, drift, linkage)
  - Semântica de entidade: `docs/reference/<ENTIDADE>.md` (definição, grão, armadilhas, drifts)

- **Estável (consumo repetível)**
  - Queries de estudo: `queries/studies/<estudo>/...` (BI-safe, reexecutável)
  - Contrato e critérios: `eda/<estudo>/DECISION_TREE.md` e `eda/<estudo>/*CONTRATO*.md`

> Para convenções de pastas em `queries/`, leia `docs/how_to/WORKING_WITH_QUERIES.md`.

## Ritual mínimo (sem burocracia)

1) **Defina o universo** (população) e o **período/âncora** antes de “distribuições bonitas”.  
2) Defina **eixos e classes provisórias** (o objetivo é descobrir onde quebra).  
3) Explicite onde cada sinal é **histórico** vs **snapshot/capacidade** (evita âncoras erradas).  
4) Execute em Snowflake (Snowflake-first) e só então sintetize.

## Regra de incerteza (obrigatória para agentes)

Se surgir ambiguidade que pode mudar **qualquer** um dos itens abaixo, **pare** e faça perguntas (1–3) antes de avançar:
- população/universo (quem entra/sai)
- âncora temporal (mês/janela; “mês parcial”)
- definição de “no mês”, “ever”, “ativo”
- classes/buckets/eixos (inclui/exclui subgrupos)
- semântica de status/timestamps (ex.: `created_at` como evento vs cadastro)

**Anti-pattern**: assumir e seguir “para ver no que dá” quando isso muda contagens/interpretação.

## Registro leve de incertezas (sem inchar)

Durante a fase tateante:
- Liste no `eda/<estudo>/README.md` (curto): **o que não sabemos ainda** + impacto provável (“se for falso, muda X/Y”).
- Só promova para artefato “core” quando a incerteza virar:
  - **invariante verificável** (microtest) e/ou
  - **mudança de semântica/contrato** (doc reference + decisão/ADR).

## Artefatos gerados (CSVs/PNGs) — evitar inchaço local

- **Default**: trate CSV/PNG como **artefato gerável** (transitório).
- Se precisar salvar um CSV “só para inspecionar”, prefira a pasta temporária do sistema:
  - `python -m src.cli.run_scratchpad_block --scratchpad eda/<estudo>/scratchpad.sql --block <BLOCO> --out-csv "@temp"`
- Para scripts em `eda/<estudo>/scripts/` que geram PNG/CSV, prefira `--out-dir "@temp"` e só escreva no repo quando for “publicar”.
- Só mantenha artefatos dentro de `eda/<estudo>/outputs/` quando houver motivo explícito (ex.: publicação/referência externa).

