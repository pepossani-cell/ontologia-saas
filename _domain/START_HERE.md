# SAAS Domain — Ontologia Semântica

> **Domain ID**: SAAS
> **Status**: Active
> **Last Updated**: 2026-02-01
> **Complemento**: Para guia operacional (execução de queries), veja [`docs/START_HERE.md`](../docs/START_HERE.md)

## O que é este domínio?

O domínio SAAS gerencia os aspectos operacionais do Capim Clinic OS:
- **Clínicas**: Cadastro, credenciamento, configurações
- **Pacientes**: CRM, histórico, documentos
- **Agendamentos**: Time slots, disponibilidades, marcadores
- **Orçamentos**: Budgets, procedimentos, checkouts
- **Financeiro**: Registros, operações, transações

---

## Estrutura

```
_domain/
├── START_HERE.md                    # Este arquivo (ponto de entrada)
├── _governance/                     # Regras e constituição
│   └── MEMORY_ARCHITECTURE_CONSTITUTION.md
├── _docs/                           # Documentação semântica
│   ├── ENTITY_INDEX.yaml            # Índice estruturado de entidades
│   ├── ENTITY_GRAPH.yaml            # Grafo de relacionamentos
│   └── reference/                   # Fichas semânticas por entidade
│       ├── BUDGETS_SEMANTIC.md      # Ficha semântica (curada)
│       └── ...
├── _queries/                        # Queries isoladas
│   └── refactor_scratchpad.sql
└── _utils/                          # Scripts de utilidade
    ├── sf_connection_refactor.py
    └── validate_entity.py
```

---

## Tipos de Documentação

| Tipo | Localização | Propósito |
|------|-------------|-----------|
| **Data Dictionary** | `docs/reference/BUDGETS.md` | Profiling completo, schema bruto, estatísticas |
| **Ficha Semântica** | `_domain/_docs/reference/BUDGETS_SEMANTIC.md` | Contexto de negócio, armadilhas, dependências |

> As fichas semânticas referenciam o Data Dictionary via `full_reference`.

---

## Navegação Rápida

| Recurso | Caminho |
|---------|---------|
| Índice de Entidades | `_docs/ENTITY_INDEX.yaml` |
| Grafo de Relacionamentos | `_docs/ENTITY_GRAPH.yaml` |
| Constituição de Memória | `_governance/MEMORY_ARCHITECTURE_CONSTITUTION.md` |
| Data Dictionary (completo) | `../docs/reference/` |

---

## Como Usar

### Para Agentes de IA
1. Ler `ENTITY_INDEX.yaml` para descoberta de entidades
2. Usar `ENTITY_GRAPH.yaml` para entender relacionamentos
3. Consultar `reference/*_SEMANTIC.md` para contexto de negócio
4. Se precisar de detalhes técnicos, consultar `docs/reference/*.md`

### Para Humanos
1. Começar por este arquivo
2. Consultar a entidade específica em `_docs/reference/`
3. Para profiling detalhado, ver `docs/reference/`

---

## Status

- [x] Fase 1: Estrutura criada
- [x] Fase 2: Documentação semântica (35 entidades)
- [x] Fase 3: Índice e Grafo
- [x] Fase 4: Renomeação para `_domain/` e `*_SEMANTIC.md`
