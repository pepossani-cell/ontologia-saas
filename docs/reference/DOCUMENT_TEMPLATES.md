# DOCUMENT_TEMPLATES

Fonte: `capim_data.DASH_PRODUCTION.document_templates`
Query canonica: `queries/origin/dash_production_document_templates.sql`

## O que e
Modelos de documentos da clinica (conteudo e metadados).

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `document_template_id`.
- **Chave primaria**: `document_template_id` (origem: `document_templates.id`).
- **Relacionamentos**:
  - `clinic_id`
- **Timestamps**:
  - `created_at`, `updated_at`
- **Exclusao logica**: inferir por `discarded_at` (mantem historico).
- **Campos confirmados**:
  - `name` e o nome geral do template.
  - `title` e o titulo que aparece no documento gerado.
  - `default` indica template padrao da clinica.

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| NAME | TEXT | YES | 2 |
| TITLE | TEXT | YES | 3 |
| CONTENT | TEXT | YES | 4 |
| CLINIC_ID | NUMBER | YES | 5 |
| DEFAULT | BOOLEAN | YES | 6 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 7 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 8 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 9 |

## Visao geral
- linhas: **9.383** (ids distintos = **9.383**)
- clinicas distintas: **1.367**
- janela `created_at`: **2024-07-30** -> **2026-01-21**
- janela `updated_at`: **2024-07-30** -> **2026-01-21**
- descartados (`discarded_at`): **2.190** (**23,34%**)

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| name | 0 | 0,00 |
| title | 0 | 0,00 |
| content | 0 | 0,00 |
| clinic_id | 2 | 0,02 |
| default | 0 | 0,00 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |
| discarded_at | 7.193 | 76,66 |

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2024-07-01 | 17 |
| 2024-08-01 | 355 |
| 2024-09-01 | 278 |
| 2024-10-01 | 339 |
| 2024-11-01 | 346 |
| 2024-12-01 | 301 |
| 2025-01-01 | 430 |
| 2025-02-01 | 566 |
| 2025-03-01 | 464 |
| 2025-04-01 | 466 |
| 2025-05-01 | 687 |
| 2025-06-01 | 519 |
| 2025-07-01 | 549 |
| 2025-08-01 | 639 |
| 2025-09-01 | 730 |
| 2025-10-01 | 801 |
| 2025-11-01 | 723 |
| 2025-12-01 | 465 |
| 2026-01-01 | 716 |
