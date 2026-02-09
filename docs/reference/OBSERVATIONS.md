# OBSERVATIONS

Fonte: `capim_data.DASH_PRODUCTION.observations`
Query canonica: `queries/origin/source_dash_observations.sql`

## O que e
Campo aberto de notas para pacientes (observacoes clinicas, administrativas e historicas), preenchido por usuarios no SaaS.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `observation_id`.
- **Chave primaria**: `observation_id` (origem: `observations.id`).
- **Relacionamentos**:
  - `clinic_id` (clinica)
  - `patient_id` (paciente; associacao obrigatoria)
  - `user_id` (usuario que escreveu a observacao no SaaS; obrigatorio)
- **Timestamps**:
  - Os campos de data/hora sao convertidos para fuso -03 na query canonica.
- **Exclusao logica**: inferir por `discarded_at` (mantem historico).
- **PII**: nao tratamos `comments` como PII nesta documentacao.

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
- linhas: **338.072** (ids distintos = **338.072**)
- clinicas distintas: **2.994**
- janela `created_at`: **0002-01-25** -> **2025-10-01**
- janela `updated_at`: **2022-09-21** -> **2025-03-24**
- descartados (`discarded_at`): **27.333** (**8,08%**)

- status de populacao (heuristica, base `UPDATED_AT`): **provavel descontinuada** (max=2025-03-24)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| clinic_id | 0 | 0,00 |
| patient_id | 0 | 0,00 |
| user_id | 0 | 0,00 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |
| discarded_at | 310.739 | 91,92 |
| comments | 0 | 0,00 |

## Observacoes
- `comments` esta 100% preenchido (sem nulos e sem strings vazias).
- `created_at` minimo em **0002-01-25** (valor muito antigo; tratar como possivel sentinela/importacao).

## Amostra de comentarios (classificacao heuristica)
Amostra estratificada por periodo (p33/p66 de `created_at`), **5.000 comentarios por periodo** (total **15.000**). Classificacao por palavras-chave (nao exclusiva; um comentario pode cair em mais de um tema).

### Total (n=15.000)
| Categoria | Contagem | Share |
|---|---:|---:|
| Clinico/procedimento | 7.524 | 50,16% |
| Agenda/comparecimento | 1.671 | 11,14% |
| Financeiro/orcamento | 1.276 | 8,51% |
| Contato/comunicacao | 124 | 0,83% |
| Condicao/saude | 294 | 1,96% |
| Outros (sem match) | 6.056 | 40,37% |

### Por periodo
| Periodo | n | Clinico/procedimento | Agenda/comparecimento | Financeiro/orcamento | Contato/comunicacao | Condicao/saude | Outros (sem match) |
|---|---:|---:|---:|---:|---:|---:|---:|
| inicio->p33 | 5.000 | 51,40% | 7,86% | 9,66% | 0,96% | 2,18% | 40,16% |
| p33->p66 | 5.000 | 49,78% | 15,98% | 7,46% | 0,78% | 1,90% | 38,18% |
| p66->atual | 5.000 | 49,30% | 9,58% | 8,40% | 0,74% | 1,80% | 42,78% |

Observacoes:
- a alta proporcao de "Outros" indica diversidade de texto livre e limitacao da heuristica de palavras-chave.
- as categorias sao **multi-rotulo** (nao exclusivas): um comentario pode contar em mais de uma categoria, entao os percentuais por categoria podem somar mais de 100%. "Outros" inclui apenas comentarios sem nenhum match.

### Termos usados na heuristica (lista completa)
**Clinico/procedimento**: proced, trat, dente, dor, canal, restaur, obtur, extrac, cirurg, ortodont, aparelho, implant, endodont, periodont, gengiv, anestes, profilax, faceta, clareament, pino, coroa, raspagem, rx

**Agenda/comparecimento**: agend, reagend, consulta, retorno, horar, horario, horário, data, faltou, nao compareceu, não compareceu, remarcar, reagendar, confirmar

**Financeiro/orcamento**: orc, orç, pagamento, boleto, cart, parcel, cobr, inadimpl, desconto, valor, preco, preço, rs , r$

**Contato/comunicacao**: ligar, whats, whatsapp, contato, mensagem, email, telefone, telefonar, retornar contato

**Condicao/saude**: alerg, diabet, hipert, gestant, gravid, medic, remed, remédio, antibiot, doenc, doença, pressao, pressão
