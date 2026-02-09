# Referencia — `C1_LIFECYCLE_SLIM`

Fonte: `CAPIM_DATA_DEV.POSSANI_SANDBOX.C1_LIFECYCLE_SLIM`
Query canonica: `queries/origin/c1_lifecycle_slim.sql`

## O que e
View no grao **1 linha por C1** (chave composta `c1_entity_type` + `c1_entity_id`), consolidando:
- decisao C1 (aprovado/rejeitado),
- sinais de risco (scores, renda, negativacao, SCR),
- funil C2 agregado,
- detalhes do "best_request" (contrato principal).

Inclui **C1 sintetico** quando ha C2 orfao sem origem C1 confiavel.

## Semantica (negocio ↔ tecnico)
- **Grao**: 1 linha por C1 (`c1_entity_type`, `c1_entity_id`).
- **C1 sintetico**: tipo `request_direct` (observado) representa C2 orfao; campos de decisao C1 ficam nulos.
- **C2 agregado**: flags `has_c2_*` e contagens `c2_n_*` representam qualquer C2 associado ao C1.
- **Best request**: `c2_request_*` e `c2_*` detalham o C2 considerado "principal".
- **PII**: `c1_cpf_effective_digits` e dados de pessoa (cidade/UF/CEP) sao sensiveis.

## Visao geral
- linhas: **3.741.732**
- C1 distintos: **3.741.732**
- clinicas distintas: **10.983**

## Janela temporal
- `c1_created_at`: **2021-03-23** → **2026-01-16**

## Dominios (principais)
### C1_ENTITY_TYPE
| VALUE | CNT |
|---|---:|
| pre_analysis | 3.441.794 |
| credit_simulation | 281.357 |
| request_direct | 18.581 |

### C1_OUTCOME_BUCKET
| VALUE | CNT |
|---|---:|
| not_approved | 2.332.515 |
| approved | 1.376.642 |
| None | 18.581 |
| unknown | 13.994 |

### C1_WAS_APPROVED
| VALUE | CNT |
|---|---:|
| False | 2.332.515 |
| True | 1.376.642 |
| None | 32.575 |

### Funil C2 (top combinacoes)
| HAS_C2_REQUEST | HAS_C2_APPROVED | HAS_C2_SIGNED | HAS_C2_PAID_IN_FULL | HAS_C2_PAID_ON_TIME_CURRENT | CNT |
|---|---|---|---|---|---:|
| False | False | False | False | False | 3.538.557 |
| True | False | False | False | False | 97.660 |
| True | True | True | True | True | 33.499 |
| True | True | True | False | False | 23.893 |
| True | True | True | False | True | 22.779 |
| True | True | False | False | False | 20.909 |

## Nulos (campos principais)
- `c1_state_raw`: **18.581** (igual ao volume de `request_direct`)
- `c1_outcome_bucket`: **18.581** (igual ao volume de `request_direct`)
- `c1_rejection_reason`: **1.469.611**
- `c2_request_id`: **3.538.557**
- `c2_contract_signed_at`: **3.657.399**

## Drift temporal (volume por mes)
Observado crescimento relevante a partir de 2022-06; 2025-07 e o pico recente:
- 2022-06: **16.409**
- 2023-08: **88.153**
- 2024-10: **113.829**
- 2025-07: **160.866**
- 2026-01: **43.573** (mes parcial)

## Fontes e linhagem (alto nivel)
Conforme DDL do view (repo `bnpl-funil`):
- `CAPIM_DATA_DEV.POSSANI_SANDBOX.C1_ENRICHED_BORROWER` (nucleo C1 + risco)
- `CAPIM_DATA_DEV.POSSANI_SANDBOX.C1_LIFECYCLE` (agregados C2 + best_request)
- `CAPIM_DATA_DEV.POSSANI_SANDBOX.C2_ENRICHED_REQUESTS`
- `CAPIM_DATA_DEV.POSSANI_SANDBOX.CREDIT_SIMULATIONS_ENRICHED_BORROWER`
- `CAPIM_DATA.RESTRICTED.SOURCE_PRE_ANALYSIS_API`

## Observacoes
- Existe tabela snapshot: `CAPIM_DATA_DEV.POSSANI_SANDBOX.C1_LIFECYCLE_SLIM_TBL` (mesmas colunas; pode ficar desatualizada).
- Para analises de origem BNPL, esta e a base canonicamente recomendada no grão C1.
