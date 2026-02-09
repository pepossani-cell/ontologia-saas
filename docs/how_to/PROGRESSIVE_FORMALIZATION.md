# How-to — Formalização progressiva (tateante → calibração → estável)

Este guia define **como “ossificar” contexto valioso** sem matar correções de rota.

## Princípio

- **Exploração boa é iterativa**: corrigir premissas faz parte.
- O que deve estabilizar não é o “caminho investigativo”, e sim:
  - **invariantes verificáveis**
  - **contratos de saída** (grão, chaves, classes/eixos)
  - **decisões de semântica** (quando a interpretação muda)

## Estados do trabalho

### A) Tateante (transitório)
- Onde: `eda/<estudo>/scratchpad.sql` + notas leves em `eda/<estudo>/README.md`.
- Meta: derrubar hipóteses erradas rápido.

### B) Calibração (semântica e invariantes)
- Onde:
  - Microtests: `queries/audit/<dominio>/...`
  - Semântica de entidade: `docs/reference/<ENTIDADE>.md`
- Meta: transformar achados em afirmações estáveis e rastreáveis.

### C) Estável/Consumo
- Onde:
  - `queries/studies/<estudo>/...` (BI-safe; reexecutável)
  - `eda/<estudo>/DECISION_TREE.md` e `eda/<estudo>/*CONTRATO*.md`
- Meta: produzir “produto analítico” (classes, KPIs, drilldowns) sem ambiguidade.

## Critérios objetivos de promoção (anti-inchaço)

Promova um bloco do scratchpad quando:
- **Vai ser reutilizado** (reexecutado por você/outros)  
  → vira `queries/audit/<dominio>/...` (se for validação/guardrail) **ou** `queries/studies/<estudo>/...` (se for análise).

- **Virou argumento/afirmação estável** no estudo  
  → crie microtest (se for invariante) e registre a semântica onde ela deve morar:
  - entidade: `docs/reference/<ENTIDADE>.md`
  - estudo: `eda/<estudo>/...` (decision tree/contrato/README)

Não promova quando:
- é variação temporária de filtro/segmentação (“só para ver”)
- é tentativa intermediária sem valor reexecutável

## O que “congelar” (e onde)

- **Invariante verificável**  
  - Onde: `queries/audit/<dominio>/...`  
  - Ex.: “`settlement_date` só é confiável sob condição X”.

- **Semântica de entidade (grão, chaves, timestamps, armadilhas)**  
  - Onde: `docs/reference/<ENTIDADE>.md`

- **Contrato do estudo (output e interpretação)**
  - Onde: `eda/<estudo>/*CONTRATO*.md` + `DECISION_TREE.md`

- **Mudança de interpretação (decisão)**
  - Onde: ADR (`docs/adr/`) quando a decisão for estrutural e reutilizável.

## Evitando drift entre docs e queries

- **Um fato deve ter uma “casa”** (fonte de verdade por tipo):
  - semântica de entidade → `docs/reference/`
  - regras/classes do estudo → `eda/<estudo>/`
  - validações/microtests → `queries/audit/`
  - produto analítico → `queries/studies/`
- Use links canônicos nos READMEs do estudo apontando para as queries promovidas.

