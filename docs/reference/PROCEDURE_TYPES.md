# PROCEDURE_TYPES

Fonte: `capim_data.DASH_PRODUCTION.procedure_types`
Query canonica: `queries/origin/source_dash_procedure_types.sql`

## O que e
Catalogo de tipos de procedimentos por clinica. Cada linha representa um tipo de procedimento cadastrado em uma clinica.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por (`clinic_id`, `procedure_type_id`).
- **Chave primaria**: `procedure_type_id` (origem: `procedure_types.id`).
- **Relacionamentos**:
  - `PROCEDURES` usa `procedure_type_id` para referenciar o tipo.
- **Timestamps**:
  - Os campos de data/hora sao convertidos para fuso -03 na query canonica.
- **`procedure_type_code`**: atributo informativo, sem unicidade (pode repetir dentro da mesma clinica).
- **`procedure_type_base_value`**:
  - `NULL` = preco nao cadastrado/ausente.
  - `0` = preco cadastrado como zero, mas pode representar erro de cadastro; tratar com cautela.
- **Exclusao logica**: inferir por `procedure_type_discarded_at` (mantem historico).
- **Nota de grão**: `procedure_type_id` e globalmente unico na fonte, mas adotamos o grão com `clinic_id` por regra de negocio.

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| NAME | TEXT | YES | 2 |
| CODE | TEXT | YES | 3 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 4 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 5 |
| CLINIC_ID | NUMBER | YES | 6 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 11 |
| BASE_VALUE | NUMBER | YES | 12 |

## Campos na query canonica
| column | origem | descricao |
|---|---|---|
| procedure_type_id | `procedure_types.id` | identificador do tipo de procedimento |
| procedure_type_code | `procedure_types.code` | codigo do tipo de procedimento |
| clinic_id | `procedure_types.clinic_id` | clinica proprietaria do tipo |
| procedure_type_created_at | `procedure_types.created_at` | criado em (UTC-03) |
| procedure_type_updated_at | `procedure_types.updated_at` | atualizado em (UTC-03) |
| procedure_type_discarded_at | `procedure_types.discarded_at` | descartado em (UTC-03) |
| procedure_type_name | `procedure_types.name` | nome do tipo |
| procedure_type_base_value | `procedure_types.base_value` | valor base do tipo |

## Visao geral
- linhas: **17.290.059** (ids distintos = **17.290.059**)
- clinicas distintas: **46.313**
- janela `created_at`: **2022-08-05** -> **2026-01-21**
- janela `updated_at`: **2023-01-11** -> **2026-01-21**
- descartados (`discarded_at`): **310.291** (**1,79%**)

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| code | 886.721 | 5,13 |
| clinic_id | 0 | 0,00 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |
| discarded_at | 16.979.768 | 98,21 |
| name | 0 | 0,00 |
| base_value | 16.709.413 | 96,64 |

## Amounts
### BASE_VALUE (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | NULL |
|---|---|---|---|---|---|---|---|---|
| 0 | 1.804.600.000 | 135.363,63 | 20.000 | 150.000 | 1.609.580 | 116.594 | 0 | 16.709.413 |

## Observacoes
- `procedure_type_base_value` nao garante consistencia com valores cobrados em `PROCEDURES`.
- Nao ha duplicidade de `id` na amostra (0 duplicados).
