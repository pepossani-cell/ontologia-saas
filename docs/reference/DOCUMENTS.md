# DOCUMENTS

Fonte: `capim_data.DASH_PRODUCTION.documents`
Query canonica: `queries/origin/dash_production_documents.sql`

## O que e
Documentos e arquivos associados a pacientes ou entidades do SaaS (uploads e documentos gerados).

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `document_id`.
- **Chave primaria**: `document_id` (origem: `documents.id`).
- **Relacionamentos**:
  - `clinic_id`
  - `patient_id`
  - `documentable_type` + `documentable_id` (relacao polimorfica com a entidade relacionada)
- **Timestamps**:
  - `created_at`, `updated_at`
- **Exclusao logica**: inferir por `discarded_at` (mantem historico).
- **Tipos livres**:
  - `CustomDocument`: documento livre criado pelo usuario (pode virar template).
  - `UploadFile`: arquivo enviado ao "drive" da clinica.
- **Autor**: `user_id` aparenta indicar o autor, mas e nulo em **84,89%** dos registros.

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| NAME | TEXT | YES | 2 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 3 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 4 |
| FOLDER_ID | NUMBER | YES | 5 |
| CLINIC_ID | NUMBER | YES | 6 |
| PATIENT_ID | NUMBER | YES | 11 |
| DOCUMENTABLE_TYPE | TEXT | YES | 12 |
| DOCUMENTABLE_ID | NUMBER | YES | 13 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 14 |
| USER_ID | NUMBER | YES | 15 |

## Visao geral
- linhas: **1.494.299** (ids distintos = **1.494.299**)
- clinicas distintas: **10.150**
- janela `created_at`: **2022-08-05** -> **2026-01-21**
- janela `updated_at`: **2023-09-11** -> **2026-01-21**
- descartados (`discarded_at`): **43.492** (**2,91%**)

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| name | 0 | 0,00 |
| folder_id | 1.441.214 | 96,45 |
| clinic_id | 0 | 0,00 |
| patient_id | 3 | 0,00 |
| documentable_type | 579 | 0,04 |
| documentable_id | 579 | 0,04 |
| user_id | 1.268.547 | 84,89 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |
| discarded_at | 1.450.807 | 97,09 |

## Dominios (TEXT)
### DOCUMENTABLE_TYPE
| VALUE | CNT |
|---|---|
| UploadFile | 700.393 |
| Budget | 440.704 |
| Prescription | 123.918 |
| CustomDocument | 83.445 |
| SickNote | 76.962 |
| Evolution | 62.598 |
| Receipt | 5.700 |
| <NULL> | 579 |

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2022-08-01 | 40 |
| 2022-09-01 | 22 |
| 2022-10-01 | 43 |
| 2022-11-01 | 5 |
| 2022-12-01 | 19 |
| 2023-01-01 | 155 |
| 2023-02-01 | 265 |
| 2023-03-01 | 514 |
| 2023-04-01 | 458 |
| 2023-05-01 | 1.197 |
| 2023-06-01 | 2.081 |
| 2023-07-01 | 3.447 |
| 2023-08-01 | 5.448 |
| 2023-09-01 | 7.375 |
| 2023-10-01 | 6.561 |
| 2023-11-01 | 7.179 |
| 2023-12-01 | 6.752 |
| 2024-01-01 | 11.556 |
| 2024-02-01 | 20.854 |
| 2024-03-01 | 15.765 |
| 2024-04-01 | 23.584 |
| 2024-05-01 | 25.832 |
| 2024-06-01 | 27.143 |
| 2024-07-01 | 36.128 |
| 2024-08-01 | 42.004 |
| 2024-09-01 | 36.991 |
| 2024-10-01 | 42.346 |
| 2024-11-01 | 45.024 |
| 2024-12-01 | 39.734 |
| 2025-01-01 | 50.119 |
| 2025-02-01 | 66.025 |
| 2025-03-01 | 61.468 |
| 2025-04-01 | 68.167 |
| 2025-05-01 | 79.255 |
| 2025-06-01 | 74.646 |
| 2025-07-01 | 91.137 |
| 2025-08-01 | 101.216 |
| 2025-09-01 | 105.669 |
| 2025-10-01 | 116.259 |
| 2025-11-01 | 106.758 |
| 2025-12-01 | 90.690 |
| 2026-01-01 | 74.368 |
