# How-to — Contratos e decisões (semântica, classes, outputs)

Use este guia quando você precisar **estabilizar interfaces** (o que um output “significa”) sem travar a exploração.

## O que é “contrato” neste repo (pragmático)

Contrato é a especificação mínima para alguém reexecutar/consumir um output sem “adivinhar”:
- **grão** (1 linha por quê?)
- **chaves**
- **universo/população**
- **período/âncora** (inclui mês parcial quando aplicável)
- **classes/eixos** (definições)
- **limitações/miopias** (o que o dado não enxerga)

### Onde registrar contratos

- Para estudos: `eda/<estudo>/WIDE_SUMMARY__CONTRATO.md` (ou arquivo equivalente com “CONTRATO” no nome).
- Para entidades: `docs/reference/<ENTIDADE>.md` (semântica + armadilhas).

## Decisões (quando registrar e onde)

Registre decisão quando houver mudança que altera interpretação ou comparabilidade histórica, por exemplo:
- redefinir classe/bucket/eixo (“TAG só fora”, “ever”, “no mês”, etc.)
- trocar fonte/sinal de um eixo (ex.: substituir proxy operacional)
- mudar regra de timestamp/âncora (evento vs cadastro/snapshot)

### Onde registrar decisões

- Se for estrutural e reutilizável (impacta mais de um estudo/domínio): crie/atualize um ADR em `docs/adr/`.
- Se for local ao estudo (impacto restrito): registre no `eda/<estudo>/README.md` (curto, com links para evidências/queries).

## Regras rápidas para agentes (evitar “drift semântico”)

- Se for alterar semântica/definição: **releia** o contrato do estudo e o `docs/reference` das entidades tocadas.
- Se for ambíguo (pode mudar população/âncora/classes): **pare e pergunte** antes de codar.

