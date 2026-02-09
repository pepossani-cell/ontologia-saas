# EVOLUTIONS

Fonte: `capim_data.DASH_PRODUCTION.evolutions`
Query canonica: `queries/origin/dash_production_evolutions.sql`

## O que e
Evolucoes clinicas em texto livre associadas a pacientes, registradas por usuarios no SaaS.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `evolution_id`.
- **Chave primaria**: `evolution_id` (origem: `evolutions.id`).
- **Relacionamentos**:
  - `clinic_id`
  - `patient_id`
  - `user_id`
- **Timestamps**:
  - `created_at`, `updated_at`
- **Exclusao logica**: inferir por `discarded_at` (mantem historico).
- **PII**: nao tratamos `content` como PII nesta documentacao.
- **Conteudo**: campo aberto, esperado como clinico, mas pode incluir outros temas.
- **Editabilidade**: em investigacao.
- **Relacao com annotations/observations**: em investigacao (possivel transicao de anotacao -> evolucao).

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| CLINIC_ID | NUMBER | YES | 2 |
| PATIENT_ID | NUMBER | YES | 3 |
| USER_ID | NUMBER | YES | 4 |
| CONTENT | TEXT | YES | 5 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 6 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 7 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 8 |

## Visao geral
- linhas: **62.400** (ids distintos = **62.400**)
- clinicas distintas: **1.763**
- janela `created_at`: **2025-06-23** -> **2026-01-21**
- janela `updated_at`: **2025-06-23** -> **2026-01-21**
- descartados (`discarded_at`): **542** (**0,87%**)

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| clinic_id | 0 | 0,00 |
| patient_id | 0 | 0,00 |
| user_id | 0 | 0,00 |
| content | 0 | 0,00 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |
| discarded_at | 61.858 | 99,13 |

## Observacoes
- `content` esta 100% preenchido (sem nulos e sem strings vazias).

## Amostra de conteudo (classificacao heuristica)
Amostra estratificada por periodo (p33/p66 de `created_at`), **5.000 evolucoes por periodo** (total **15.000**). Classificacao por palavras-chave (nao exclusiva; uma evolucao pode cair em mais de um tema).

### Total (n=15.000)
| Categoria | Contagem | Share |
|---|---:|---:|
| Clinico/procedimento | 9.780 | 65,20% |
| Agenda/comparecimento | 2.170 | 14,47% |
| Financeiro/orcamento | 666 | 4,44% |
| Contato/comunicacao | 172 | 1,15% |
| Condicao/saude | 637 | 4,25% |
| Outros (sem match) | 4.377 | 29,18% |

### Por periodo
| Periodo | n | Clinico/procedimento | Agenda/comparecimento | Financeiro/orcamento | Contato/comunicacao | Condicao/saude | Outros (sem match) |
|---|---:|---:|---:|---:|---:|---:|---:|
| inicio->p33 | 5.000 | 68,74% | 14,52% | 3,82% | 1,22% | 4,36% | 26,22% |
| p33->p66 | 5.000 | 64,08% | 15,80% | 4,64% | 1,10% | 4,40% | 29,98% |
| p66->atual | 5.000 | 62,78% | 13,08% | 4,86% | 1,12% | 3,98% | 31,34% |

Observacoes:
- as categorias sao **multi-rotulo** (nao exclusivas): uma evolucao pode contar em mais de uma categoria, entao os percentuais por categoria podem somar mais de 100%. "Outros" inclui apenas evolucoes sem nenhum match.

### Termos usados na heuristica (lista completa)
**Clinico/procedimento**: proced, trat, dente, dor, canal, restaur, obtur, extrac, cirurg, ortodont, aparelho, implant, endodont, periodont, gengiv, anestes, profilax, faceta, clareament, pino, coroa, raspagem, rx

**Agenda/comparecimento**: agend, reagend, consulta, retorno, horar, horario, horário, data, faltou, nao compareceu, não compareceu, remarcar, reagendar, confirmar

**Financeiro/orcamento**: orc, orç, pagamento, boleto, cart, parcel, cobr, inadimpl, desconto, valor, preco, preço, rs , r$

**Contato/comunicacao**: ligar, whats, whatsapp, contato, mensagem, email, telefone, telefonar, retornar contato

**Condicao/saude**: alerg, diabet, hipert, gestant, gravid, medic, remed, remédio, antibiot, doenc, doença, pressao, pressão
