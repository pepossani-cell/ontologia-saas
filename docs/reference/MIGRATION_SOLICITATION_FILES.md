# MIGRATION_SOLICITATION_FILES

Fonte: `capim_data.DASH_PRODUCTION.migration_solicitation_files`
Query canonica: `queries/origin/dash_production_migration_solicitation_files.sql`

## O que e
Arquivos e evidencias associados ao processo de migracao por clinica (por categoria).

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `migration_solicitation_file_id`.
- **Chave primaria**: `migration_solicitation_file_id` (origem: `migration_solicitation_files.id`).
- **Relacionamentos**:
  - `clinic_id` (nao ha `migration_solicitation_id` explicito na tabela).
- **Timestamps**:
  - `created_at`, `updated_at`
- **Exclusao logica**: inferir por `discarded_at` (mantem historico).
- **Escopo**: `category` indica a entidade/escopo migrado (ex.: patients, procedures).
- **Status**: `status` representa o estado do **arquivo** (ex.: analyzing, finished).
- **External_id**: referencia externa no Hubspot.

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| CATEGORY | TEXT | YES | 2 |
| STATUS | TEXT | YES | 3 |
| EXTERNAL_ID | TEXT | YES | 4 |
| PROBLEM_TYPE | TEXT | YES | 5 |
| PROBLEM_DESCRIPTION | TEXT | YES | 6 |
| CANCELLATION_REASON | TEXT | YES | 7 |
| CLINIC_ID | NUMBER | YES | 8 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 9 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 10 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 11 |

## Visao geral
- linhas: **7.599** (ids distintos = **7.599**)
- janela `created_at`: **2024-11-04** -> **2026-01-21**
- janela `updated_at`: **2024-11-05** -> **2026-01-21**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| category | 0 | 0,00 |
| status | 6 | 0,08 |
| external_id | 1.880 | 24,74 |
| problem_type | 6.854 | 90,20 |
| problem_description | 6.853 | 90,18 |
| cancellation_reason | 7.119 | 93,68 |
| clinic_id | 0 | 0,00 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |
| discarded_at | 5.779 | 76,05 |

## Dominios (TEXT)
### STATUS
| VALUE | CNT |
|---|---|
| finished | 3.562 |
| analyzing | 3.033 |
| canceled | 624 |
| migrating | 315 |
| problem_detected | 59 |
| <NULL> | 6 |

### CATEGORY
| VALUE | CNT |
|---|---|
| patients | 2.103 |
| other_categories | 1.339 |
| financial_registries | 1.173 |
| time_slots | 1.126 |
| procedures | 1.038 |
| procedure_types | 820 |

## Observacoes
- `problem_type`, `problem_description` e `cancellation_reason` sao altamente esparsos (>90% nulos).
- Vínculo com solicitations ocorre por `clinic_id`:
  - **100%** dos arquivos possuem `clinic_id` presente em `migration_solicitations`.
  - p50 do lag entre arquivo e solicitacao mais proxima: **3 dias**; **63,97%** em ate 7 dias.
