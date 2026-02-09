# USERS_SENSITIVE_INFORMATION

Fonte: `capim_data.RESTRICTED.users_sensitive_information`
Query canonica: `queries/origin/restricted_users_sensitive_information.sql`

## O que e
Versao restrita com dados pessoais de usuarios (nome, email, telefone) e campos sensiveis.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `user_id`.
- **Chave primaria**: `user_id` (origem: `users_sensitive_information.user_id`).
- **Relacionamentos**:
  - `user_id` (com `users.id`)
  - `clinic_id`
- **PII**: tabela restrita; nao expor dados sensiveis.

## Schema
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| USER_ID | NUMBER | YES | 1 |
| CLINIC_ID | NUMBER | YES | 2 |
| ROLE | TEXT | YES | 3 |
| USER_NAME | TEXT | YES | 4 |
| USER_EMAIL | TEXT | YES | 5 |
| PHONE_NUMBER | TEXT | YES | 6 |

## Visao geral
- linhas: **74.104** (user_ids distintos = **74.104**)
- clinicas distintas: **46.180**
- cobertura em `USERS`: **99,98%** (join por `user_id`)
- consistencia com `USERS`: email identico em **100,00%**; telefone divergente em **0,01%**.

## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| user_id | 0 | 0,00 |
| clinic_id | 0 | 0,00 |
| role | 6 | 0,01 |
| user_name | 1 | 0,00 |
| user_email | 0 | 0,00 |
| phone_number | 4.952 | 6,68 |

## Dominios (TEXT)
### ROLE
| VALUE | CNT |
|---|---|
| dentist | 63.380 |
| staff | 10.718 |
| <NULL> | 6 |
