# DOCUMENT_SIGNERS

Fonte: `capim_data.DASH_PRODUCTION.document_signers`
Query canonica: `queries/origin/dash_production_document_signers.sql`

## O que e
Signatarios associados a documentos assinaveis e seu status de assinatura.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `document_signer_id`.
- **Chave primaria**: `document_signer_id` (origem: `document_signers.id`).
- **Relacionamentos**:
  - `clinic_id`
  - `signed_document_id` (origem: `signed_documents.id`)
- **Timestamps**:
  - `created_at`, `updated_at`
- **Exclusao logica**: `discarded_at` (100% nulo; provavelmente nao utilizado).
- **Signer**:
  - `signer_type` indica a entidade (`Patient` ou `User`).
  - `signer_id` referencia a entidade correspondente.
- **Auth**:
  - dominios: `without_certificate`, `with_certificate`, `<NULL>`.
  - `signature_external_key` esta **sempre preenchida**.
  - semantica de `auth` e `signature_external_key` ainda nao validada (provavel campo do provedor).

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| URL | TEXT | YES | 2 |
| SIGNED_DOCUMENT_ID | NUMBER | YES | 3 |
| SIGNER_TYPE | TEXT | YES | 4 |
| SIGNER_ID | NUMBER | YES | 5 |
| CLINIC_ID | NUMBER | YES | 6 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 7 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 8 |
| SIGNATURE_EXTERNAL_KEY | TEXT | YES | 9 |
| STATUS | TEXT | YES | 14 |
| SIGNED_AT | TIMESTAMP_NTZ | YES | 15 |
| REFUSED_AT | TIMESTAMP_NTZ | YES | 16 |
| EXTERNAL_SIGNER_ID | TEXT | YES | 17 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 18 |
| AUTH | TEXT | YES | 19 |

## Visao geral
- linhas: **140.990** (ids distintos = **140.990**)
- janela `created_at`: **2023-05-08** -> **2026-01-21**
- janela `updated_at`: **2023-05-08** -> **2026-01-21**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| url | 0 | 0,00 |
| signed_document_id | 0 | 0,00 |
| signer_type | 0 | 0,00 |
| signer_id | 0 | 0,00 |
| clinic_id | 0 | 0,00 |
| status | 29.306 | 20,79 |
| signed_at | 89.440 | 63,44 |
| refused_at | 140.893 | 99,93 |
| external_signer_id | 29.451 | 20,89 |
| auth | 36.556 | 25,93 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |
| discarded_at | 140.990 | 100,00 |

## Dominios (TEXT)
### SIGNER_TYPE
| VALUE | CNT |
|---|---|
| Patient | 109.179 |
| User | 31.811 |

### STATUS
| VALUE | CNT |
|---|---|
| pending | 60.037 |
| signed | 51.550 |
| <NULL> | 29.306 |
| refused | 97 |

### AUTH
| VALUE | CNT |
|---|---|
| without_certificate | 101.339 |
| <NULL> | 36.556 |
| with_certificate | 3.095 |

## Consistencia de status
- `signed` -> `signed_at` preenchido (100%).
- `refused` -> `refused_at` preenchido (100%).
- `pending`/`<NULL>` -> sem `signed_at` e sem `refused_at`.

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2023-05-01 | 69 |
| 2023-06-01 | 246 |
| 2023-07-01 | 254 |
| 2023-08-01 | 292 |
| 2023-09-01 | 238 |
| 2023-10-01 | 378 |
| 2023-11-01 | 355 |
| 2023-12-01 | 351 |
| 2024-01-01 | 709 |
| 2024-02-01 | 847 |
| 2024-03-01 | 891 |
| 2024-04-01 | 1.052 |
| 2024-05-01 | 984 |
| 2024-06-01 | 1.025 |
| 2024-07-01 | 1.230 |
| 2024-08-01 | 1.521 |
| 2024-09-01 | 1.646 |
| 2024-10-01 | 1.536 |
| 2024-11-01 | 1.423 |
| 2024-12-01 | 1.210 |
| 2025-01-01 | 1.937 |
| 2025-02-01 | 2.163 |
| 2025-03-01 | 2.203 |
| 2025-04-01 | 2.532 |
| 2025-05-01 | 3.153 |
| 2025-06-01 | 2.963 |
| 2025-07-01 | 6.074 |
| 2025-08-01 | 8.924 |
| 2025-09-01 | 12.003 |
| 2025-10-01 | 21.987 |
| 2025-11-01 | 21.725 |
| 2025-12-01 | 20.826 |
| 2026-01-01 | 18.243 |
