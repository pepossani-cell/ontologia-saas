# MIGRATION_SOLICITATIONS

Fonte: `capim_data.DASH_PRODUCTION.migration_solicitations`
Query canonica: `queries/origin/dash_production_migration_solicitations.sql`

## O que e
Solicitacoes de migracao de dados feitas por clinicas no SaaS.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `migration_solicitation_id`.
- **Chave primaria**: `migration_solicitation_id` (origem: `migration_solicitations.id`).
- **Relacionamentos**:
  - `clinic_id`
- **Timestamps**:
  - `created_at`, `updated_at`
- **Status/etapas**: `step` representa o andamento do processo (ex.: `start` -> `confirm_dentists` -> `previous_software` -> `finished`).
- **Previous_software**: catalogo oficial com muitos valores (ver dominios e percentuais).

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| CLINIC_ID | NUMBER | YES | 2 |
| PREVIOUS_SOFTWARE | TEXT | YES | 3 |
| FILE_EXTENSION | TEXT | YES | 4 |
| HUBSPOT_FILE_ID | TEXT | YES | 5 |
| HUBSPOT_STATUS | TEXT | YES | 6 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 7 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 8 |
| STEP | TEXT | YES | 13 |

## Visao geral
- linhas: **8.018** (ids distintos = **8.018**)
- clinicas distintas: **7.992**
- janela `created_at`: **2023-11-01** -> **2026-01-21**
- janela `updated_at`: **2023-11-01** -> **2026-01-21**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| clinic_id | 0 | 0,00 |
| previous_software | 4.073 | 50,80 |
| file_extension | 8.018 | 100,00 |
| hubspot_file_id | 8.018 | 100,00 |
| hubspot_status | 8.018 | 100,00 |
| step | 1.564 | 19,51 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |

## Dominios (TEXT)
### STEP
| VALUE | CNT |
|---|---|
| start | 3.324 |
| finished | 2.310 |
| <NULL> | 1.564 |
| previous_software | 479 |
| confirm_dentists | 341 |

### PREVIOUS_SOFTWARE (top 15)
| VALUE | CNT | PCT |
|---|---:|---:|
| <NULL> | 4.074 | 50,79 |
| simples_dental | 1.225 | 15,27 |
| clinicorp | 736 | 9,18 |
| dental_office | 192 | 2,39 |
| controle_odonto | 146 | 1,82 |
| Codental | 112 | 1,40 |
| dontus | 70 | 0,87 |
| codental | 61 | 0,76 |
| Dentista Organizado | 31 | 0,39 |
| capim | 31 | 0,39 |
| Capim | 26 | 0,32 |
| excel | 25 | 0,31 |
| dentista organizado | 23 | 0,29 |
| CODENTAL | 22 | 0,27 |
| Excel | 21 | 0,26 |

## Observacoes
- Campos `file_extension`, `hubspot_file_id` e `hubspot_status` estao **100% nulos** (provavel fluxo descontinuado ou ainda nao populado).
- `previous_software` possui cauda longa de valores (catalogo extenso).
