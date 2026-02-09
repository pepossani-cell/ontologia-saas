# PROCEDURE_COMMISSIONS

Fonte: `capim_data.DASH_PRODUCTION.procedure_commissions`
Query canonica: `queries/origin/dash_production_procedure_commissions.sql`

## O que e
Registros de comissao associados a tipos de procedimento, clinicas e usuarios.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `id`.
- **Chave primaria**: `id`.
- **Relacionamentos**:
  - `clinic_id`
  - `procedure_type_id`
  - `user_id`
- **Timestamps**:
  - `created_at`, `updated_at`
- **Comissao (mecanica)**:
  - `amount` e `percentage` **nao sao mutuamente exclusivos**: ~**61,2%** das linhas tem ambos preenchidos; ~**38,8%** tem apenas `amount`; `percentage` sem `amount` nao aparece.
  - `percentage` parece misturar escalas: ~**52,3%** dos valores estao em **0–1** e o restante em **0–100**, com poucos outliers >100. Tratar com cautela ate padronizar.
  - `amount` tem forte sinal de centavos (maioria multipla de 100), mas a escala deve ser confirmada com regra de negocio.
- **User_id**:
  - `user_id` casa 100% com `DASH_PRODUCTION.USERS.id` (candidata a fonte canonica de usuarios).
  - interpretacao operacional em investigacao (provavel beneficiario da comissao).

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| AMOUNT | NUMBER | YES | 3 |
| CLINIC_ID | NUMBER | YES | 4 |
| PROCEDURE_TYPE_ID | NUMBER | YES | 5 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 6 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 7 |
| USER_ID | NUMBER | YES | 8 |
| PERCENTAGE | NUMBER | YES | 16 |

## Visao geral
- linhas: **12.712** (ids distintos = **12.712**)
- clinicas distintas: **1.783**
- janela `created_at`: **2023-11-29** -> **2026-01-21**
- janela `updated_at`: **2023-11-29** -> **2026-01-21**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| amount | 0 | 0,00 |
| clinic_id | 0 | 0,00 |
| procedure_type_id | 0 | 0,00 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |
| user_id | 0 | 0,00 |
| percentage | 4.930 | 38,78 |

## Amounts
### AMOUNT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | NULL |
|---|---|---|---|---|---|---|---|---|
| 0 | 27.000.000 | 24.691,04 | 4.000 | 40.000 | 204.548,44 | 3.934 | 0 | 0 |

### PERCENTAGE (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | NULL |
|---|---|---|---|---|---|---|---|---|
| 0,00 | 133.333,33 | 39,02 | 1,00 | 60,00 | 100,00 | 373 | 0 | 4.930 |

## Observacoes
- `percentage` tem nulos em **38,78%** das linhas.
- Chave (`clinic_id`, `procedure_type_id`, `user_id`) e quase unica: **11** trincas duplicadas (provavel duplicidade tecnica, timestamps quase identicos).

## Drift temporal (percentage / mecanica)
- Ate **2024-12**, `percentage` aparece majoritariamente em escala **0–1**.
- A partir de **2025-01**, ha uma mudanca brusca para escala **1–100**, com `amount_only` dominante e `percentage` presente em escala 0–100.
- Sinal de mudanca de regra/entrada: `percentage` em 0–1 praticamente desaparece apos 2025-01.
