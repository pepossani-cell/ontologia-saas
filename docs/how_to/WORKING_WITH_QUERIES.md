# Como organizar `queries/` (convenções do repo)

Este guia define **o papel de cada pasta em `queries/`** e como migrar uma investigação de “ad‑hoc” para “core”.

## Princípio central
- **Snowflake-first**: preferir SQL autocontido e executável no Worksheet.
- **Anti-inchaço**: não espalhar SQL temporário pelo repo.
- **Regra obrigatória (EDA)**: EDA/ad‑hoc vai somente para `eda/<dominio>/scratchpad.sql` até estabilizar.
- **Regra obrigatória (fora de EDA)**: investigações rápidas “soltas” (não associadas a uma EDA) vão para `queries/audit/scratchpad.sql`.

## Mapa de pastas (o que vai onde)

### `queries/origin/` — espelho canônico (fonte)
Use para SQLs que “espelham” tabelas fonte (ou staging/restricted) e servem como referência técnica.
- Ex.: `source_dash_*`, `dash_production_*`, `restricted_*` (conforme padrão do repo).

### `queries/views/` — DDL de views (consumo padronizado)
Use para `CREATE VIEW ...` e materializações derivadas que viram padrão de consumo.
- Regra: DDLs devem ser idempotentes/claros e ter nome `create_view_*.sql`.

### `queries/audit/` — auditoria/saúde do dado (qualidade e consistência)
Use para queries de:
- **Cobertura/completude** (fill rates, presença por janela/opt-in)
- **Sanidade** (domínios, nulos, outliers)
- **Drift temporal** (mudanças de distribuição/volume)
- **Linkage/relacionamentos** (chaves fracas, colisões N:N, match quality)
- **Reconciliações** (invariantes, soma/contagem bate, trilhas financeiras)

Inclui:
- `queries/audit/scratchpad.sql`: scratchpad **global** para exploração ad‑hoc/iterativa **fora** de uma EDA.

### `queries/studies/` — estudos analíticos (produto/negócio)
Use para estudos que buscam responder perguntas analíticas (e não “validar a saúde do dado”):
- coortes, before/after, matching, hipóteses de produto
- séries e decomposições orientadas a leitura executiva

> Regra: se a query vira **validação/guardrail**, ela deve migrar para `queries/audit/…`.

### `queries/catalog/` — catálogo/documentação operacional
Use para queries que produzem “inventários”/catálogos (ex.: listas de colunas documentadas, geração de catálogo de views).
Não use para EDA de negócio; isso é `queries/studies/`.

## Convenções práticas (5 regras simples)
1) **Comece sempre no scratchpad** (EDA/ad‑hoc):
   - Em EDA: `eda/<dominio>/scratchpad.sql`
   - Fora de EDA: `queries/audit/scratchpad.sql`
2) Se virou **reprodutível e recorrente**, migre do scratchpad para uma pasta-alvo:
   - audit (qualidade/consistência) ou studies (análise).
3) Se virou **contrato de consumo**, crie view em `queries/views/` e documente em `docs/reference/`.
4) **Não criar pastas por “sentimento”**: crie subpasta quando houver 3+ arquivos coerentes.
5) **Links em docs** sempre apontam para o caminho canônico (e devem existir).

## Fluxo recomendado (lifecycle)
Ad‑hoc → (estabiliza) → audit/studies → (vira padrão) → view + doc reference

