# MARKERS

Fonte: `capim_data.DASH_PRODUCTION.markers`
Query canonica: `queries/origin/dash_production_markers.sql`

## O que e
Marcadores (labels) cadastrados por clinica para classificar eventos da agenda.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `marker_id`.
- **Chave primaria**: `marker_id` (origem: `markers.id`).
- **Relacionamentos**:
  - `clinic_id`
- **Timestamps**:
  - `created_at`, `updated_at`
- **Exclusao logica**: inferir por `discarded_at` (mantem historico).
- **Uso**:
  - marcadores **complementam** `time_slots.event_kind` (nao substituem).
  - `color` e **puramente visual**.
  - `name` combina **marcadores nativos** e **livres** (lista aberta).
  - maioria das clinicas tem **2 marcadores** (provavel base nativa); poucas clinicas adicionam muitos marcadores (cauda longa).

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| CLINIC_ID | NUMBER | YES | 2 |
| COLOR | TEXT | YES | 3 |
| NAME | TEXT | YES | 4 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 5 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 6 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 7 |

## Visao geral
- linhas: **112.252** (ids distintos = **112.252**)
- clinicas distintas: **45.894**
- janela `created_at`: **2024-08-23** -> **2026-01-21**
- janela `updated_at`: **2024-08-23** -> **2026-01-21**
- descartados (`discarded_at`): **6.227** (**5,55%**)

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| clinic_id | 0 | 0,00 |
| name | 0 | 0,00 |
| color | 0 | 0,00 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |
| discarded_at | 106.025 | 94,45 |

## Dominios (TEXT)
### NAME (top 30)
| VALUE | CNT |
|---|---|
| Cirurgia | 46.104 |
| Cadeira 1 | 45.916 |
| Avaliacao | 403 |
| Restauracao | 297 |
| Limpeza | 270 |
| Ortodontia | 267 |
| Avaliacao  | 253 |
| Endodontia | 211 |
| Clareamento | 210 |
| Protese | 204 |
| Restauracao  | 181 |
| Implante | 161 |
| Canal | 148 |
| Retorno | 142 |
| AVALIACAO | 136 |
| Protese  | 108 |
| Manutencao | 108 |
| LIMPEZA | 103 |
| RESTAURACAO | 101 |
| CIRURGIA | 101 |
| Cadeira 2 | 94 |
| Clareamento  | 91 |
| Particular | 89 |
| 1 consulta | 89 |
| Moldagem | 89 |
| Profilaxia | 88 |
| HOF | 87 |
| Consulta | 86 |
| Ortodontia  | 85 |
| Cirurgia  | 81 |

## Observacoes
- Distribuicao por clinica: **42.725** clinicas com **2** marcadores; p50=2, p90=2, p99=13 (forte indicio de conjunto nativo minimo).
- `name` e fonte rica de insight qualitativo (ex.: especialidades, salas, tipos de consulta, planos).
- Investigacao de provisionamento automatico (proxy: `users.created_at`):
  - **49,68%** das clinicas com markers recebem o primeiro marker em **0–1 dia** do primeiro usuario.
  - p50 ~ **19,8 dias**; ha cauda longa (>30 dias em **~49%**), sugerindo provisionamento tardio ou clinicas antigas.