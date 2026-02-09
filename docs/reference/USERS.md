# USERS

Fonte: `capim_data.DASH_PRODUCTION.users`
Query canonica: `queries/origin/dash_production_users.sql`

## O que e
Usuarios do SaaS associados a clinicas (dentistas e staff).

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `user_id`.
- **Chave primaria**: `user_id` (origem: `users.id`).
- **Relacionamentos**:
  - `clinic_id`
- **Timestamps**:
  - `created_at`, `updated_at`
- **Exclusao logica**: inferir por `discarded_at` (mantem historico).
- **PII**: contem dados sensiveis (`email`, `phone`, `cpf`, IPs, etc). Evitar expor fora de contexto controlado.
- **Created by**:
  - `created_by` domina como `user` (43.552), seguido de `clinic` (24.220) e `capim` (1.699); **4.648** nulos.
  - `clinic` **nao** parece indicar "primeiro user da clinica": apenas **0,11%** sao o primeiro `created_at` da clinica.
  - `capim` **nao** se alinha com email Capim: apenas **8,71%** com `@capim` e **7,06%** com `base_capim_email` preenchido.
  - `user` concentra em `admin=true` e `role=dentist` (42.448 casos).
  - **Primeiro user da clinica**: `created_by` domina como `user` (**42.894**), depois `<NULL>` (**2.927**), `capim` (**340**) e `clinic` (**27**).
  - **Perspectiva historica (primeiro user por clinica)**:
    - 2022-07 a 2022-11: dominado por `<NULL>` (ex.: 2.609 em 2022-11).
    - A partir de 2022-12: passa a dominar `user`, com `capim` residual e `clinic` quase nulo.
- **Slug**:
  - preenchido em **99,92%**; aparenta slug do nome do usuario (ex.: `nome-sobrenome`).
- **Registro profissional**:
  - `professional_registry` preenchido em **34,24%**; valores sugerem numeros livres (ex.: `12345`/`00000`).
  - `professional_registry_state` usa UF (SP, MG, RJ, ...), com **79,98%** nulo.

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| EMAIL | TEXT | YES | 2 |
| ENCRYPTED_PASSWORD | TEXT | YES | 3 |
| RESET_PASSWORD_TOKEN | TEXT | YES | 4 |
| RESET_PASSWORD_SENT_AT | TIMESTAMP_NTZ | YES | 5 |
| REMEMBER_CREATED_AT | TIMESTAMP_NTZ | YES | 6 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 7 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 8 |
| ROLE | TEXT | YES | 9 |
| NAME | TEXT | YES | 10 |
| CLINIC_ID | NUMBER | YES | 11 |
| PHONE | TEXT | YES | 12 |
| CONFIRMATION_TOKEN | TEXT | YES | 13 |
| CONFIRMED_AT | TIMESTAMP_NTZ | YES | 14 |
| CONFIRMATION_SENT_AT | TIMESTAMP_NTZ | YES | 15 |
| ADMIN | BOOLEAN | YES | 16 |
| TERMS_ACCEPTED_AT | TIMESTAMP_NTZ | YES | 17 |
| HAS_LOGGED_IN_BEFORE | BOOLEAN | YES | 22 |
| CREATED_BY | TEXT | YES | 23 |
| SLUG | TEXT | YES | 24 |
| SIGN_IN_COUNT | NUMBER | YES | 25 |
| CURRENT_SIGN_IN_AT | TIMESTAMP_NTZ | YES | 26 |
| LAST_SIGN_IN_AT | TIMESTAMP_NTZ | YES | 27 |
| CURRENT_SIGN_IN_IP | TEXT | YES | 28 |
| LAST_SIGN_IN_IP | TEXT | YES | 29 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 30 |
| PROFILE_COLOR | TEXT | YES | 31 |
| PROFESSIONAL_REGISTRY | TEXT | YES | 32 |
| PROFESSIONAL_REGISTRY_STATE | TEXT | YES | 33 |
| BASE_CAPIM_EMAIL | TEXT | YES | 34 |
| BIRTHDATE | DATE | YES | 35 |
| CPF | TEXT | YES | 36 |
| EXTERNAL_SIGNER_ID | TEXT | YES | 37 |
| EXTERNAL_SIGNER_WITH_CERTIFICATE_ID | TEXT | YES | 38 |
| CRM_EXTERNAL_ID | TEXT | YES | 39 |

## Visao geral
- linhas: **74.119** (ids distintos = **74.119**)
- clinicas distintas: **46.188**
- janela `created_at`: **2022-07-21** -> **2026-01-21**
- janela `updated_at`: **2022-08-10** -> **2026-01-21**
- descartados (`discarded_at`): **9.001** (**12,14%**)

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| clinic_id | 0 | 0,00 |
| name | 1 | 0,00 |
| email | 0 | 0,00 |
| role | 6 | 0,01 |
| phone | 4.952 | 6,68 |
| admin | 701 | 0,95 |
| terms_accepted_at | 32.205 | 43,45 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |
| discarded_at | 65.118 | 87,86 |

## Dominios (TEXT/BOOLEAN)
### ROLE
| VALUE | CNT |
|---|---|
| dentist | 63.392 |
| staff | 10.721 |
| <NULL> | 6 |

### ADMIN
| VALUE | CNT |
|---|---|
| true | 53.576 |
| false | 19.842 |
| <NULL> | 701 |

### TERMS_ACCEPTED
| VALUE | CNT |
|---|---|
| yes | 41.914 |
| no | 32.205 |

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2022-07-01 | 8 |
| 2022-08-01 | 85 |
| 2022-09-01 | 100 |
| 2022-10-01 | 157 |
| 2022-11-01 | 4.311 |
| 2022-12-01 | 237 |
| 2023-01-01 | 645 |
| 2023-02-01 | 343 |
| 2023-03-01 | 562 |
| 2023-04-01 | 1.195 |
| 2023-05-01 | 1.467 |
| 2023-06-01 | 1.039 |
| 2023-07-01 | 1.491 |
| 2023-08-01 | 1.617 |
| 2023-09-01 | 1.510 |
| 2023-10-01 | 1.699 |
| 2023-11-01 | 1.811 |
| 2023-12-01 | 1.109 |
| 2024-01-01 | 2.037 |
| 2024-02-01 | 1.749 |
| 2024-03-01 | 1.858 |
| 2024-04-01 | 2.049 |
| 2024-05-01 | 2.001 |
| 2024-06-01 | 1.940 |
| 2024-07-01 | 2.426 |
| 2024-08-01 | 2.391 |
| 2024-09-01 | 2.350 |
| 2024-10-01 | 2.050 |
| 2024-11-01 | 2.345 |
| 2024-12-01 | 1.487 |
| 2025-01-01 | 2.861 |
| 2025-02-01 | 2.753 |
| 2025-03-01 | 2.800 |
| 2025-04-01 | 2.690 |
| 2025-05-01 | 2.531 |
| 2025-06-01 | 2.165 |
| 2025-07-01 | 2.074 |
| 2025-08-01 | 2.106 |
| 2025-09-01 | 2.474 |
| 2025-10-01 | 2.120 |
| 2025-11-01 | 2.404 |
| 2025-12-01 | 1.483 |
| 2026-01-01 | 1.589 |
