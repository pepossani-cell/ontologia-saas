# How-to — índice (roteamento rápido para agentes)

Este diretório reúne guias operacionais do repo. A regra é simples: **não leia tudo** — use o roteamento abaixo conforme a intenção.

## Roteamento por intenção (qual arquivo ler)

- **Quero começar uma EDA/estudo e evitar premissas erradas**  
  Leia: `docs/how_to/EDA_PLAYBOOK.md`

- **Tenho uma incerteza/ambiguidade que pode mudar semântica/população/âncora/classes**  
  Leia: `docs/how_to/EDA_PLAYBOOK.md` (seção “Regra de incerteza”)  
  Ação: **pare e faça perguntas** (1–3) antes de avançar.

- **Quero transformar achado em algo estável sem inchar o repo**  
  Leia: `docs/how_to/PROGRESSIVE_FORMALIZATION.md`

- **Quero investigar/documentar uma entidade (sem “adivinhar” semântica)**  
  Leia: `docs/how_to/INVESTIGATE_ENTITY.md`

- **Quero entender onde cada query deve morar (`scratchpad` vs audit vs studies vs views)**  
  Leia: `docs/how_to/WORKING_WITH_QUERIES.md`

- **Quero detectar/registrar drift (volume, domínio, preenchimento, relacionamento, semântica)**  
  Leia: `docs/how_to/DETECT_DRIFT.md`

- **Quero escrever/atualizar contrato (grão/chaves/campos/limitações) e decisões de semântica**  
  Leia: `docs/how_to/CONTRACTS_AND_DECISIONS.md`

## Regra de ouro (anti-inchaço)

- EDA/ad-hoc fica **somente** no scratchpad da EDA: `eda/<dominio>/scratchpad.sql`.
- O scratchpad global `queries/audit/scratchpad.sql` é reservado para investigações rápidas **fora** de uma EDA.
- Quando estabilizar e virar “core”, promova para `queries/audit/<dominio>/...` e/ou `queries/studies/<estudo>/...` e/ou `docs/reference/...`.

