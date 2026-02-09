# EXPENSES

Fonte: `capim_data.DASH_PRODUCTION.expenses`
Query canonica: `queries/origin/dash_production_expenses.sql`

## O que e
Despesas registradas manualmente no SaaS por clinicas/usuarios.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `expense_id`.
- **Chave primaria**: `expense_id` (origem: `expenses.id`).
- **Relacionamentos**:
  - `clinic_id`
  - `dentist_id` (provavel destinatario do pagamento; em investigacao)
- **Timestamps**:
  - `created_at`, `updated_at`
- **Exclusao logica**: inferir por `discarded_at` (mantem historico).
- **PII**: nao tratamos `description` como PII nesta documentacao.
- **Status**: `paid` vs `pending` refletem **pagamento informado** (proxy, nao necessariamente caixa realizado).
- **Recorrencia / parcelamento**: `recurring_event_id` e `installments_qty` indicam despesas recorrentes e/ou parceladas.
- **Escala de valores**: aparenta estar em **reais** (sem fracionarios, mas com valores nao multiplos de 10/100; p50 ~ 12.004,30).
- **Categoria**: em investigacao (livre vs catalogo).

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| CLINIC_ID | NUMBER | YES | 2 |
| DENTIST_ID | NUMBER | YES | 3 |
| STATUS | TEXT | YES | 4 |
| DESCRIPTION | TEXT | YES | 5 |
| TOTAL_AMOUNT | NUMBER | YES | 6 |
| CATEGORY | TEXT | YES | 7 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 8 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 9 |
| RECURRING_EVENT_ID | NUMBER | YES | 14 |
| INSTALLMENTS_QTY | NUMBER | YES | 15 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 16 |

## Visao geral
- linhas: **53.725** (ids distintos = **53.725**)
- clinicas distintas: **439**
- janela `created_at`: **2023-05-23** -> **2024-02-12**
- janela `updated_at`: **2023-07-26** -> **2024-02-12**
- descartados (`discarded_at`): **338** (**0,63%**)

- status de populacao (heuristica, base `UPDATED_AT`): **provavel descontinuada** (max=2024-02-12)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| clinic_id | 0 | 0,00 |
| dentist_id | 46.484 | 86,52 |
| status | 0 | 0,00 |
| description | 743 | 1,38 |
| total_amount | 5 | 0,01 |
| category | 741 | 1,38 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |
| recurring_event_id | 49.964 | 93,00 |
| installments_qty | 246 | 0,46 |
| discarded_at | 53.387 | 99,37 |

## Dominios (TEXT)
### STATUS
| VALUE | CNT |
|---|---|
| paid | 43.978 |
| pending | 9.747 |

### CATEGORY (top 30)
| VALUE | CNT |
|---|---|
| others | 21.842 |
| wages | 10.656 |
| dental_material | 7.194 |
| bank_fees | 3.992 |
| tax | 1.524 |
| rent | 1.340 |
| accounting | 936 |
| internet_bill | 929 |
| <NULL> | 741 |
| sales_and_marketing | 712 |
| energy_bill | 681 |
| kitchen_supplies | 577 |
| office_supplies | 483 |
| labor_benefits | 481 |
| water_bill | 407 |
| condominium_bill | 348 |
| hygiene_supplies | 285 |
| postal_service | 182 |
| security | 138 |
| transportation_vouchers | 77 |
| insurance | 75 |
| interest_and_fines | 49 |
| thirteenth_salary | 29 |
| meal_ticket | 27 |
| iptu | 11 |
| vacation | 8 |
| gas_bill | 1 |

## Amounts
### TOTAL_AMOUNT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | NULL |
|---|---|---|---|---|---|---|---|---|
| 0 | 150.000.000 | 80.476,64 | 12.004,30 | 100.000,00 | 307.914,66 | 411 | 0 | 5 |

## Observacoes
- `dentist_id` e altamente esparso (**86,52%** nulo); interpretacao em investigacao.
- `recurring_event_id` e majoritariamente nulo (**93,00%**).
- `total_amount` nao tem fracionarios; apenas **52,08%** multiplos de 100 e **63,79%** multiplos de 10, sugerindo escala em reais (nao centavos).
