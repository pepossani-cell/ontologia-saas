# SIGNED_DOCUMENTS

Fonte: `capim_data.DASH_PRODUCTION.signed_documents`
Query canonica: `queries/origin/dash_production_signed_documents.sql`

## O que e
Registros de documentos gerados/assinados via provedor externo.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `signed_document_id`.
- **Chave primaria**: `signed_document_id` (origem: `signed_documents.id`).
- **Relacionamentos**:
  - `clinic_id`
  - `document_id` (origem: `documents.id`)
- **Timestamps**:
  - `created_at`, `updated_at`
- **Provedor**: Docksign.
- **Status**:
  - `generation_status` indica se o documento assinavel foi corretamente criado.
  - `external_status` aparece como `closed`, `canceled`, `running`.
    - **Inferencia**: `closed` = assinado, `canceled` = cancelado, `running` = em aberto.

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| EXTERNAL_ID | TEXT | YES | 2 |
| EXTERNAL_STATUS | TEXT | YES | 3 |
| DOCUMENT_TYPE | TEXT | YES | 4 |
| DOCUMENT_ID | NUMBER | YES | 5 |
| CLINIC_ID | NUMBER | YES | 6 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 7 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 8 |
| GENERATION_STATUS | TEXT | YES | 9 |

## Visao geral
- linhas: **118.922** (ids distintos = **118.922**)
- janela `created_at`: **2023-05-08** -> **2026-01-21**
- janela `updated_at`: **2023-05-08** -> **2026-01-21**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| external_id | 291 | 0,24 |
| external_status | 291 | 0,24 |
| document_type | 0 | 0,00 |
| document_id | 0 | 0,00 |
| clinic_id | 0 | 0,00 |
| generation_status | 0 | 0,00 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |

## Dominios (TEXT)
### DOCUMENT_TYPE
| VALUE | CNT |
|---|---|
| Anamnesis | 63.992 |
| Document | 54.930 |

### EXTERNAL_STATUS
| VALUE | CNT |
|---|---|
| closed | 64.516 |
| canceled | 35.612 |
| running | 18.503 |
| <NULL> | 291 |

### GENERATION_STATUS
| VALUE | CNT |
|---|---|
| finished | 116.414 |
| failed | 2.501 |
| pending | 7 |

## Relacao com DOCUMENTS
- `signed_documents.document_id` referencia `documents.id` em **98,83%** dos casos.
- `document_type` vs `documents.documentable_type`:
  - `Anamnesis` aparece sobretudo em `UploadFile` e `Prescription`.
  - `Document` aparece sobretudo em `Evolution`, `CustomDocument` e `Budget`.
- Observacao: a conversao de anamnese em documento generico para assinatura e uma **hipotese** para explicar `UploadFile` em `Anamnesis`.
- Os **1,17%** sem match com `documents` sao esperados (documentos nao assinaveis ou fluxos antigos).
- Ligacao com templates: assumimos que o vinculo com `DOCUMENT_TEMPLATES` e indireto via `DOCUMENTS` + `documentable_*` (nao ha FK explicita observada).

## Drift por tipo de documento
- `Document` passa a aparecer a partir de **2025-04** e cresce forte a partir de **2025-07**.

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2023-05-01 | 74 |
| 2023-06-01 | 248 |
| 2023-07-01 | 261 |
| 2023-08-01 | 295 |
| 2023-09-01 | 239 |
| 2023-10-01 | 382 |
| 2023-11-01 | 360 |
| 2023-12-01 | 360 |
| 2024-01-01 | 736 |
| 2024-02-01 | 916 |
| 2024-03-01 | 910 |
| 2024-04-01 | 1.077 |
| 2024-05-01 | 1.071 |
| 2024-06-01 | 1.033 |
| 2024-07-01 | 1.248 |
| 2024-08-01 | 1.553 |
| 2024-09-01 | 1.654 |
| 2024-10-01 | 1.551 |
| 2024-11-01 | 1.433 |
| 2024-12-01 | 1.225 |
| 2025-01-01 | 1.958 |
| 2025-02-01 | 2.182 |
| 2025-03-01 | 2.222 |
| 2025-04-01 | 2.634 |
| 2025-05-01 | 3.189 |
| 2025-06-01 | 3.001 |
| 2025-07-01 | 6.620 |
| 2025-08-01 | 9.041 |
| 2025-09-01 | 11.939 |
| 2025-10-01 | 15.936 |
| 2025-11-01 | 15.450 |
| 2025-12-01 | 15.092 |
| 2026-01-01 | 13.032 |
