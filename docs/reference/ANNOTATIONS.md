# ANNOTATIONS

Fonte: `capim_data.DASH_PRODUCTION.annotations`
Query canonica: `queries/origin/dash_production_annotations.sql`

## O que e
Anotacoes em texto livre associadas a pacientes, registradas por usuarios no SaaS.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `annotation_id`.
- **Chave primaria**: `annotation_id` (origem: `annotations.id`).
- **Relacionamentos**:
  - `clinic_id`
  - `patient_id` (associacao obrigatoria)
  - `user_id` (autor)
- **Timestamps**:
  - `created_at`, `updated_at` (proxy de edicoes)
- **Exclusao logica**: inferir por `discarded_at` (mantem historico).
- **PII**: nao tratamos `comments` como PII nesta documentacao.
- **Conteudo**: campo aberto, esperado como clinico, mas pode incluir outros temas.
- **Editabilidade**: editavel; use `updated_at` como proxy de alteracao.
- **Relacao com observations/evolutions**:
  - `annotations` parece ter **substituido** `observations` no tempo (observations tem volume ate **2025-03**; annotations seguem ativas depois disso), considerando `created_at >= 2000`.
  - possivel transicao anotacao -> evolucao (a validar).

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| COMMENTS | TEXT | YES | 2 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 3 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 4 |
| CLINIC_ID | NUMBER | YES | 5 |
| PATIENT_ID | NUMBER | YES | 6 |
| USER_ID | NUMBER | YES | 7 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 8 |

## Visao geral
- linhas: **1.531.936** (ids distintos = **1.531.936**)
- clinicas distintas: **4.489**
- janela `created_at`: **0001-01-01** -> **7201-07-07**
- janela `updated_at`: **2022-09-21** -> **2026-01-21**
- descartados (`discarded_at`): **157.588** (**10,29%**)

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| clinic_id | 0 | 0,00 |
| patient_id | 0 | 0,00 |
| user_id | 0 | 0,00 |
| comments | 0 | 0,00 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |
| discarded_at | 1.374.348 | 89,71 |

## Observacoes
- `comments` esta 100% preenchido (sem nulos e sem strings vazias).
- `created_at` tem valores impossiveis (**0001-01-01** e **7201-07-07**); tratar como sentinela/drift e evitar usar como timestamp de negocio.

## Amostra de comentarios (classificacao heuristica)
Amostra estratificada por periodo (p33/p66 de `created_at`), **5.000 anotacoes por periodo** (total **15.000**). Classificacao por palavras-chave (nao exclusiva; uma anotacao pode cair em mais de um tema).

### Total (n=15.000)
| Categoria | Contagem | Share |
|---|---:|---:|
| Clinico/procedimento | 7.318 | 48,79% |
| Agenda/comparecimento | 1.533 | 10,22% |
| Financeiro/orcamento | 990 | 6,60% |
| Contato/comunicacao | 295 | 1,97% |
| Condicao/saude | 270 | 1,80% |
| Outros (sem match) | 6.334 | 42,23% |

### Por periodo
| Periodo | n | Clinico/procedimento | Agenda/comparecimento | Financeiro/orcamento | Contato/comunicacao | Condicao/saude | Outros (sem match) |
|---|---:|---:|---:|---:|---:|---:|---:|
| inicio->p33 | 5.000 | 42,12% | 10,88% | 2,88% | 3,84% | 0,90% | 47,92% |
| p33->p66 | 5.000 | 52,40% | 10,06% | 7,48% | 1,00% | 2,20% | 39,02% |
| p66->atual | 5.000 | 51,84% | 9,72% | 9,44% | 1,06% | 2,30% | 39,74% |

Observacoes:
- as categorias sao **multi-rotulo** (nao exclusivas): uma anotacao pode contar em mais de uma categoria, entao os percentuais por categoria podem somar mais de 100%. "Outros" inclui apenas anotacoes sem nenhum match.

### Termos usados na heuristica (lista completa)
**Clinico/procedimento**: proced, trat, dente, dor, canal, restaur, obtur, extrac, cirurg, ortodont, aparelho, implant, endodont, periodont, gengiv, anestes, profilax, faceta, clareament, pino, coroa, raspagem, rx

**Agenda/comparecimento**: agend, reagend, consulta, retorno, horar, horario, horário, data, faltou, nao compareceu, não compareceu, remarcar, reagendar, confirmar

**Financeiro/orcamento**: orc, orç, pagamento, boleto, cart, parcel, cobr, inadimpl, desconto, valor, preco, preço, rs , r$

**Contato/comunicacao**: ligar, whats, whatsapp, contato, mensagem, email, telefone, telefonar, retornar contato

**Condicao/saude**: alerg, diabet, hipert, gestant, gravid, medic, remed, remédio, antibiot, doenc, doença, pressao, pressão
