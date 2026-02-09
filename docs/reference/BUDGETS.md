# BUDGETS

Fonte: `capim_data.DASH_PRODUCTION.budgets`
Query canônica: `queries/origin/dash_production_budgets.sql`

## Fontes recomendadas (METADATA)
- Procedimentos do budget (preferir metadata): [`BUDGETS_METADATA_PROCEDURES_V1`](BUDGETS_METADATA_PROCEDURES_V1.md)
- Checkouts do budget (intencao/estrutura): [`BUDGETS_METADATA_CHECKOUTS_V1`](BUDGETS_METADATA_CHECKOUTS_V1.md)
- Decisao (ADR): [`docs/adr/0001-use-budgets-metadata-over-budgeted-procedures.md`](../adr/0001-use-budgets-metadata-over-budgeted-procedures.md)

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| TOTAL_AMOUNT | NUMBER | YES | 2 |
| METADATA | VARIANT | YES | 3 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 4 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 5 |
| CLINIC_ID | NUMBER | YES | 6 |
| PATIENT_ID | NUMBER | YES | 7 |
| APPROVED_BY_USER_ID | NUMBER | YES | 8 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 9 |
| DISCOUNT_AMOUNT | NUMBER | YES | 10 |
| DISPLAY_TOTAL_AMOUNT | BOOLEAN | YES | 11 |
| STATUS | TEXT | YES | 12 |
| DENTIST_ID | NUMBER | YES | 17 |
| CREATED_BY_USER_ID | NUMBER | YES | 18 |
| REVENUE_ID | NUMBER | YES | 19 |
| INSTALLMENTABLE_TYPE | TEXT | YES | 20 |
| INSTALLMENTABLE_ID | NUMBER | YES | 21 |
| FINANCIAL_REGISTRY_ID | NUMBER | YES | 22 |
| COMMISSION_FORMAT | TEXT | YES | 23 |
| OBSERVATIONS | TEXT | YES | 24 |
| DISPLAY_PROCEDURE_AMOUNT | BOOLEAN | YES | 25 |
| CREATION_SOURCE | TEXT | YES | 26 |
| DISCOUNT_TYPE | TEXT | YES | 27 |
| DISPLAY_DISCOUNT | BOOLEAN | YES | 28 |
| DISPLAY_DENTISTS | BOOLEAN | YES | 29 |
| DISPLAY_OBSERVATION | BOOLEAN | YES | 30 |
| DISPLAY_PAYMENT_METHOD | BOOLEAN | YES | 31 |
| TITLE | TEXT | YES | 32 |
| VALID_UNTIL | TIMESTAMP_NTZ | YES | 33 |
| OUTSTANDING_BALANCE | NUMBER | YES | 34 |

## Perfil por coluna
Observacao: stats completos para todo o periodo historico.
| column_name | data_type | null_count | null_pct | approx_distinct | min_value | max_value | avg_value | cnt_negative | cnt_true | cnt_false |
|---|---|---|---|---|---|---|---|---|---|---|
| ID | NUMBER | 0.0 | 0.0 | 440687.0 | 1.0 | 452497.0 | 226370.972293 | 0.0 | nan | nan |
| TOTAL_AMOUNT | NUMBER | 498.0 | 0.11 | 14596.0 | 0 | 800000000 | 194386.605238 | 0.0 | nan | nan |
| METADATA | VARIANT | 494.0 | 0.11 | nan | None | None | None | nan | nan | nan |
| CREATED_AT | TIMESTAMP_NTZ | 0.0 | 0.0 | 457410.0 | 2022-08-05 14:08:50.286000 | 2026-01-14 22:40:33.447000 | None | nan | nan | nan |
| UPDATED_AT | TIMESTAMP_NTZ | 0.0 | 0.0 | 452131.0 | 2023-01-16 19:43:56.337000 | 2026-01-14 22:41:29.824000 | None | nan | nan | nan |
| CLINIC_ID | NUMBER | 0.0 | 0.0 | 8160.0 | 62.0 | 47280.0 | 19789.667325 | 0.0 | nan | nan |
| PATIENT_ID | NUMBER | 0.0 | 0.0 | 259832.0 | 6 | 9966159 | 3878623.181603 | 0.0 | nan | nan |
| APPROVED_BY_USER_ID | NUMBER | 0.0 | 0.0 | 10518.0 | 1.0 | 74342.0 | 31149.351689 | 0.0 | nan | nan |
| DISCARDED_AT | TIMESTAMP_NTZ | 402166.0 | 88.99 | 49683.0 | 2022-09-02 14:11:51.793000 | 2026-01-14 22:06:36.601000 | None | nan | nan | nan |
| DISCOUNT_AMOUNT | NUMBER | 130440.0 | 28.86 | 3805.0 | -407 | 26885000 | 5338.800633 | 1.0 | nan | nan |
| DISPLAY_TOTAL_AMOUNT | BOOLEAN | 557.0 | 0.12 | nan | None | None | None | nan | 450317.0 | 1068.0 |
| STATUS | TEXT | 2904.0 | 0.64 | 5.0 | None | None | None | nan | nan | nan |
| DENTIST_ID | NUMBER | 268318.0 | 59.37 | 7088.0 | 2.0 | 47669.0 | 20633.478004 | 0.0 | nan | nan |
| CREATED_BY_USER_ID | NUMBER | 0.0 | 0.0 | 10518.0 | 1.0 | 74342.0 | 31149.351689 | 0.0 | nan | nan |
| REVENUE_ID | NUMBER | 451756.0 | 99.96 | 188.0 | 39.0 | 224.0 | 131.5 | 0.0 | nan | nan |
| INSTALLMENTABLE_TYPE | TEXT | 430655.0 | 95.29 | 3.0 | None | None | None | nan | nan | nan |
| INSTALLMENTABLE_ID | NUMBER | 430655.0 | 95.29 | 20546.0 | 1 | 311198 | 100041.030253 | 0.0 | nan | nan |
| FINANCIAL_REGISTRY_ID | NUMBER | 451942.0 | 100.0 | 0.0 | nan | nan | nan | 0.0 | nan | nan |
| COMMISSION_FORMAT | TEXT | 240929.0 | 53.31 | 3.0 | None | None | None | nan | nan | nan |
| OBSERVATIONS | TEXT | 100737.0 | 22.29 | 30597.0 | None | None | None | nan | nan | nan |
| DISPLAY_PROCEDURE_AMOUNT | BOOLEAN | 91473.0 | 20.24 | nan | None | None | None | nan | 356558.0 | 3911.0 |
| CREATION_SOURCE | TEXT | 217692.0 | 48.17 | 3.0 | None | None | None | nan | nan | nan |
| DISCOUNT_TYPE | TEXT | 180585.0 | 39.96 | 2.0 | None | None | None | nan | nan | nan |
| DISPLAY_DISCOUNT | BOOLEAN | 214814.0 | 47.53 | nan | None | None | None | nan | 234395.0 | 2733.0 |
| DISPLAY_DENTISTS | BOOLEAN | 214814.0 | 47.53 | nan | None | None | None | nan | 234757.0 | 2371.0 |
| DISPLAY_OBSERVATION | BOOLEAN | 214814.0 | 47.53 | nan | None | None | None | nan | 234770.0 | 2358.0 |
| DISPLAY_PAYMENT_METHOD | BOOLEAN | 214814.0 | 47.53 | nan | None | None | None | nan | 231681.0 | 5447.0 |
| TITLE | TEXT | 311059.0 | 68.83 | 10292.0 | None | None | None | nan | nan | nan |
| VALID_UNTIL | TIMESTAMP_NTZ | 440894.0 | 97.56 | 332.0 | 2025-07-01 03:00:00 | 2825-07-29 03:00:00 | None | nan | nan | nan |
| OUTSTANDING_BALANCE | NUMBER | 354748.0 | 78.49 | 6347.0 | -600000 | 264000000 | 177980.236589 | 171.0 | nan | nan |

## Valores mais frequentes (TEXT)

### STATUS
| VALUE | CNT |
|---|---|
| finished | 257224 |
| pending | 77298 |
| draft | 72350 |
| created | 41843 |
| <NULL> | 2904 |
| analyzing | 323 |

#### Drift temporal (STATUS)
Primeira aparicao por status:
- `pending`: 2022-08-05
- `finished`: 2022-09-14
- `draft`: 2023-08-29
- `created`: 2023-11-04
- `analyzing`: 2023-02-27

Mudancas relevantes:
- `draft` passa a **crescer fortemente** a partir de 2024-06/07.
- `created` ganha peso apenas a partir de 2025-05.
- `pending` perde participacao a partir de 2024-07.

### INSTALLMENTABLE_TYPE
| VALUE | CNT |
|---|---|
| <NULL> | 430655 |
| Revenue | 19547 |
| Credit | 1387 |
| PaymentBook | 353 |

### COMMISSION_FORMAT
| VALUE | CNT |
|---|---|
| <NULL> | 240929 |
| by_procedure | 138560 |
| none | 70500 |
| fixed | 1953 |

### OBSERVATIONS
| VALUE | CNT |
|---|---|
|  | 317655 |
| <NULL> | 100737 |
| Dinheiro  | 110 |
| Pix | 93 |
| Formas de pagamento: dinheiro, pix, crédito ou débito. Parcelamento em até 12X no cartão de crédito com acréscimo da taxa da maquina.
Este orçamento tem validade de 90 dias a partir da data de hoje.
Parcelamento através de boleto através da financeira CAPIM. | 79 |
| Pix  | 69 |
| Orçamento válido por 90 dias. | 68 |
| teste teste  | 59 |
| Crédito  | 55 |
| 
 | 45 |
| DINHEIRO | 44 |
| teste  | 43 |
| teste | 42 |
| Orçamento válido por 15 dias | 40 |
| Formas de pagamento: dinheiro, pix, crédito ou débito. Parcelamento em até 12X no cartão de crédito com acréscimo da taxa da maquina.
Este orçamento tem validade de 90 dias a partir da data de hoje. | 36 |

### CREATION_SOURCE
| VALUE | CNT |
|---|---|
| <NULL> | 217692 |
| budgets_index | 176000 |
| treatment_plan | 58053 |
| tutorial | 197 |

Observacao temporal:
- A partir de **2025-05**, budgets `created` com `creation_source = NULL` exibem **maior conversao** para registry/ops do que `creation_source != NULL` (detalhes em `docs/reference/BUDGETS_METADATA_CHECKOUTS_V1.md`).

### DISCOUNT_TYPE
| VALUE | CNT |
|---|---|
| amount | 270018 |
| <NULL> | 180585 |
| percentage | 1339 |

### TITLE
| VALUE | CNT |
|---|---|
| <NULL> | 311059 |
|  | 121779 |
| Orçamento | 325 |
| PLANO DE TRATAMENTO | 246 |
| ORÇAMENTO | 220 |
| Orçamento  | 158 |
| orçamento | 135 |
| ORÇAMENTO  | 102 |
| Limpeza | 98 |
| Plano de tratamento | 82 |
| plano de tratamento | 81 |
| LIMPEZA | 80 |
| Plano de Tratamento | 79 |
| manu | 76 |
| pilates | 71 |

## Flags BOOLEAN (distribuicao)

### DISPLAY_TOTAL_AMOUNT
| NULL_COUNT | CNT_TRUE | CNT_FALSE |
|---|---|---|
| 557 | 450317 | 1068 |

### DISPLAY_PROCEDURE_AMOUNT
| NULL_COUNT | CNT_TRUE | CNT_FALSE |
|---|---|---|
| 91473 | 356558 | 3911 |

### DISPLAY_DISCOUNT
| NULL_COUNT | CNT_TRUE | CNT_FALSE |
|---|---|---|
| 214814 | 234395 | 2733 |

### DISPLAY_DENTISTS
| NULL_COUNT | CNT_TRUE | CNT_FALSE |
|---|---|---|
| 214814 | 234757 | 2371 |

### DISPLAY_OBSERVATION
| NULL_COUNT | CNT_TRUE | CNT_FALSE |
|---|---|---|
| 214814 | 234770 | 2358 |

### DISPLAY_PAYMENT_METHOD
| NULL_COUNT | CNT_TRUE | CNT_FALSE |
|---|---|---|
| 214814 | 231681 | 5447 |

## Escala dos amounts (possivel divisao por 100)
Abaixo, stats no valor bruto e dividido por 100, para avaliar escala em reais.

### DISCOUNT_AMOUNT
| ROW_COUNT | NULL_COUNT | MIN_VALUE | MAX_VALUE | AVG_VALUE | MIN_VALUE_DIV_100 | MAX_VALUE_DIV_100 | AVG_VALUE_DIV_100 | CNT_DIVISIBLE_100 |
|---|---|---|---|---|---|---|---|---|
| 451942 | 130440 | -407 | 26885000 | 5338.800633 | -4.07 | 268850.0 | 53.388006326555 | 317678 |

### TOTAL_AMOUNT
| ROW_COUNT | NULL_COUNT | MIN_VALUE | MAX_VALUE | AVG_VALUE | MIN_VALUE_DIV_100 | MAX_VALUE_DIV_100 | AVG_VALUE_DIV_100 | CNT_DIVISIBLE_100 |
|---|---|---|---|---|---|---|---|---|
| 451942 | 498 | 0 | 800000000 | 194386.605238 | 0.0 | 8000000.0 | 1943.866052378590 | 438063 |

### OUTSTANDING_BALANCE
| ROW_COUNT | NULL_COUNT | MIN_VALUE | MAX_VALUE | AVG_VALUE | MIN_VALUE_DIV_100 | MAX_VALUE_DIV_100 | AVG_VALUE_DIV_100 | CNT_DIVISIBLE_100 |
|---|---|---|---|---|---|---|---|---|
| 451942 | 354748 | -600000 | 264000000 | 177980.236589 | -6000.0 | 2640000.0 | 1779.802365886783 | 94149 |

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2022-08-01 | 54 |
| 2022-09-01 | 29 |
| 2022-10-01 | 46 |
| 2022-11-01 | 9 |
| 2022-12-01 | 18 |
| 2023-01-01 | 143 |
| 2023-02-01 | 250 |
| 2023-03-01 | 489 |
| 2023-04-01 | 479 |
| 2023-05-01 | 1224 |
| 2023-06-01 | 1137 |
| 2023-07-01 | 1914 |
| 2023-08-01 | 2776 |
| 2023-09-01 | 3530 |
| 2023-10-01 | 4141 |
| 2023-11-01 | 4854 |
| 2023-12-01 | 5318 |
| 2024-01-01 | 8304 |
| 2024-02-01 | 8889 |
| 2024-03-01 | 10291 |
| 2024-04-01 | 13441 |
| 2024-05-01 | 14847 |
| 2024-06-01 | 14866 |
| 2024-07-01 | 16663 |
| 2024-08-01 | 16557 |
| 2024-09-01 | 16242 |
| 2024-10-01 | 17042 |
| 2024-11-01 | 15718 |
| 2024-12-01 | 14343 |
| 2025-01-01 | 17466 |
| 2025-02-01 | 17542 |
| 2025-03-01 | 17069 |
| 2025-04-01 | 18899 |
| 2025-05-01 | 20256 |
| 2025-06-01 | 19083 |
| 2025-07-01 | 22928 |
| 2025-08-01 | 21619 |
| 2025-09-01 | 23990 |
| 2025-10-01 | 25103 |
| 2025-11-01 | 23023 |
| 2025-12-01 | 21237 |
| 2026-01-01 | 10113 |

## METADATA (VARIANT) ??? paths e tipos
Tabela completa de paths (recursive flatten).

### Drift temporal do METADATA (alto nivel)
- `procedure_commissions`: passa de ~0% ate 2024-05 para **~100% em 2024-08**.
- `checkouts` e `last_step`: quase ausentes ate 2024-11; sobem em 2025-02 (~45%) e ficam **~100% a partir de 2025-03**.
- `metadata` nulo tem pico pequeno em **2024-12/2025-01** e depois volta a ~0%.
- Detalhes e efeitos operacionais: `docs/reference/BUDGETS_METADATA_CHECKOUTS_V1.md`.
| PATH | VALUE_TYPE | CNT | APPROX_DISTINCT |
|---|---|---|---|
| procedures | ARRAY | 451448 | 434632 |
| procedures[0] | OBJECT | 448263 | 431258 |
| procedures[0].tooth | VARCHAR | 448256 | 59 |
| procedures[0].name | VARCHAR | 448256 | 34764 |
| procedures[0].id | VARCHAR | 448228 | 410040 |
| procedures[0].amount | DECIMAL | 441921 | 6003 |
| procedures[0].tooth_surfaces | ARRAY | 422314 | 690 |
| procedure_commissions | ARRAY | 353923 | 90821 |
| procedures[0].procedure_type_id | INTEGER | 350735 | 78980 |
| procedures[0].commission | OBJECT | 259394 | 101437 |
| procedures[0].dentist_id | INTEGER | 256272 | 6759 |
| procedures[0].commission.procedure_type_id | INTEGER | 235977 | 60307 |
| procedures[0].dentist_name | VARCHAR | 232682 | 6922 |
| procedures[0].commission.amount | DECIMAL | 232542 | 1085 |
| checkouts | ARRAY | 232280 | 74688 |
| last_step | INTEGER | 232268 | 3 |
| procedures[1] | OBJECT | 229666 | 215648 |
| procedures[1].name | VARCHAR | 229659 | 23700 |
| procedures[1].tooth | VARCHAR | 229659 | 59 |
| procedures[1].id | VARCHAR | 229640 | 211634 |
| procedures[1].amount | DECIMAL | 225819 | 3305 |
| procedures[1].tooth_surfaces | ARRAY | 220998 | 584 |
| procedures[0].commission.dentist_id | INTEGER | 210520 | 5915 |
| procedures[0].commission.type | VARCHAR | 197100 | 41429 |
| procedures[1].procedure_type_id | INTEGER | 187090 | 54839 |
| procedures[2] | OBJECT | 156559 | 151455 |
| procedures[2].name | VARCHAR | 156556 | 17855 |
| procedures[2].tooth | VARCHAR | 156556 | 59 |
| procedures[2].id | VARCHAR | 156540 | 146062 |
| procedures[2].amount | DECIMAL | 153979 | 2505 |
| procedures[2].tooth_surfaces | ARRAY | 152781 | 459 |
| procedures[1].commission | OBJECT | 144183 | 66906 |
| procedure_commissions[0] | OBJECT | 142493 | 56516 |
| procedure_commissions[0].amount | DECIMAL | 142491 | 1140 |
| procedure_commissions[0].procedure_type_id | INTEGER | 142462 | 40108 |
| procedures[1].dentist_id | INTEGER | 137565 | 5473 |
| procedures[1].commission.amount | DECIMAL | 131050 | 637 |
| procedures[2].procedure_type_id | INTEGER | 129152 | 40555 |
| procedures[1].commission.procedure_type_id | INTEGER | 126531 | 41878 |
| procedures[1].dentist_name | VARCHAR | 126276 | 5560 |
| procedures[3] | OBJECT | 118888 | 113104 |
| procedures[3].tooth | VARCHAR | 118886 | 59 |
| procedures[3].name | VARCHAR | 118886 | 13910 |
| procedures[3].id | VARCHAR | 118874 | 111666 |
| procedures[3].amount | DECIMAL | 118008 | 1965 |
| procedures[3].tooth_surfaces | ARRAY | 116858 | 439 |
| checkouts[0] | OBJECT | 110827 | 69727 |
| checkouts[0].type | VARCHAR | 110827 | 2 |
| checkouts[0].total_amount | DECIMAL | 110780 | 5650 |
| procedures[1].commission.dentist_id | INTEGER | 110773 | 4792 |
| checkouts[0].financial_operations_quantity | INTEGER | 110672 | 24 |
| checkouts[0].payment_method | VARCHAR | 110470 | 8 |
| checkouts[0].base_due_date | VARCHAR | 110060 | 678 |
| procedures[1].commission.type | VARCHAR | 108399 | 29858 |
| procedure_commissions[0].dentist_id | INTEGER | 105846 | 4846 |
| procedures[2].commission | OBJECT | 100417 | 47394 |
| procedures[3].procedure_type_id | INTEGER | 98490 | 31304 |
| procedures[2].dentist_id | INTEGER | 95002 | 4662 |
| procedures[2].commission.amount | DECIMAL | 91551 | 403 |
| procedures[4].tooth | VARCHAR | 91546 | 59 |
| procedures[4].name | VARCHAR | 91546 | 11371 |
| procedures[4] | OBJECT | 91546 | 83473 |
| procedures[4].id | VARCHAR | 91539 | 84252 |
| procedures[4].amount | DECIMAL | 91277 | 1699 |
| procedures[4].tooth_surfaces | ARRAY | 90124 | 389 |
| procedures[2].dentist_name | VARCHAR | 87476 | 4622 |
| procedures[2].commission.procedure_type_id | INTEGER | 86723 | 30786 |
| commission_amount | DECIMAL | 86228 | 1903 |
| procedures[3].commission | OBJECT | 76843 | 36258 |
| procedures[4].procedure_type_id | INTEGER | 75940 | 24856 |
| procedures[2].commission.dentist_id | INTEGER | 75411 | 4132 |
| procedures[2].commission.type | VARCHAR | 74801 | 21840 |
| procedure_commissions[1].amount | DECIMAL | 74697 | 624 |
| procedure_commissions[1] | OBJECT | 74697 | 36231 |
| procedure_commissions[1].procedure_type_id | INTEGER | 74671 | 27424 |
| procedures[5].name | VARCHAR | 73262 | 9216 |
| procedures[5].tooth | VARCHAR | 73262 | 59 |
| procedures[5] | OBJECT | 73262 | 68843 |
| procedures[5].id | VARCHAR | 73258 | 68800 |
| procedures[5].amount | DECIMAL | 73015 | 1456 |
| procedures[3].dentist_id | INTEGER | 72329 | 4121 |
| procedures[5].tooth_surfaces | ARRAY | 72130 | 354 |
| procedures[3].commission.amount | DECIMAL | 70083 | 256 |
| procedures[3].dentist_name | VARCHAR | 66678 | 4113 |
| procedures[3].commission.procedure_type_id | INTEGER | 65898 | 23736 |
| procedures[5].procedure_type_id | INTEGER | 60979 | 20760 |
| procedures[4].commission | OBJECT | 59386 | 28133 |
| procedures[6] | OBJECT | 58594 | 54964 |
| procedures[6].name | VARCHAR | 58594 | 7725 |
| procedures[6].tooth | VARCHAR | 58594 | 59 |
| procedures[6].id | VARCHAR | 58590 | 54505 |
| procedures[6].amount | DECIMAL | 58313 | 1278 |
| procedures[6].tooth_surfaces | ARRAY | 57790 | 323 |
| procedures[3].commission.dentist_id | INTEGER | 57064 | 3656 |
| procedures[3].commission.type | VARCHAR | 56889 | 16690 |
| procedures[4].dentist_id | INTEGER | 55757 | 3656 |
| procedures[4].commission.amount | DECIMAL | 54164 | 202 |
| procedure_commissions[1].dentist_id | INTEGER | 53480 | 3750 |
| procedures[4].dentist_name | VARCHAR | 51483 | 3596 |
| procedure_commissions[2] | OBJECT | 51414 | 26010 |
| procedure_commissions[2].amount | DECIMAL | 51413 | 381 |
| procedure_commissions[2].procedure_type_id | INTEGER | 51389 | 20286 |
| procedures[4].commission.procedure_type_id | INTEGER | 50622 | 19102 |
| procedures[6].procedure_type_id | INTEGER | 48876 | 17273 |
| procedures[5].commission | OBJECT | 47767 | 23263 |
| procedures[7].name | VARCHAR | 47539 | 6730 |
| procedures[7] | OBJECT | 47539 | 45013 |
| procedures[7].tooth | VARCHAR | 47539 | 59 |
| procedures[7].id | VARCHAR | 47537 | 43900 |
| procedures[7].amount | DECIMAL | 47049 | 1121 |
| procedures[7].tooth_surfaces | ARRAY | 46930 | 303 |
| procedures[5].dentist_id | INTEGER | 44809 | 3288 |
| procedures[0].tooth_surfaces[0] | VARCHAR | 44249 | 8 |
| procedures[4].commission.dentist_id | INTEGER | 43770 | 3224 |
| procedures[4].commission.type | VARCHAR | 43643 | 13091 |
| procedures[5].commission.amount | DECIMAL | 43589 | 164 |
| procedures[5].dentist_name | VARCHAR | 41410 | 3254 |
| procedures[5].commission.procedure_type_id | INTEGER | 40633 | 15518 |
| procedures[7].procedure_type_id | INTEGER | 39855 | 14947 |
| procedure_commissions[3] | OBJECT | 39298 | 20030 |
| procedure_commissions[3].amount | DECIMAL | 39298 | 252 |
| procedure_commissions[3].procedure_type_id | INTEGER | 39276 | 15764 |
| procedures[8] | OBJECT | 38429 | 36072 |
| procedures[8].name | VARCHAR | 38429 | 5850 |
| procedures[8].tooth | VARCHAR | 38429 | 58 |
| procedures[8].id | VARCHAR | 38428 | 36159 |
| procedures[6].commission | OBJECT | 38345 | 18960 |
| procedures[8].amount | DECIMAL | 38254 | 1002 |
| procedures[8].tooth_surfaces | ARRAY | 37917 | 268 |
| procedure_commissions[2].dentist_id | INTEGER | 36524 | 3182 |
| procedures[6].dentist_id | INTEGER | 36012 | 2986 |
| procedures[1].tooth_surfaces[0] | VARCHAR | 35956 | 8 |
| procedures[5].commission.dentist_id | INTEGER | 35116 | 2883 |
| procedures[5].commission.type | VARCHAR | 35051 | 10743 |
| procedures[6].commission.amount | DECIMAL | 35016 | 145 |
| procedures[6].dentist_name | VARCHAR | 33261 | 2959 |
| procedures[6].commission.procedure_type_id | INTEGER | 32549 | 12686 |
| procedures[8].procedure_type_id | INTEGER | 32237 | 12860 |
| procedures[7].commission | OBJECT | 31318 | 15435 |
| procedures[9].tooth | VARCHAR | 31178 | 58 |
| procedures[9] | OBJECT | 31178 | 29810 |
| procedures[9].name | VARCHAR | 31178 | 4956 |
| procedures[9].id | VARCHAR | 31177 | 29239 |
| procedures[9].amount | DECIMAL | 31012 | 906 |
| procedures[9].tooth_surfaces | ARRAY | 30821 | 253 |
| procedure_commissions[4] | OBJECT | 30497 | 14948 |
| procedure_commissions[4].amount | DECIMAL | 30497 | 196 |
| procedure_commissions[4].procedure_type_id | INTEGER | 30481 | 12391 |
| procedures[2].tooth_surfaces[0] | VARCHAR | 29536 | 8 |
| procedures[7].dentist_id | INTEGER | 29374 | 2715 |
| procedures[7].commission.amount | DECIMAL | 28598 | 120 |
| procedures[6].commission.dentist_id | INTEGER | 28118 | 2632 |
| procedures[6].commission.type | VARCHAR | 28086 | 8927 |
| procedure_commissions[3].dentist_id | INTEGER | 27791 | 2805 |
| procedures[7].dentist_name | VARCHAR | 27151 | 2676 |
| procedures[7].commission.procedure_type_id | INTEGER | 26540 | 11090 |
| procedures[9].procedure_type_id | INTEGER | 26245 | 10785 |
| procedures[0].tooth_surfaces | NULL_VALUE | 25942 | 1 |
| procedures[8].commission | OBJECT | 25421 | 13097 |
| procedures[10].name | VARCHAR | 24917 | 4309 |
| procedures[10].tooth | VARCHAR | 24917 | 58 |
| procedures[10] | OBJECT | 24917 | 23293 |
| procedures[10].id | VARCHAR | 24916 | 23346 |
| procedures[3].tooth_surfaces[0] | VARCHAR | 24898 | 8 |
| procedures[10].amount | INTEGER | 24770 | 811 |
| procedures[10].tooth_surfaces | ARRAY | 24598 | 222 |
| procedure_commissions[5] | OBJECT | 24496 | 12337 |
| procedure_commissions[5].amount | DECIMAL | 24496 | 160 |
| procedure_commissions[5].procedure_type_id | INTEGER | 24482 | 10084 |
| procedures[8].dentist_id | INTEGER | 23825 | 2450 |
| procedures[8].commission.amount | DECIMAL | 23232 | 106 |
| procedures[7].commission.dentist_id | INTEGER | 22908 | 2358 |
| procedures[7].commission.type | VARCHAR | 22896 | 7514 |
| procedures[8].dentist_name | VARCHAR | 22052 | 2419 |
| procedure_commissions[4].dentist_id | INTEGER | 21619 | 2494 |
| procedures[8].commission.procedure_type_id | INTEGER | 21491 | 9533 |
| procedures[10].procedure_type_id | INTEGER | 21094 | 8998 |
| procedures[9].commission | OBJECT | 20735 | 11103 |
| procedures[4].tooth_surfaces[0] | VARCHAR | 20692 | 8 |
| procedures[11].name | VARCHAR | 20133 | 3740 |
| procedures[11].id | VARCHAR | 20133 | 18660 |
| procedures[11].tooth | VARCHAR | 20133 | 56 |
| procedures[11] | OBJECT | 20133 | 19122 |
| procedures[11].amount | INTEGER | 20003 | 727 |
| procedures[11].tooth_surfaces | ARRAY | 19892 | 216 |
| procedure_commissions[6] | OBJECT | 19611 | 10302 |
| procedure_commissions[6].amount | DECIMAL | 19611 | 135 |
| procedure_commissions[6].procedure_type_id | INTEGER | 19599 | 8479 |
| procedures[9].dentist_id | INTEGER | 19385 | 2236 |
| procedures[9].commission.amount | DECIMAL | 18972 | 96 |
| procedures[8].commission.type | VARCHAR | 18536 | 6430 |
| procedures[8].commission.dentist_id | INTEGER | 18534 | 2102 |
| procedures[9].dentist_name | VARCHAR | 17922 | 2201 |
| procedures[0].tooth_surfaces[1] | VARCHAR | 17603 | 8 |
| procedures[9].commission.procedure_type_id | INTEGER | 17517 | 8187 |
| procedure_commissions[5].dentist_id | INTEGER | 17407 | 2248 |
| procedures[11].procedure_type_id | INTEGER | 17072 | 7659 |
| procedures[5].tooth_surfaces[0] | VARCHAR | 16923 | 8 |
| procedures[10].commission | OBJECT | 16682 | 9040 |
| procedures[12].tooth | VARCHAR | 16290 | 57 |
| procedures[12].name | VARCHAR | 16290 | 3230 |
| procedures[12] | OBJECT | 16290 | 14991 |
| procedures[12].id | VARCHAR | 16290 | 15211 |
| procedures[12].amount | INTEGER | 16167 | 695 |
| procedures[12].tooth_surfaces | ARRAY | 16104 | 174 |
| procedure_commissions[7].amount | DECIMAL | 15926 | 123 |
| procedure_commissions[7] | OBJECT | 15926 | 8660 |
| procedure_commissions[7].procedure_type_id | INTEGER | 15920 | 7151 |
| procedures[10].dentist_id | INTEGER | 15596 | 1999 |
| procedures[10].commission.amount | DECIMAL | 15272 | 86 |
| procedures[9].commission.type | VARCHAR | 15135 | 5341 |
| procedures[9].commission.dentist_id | INTEGER | 15032 | 1901 |
| procedures[10].dentist_name | VARCHAR | 14413 | 1919 |
| procedures[10].commission.procedure_type_id | INTEGER | 14028 | 6667 |
| procedure_commissions[6].dentist_id | INTEGER | 13976 | 2062 |
| procedures[12].procedure_type_id | INTEGER | 13812 | 6639 |
| procedures[6].tooth_surfaces[0] | VARCHAR | 13737 | 8 |
| procedures[11].commission | OBJECT | 13470 | 7420 |
| checkouts[1].type | VARCHAR | 13343 | 2 |
| checkouts[1] | OBJECT | 13343 | 12870 |
| checkouts[1].total_amount | DECIMAL | 13338 | 2262 |
| checkouts[1].payment_method | VARCHAR | 13330 | 8 |
| checkouts[1].financial_operations_quantity | INTEGER | 13319 | 24 |
| checkouts[1].base_due_date | VARCHAR | 13262 | 452 |
| procedures[13] | OBJECT | 13246 | 12704 |
| procedures[13].tooth | VARCHAR | 13246 | 54 |
| procedures[13].id | VARCHAR | 13246 | 12448 |
| procedures[13].name | VARCHAR | 13246 | 2756 |
| procedures[13].amount | INTEGER | 13131 | 632 |
| procedures[13].tooth_surfaces | ARRAY | 13073 | 177 |
| procedure_commissions[8].amount | DECIMAL | 12932 | 101 |
| procedure_commissions[8] | OBJECT | 12932 | 7377 |
| procedure_commissions[8].procedure_type_id | INTEGER | 12927 | 6173 |
| procedures[1].tooth_surfaces[1] | VARCHAR | 12865 | 8 |
| procedures[11].dentist_id | INTEGER | 12607 | 1765 |
| procedures[11].commission.amount | DECIMAL | 12330 | 56 |
| procedures[10].commission.type | VARCHAR | 12118 | 4499 |
| procedures[10].commission.dentist_id | INTEGER | 12025 | 1701 |
| procedures[11].dentist_name | VARCHAR | 11640 | 1696 |
| procedure_commissions[7].dentist_id | INTEGER | 11415 | 1879 |
| procedures[11].commission.procedure_type_id | INTEGER | 11348 | 5673 |
| procedures[13].procedure_type_id | INTEGER | 11236 | 5622 |
| procedures[7].tooth_surfaces[0] | VARCHAR | 11122 | 8 |
| procedures[12].commission | OBJECT | 10915 | 6013 |
| procedures[14].id | VARCHAR | 10799 | 9745 |
| procedures[14] | OBJECT | 10799 | 10369 |
| procedures[14].tooth | VARCHAR | 10799 | 55 |
| procedures[14].name | VARCHAR | 10799 | 2478 |
| procedures[14].amount | INTEGER | 10694 | 574 |
| procedures[14].tooth_surfaces | ARRAY | 10654 | 142 |
| procedure_commissions[9] | OBJECT | 10535 | 6066 |
| procedure_commissions[9].amount | DECIMAL | 10535 | 95 |
| procedure_commissions[9].procedure_type_id | INTEGER | 10531 | 5212 |
| procedure_commissions[0].percentage | DECIMAL | 10486 | 76 |
| procedures[12].dentist_id | INTEGER | 10204 | 1598 |
| procedures[12].commission.amount | DECIMAL | 10012 | 56 |
| procedures[11].commission.type | VARCHAR | 9803 | 3782 |
| procedures[11].commission.dentist_id | INTEGER | 9680 | 1468 |
| procedures[2].tooth_surfaces[1] | VARCHAR | 9581 | 8 |
| procedures[12].dentist_name | VARCHAR | 9428 | 1519 |
| procedure_commissions[8].dentist_id | INTEGER | 9298 | 1718 |
| procedures[12].commission.procedure_type_id | INTEGER | 9186 | 4793 |
| procedures[14].procedure_type_id | INTEGER | 9158 | 4718 |
| procedures[13].commission | OBJECT | 8885 | 5173 |
| procedures[8].tooth_surfaces[0] | VARCHAR | 8862 | 8 |
| procedures[15].tooth | VARCHAR | 8814 | 50 |
| procedures[15].name | VARCHAR | 8814 | 2154 |
| procedures[15] | OBJECT | 8814 | 8341 |
| procedures[15].id | VARCHAR | 8814 | 8145 |
| procedures[15].amount | INTEGER | 8720 | 517 |
| procedures[15].tooth_surfaces | ARRAY | 8716 | 126 |
| procedures[1].tooth_surfaces | NULL_VALUE | 8661 | 1 |
| procedure_commissions[10] | OBJECT | 8521 | 5095 |
| procedure_commissions[10].amount | DECIMAL | 8520 | 82 |
| procedure_commissions[10].procedure_type_id | INTEGER | 8518 | 4438 |
| procedures[13].dentist_id | INTEGER | 8278 | 1400 |
| procedures[13].commission.amount | INTEGER | 8165 | 46 |
| procedures[12].commission.type | VARCHAR | 7969 | 3142 |
| procedures[12].commission.dentist_id | INTEGER | 7851 | 1317 |
| procedures[3].tooth_surfaces[1] | VARCHAR | 7789 | 8 |
| procedures[13].dentist_name | VARCHAR | 7645 | 1325 |
| procedure_commissions[9].dentist_id | INTEGER | 7550 | 1530 |
| procedures[15].procedure_type_id | INTEGER | 7490 | 4035 |
| procedures[13].commission.procedure_type_id | INTEGER | 7486 | 4106 |
| procedures[0].commission | NULL_VALUE | 7379 | 1 |
| procedures[14].commission | OBJECT | 7235 | 4227 |
| procedures[16].tooth | VARCHAR | 7188 | 50 |
| procedures[16].id | VARCHAR | 7188 | 6694 |
| procedures[16] | OBJECT | 7188 | 6654 |
| procedures[16].name | VARCHAR | 7188 | 1908 |
| procedures[9].tooth_surfaces[0] | VARCHAR | 7167 | 8 |
| procedures[16].amount | INTEGER | 7095 | 452 |
| procedures[16].tooth_surfaces | ARRAY | 7094 | 120 |
| procedure_commissions[11] | OBJECT | 6861 | 4245 |
| procedure_commissions[11].procedure_type_id | INTEGER | 6858 | 3637 |
| procedure_commissions[11].amount | DECIMAL | 6798 | 52 |
| procedures[14].dentist_id | INTEGER | 6749 | 1241 |
| procedures[14].commission.amount | INTEGER | 6652 | 39 |
| procedures[13].commission.type | VARCHAR | 6482 | 2721 |
| procedures[13].commission.dentist_id | INTEGER | 6366 | 1139 |
| procedures[4].tooth_surfaces[1] | VARCHAR | 6308 | 8 |
| procedures[14].dentist_name | VARCHAR | 6232 | 1162 |
| procedure_commissions[0].type | VARCHAR | 6225 | 1684 |
| procedures[0].dentist_id | NULL_VALUE | 6199 | 1 |
| procedure_commissions[10].dentist_id | INTEGER | 6129 | 1361 |
| procedures[16].procedure_type_id | INTEGER | 6105 | 3385 |
| procedures[14].commission.procedure_type_id | INTEGER | 6065 | 3385 |
| procedures[0].amount | INTEGER | 6037 | 534 |
| procedures[17].id | VARCHAR | 5954 | 5382 |
| procedures[17] | OBJECT | 5954 | 5509 |
| procedures[17].tooth | VARCHAR | 5954 | 49 |
| procedures[17].name | VARCHAR | 5954 | 1663 |
| procedures[15].commission | OBJECT | 5907 | 3485 |
| procedures[17].tooth_surfaces | ARRAY | 5886 | 106 |
| procedures[17].amount | INTEGER | 5870 | 430 |
| procedures[0].tooth_surfaces[2] | VARCHAR | 5636 | 8 |
| procedures[10].tooth_surfaces[0] | VARCHAR | 5630 | 8 |
| procedures[15].dentist_id | INTEGER | 5499 | 1097 |
| procedure_commissions[12] | OBJECT | 5495 | 3442 |
| procedure_commissions[12].procedure_type_id | INTEGER | 5493 | 3089 |
| procedures[15].commission.amount | INTEGER | 5436 | 35 |
| procedures[14].commission.type | VARCHAR | 5258 | 2248 |
| procedures[5].tooth_surfaces[1] | VARCHAR | 5205 | 8 |
| procedures[14].commission.dentist_id | INTEGER | 5171 | 992 |
| procedures[15].dentist_name | VARCHAR | 5076 | 1016 |
| procedures[17].procedure_type_id | INTEGER | 5043 | 2932 |
| procedures[15].commission.procedure_type_id | INTEGER | 4955 | 2912 |
| procedure_commissions[11].dentist_id | INTEGER | 4937 | 1215 |
| procedures[18] | OBJECT | 4883 | 4479 |
| procedures[18].tooth | VARCHAR | 4883 | 47 |
| procedures[18].name | VARCHAR | 4883 | 1466 |
| procedures[18].id | VARCHAR | 4883 | 4477 |
| procedures[0].commission.dentist_id | NULL_VALUE | 4823 | 1 |
| procedures[16].commission | OBJECT | 4816 | 2982 |
| procedures[0].dentist_name | NULL_VALUE | 4815 | 1 |
| procedures[18].tooth_surfaces | ARRAY | 4813 | 88 |
| procedures[18].amount | INTEGER | 4803 | 375 |
| checkouts[0].point_of_sale_id | VARCHAR | 4712 | 380 |
| checkouts[0].card_brand | VARCHAR | 4610 | 14 |
| procedure_commissions[12].amount | INTEGER | 4577 | 52 |
| procedures[16].dentist_id | INTEGER | 4496 | 959 |
| procedures[11].tooth_surfaces[0] | VARCHAR | 4468 | 8 |
| procedure_commissions[13] | OBJECT | 4464 | 2902 |
| procedure_commissions[13].amount | INTEGER | 4464 | 43 |
| procedure_commissions[13].procedure_type_id | INTEGER | 4463 | 2604 |
| procedures[16].commission.amount | INTEGER | 4424 | 27 |
| procedures[15].commission.type | VARCHAR | 4298 | 1879 |
| procedures[6].tooth_surfaces[1] | VARCHAR | 4264 | 8 |
| procedures[1].dentist_id | NULL_VALUE | 4220 | 1 |
| procedures[15].commission.dentist_id | INTEGER | 4210 | 862 |
| procedures[16].dentist_name | VARCHAR | 4151 | 881 |
| procedures[18].procedure_type_id | INTEGER | 4124 | 2507 |
| procedure_commissions[1].percentage | DECIMAL | 4085 | 48 |
| procedures[16].commission.procedure_type_id | INTEGER | 4053 | 2459 |
| procedures[1].commission | NULL_VALUE | 4050 | 1 |
| procedures[19].name | VARCHAR | 4023 | 1256 |
| procedures[19] | OBJECT | 4023 | 3839 |
| procedures[19].tooth | VARCHAR | 4023 | 42 |
| procedures[19].id | VARCHAR | 4023 | 3696 |
| procedures[19].tooth_surfaces | ARRAY | 3963 | 77 |
| procedures[19].amount | INTEGER | 3950 | 341 |
| procedures[17].commission | OBJECT | 3945 | 2447 |
| procedure_commissions[12].dentist_id | INTEGER | 3941 | 1061 |
| procedures[2].tooth_surfaces | NULL_VALUE | 3775 | 1 |
| procedures[1].tooth_surfaces[2] | VARCHAR | 3719 | 8 |
| procedures[17].dentist_id | INTEGER | 3700 | 844 |
| procedure_commissions[14].amount | INTEGER | 3663 | 37 |
| procedure_commissions[14] | OBJECT | 3663 | 2439 |
| procedure_commissions[14].procedure_type_id | INTEGER | 3662 | 2207 |
| procedures[17].commission.amount | INTEGER | 3638 | 28 |
| procedures[1].commission.dentist_id | NULL_VALUE | 3544 | 1 |
| procedures[1].dentist_name | NULL_VALUE | 3535 | 1 |
| procedures[12].tooth_surfaces[0] | VARCHAR | 3504 | 8 |
| procedures[16].commission.type | VARCHAR | 3495 | 1624 |
| procedures[7].tooth_surfaces[1] | VARCHAR | 3491 | 8 |
| procedures[1].amount | INTEGER | 3490 | 365 |
| procedures[16].commission.dentist_id | INTEGER | 3448 | 745 |
| procedures[17].dentist_name | VARCHAR | 3407 | 759 |
| procedures[19].procedure_type_id | INTEGER | 3396 | 2135 |
| procedures[17].commission.procedure_type_id | INTEGER | 3306 | 2022 |
| procedures[20] | OBJECT | 3253 | 3038 |
| procedures[20].name | VARCHAR | 3253 | 1102 |
| procedures[20].tooth | VARCHAR | 3253 | 38 |
| procedures[20].id | VARCHAR | 3253 | 2951 |
| procedures[18].commission | OBJECT | 3213 | 2003 |
| procedures[20].tooth_surfaces | ARRAY | 3209 | 69 |
| procedure_commissions[13].dentist_id | INTEGER | 3194 | 930 |
| procedures[20].amount | INTEGER | 3190 | 283 |
| procedures[2].dentist_id | NULL_VALUE | 3113 | 1 |
| procedures[18].dentist_id | INTEGER | 3013 | 730 |
| procedures[2].commission | NULL_VALUE | 2991 | 1 |
| procedure_commissions[15].amount | INTEGER | 2983 | 33 |
| procedure_commissions[15] | OBJECT | 2983 | 2072 |
| procedure_commissions[15].procedure_type_id | INTEGER | 2982 | 1858 |
| procedures[18].commission.amount | INTEGER | 2951 | 21 |
| procedures[17].commission.type | VARCHAR | 2864 | 1372 |
| procedures[8].tooth_surfaces[1] | VARCHAR | 2837 | 8 |
| procedures[17].commission.dentist_id | INTEGER | 2812 | 638 |
| procedures[2].tooth_surfaces[2] | VARCHAR | 2805 | 8 |
| procedures[18].dentist_name | VARCHAR | 2772 | 668 |
| procedures[13].tooth_surfaces[0] | VARCHAR | 2763 | 8 |
| procedures[20].procedure_type_id | INTEGER | 2732 | 1847 |
| procedures[18].commission.procedure_type_id | INTEGER | 2696 | 1693 |
| procedures[21].tooth | VARCHAR | 2647 | 39 |
| procedures[21].id | VARCHAR | 2647 | 2454 |
| procedures[21] | OBJECT | 2647 | 2465 |
| procedures[21].name | VARCHAR | 2647 | 938 |
| procedures[19].commission | OBJECT | 2639 | 1722 |
| procedure_commissions[14].dentist_id | INTEGER | 2631 | 832 |
| procedures[2].commission.dentist_id | NULL_VALUE | 2618 | 1 |
| procedures[21].tooth_surfaces | ARRAY | 2609 | 68 |
| procedures[2].dentist_name | NULL_VALUE | 2608 | 1 |
| procedures[21].amount | INTEGER | 2594 | 256 |
| procedures[19].dentist_id | INTEGER | 2489 | 630 |
| procedures[3].dentist_id | NULL_VALUE | 2446 | 1 |
| procedure_commissions[16] | OBJECT | 2435 | 1756 |
| procedure_commissions[16].amount | INTEGER | 2435 | 26 |
| procedure_commissions[16].procedure_type_id | INTEGER | 2434 | 1620 |
| procedures[19].commission.amount | INTEGER | 2415 | 18 |
| procedure_commissions[2].percentage | DECIMAL | 2345 | 36 |
| procedures[18].commission.type | VARCHAR | 2325 | 1148 |
| procedures[19].dentist_name | VARCHAR | 2294 | 569 |
| procedures[18].commission.dentist_id | INTEGER | 2289 | 548 |
| procedures[9].tooth_surfaces[1] | VARCHAR | 2289 | 8 |
| procedures[3].commission | NULL_VALUE | 2271 | 1 |
| procedures[2].amount | INTEGER | 2266 | 265 |
| procedures[19].commission.procedure_type_id | INTEGER | 2218 | 1419 |
| procedures[21].procedure_type_id | INTEGER | 2208 | 1497 |
| procedures[3].tooth_surfaces[2] | VARCHAR | 2201 | 8 |
| procedures[14].tooth_surfaces[0] | VARCHAR | 2169 | 8 |
| procedures[22].tooth | VARCHAR | 2162 | 38 |
| procedures[22] | OBJECT | 2162 | 2040 |
| procedures[22].name | VARCHAR | 2162 | 821 |
| procedures[22].id | VARCHAR | 2162 | 1970 |
| procedures[22].tooth_surfaces | ARRAY | 2128 | 57 |
| procedure_commissions[15].dentist_id | INTEGER | 2124 | 732 |
| procedures[20].commission | OBJECT | 2110 | 1390 |
| procedures[22].amount | INTEGER | 2108 | 238 |
| procedures[3].commission.dentist_id | NULL_VALUE | 2060 | 1 |
| procedures[3].dentist_name | NULL_VALUE | 2054 | 1 |
| procedures[3].tooth_surfaces | NULL_VALUE | 2028 | 1 |
| procedures[20].dentist_id | INTEGER | 2010 | 557 |
| procedure_commissions[17].amount | INTEGER | 2003 | 26 |
| procedure_commissions[17] | OBJECT | 2003 | 1500 |
| procedure_commissions[17].procedure_type_id | INTEGER | 2002 | 1336 |
| procedures[20].commission.amount | INTEGER | 1948 | 14 |
| procedures[19].commission.type | VARCHAR | 1904 | 951 |
| procedures[19].commission.dentist_id | INTEGER | 1899 | 472 |
| procedures[4].dentist_id | NULL_VALUE | 1896 | 1 |
| procedures[10].tooth_surfaces[1] | VARCHAR | 1851 | 8 |
| procedures[20].dentist_name | VARCHAR | 1846 | 504 |
| procedure_commissions[1].type | VARCHAR | 1832 | 701 |
| procedures[23].id | VARCHAR | 1826 | 1650 |
| procedures[23].tooth | VARCHAR | 1826 | 37 |
| procedures[23] | OBJECT | 1826 | 1695 |
| procedures[23].name | VARCHAR | 1826 | 720 |
| procedures[22].procedure_type_id | INTEGER | 1792 | 1231 |
| procedures[4].tooth_surfaces[2] | VARCHAR | 1789 | 8 |
| procedures[23].tooth_surfaces | ARRAY | 1786 | 49 |
| procedures[23].amount | INTEGER | 1779 | 221 |
| procedures[20].commission.procedure_type_id | INTEGER | 1769 | 1217 |
| procedures[4].commission | NULL_VALUE | 1753 | 1 |
| procedure_commissions[16].dentist_id | INTEGER | 1743 | 635 |
| procedures[15].tooth_surfaces[0] | VARCHAR | 1739 | 8 |
| procedures[21].commission | OBJECT | 1715 | 1165 |
| procedure_commissions[3].percentage | DECIMAL | 1683 | 30 |
| procedures[21].dentist_id | INTEGER | 1635 | 462 |
| procedure_commissions[18].amount | INTEGER | 1622 | 20 |
| procedure_commissions[18] | OBJECT | 1622 | 1221 |
| procedure_commissions[18].procedure_type_id | INTEGER | 1621 | 1103 |
| procedures[4].commission.dentist_id | NULL_VALUE | 1603 | 1 |
| procedures[4].dentist_name | NULL_VALUE | 1597 | 1 |
| procedures[21].commission.amount | INTEGER | 1582 | 11 |
| procedures[0].tooth_surfaces[3] | VARCHAR | 1580 | 8 |
| procedures[5].dentist_id | NULL_VALUE | 1544 | 1 |
| procedures[20].commission.type | VARCHAR | 1530 | 783 |
| procedures[20].commission.dentist_id | INTEGER | 1522 | 412 |
| procedures[24].id | VARCHAR | 1513 | 1357 |
| procedures[24].tooth | VARCHAR | 1513 | 36 |
| procedures[24].name | VARCHAR | 1513 | 606 |
| procedures[24] | OBJECT | 1513 | 1399 |
| procedures[21].dentist_name | VARCHAR | 1508 | 422 |
| procedures[11].tooth_surfaces[1] | VARCHAR | 1498 | 8 |
| procedures[23].procedure_type_id | INTEGER | 1495 | 1047 |
| procedures[5].tooth_surfaces[2] | VARCHAR | 1489 | 8 |
| procedures[24].tooth_surfaces | ARRAY | 1483 | 38 |
| procedures[24].amount | INTEGER | 1470 | 201 |
| procedures[21].commission.procedure_type_id | INTEGER | 1446 | 1002 |
| procedure_commissions[17].dentist_id | INTEGER | 1435 | 555 |
| procedures[4].tooth_surfaces | NULL_VALUE | 1422 | 1 |
| procedures[5].commission | NULL_VALUE | 1401 | 1 |
| procedures[22].commission | OBJECT | 1395 | 959 |
| checkouts[2].total_amount | INTEGER | 1327 | 386 |
| checkouts[2] | OBJECT | 1327 | 1248 |
| checkouts[2].financial_operations_quantity | INTEGER | 1327 | 1 |
| checkouts[2].type | VARCHAR | 1327 | 2 |
| procedures[16].tooth_surfaces[0] | VARCHAR | 1326 | 8 |
| procedure_commissions[19] | OBJECT | 1325 | 1009 |
| procedure_commissions[19].amount | INTEGER | 1325 | 18 |
| procedure_commissions[19].procedure_type_id | INTEGER | 1324 | 930 |
| checkouts[2].payment_method | VARCHAR | 1324 | 8 |
| checkouts[2].base_due_date | VARCHAR | 1316 | 300 |
| procedures[22].dentist_id | INTEGER | 1314 | 389 |
| procedures[5].commission.dentist_id | NULL_VALUE | 1311 | 1 |
| procedures[5].dentist_name | NULL_VALUE | 1308 | 1 |
| procedures[25].name | VARCHAR | 1281 | 526 |
| procedures[22].commission.amount | INTEGER | 1281 | 9 |
| procedures[25].tooth | VARCHAR | 1281 | 38 |
| procedures[25] | OBJECT | 1281 | 1188 |
| procedures[25].id | VARCHAR | 1281 | 1128 |
| procedures[25].tooth_surfaces | ARRAY | 1259 | 35 |
| procedures[21].commission.type | VARCHAR | 1254 | 665 |
| procedures[21].commission.dentist_id | INTEGER | 1251 | 334 |
| procedures[25].amount | INTEGER | 1245 | 170 |
| procedures[6].dentist_id | NULL_VALUE | 1234 | 1 |
| procedures[24].procedure_type_id | INTEGER | 1231 | 867 |
| procedures[6].tooth_surfaces[2] | VARCHAR | 1219 | 8 |
| procedures[22].dentist_name | VARCHAR | 1215 | 354 |
| procedure_commissions[4].percentage | DECIMAL | 1203 | 23 |
| procedures[12].tooth_surfaces[1] | VARCHAR | 1192 | 8 |
| procedures[22].commission.procedure_type_id | INTEGER | 1188 | 850 |
| procedure_commissions[18].dentist_id | INTEGER | 1161 | 470 |
| procedures[23].commission | OBJECT | 1151 | 774 |
| procedures[5].tooth_surfaces | NULL_VALUE | 1132 | 1 |
| procedures[6].commission | NULL_VALUE | 1116 | 1 |
| procedures[23].dentist_id | INTEGER | 1077 | 333 |
| procedures[26].tooth | VARCHAR | 1075 | 36 |
| procedures[26].id | VARCHAR | 1075 | 974 |
| procedures[26] | OBJECT | 1075 | 981 |
| procedures[26].name | VARCHAR | 1075 | 460 |
| procedures[7].tooth_surfaces[2] | VARCHAR | 1073 | 8 |
| procedures[26].tooth_surfaces | ARRAY | 1061 | 36 |
| procedures[6].commission.dentist_id | NULL_VALUE | 1058 | 1 |
| procedures[6].dentist_name | NULL_VALUE | 1055 | 1 |
| procedures[23].commission.amount | INTEGER | 1054 | 6 |
| procedures[17].tooth_surfaces[0] | VARCHAR | 1047 | 8 |
| procedure_commissions[20].amount | INTEGER | 1043 | 13 |
| procedure_commissions[20] | OBJECT | 1043 | 822 |
| procedure_commissions[20].procedure_type_id | INTEGER | 1043 | 763 |
| procedures[26].amount | INTEGER | 1042 | 154 |
| procedures[25].procedure_type_id | INTEGER | 1042 | 759 |
| procedures[7].dentist_id | NULL_VALUE | 1032 | 1 |
| procedures[22].commission.type | VARCHAR | 1031 | 557 |
| procedures[22].commission.dentist_id | INTEGER | 1021 | 284 |
| checkouts[0].card_brand | NULL_VALUE | 993 | 1 |
| procedures[23].dentist_name | VARCHAR | 990 | 302 |
| procedures[23].commission.procedure_type_id | INTEGER | 981 | 717 |
| checkouts[0].point_of_sale_id | NULL_VALUE | 976 | 1 |
| procedure_commissions[19].dentist_id | INTEGER | 960 | 402 |
| procedures[1].tooth_surfaces[3] | VARCHAR | 960 | 8 |
| procedure_commissions[5].percentage | DECIMAL | 954 | 20 |
| procedures[24].commission | OBJECT | 942 | 646 |
| procedures[13].tooth_surfaces[1] | VARCHAR | 924 | 8 |
| procedure_commissions[12].amount | DECIMAL | 918 | 12 |
| procedures[7].commission | NULL_VALUE | 916 | 1 |
| procedures[27].name | VARCHAR | 909 | 404 |
| procedures[27].tooth | VARCHAR | 909 | 37 |
| procedures[27] | OBJECT | 909 | 846 |
| procedures[27].id | VARCHAR | 909 | 808 |
| procedures[27].tooth_surfaces | ARRAY | 895 | 32 |
| procedures[7].commission.dentist_id | NULL_VALUE | 886 | 1 |
| procedures[7].dentist_name | NULL_VALUE | 883 | 1 |
| procedures[24].dentist_id | INTEGER | 878 | 277 |
| procedures[27].amount | INTEGER | 876 | 134 |
| procedures[26].procedure_type_id | INTEGER | 873 | 641 |
| procedures[8].tooth_surfaces[2] | VARCHAR | 867 | 8 |
| procedures[24].commission.amount | INTEGER | 858 | 8 |
| procedures[8].dentist_id | NULL_VALUE | 858 | 1 |
| procedures[23].commission.type | VARCHAR | 843 | 460 |
| procedure_commissions[21].procedure_type_id | INTEGER | 835 | 623 |
| procedure_commissions[21].amount | INTEGER | 835 | 9 |
| procedure_commissions[21] | OBJECT | 835 | 665 |
| procedure_commissions[2].type | VARCHAR | 832 | 419 |
| procedures[23].commission.dentist_id | INTEGER | 830 | 246 |
| procedures[24].dentist_name | VARCHAR | 808 | 257 |
| procedures[24].commission.procedure_type_id | INTEGER | 805 | 573 |
| procedures[6].tooth_surfaces | NULL_VALUE | 804 | 1 |
| procedures[25].commission | OBJECT | 798 | 550 |
| procedures[18].tooth_surfaces[0] | VARCHAR | 791 | 8 |
| procedures[28].id | VARCHAR | 776 | 676 |
| procedures[28].name | VARCHAR | 776 | 346 |
| procedures[28] | OBJECT | 776 | 698 |
| procedures[28].tooth | VARCHAR | 776 | 36 |
| procedure_commissions[20].dentist_id | INTEGER | 770 | 348 |
| procedures[28].tooth_surfaces | ARRAY | 766 | 31 |
| procedures[8].commission | NULL_VALUE | 757 | 1 |
| checkouts[3].type | VARCHAR | 748 | 2 |
| checkouts[3].total_amount | INTEGER | 748 | 269 |
| checkouts[3].financial_operations_quantity | INTEGER | 748 | 1 |
| checkouts[3] | OBJECT | 748 | 720 |
| checkouts[3].payment_method | VARCHAR | 747 | 8 |
| procedures[14].tooth_surfaces[1] | VARCHAR | 747 | 7 |
| checkouts[3].base_due_date | VARCHAR | 745 | 255 |
| procedures[25].dentist_id | INTEGER | 745 | 238 |
| procedures[28].amount | INTEGER | 744 | 117 |
| procedures[8].commission.dentist_id | NULL_VALUE | 732 | 1 |
| procedures[27].procedure_type_id | INTEGER | 730 | 534 |
| procedures[8].dentist_name | NULL_VALUE | 729 | 1 |
| procedures[25].commission.amount | INTEGER | 727 | 6 |
| procedures[9].dentist_id | NULL_VALUE | 725 | 1 |
| procedure_commissions[6].percentage | DECIMAL | 720 | 23 |
| procedures[25].dentist_name | VARCHAR | 694 | 221 |
| procedures[25].commission.procedure_type_id | INTEGER | 690 | 498 |
| procedures[24].commission.type | VARCHAR | 690 | 367 |
| procedures[9].tooth_surfaces[2] | VARCHAR | 683 | 8 |
| procedures[24].commission.dentist_id | INTEGER | 677 | 209 |
| procedures[26].commission | OBJECT | 666 | 462 |
| procedure_commissions[22].amount | INTEGER | 663 | 8 |
| procedure_commissions[22] | OBJECT | 663 | 533 |
| procedure_commissions[22].procedure_type_id | INTEGER | 663 | 517 |
| procedures[29].name | VARCHAR | 638 | 301 |
| procedures[29] | OBJECT | 638 | 591 |
| procedures[29].tooth | VARCHAR | 638 | 37 |
| procedures[29].id | VARCHAR | 638 | 577 |
| procedures[2].tooth_surfaces[3] | VARCHAR | 635 | 8 |
| procedures[3].amount | INTEGER | 631 | 136 |
| procedures[29].tooth_surfaces | ARRAY | 630 | 22 |
| procedures[26].dentist_id | INTEGER | 627 | 206 |
| procedures[9].commission.dentist_id | NULL_VALUE | 624 | 1 |
| procedures[9].dentist_name | NULL_VALUE | 621 | 1 |
| procedures[28].procedure_type_id | INTEGER | 615 | 444 |
| procedure_commissions[21].dentist_id | INTEGER | 613 | 298 |
| procedures[15].tooth_surfaces[1] | VARCHAR | 612 | 8 |
| procedures[9].commission | NULL_VALUE | 611 | 1 |
| procedures[7].tooth_surfaces | NULL_VALUE | 609 | 1 |
| procedures[19].tooth_surfaces[0] | VARCHAR | 603 | 8 |
| procedures[29].amount | INTEGER | 602 | 118 |
| procedures[26].commission.amount | INTEGER | 600 | 5 |
| procedures[10].dentist_id | NULL_VALUE | 597 | 1 |
| procedures[25].commission.type | VARCHAR | 590 | 319 |
| procedures[10].tooth_surfaces[2] | VARCHAR | 587 | 8 |
| procedures[25].commission.dentist_id | INTEGER | 585 | 185 |
| procedures[26].dentist_name | VARCHAR | 584 | 189 |
| procedures[26].commission.procedure_type_id | INTEGER | 580 | 423 |
| procedure_commissions[23] | OBJECT | 567 | 445 |
| procedure_commissions[23].amount | INTEGER | 567 | 6 |
| procedure_commissions[23].procedure_type_id | INTEGER | 567 | 440 |
| procedures[27].commission | OBJECT | 559 | 392 |
| procedures[30] | OBJECT | 545 | 512 |
| procedures[30].name | VARCHAR | 545 | 266 |
| procedures[30].tooth | VARCHAR | 545 | 36 |
| procedures[30].id | VARCHAR | 545 | 489 |
| procedures[30].tooth_surfaces | ARRAY | 537 | 18 |
| checkouts[4].total_amount | INTEGER | 534 | 208 |
| checkouts[4] | OBJECT | 534 | 509 |
| checkouts[4].type | VARCHAR | 534 | 1 |
| checkouts[4].financial_operations_quantity | INTEGER | 534 | 1 |
| checkouts[4].payment_method | VARCHAR | 534 | 8 |
| checkouts[4].base_due_date | VARCHAR | 533 | 221 |
| procedures[27].dentist_id | INTEGER | 522 | 176 |
| procedures[3].tooth_surfaces[3] | VARCHAR | 521 | 8 |
| procedures[30].amount | INTEGER | 515 | 118 |
| procedures[11].dentist_id | NULL_VALUE | 513 | 1 |
| procedures[10].commission.dentist_id | NULL_VALUE | 513 | 1 |
| procedures[29].procedure_type_id | INTEGER | 512 | 376 |
| procedures[8].tooth_surfaces | NULL_VALUE | 512 | 1 |
| procedures[10].dentist_name | NULL_VALUE | 511 | 1 |
| procedures[10].commission | NULL_VALUE | 506 | 1 |
| procedures[27].commission.amount | INTEGER | 500 | 5 |
| procedure_commissions[7].percentage | DECIMAL | 499 | 19 |
| checkouts[1].point_of_sale_id | VARCHAR | 497 | 165 |
| procedures[26].commission.dentist_id | INTEGER | 495 | 165 |
| procedures[26].commission.type | VARCHAR | 493 | 275 |
| procedure_commissions[3].type | VARCHAR | 493 | 271 |
| procedures[16].tooth_surfaces[1] | VARCHAR | 491 | 8 |
| procedures[0].tooth_surfaces[4] | VARCHAR | 488 | 8 |
| procedures[27].dentist_name | VARCHAR | 487 | 163 |
| procedures[27].commission.procedure_type_id | INTEGER | 486 | 357 |
| checkouts[1].card_brand | VARCHAR | 482 | 12 |
| procedure_commissions[22].dentist_id | INTEGER | 475 | 240 |
| procedures[28].commission | OBJECT | 475 | 323 |
| procedures[31].id | VARCHAR | 473 | 416 |
| procedures[31].name | VARCHAR | 473 | 238 |
| procedures[31].tooth | VARCHAR | 473 | 37 |
| procedures[31] | OBJECT | 473 | 439 |
| procedures[11].tooth_surfaces[2] | VARCHAR | 471 | 8 |
| procedure_commissions[24].amount | INTEGER | 469 | 7 |
| procedure_commissions[24] | OBJECT | 469 | 384 |
| procedure_commissions[24].procedure_type_id | INTEGER | 469 | 376 |
| procedures[31].tooth_surfaces | ARRAY | 463 | 21 |
| procedures[20].tooth_surfaces[0] | VARCHAR | 463 | 8 |
| procedures[31].amount | INTEGER | 450 | 103 |
| procedures[28].dentist_id | INTEGER | 443 | 160 |
| procedures[11].commission.dentist_id | NULL_VALUE | 437 | 1 |
| procedures[11].dentist_name | NULL_VALUE | 435 | 1 |
| procedures[11].commission | NULL_VALUE | 431 | 1 |
| procedures[30].procedure_type_id | INTEGER | 429 | 327 |
| procedures[28].commission.amount | INTEGER | 426 | 4 |
| procedures[28].dentist_name | VARCHAR | 416 | 148 |
| procedures[27].commission.type | VARCHAR | 414 | 231 |
| procedures[4].tooth_surfaces[3] | VARCHAR | 413 | 8 |
| procedures[12].dentist_id | NULL_VALUE | 412 | 1 |
| procedures[27].commission.dentist_id | INTEGER | 411 | 139 |
| procedures[28].commission.procedure_type_id | INTEGER | 409 | 293 |
| procedure_commissions[23].dentist_id | INTEGER | 400 | 203 |
| procedures[29].commission | OBJECT | 397 | 281 |
| procedure_commissions[25] | OBJECT | 396 | 321 |
| procedure_commissions[25].procedure_type_id | INTEGER | 396 | 319 |
| procedure_commissions[25].amount | INTEGER | 396 | 5 |
| procedures[32].tooth | VARCHAR | 389 | 35 |
| procedures[32].id | VARCHAR | 389 | 344 |
| procedures[32].name | VARCHAR | 389 | 199 |
| procedures[32] | OBJECT | 389 | 356 |
| checkouts[5].base_due_date | VARCHAR | 388 | 184 |
| checkouts[5].total_amount | INTEGER | 388 | 178 |
| checkouts[5].financial_operations_quantity | INTEGER | 388 | 1 |
| checkouts[5] | OBJECT | 388 | 369 |
| checkouts[5].type | VARCHAR | 388 | 1 |
| checkouts[5].payment_method | VARCHAR | 388 | 8 |
| procedure_commissions[8].percentage | DECIMAL | 382 | 20 |
| procedures[12].tooth_surfaces[2] | VARCHAR | 381 | 8 |
| procedures[32].tooth_surfaces | ARRAY | 380 | 17 |
| procedures[29].dentist_id | INTEGER | 378 | 138 |
| procedures[17].tooth_surfaces[1] | VARCHAR | 377 | 8 |
| procedures[21].tooth_surfaces[0] | VARCHAR | 369 | 7 |
| procedures[31].procedure_type_id | INTEGER | 366 | 284 |
| procedures[32].amount | INTEGER | 365 | 93 |
| procedures[29].commission.amount | INTEGER | 359 | 3 |
| procedures[29].dentist_name | VARCHAR | 359 | 128 |
| procedures[9].tooth_surfaces | NULL_VALUE | 357 | 1 |
| procedures[12].commission.dentist_id | NULL_VALUE | 356 | 1 |
| procedures[13].dentist_id | NULL_VALUE | 355 | 1 |
| procedures[12].dentist_name | NULL_VALUE | 354 | 1 |
| procedures[1].amount | NULL_VALUE | 353 | 1 |
| procedures[33] | OBJECT | 349 | 320 |
| procedures[33].tooth | VARCHAR | 349 | 36 |
| procedures[33].name | VARCHAR | 349 | 176 |
| procedures[33].id | VARCHAR | 349 | 301 |
| procedures[28].commission.type | VARCHAR | 348 | 184 |
| procedures[12].commission | NULL_VALUE | 346 | 1 |
| procedures[28].commission.dentist_id | INTEGER | 345 | 122 |
| procedures[33].tooth_surfaces | ARRAY | 343 | 16 |
| procedures[29].commission.procedure_type_id | INTEGER | 338 | 251 |
| procedures[1].tooth_surfaces[4] | VARCHAR | 336 | 8 |
| procedures[33].amount | INTEGER | 336 | 96 |
| procedure_commissions[24].dentist_id | INTEGER | 329 | 176 |
| procedure_commissions[26] | OBJECT | 328 | 269 |
| procedure_commissions[26].procedure_type_id | INTEGER | 328 | 262 |
| procedure_commissions[26].amount | INTEGER | 328 | 5 |
| procedures[30].commission | OBJECT | 327 | 238 |
| procedure_commissions[0].dentist_id | NULL_VALUE | 323 | 1 |
| procedures[5].tooth_surfaces[3] | VARCHAR | 321 | 8 |
| procedures[10].tooth_surfaces | NULL_VALUE | 319 | 1 |
| procedures[7].amount | INTEGER | 319 | 103 |
| procedures[13].tooth_surfaces[2] | VARCHAR | 318 | 8 |
| procedures[30].dentist_id | INTEGER | 310 | 118 |
| procedures[13].commission.dentist_id | NULL_VALUE | 308 | 1 |
| procedures[2].amount | NULL_VALUE | 308 | 1 |
| procedure_commissions[4].type | VARCHAR | 307 | 179 |
| procedure_commissions[9].percentage | DECIMAL | 307 | 18 |
| procedures[13].dentist_name | NULL_VALUE | 306 | 1 |
| procedures[34].tooth | VARCHAR | 302 | 36 |
| procedures[34].id | VARCHAR | 302 | 260 |
| procedures[34] | OBJECT | 302 | 276 |
| procedures[34].name | VARCHAR | 302 | 162 |
| procedures[0].amount | NULL_VALUE | 302 | 1 |
| procedures[34].tooth_surfaces | ARRAY | 299 | 12 |
| procedures[32].procedure_type_id | INTEGER | 297 | 232 |
| procedures[30].commission.amount | INTEGER | 294 | 3 |
| checkouts[6].base_due_date | VARCHAR | 294 | 154 |
| checkouts[6].payment_method | VARCHAR | 294 | 8 |
| checkouts[6].financial_operations_quantity | INTEGER | 294 | 1 |
| procedures[29].commission.dentist_id | INTEGER | 294 | 105 |
| checkouts[6].total_amount | INTEGER | 294 | 146 |
| procedures[30].dentist_name | VARCHAR | 294 | 110 |
| checkouts[6] | OBJECT | 294 | 284 |
| checkouts[6].type | VARCHAR | 294 | 1 |
| procedures[29].commission.type | VARCHAR | 290 | 166 |
| procedures[34].amount | INTEGER | 289 | 80 |
| procedure_commissions[25].dentist_id | INTEGER | 284 | 155 |
| procedures[13].commission | NULL_VALUE | 282 | 1 |
| procedures[22].tooth_surfaces[0] | VARCHAR | 280 | 8 |
| procedures[31].commission | OBJECT | 277 | 204 |
| procedures[18].tooth_surfaces[1] | VARCHAR | 276 | 8 |
| procedures[30].commission.procedure_type_id | INTEGER | 276 | 212 |
| procedures[0].tooth_surfaces[5] | VARCHAR | 275 | 8 |
| procedures[6].tooth_surfaces[3] | VARCHAR | 273 | 8 |
| procedure_commissions[27].amount | INTEGER | 272 | 5 |
| procedure_commissions[27].procedure_type_id | INTEGER | 272 | 211 |
| procedure_commissions[27] | OBJECT | 272 | 218 |
| procedures[14].dentist_id | NULL_VALUE | 268 | 1 |
| procedures[33].procedure_type_id | INTEGER | 264 | 206 |
| procedures[31].dentist_id | INTEGER | 261 | 98 |
| procedures[7].tooth_surfaces[3] | VARCHAR | 258 | 8 |
| procedures[35] | OBJECT | 257 | 234 |
| procedures[35].tooth | VARCHAR | 257 | 36 |
| procedures[35].id | VARCHAR | 257 | 222 |
| procedures[35].name | VARCHAR | 257 | 143 |
| procedures[35].tooth_surfaces | ARRAY | 251 | 11 |
| procedures[31].commission.amount | INTEGER | 251 | 3 |
| procedures[31].dentist_name | VARCHAR | 248 | 91 |
| procedures[3].amount | NULL_VALUE | 248 | 1 |
| procedures[14].tooth_surfaces[2] | VARCHAR | 241 | 8 |
| procedures[35].amount | INTEGER | 241 | 77 |
| procedures[11].tooth_surfaces | NULL_VALUE | 241 | 1 |
| procedure_commissions[26].dentist_id | INTEGER | 240 | 134 |
| procedure_commissions[28].procedure_type_id | INTEGER | 237 | 186 |
| procedures[14].commission.dentist_id | NULL_VALUE | 237 | 1 |
| procedure_commissions[28].amount | INTEGER | 237 | 4 |
| procedure_commissions[28] | OBJECT | 237 | 191 |
| procedures[14].dentist_name | NULL_VALUE | 236 | 1 |
| procedures[4].amount | NULL_VALUE | 236 | 1 |
| procedures[30].commission.type | VARCHAR | 235 | 140 |
| procedures[30].commission.dentist_id | INTEGER | 235 | 87 |
| procedures[31].commission.procedure_type_id | INTEGER | 234 | 181 |
| procedure_commissions[5].type | VARCHAR | 228 | 137 |
| procedures[23].tooth_surfaces[0] | VARCHAR | 227 | 7 |
| procedures[34].procedure_type_id | INTEGER | 227 | 180 |
| procedure_commissions[10].percentage | DECIMAL | 223 | 17 |
| procedures[14].commission | NULL_VALUE | 223 | 1 |
| procedures[32].commission | OBJECT | 222 | 163 |
| procedures[5].amount | NULL_VALUE | 221 | 1 |
| procedures[15].dentist_id | NULL_VALUE | 219 | 1 |
| procedures[36] | OBJECT | 214 | 192 |
| checkouts[7].financial_operations_quantity | INTEGER | 214 | 1 |
| procedures[36].name | VARCHAR | 214 | 126 |
| checkouts[7].total_amount | INTEGER | 214 | 108 |
| procedures[36].tooth | VARCHAR | 214 | 37 |
| checkouts[7].type | VARCHAR | 214 | 1 |
| checkouts[7].payment_method | VARCHAR | 214 | 8 |
| procedures[36].id | VARCHAR | 214 | 183 |
| checkouts[7].base_due_date | VARCHAR | 214 | 122 |
| checkouts[7] | OBJECT | 214 | 213 |
| procedures[19].tooth_surfaces[1] | VARCHAR | 211 | 8 |
| procedures[36].tooth_surfaces | ARRAY | 210 | 10 |
| procedures[2].tooth_surfaces[4] | VARCHAR | 205 | 8 |
| procedures[32].dentist_id | INTEGER | 205 | 84 |
| procedures[31].commission.type | VARCHAR | 203 | 129 |
| procedures[1].tooth_surfaces[5] | VARCHAR | 200 | 7 |
| procedures[32].commission.amount | INTEGER | 199 | 2 |
| procedure_commissions[29].amount | INTEGER | 199 | 3 |
| procedure_commissions[29].procedure_type_id | INTEGER | 199 | 158 |
| procedure_commissions[29] | OBJECT | 199 | 160 |
| procedures[31].commission.dentist_id | INTEGER | 197 | 72 |
| procedures[6].amount | NULL_VALUE | 197 | 1 |
| procedure_commissions[27].dentist_id | INTEGER | 196 | 114 |
| procedures[33].commission | OBJECT | 196 | 145 |
| procedures[8].tooth_surfaces[3] | VARCHAR | 194 | 8 |
| procedures[24].tooth_surfaces[0] | VARCHAR | 194 | 7 |
| procedures[36].amount | INTEGER | 194 | 69 |
| procedures[37].name | VARCHAR | 193 | 120 |
| procedures[37].id | VARCHAR | 193 | 170 |
| procedures[37] | OBJECT | 193 | 173 |
| procedures[37].tooth | VARCHAR | 193 | 36 |
| procedures[15].commission.dentist_id | NULL_VALUE | 193 | 1 |
| procedures[15].dentist_name | NULL_VALUE | 192 | 1 |
| procedures[32].dentist_name | VARCHAR | 192 | 78 |
| procedures[35].procedure_type_id | INTEGER | 191 | 152 |
| procedures[32].commission.procedure_type_id | INTEGER | 189 | 151 |
| procedures[15].tooth_surfaces[2] | VARCHAR | 187 | 8 |
| procedures[12].tooth_surfaces | NULL_VALUE | 186 | 1 |
| procedures[37].tooth_surfaces | ARRAY | 185 | 8 |
| procedures[33].dentist_id | INTEGER | 185 | 78 |
| procedures[15].commission | NULL_VALUE | 184 | 1 |
| procedures[37].amount | INTEGER | 180 | 62 |
| checkouts[8].type | VARCHAR | 179 | 1 |
| checkouts[8].financial_operations_quantity | INTEGER | 179 | 1 |
| checkouts[8].base_due_date | VARCHAR | 179 | 106 |
| checkouts[8].total_amount | INTEGER | 179 | 101 |
| checkouts[8].payment_method | VARCHAR | 179 | 8 |
| checkouts[8] | OBJECT | 179 | 177 |
| procedure_commissions[11].percentage | DECIMAL | 175 | 15 |
| procedures[33].commission.amount | INTEGER | 174 | 2 |
| procedures[33].dentist_name | VARCHAR | 174 | 70 |
| procedures[13].tooth_surfaces | NULL_VALUE | 173 | 1 |
| procedures[16].dentist_id | NULL_VALUE | 173 | 1 |
| procedure_commissions[28].dentist_id | INTEGER | 170 | 102 |
| procedures[7].amount | NULL_VALUE | 170 | 1 |
| procedure_commissions[30] | OBJECT | 170 | 139 |
| procedure_commissions[30].procedure_type_id | INTEGER | 170 | 137 |
| procedure_commissions[30].amount | INTEGER | 170 | 3 |
| procedures[38].tooth | VARCHAR | 168 | 37 |
| procedures[38].name | VARCHAR | 168 | 99 |
| procedures[34].commission | OBJECT | 168 | 126 |
| procedures[38] | OBJECT | 168 | 149 |
| procedures[38].id | VARCHAR | 168 | 146 |
| procedures[33].commission.procedure_type_id | INTEGER | 167 | 134 |
| procedures[38].tooth_surfaces | ARRAY | 164 | 4 |
| procedures[32].commission.type | VARCHAR | 162 | 100 |
| procedures[8].amount | NULL_VALUE | 159 | 1 |
| procedures[3].tooth_surfaces[4] | VARCHAR | 159 | 8 |
| procedures[36].procedure_type_id | INTEGER | 159 | 133 |
| procedures[16].commission | NULL_VALUE | 159 | 1 |
| procedures[25].tooth_surfaces[0] | VARCHAR | 156 | 7 |
| procedures[9].tooth_surfaces[3] | VARCHAR | 156 | 8 |
| checkouts[0].financial_operations_quantity | NULL_VALUE | 155 | 1 |
| procedure_commissions[6].type | VARCHAR | 154 | 97 |
| procedures[38].amount | INTEGER | 154 | 59 |
| procedures[32].commission.dentist_id | INTEGER | 154 | 62 |
| procedures[16].commission.dentist_id | NULL_VALUE | 154 | 1 |
| procedures[16].dentist_name | NULL_VALUE | 154 | 1 |
| procedures[34].dentist_id | INTEGER | 154 | 65 |
| procedures[9].amount | NULL_VALUE | 152 | 1 |
| procedures[20].tooth_surfaces[1] | VARCHAR | 150 | 8 |
| procedures[17].dentist_id | NULL_VALUE | 149 | 1 |
| procedures[34].commission.amount | INTEGER | 149 | 2 |
| procedure_commissions[29].dentist_id | INTEGER | 148 | 89 |
| procedures[10].amount | NULL_VALUE | 146 | 1 |
| checkouts[9].financial_operations_quantity | INTEGER | 145 | 1 |
| checkouts[9].total_amount | INTEGER | 145 | 80 |
| checkouts[9].base_due_date | VARCHAR | 145 | 89 |
| procedures[16].tooth_surfaces[2] | VARCHAR | 145 | 8 |
| checkouts[9].payment_method | VARCHAR | 145 | 8 |
| checkouts[9].type | VARCHAR | 145 | 1 |
| procedures[34].dentist_name | VARCHAR | 145 | 56 |
| procedures[14].tooth_surfaces | NULL_VALUE | 145 | 1 |
| checkouts[9] | OBJECT | 145 | 142 |
| procedures[17].commission | NULL_VALUE | 144 | 1 |
| procedures[34].commission.procedure_type_id | INTEGER | 144 | 116 |
| procedures[33].commission.type | VARCHAR | 142 | 90 |
| procedures[39].id | VARCHAR | 142 | 124 |
| procedures[39] | OBJECT | 142 | 132 |
| procedures[39].tooth | VARCHAR | 142 | 32 |
| procedures[39].name | VARCHAR | 142 | 85 |
| procedures[39].tooth_surfaces | ARRAY | 141 | 5 |
| procedures[33].commission.dentist_id | INTEGER | 141 | 57 |
| procedures[37].procedure_type_id | INTEGER | 139 | 115 |
| procedure_commissions[31].amount | INTEGER | 139 | 2 |
| procedure_commissions[31].procedure_type_id | INTEGER | 139 | 113 |
| procedure_commissions[31] | OBJECT | 139 | 113 |
| procedures[26].tooth_surfaces[0] | VARCHAR | 138 | 8 |
| procedure_commissions[12].percentage | DECIMAL | 137 | 15 |
| procedures[35].commission | OBJECT | 136 | 103 |
| procedures[0].commission.amount | INTEGER | 134 | 2 |
| procedures[17].dentist_name | NULL_VALUE | 132 | 1 |
| procedures[17].commission.dentist_id | NULL_VALUE | 132 | 1 |
| procedures[11].amount | NULL_VALUE | 130 | 1 |
| procedures[35].dentist_id | INTEGER | 128 | 53 |
| procedures[4].tooth_surfaces[4] | VARCHAR | 128 | 8 |
| procedures[40].name | VARCHAR | 127 | 76 |
| procedures[39].amount | INTEGER | 127 | 54 |
| procedures[40] | OBJECT | 127 | 116 |
| procedures[40].tooth | VARCHAR | 127 | 30 |
| procedures[40].id | VARCHAR | 127 | 113 |
| procedures[40].tooth_surfaces | ARRAY | 126 | 4 |
| procedures[10].tooth_surfaces[3] | VARCHAR | 126 | 8 |
| procedure_commissions[30].dentist_id | INTEGER | 125 | 77 |
| procedures[21].tooth_surfaces[1] | VARCHAR | 123 | 7 |
| procedures[12].amount | NULL_VALUE | 123 | 1 |
| procedures[34].commission.type | VARCHAR | 123 | 78 |
| procedures[27].tooth_surfaces[0] | VARCHAR | 121 | 7 |
| procedures[35].commission.amount | INTEGER | 121 | 2 |
| procedures[18].dentist_id | NULL_VALUE | 120 | 1 |
| procedures[34].commission.dentist_id | INTEGER | 119 | 47 |
| procedures[35].dentist_name | VARCHAR | 119 | 47 |
| procedures[38].procedure_type_id | INTEGER | 118 | 99 |
| procedures[35].commission.procedure_type_id | INTEGER | 118 | 96 |
| procedure_commissions[7].type | VARCHAR | 117 | 79 |
| checkouts[10].financial_operations_quantity | INTEGER | 116 | 1 |
| checkouts[10].type | VARCHAR | 116 | 1 |
| checkouts[10].payment_method | VARCHAR | 116 | 8 |
| checkouts[10].base_due_date | VARCHAR | 116 | 75 |
| checkouts[10].total_amount | INTEGER | 116 | 67 |
| procedures[18].commission | NULL_VALUE | 116 | 1 |
| checkouts[10] | OBJECT | 116 | 113 |
| procedures[17].tooth_surfaces[2] | VARCHAR | 115 | 8 |
| procedure_commissions[32] | OBJECT | 115 | 93 |
| procedures[40].amount | INTEGER | 115 | 48 |
| procedure_commissions[32].procedure_type_id | INTEGER | 115 | 93 |
| procedure_commissions[32].amount | INTEGER | 115 | 2 |
| procedures[13].amount | NULL_VALUE | 115 | 1 |
| procedures[36].commission | OBJECT | 111 | 86 |
| procedures[2].tooth_surfaces[5] | VARCHAR | 110 | 6 |
| procedures[11].tooth_surfaces[3] | VARCHAR | 110 | 8 |
| procedures[18].tooth_surfaces[2] | VARCHAR | 108 | 7 |
| procedures[18].commission.dentist_id | NULL_VALUE | 107 | 1 |
| procedures[18].dentist_name | NULL_VALUE | 107 | 1 |
| procedures[41].name | VARCHAR | 105 | 66 |
| procedures[41].id | VARCHAR | 105 | 95 |
| procedures[41].tooth | VARCHAR | 105 | 27 |
| procedures[14].amount | NULL_VALUE | 105 | 1 |
| procedures[41].tooth_surfaces | ARRAY | 105 | 6 |
| procedures[36].commission.amount | INTEGER | 105 | 1 |
| procedures[41] | OBJECT | 105 | 97 |
| procedures[36].dentist_id | INTEGER | 104 | 43 |
| procedure_commissions[1].dentist_id | NULL_VALUE | 103 | 1 |
| procedures[22].tooth_surfaces[1] | VARCHAR | 102 | 7 |
| procedures[35].commission.type | VARCHAR | 101 | 66 |
| procedures[5].tooth_surfaces[4] | VARCHAR | 101 | 8 |
| procedure_commissions[31].dentist_id | INTEGER | 100 | 61 |
| procedures[0].commission.amount | NULL_VALUE | 99 | 1 |
| procedures[19].dentist_id | NULL_VALUE | 99 | 1 |
| procedure_commissions[33].amount | INTEGER | 98 | 2 |
| procedure_commissions[13].percentage | DECIMAL | 98 | 13 |
| procedures[35].commission.dentist_id | INTEGER | 98 | 37 |
| procedures[15].tooth_surfaces | NULL_VALUE | 98 | 1 |
| procedures[19].commission | NULL_VALUE | 98 | 1 |
| procedure_commissions[33] | OBJECT | 98 | 79 |
| procedure_commissions[33].procedure_type_id | INTEGER | 98 | 80 |
| procedures[36].dentist_name | VARCHAR | 97 | 38 |
| procedures[39].procedure_type_id | INTEGER | 97 | 85 |
| procedures[37].commission | OBJECT | 97 | 76 |
| procedures[28].tooth_surfaces[0] | VARCHAR | 96 | 7 |
| procedures[36].commission.procedure_type_id | INTEGER | 95 | 82 |
| procedures[15].amount | NULL_VALUE | 94 | 1 |
| procedures[16].tooth_surfaces | NULL_VALUE | 94 | 1 |
| checkouts[11].payment_method | VARCHAR | 93 | 8 |
| procedures[41].amount | INTEGER | 93 | 40 |
| procedures[37].commission.amount | INTEGER | 93 | 1 |
| checkouts[11].financial_operations_quantity | INTEGER | 93 | 1 |
| procedures[16].amount | NULL_VALUE | 93 | 1 |
| checkouts[11].base_due_date | VARCHAR | 93 | 65 |
| checkouts[11] | OBJECT | 93 | 91 |
| checkouts[11].type | VARCHAR | 93 | 1 |
| checkouts[11].total_amount | INTEGER | 93 | 48 |
| procedures[42] | OBJECT | 92 | 85 |
| procedures[42].id | VARCHAR | 92 | 83 |
| procedures[42].name | VARCHAR | 92 | 55 |
| procedures[42].tooth | VARCHAR | 92 | 29 |
| procedures[42].tooth_surfaces | ARRAY | 92 | 3 |
| procedures[37].dentist_id | INTEGER | 90 | 36 |
| procedures[36].commission.type | VARCHAR | 89 | 56 |
| procedure_commissions[8].type | VARCHAR | 89 | 59 |
| procedures[3].tooth_surfaces[5] | VARCHAR | 88 | 8 |
| procedures[19].dentist_name | NULL_VALUE | 86 | 1 |
| procedures[19].commission.dentist_id | NULL_VALUE | 86 | 1 |
| procedure_commissions[34].procedure_type_id | INTEGER | 84 | 69 |
| procedure_commissions[34] | OBJECT | 84 | 69 |
| procedure_commissions[34].amount | INTEGER | 84 | 2 |
| procedures[17].amount | NULL_VALUE | 84 | 1 |
| procedures[40].procedure_type_id | INTEGER | 84 | 74 |
| procedures[6].amount | INTEGER | 83 | 46 |
| procedures[37].dentist_name | VARCHAR | 83 | 31 |
| procedures[37].commission.procedure_type_id | INTEGER | 83 | 72 |
| procedures[43] | OBJECT | 82 | 79 |
| procedures[43].id | VARCHAR | 82 | 73 |
| procedures[43].tooth | VARCHAR | 82 | 27 |
| procedures[20].dentist_id | NULL_VALUE | 82 | 1 |
| procedures[43].name | VARCHAR | 82 | 49 |
| procedures[36].commission.dentist_id | INTEGER | 81 | 30 |
| procedures[42].amount | INTEGER | 81 | 37 |
| procedures[18].amount | NULL_VALUE | 80 | 1 |
| procedure_commissions[14].percentage | DECIMAL | 80 | 12 |
| procedures[38].commission | OBJECT | 80 | 62 |
| procedures[43].tooth_surfaces | ARRAY | 80 | 3 |
| procedures[37].commission.type | VARCHAR | 79 | 52 |
| procedure_commissions[32].dentist_id | INTEGER | 78 | 50 |
| procedures[29].tooth_surfaces[0] | VARCHAR | 78 | 7 |
| procedures[1].commission.amount | INTEGER | 78 | 1 |
| procedures[6].tooth_surfaces[4] | VARCHAR | 77 | 8 |
| procedures[38].commission.amount | INTEGER | 77 | 1 |
| checkouts[12].payment_method | VARCHAR | 76 | 7 |
| checkouts[12].total_amount | INTEGER | 76 | 37 |
| checkouts[12].financial_operations_quantity | INTEGER | 76 | 1 |
| checkouts[12].type | VARCHAR | 76 | 1 |
| checkouts[12].base_due_date | VARCHAR | 76 | 57 |
| checkouts[12] | OBJECT | 76 | 77 |
| procedures[38].dentist_id | INTEGER | 75 | 34 |
| procedures[43].amount | INTEGER | 75 | 37 |
| procedures[19].tooth_surfaces[2] | VARCHAR | 75 | 7 |
| procedures[23].tooth_surfaces[1] | VARCHAR | 75 | 7 |
| procedures[12].tooth_surfaces[3] | VARCHAR | 73 | 8 |
| procedures[19].amount | NULL_VALUE | 73 | 1 |
| procedures[20].commission | NULL_VALUE | 73 | 1 |
| procedures[44].id | VARCHAR | 72 | 65 |
| procedures[44].name | VARCHAR | 72 | 48 |
| procedures[44].tooth | VARCHAR | 72 | 28 |
| procedure_commissions[9].type | VARCHAR | 72 | 49 |
| procedures[44] | OBJECT | 72 | 72 |
| procedures[18].tooth_surfaces | NULL_VALUE | 70 | 1 |
| procedures[20].dentist_name | NULL_VALUE | 70 | 1 |
| procedures[20].commission.dentist_id | NULL_VALUE | 70 | 1 |
| procedure_commissions[33].dentist_id | INTEGER | 70 | 47 |
| procedures[41].procedure_type_id | INTEGER | 69 | 60 |
| procedures[37].commission.dentist_id | INTEGER | 69 | 24 |
| procedures[44].tooth_surfaces | ARRAY | 69 | 2 |
| procedures[38].dentist_name | VARCHAR | 68 | 29 |
| procedures[17].tooth_surfaces | NULL_VALUE | 68 | 1 |
| procedure_commissions[35] | OBJECT | 67 | 54 |
| procedure_commissions[35].procedure_type_id | INTEGER | 67 | 55 |
| procedures[38].commission.procedure_type_id | INTEGER | 67 | 59 |
| procedure_commissions[35].amount | INTEGER | 67 | 2 |
| procedures[30].tooth_surfaces[0] | VARCHAR | 67 | 7 |
| procedures[13].tooth_surfaces[3] | VARCHAR | 66 | 8 |
| procedures[39].commission | OBJECT | 66 | 52 |
| procedures[7].tooth_surfaces[4] | VARCHAR | 66 | 8 |
| procedures[44].amount | INTEGER | 66 | 36 |
| procedures[14].tooth_surfaces[3] | VARCHAR | 65 | 8 |
| procedures[38].commission.type | VARCHAR | 64 | 42 |
| procedures[39].commission.amount | INTEGER | 64 | 1 |
| procedure_commissions[11].amount | INTEGER | 63 | 16 |
| procedure_commissions[15].percentage | DECIMAL | 63 | 11 |
| procedures[20].amount | NULL_VALUE | 63 | 1 |
| checkouts[13].financial_operations_quantity | INTEGER | 62 | 1 |
| checkouts[13].payment_method | VARCHAR | 62 | 7 |
| checkouts[13] | OBJECT | 62 | 62 |
| checkouts[13].base_due_date | VARCHAR | 62 | 50 |
| checkouts[13].total_amount | INTEGER | 62 | 31 |
| checkouts[13].type | VARCHAR | 62 | 1 |
| procedures[21].commission | NULL_VALUE | 61 | 1 |
| procedures[45].id | VARCHAR | 61 | 56 |
| procedures[45].name | VARCHAR | 61 | 42 |
| procedure_commissions[2].dentist_id | NULL_VALUE | 61 | 1 |
| procedures[45] | OBJECT | 61 | 59 |
| procedures[45].tooth | VARCHAR | 61 | 24 |
| procedures[20].tooth_surfaces[2] | VARCHAR | 61 | 8 |
| procedures[45].tooth_surfaces | ARRAY | 60 | 2 |
| procedures[19].tooth_surfaces | NULL_VALUE | 60 | 1 |
| procedures[31].tooth_surfaces[0] | VARCHAR | 59 | 7 |
| procedures[39].dentist_id | INTEGER | 59 | 28 |
| procedures[2].commission.amount | INTEGER | 59 | 1 |
| procedures[42].procedure_type_id | INTEGER | 58 | 52 |
| procedures[4].tooth_surfaces[5] | VARCHAR | 58 | 6 |
| procedures[21].dentist_id | NULL_VALUE | 58 | 1 |
| procedures[24].tooth_surfaces[1] | VARCHAR | 58 | 6 |
| procedures[39].dentist_name | VARCHAR | 56 | 26 |
| procedures[39].commission.procedure_type_id | INTEGER | 56 | 51 |
| checkouts[0].base_due_date | NULL_VALUE | 56 | 1 |
| procedure_commissions[34].dentist_id | INTEGER | 56 | 36 |
| procedures[38].commission.dentist_id | INTEGER | 55 | 21 |
| procedures[45].amount | INTEGER | 55 | 31 |
| procedures[22].amount | NULL_VALUE | 54 | 1 |
| procedures[40].commission | OBJECT | 54 | 41 |
| procedures[21].tooth_surfaces[2] | VARCHAR | 54 | 7 |
| procedures[21].amount | NULL_VALUE | 53 | 1 |
| procedure_commissions[10].type | VARCHAR | 53 | 39 |
| procedures[39].commission.type | VARCHAR | 53 | 35 |
| procedures[5].tooth_surfaces[5] | VARCHAR | 53 | 6 |
| procedures[43].procedure_type_id | INTEGER | 52 | 46 |
| procedures[46] | OBJECT | 52 | 50 |
| procedures[46].id | VARCHAR | 52 | 49 |
| checkouts[14].type | VARCHAR | 52 | 1 |
| checkouts[14] | OBJECT | 52 | 52 |
| checkouts[14].payment_method | VARCHAR | 52 | 7 |
| procedures[46].tooth | VARCHAR | 52 | 20 |
| procedures[46].tooth_surfaces | ARRAY | 52 | 3 |
| checkouts[14].base_due_date | VARCHAR | 52 | 42 |
| procedures[40].dentist_id | INTEGER | 52 | 27 |
| checkouts[14].financial_operations_quantity | INTEGER | 52 | 1 |
| procedures[40].commission.amount | INTEGER | 52 | 1 |
| procedures[46].name | VARCHAR | 52 | 37 |
| checkouts[14].total_amount | INTEGER | 52 | 28 |
| procedures[22].dentist_id | NULL_VALUE | 51 | 1 |
| procedures[40].dentist_name | VARCHAR | 49 | 25 |
| procedure_commissions[36].amount | INTEGER | 49 | 1 |
| procedure_commissions[36].procedure_type_id | INTEGER | 49 | 44 |
| procedure_commissions[36] | OBJECT | 49 | 43 |
| checkouts[15] | OBJECT | 48 | 47 |
| procedures[21].dentist_name | NULL_VALUE | 48 | 1 |
| procedures[44].procedure_type_id | INTEGER | 48 | 42 |
| checkouts[15].payment_method | VARCHAR | 48 | 7 |
| checkouts[15].type | VARCHAR | 48 | 1 |
| checkouts[15].financial_operations_quantity | INTEGER | 48 | 1 |
| procedures[21].commission.dentist_id | NULL_VALUE | 48 | 1 |
| procedures[25].tooth_surfaces[1] | VARCHAR | 48 | 6 |
| checkouts[15].total_amount | INTEGER | 48 | 26 |
| checkouts[15].base_due_date | VARCHAR | 48 | 38 |
| procedures[46].amount | INTEGER | 47 | 28 |
| procedures[23].dentist_id | NULL_VALUE | 47 | 1 |
| procedures[23].amount | NULL_VALUE | 47 | 1 |
| procedures[3].commission.amount | INTEGER | 47 | 1 |
| procedures[22].commission | NULL_VALUE | 46 | 1 |
| procedures[47].tooth_surfaces | ARRAY | 45 | 4 |
| procedure_commissions[35].dentist_id | INTEGER | 45 | 31 |
| procedures[47].id | VARCHAR | 45 | 43 |
| procedures[47].tooth | VARCHAR | 45 | 18 |
| procedures[47] | OBJECT | 45 | 43 |
| procedures[26].tooth_surfaces[1] | VARCHAR | 45 | 7 |
| procedures[47].name | VARCHAR | 45 | 32 |
| procedures[39].commission.dentist_id | INTEGER | 45 | 20 |
| checkouts[0].total_amount | INTEGER | 44 | 26 |
| procedures[40].commission.procedure_type_id | INTEGER | 44 | 39 |
| procedures[20].tooth_surfaces | NULL_VALUE | 44 | 1 |
| procedures[48] | OBJECT | 43 | 42 |
| procedures[23].commission | NULL_VALUE | 43 | 1 |
| procedures[48].id | VARCHAR | 43 | 41 |
| procedures[24].amount | NULL_VALUE | 43 | 1 |
| procedures[22].tooth_surfaces[2] | VARCHAR | 43 | 6 |
| procedures[48].name | VARCHAR | 43 | 29 |
| procedures[48].tooth_surfaces | ARRAY | 43 | 3 |
| procedures[48].tooth | VARCHAR | 43 | 17 |
| checkouts[16].total_amount | INTEGER | 42 | 21 |
| procedure_commissions[37].amount | INTEGER | 42 | 1 |
| procedures[15].tooth_surfaces[3] | VARCHAR | 42 | 7 |
| procedures[40].commission.type | VARCHAR | 42 | 28 |
| procedure_commissions[11].type | VARCHAR | 42 | 30 |
| procedures[41].commission | OBJECT | 42 | 33 |
| checkouts[16].type | VARCHAR | 42 | 1 |
| procedure_commissions[37] | OBJECT | 42 | 37 |
| procedure_commissions[37].procedure_type_id | INTEGER | 42 | 37 |
| checkouts[16].financial_operations_quantity | INTEGER | 42 | 1 |
| checkouts[16] | OBJECT | 42 | 42 |
| checkouts[16].base_due_date | VARCHAR | 42 | 34 |
| checkouts[16].payment_method | VARCHAR | 42 | 7 |
| procedures[41].dentist_id | INTEGER | 41 | 26 |
| procedures[22].commission.dentist_id | NULL_VALUE | 41 | 1 |
| procedures[22].dentist_name | NULL_VALUE | 41 | 1 |
| checkouts[17].base_due_date | VARCHAR | 40 | 34 |
| checkouts[17].total_amount | INTEGER | 40 | 19 |
| procedures[23].tooth_surfaces | NULL_VALUE | 40 | 1 |
| checkouts[17].payment_method | VARCHAR | 40 | 7 |
| checkouts[17].type | VARCHAR | 40 | 1 |
| procedures[24].dentist_id | NULL_VALUE | 40 | 1 |
| checkouts[17].financial_operations_quantity | INTEGER | 40 | 1 |
| procedures[16].tooth_surfaces[3] | VARCHAR | 40 | 6 |
| checkouts[17] | OBJECT | 40 | 40 |
| procedures[33].tooth_surfaces[0] | VARCHAR | 40 | 6 |
| procedures[45].procedure_type_id | INTEGER | 40 | 37 |
| procedures[41].commission.amount | INTEGER | 40 | 1 |
| procedures[9].tooth_surfaces[4] | VARCHAR | 39 | 8 |
| procedures[8].tooth_surfaces[4] | VARCHAR | 39 | 7 |
| procedures[47].amount | INTEGER | 39 | 24 |
| procedures[32].tooth_surfaces[0] | VARCHAR | 39 | 6 |
| procedure_commissions[38].procedure_type_id | INTEGER | 38 | 34 |
| procedure_commissions[3].dentist_id | NULL_VALUE | 38 | 1 |
| procedures[49].tooth | VARCHAR | 38 | 16 |
| procedure_commissions[38] | OBJECT | 38 | 34 |
| procedures[49].tooth_surfaces | ARRAY | 38 | 2 |
| procedures[41].dentist_name | VARCHAR | 38 | 24 |
| procedures[49] | OBJECT | 38 | 37 |
| procedures[21].tooth_surfaces | NULL_VALUE | 38 | 1 |
| procedures[49].name | VARCHAR | 38 | 28 |
| procedure_commissions[38].amount | INTEGER | 38 | 1 |
| procedures[23].dentist_name | NULL_VALUE | 38 | 1 |
| procedures[23].commission.dentist_id | NULL_VALUE | 38 | 1 |
| procedures[49].id | VARCHAR | 38 | 36 |
| procedures[50].id | VARCHAR | 37 | 35 |
| procedures[27].tooth_surfaces[1] | VARCHAR | 37 | 8 |
| checkouts[18] | OBJECT | 37 | 36 |
| procedures[50].tooth_surfaces | ARRAY | 37 | 3 |
| procedures[50] | OBJECT | 37 | 36 |
| procedures[48].amount | INTEGER | 37 | 21 |
| procedures[50].tooth | VARCHAR | 37 | 17 |
| procedures[50].name | VARCHAR | 37 | 26 |
| checkouts[18].financial_operations_quantity | INTEGER | 37 | 1 |
| checkouts[18].total_amount | INTEGER | 37 | 19 |
| checkouts[18].payment_method | VARCHAR | 37 | 7 |
| procedures[40].commission.dentist_id | INTEGER | 37 | 17 |
| checkouts[18].base_due_date | VARCHAR | 37 | 32 |
| procedures[7].tooth_surfaces[5] | VARCHAR | 37 | 6 |
| checkouts[18].type | VARCHAR | 37 | 1 |
| procedures[6].tooth_surfaces[5] | VARCHAR | 37 | 6 |
| procedures[42].commission | OBJECT | 36 | 30 |
| procedures[25].amount | NULL_VALUE | 36 | 1 |
| procedures[29].amount | NULL_VALUE | 36 | 1 |
| procedures[24].commission | NULL_VALUE | 36 | 1 |
| procedures[46].procedure_type_id | INTEGER | 36 | 33 |
| procedures[25].dentist_id | NULL_VALUE | 35 | 1 |
| procedures[22].tooth_surfaces | NULL_VALUE | 34 | 1 |
| procedures[42].commission.amount | INTEGER | 34 | 1 |
| procedures[10].tooth_surfaces[4] | VARCHAR | 34 | 6 |
| procedures[41].commission.procedure_type_id | INTEGER | 34 | 31 |
| procedures[49].amount | INTEGER | 34 | 20 |
| procedures[1].commission.amount | NULL_VALUE | 34 | 1 |
| procedures[51].id | VARCHAR | 33 | 32 |
| checkouts[19].total_amount | INTEGER | 33 | 17 |
| checkouts[19].financial_operations_quantity | INTEGER | 33 | 1 |
| procedures[26].amount | NULL_VALUE | 33 | 1 |
| checkouts[19] | OBJECT | 33 | 33 |
| procedures[4].commission.amount | INTEGER | 33 | 1 |
| checkouts[19].type | VARCHAR | 33 | 1 |
| procedures[27].amount | NULL_VALUE | 33 | 1 |
| procedures[50].amount | INTEGER | 33 | 19 |
| procedures[28].tooth_surfaces[1] | VARCHAR | 33 | 6 |
| procedures[51].tooth | VARCHAR | 33 | 11 |
| procedure_commissions[39].amount | INTEGER | 33 | 1 |
| procedures[51] | OBJECT | 33 | 31 |
| procedure_commissions[39].procedure_type_id | INTEGER | 33 | 29 |
| procedures[25].commission | NULL_VALUE | 33 | 1 |
| procedures[51].name | VARCHAR | 33 | 24 |
| checkouts[19].payment_method | VARCHAR | 33 | 6 |
| checkouts[19].base_due_date | VARCHAR | 33 | 28 |
| procedures[4].amount | INTEGER | 33 | 26 |
| procedure_commissions[39] | OBJECT | 33 | 29 |
| procedures[42].dentist_id | INTEGER | 32 | 20 |
| procedure_commissions[36].dentist_id | INTEGER | 32 | 25 |
| procedures[28].amount | NULL_VALUE | 32 | 1 |
| procedures[43].commission | OBJECT | 32 | 26 |
| procedures[41].commission.type | VARCHAR | 32 | 20 |
| procedures[51].tooth_surfaces | ARRAY | 32 | 5 |
| procedure_commissions[12].type | VARCHAR | 32 | 24 |
| procedures[52].name | VARCHAR | 31 | 22 |
| procedures[52].tooth | VARCHAR | 31 | 15 |
| procedures[52] | OBJECT | 31 | 30 |
| procedures[26].dentist_id | NULL_VALUE | 31 | 1 |
| procedures[42].dentist_name | VARCHAR | 31 | 19 |
| procedures[24].dentist_name | NULL_VALUE | 31 | 1 |
| procedures[52].id | VARCHAR | 31 | 30 |
| procedures[24].commission.dentist_id | NULL_VALUE | 31 | 1 |
| procedures[42].commission.procedure_type_id | INTEGER | 30 | 28 |
| checkouts[20].payment_method | VARCHAR | 30 | 5 |
| checkouts[20] | OBJECT | 30 | 30 |
| procedures[47].procedure_type_id | INTEGER | 30 | 27 |
| procedures[17].tooth_surfaces[3] | VARCHAR | 30 | 8 |
| checkouts[20].financial_operations_quantity | INTEGER | 30 | 1 |
| procedures[30].amount | NULL_VALUE | 30 | 1 |
| procedures[24].tooth_surfaces | NULL_VALUE | 30 | 1 |
| checkouts[20].total_amount | INTEGER | 30 | 13 |
| procedures[52].tooth_surfaces | ARRAY | 30 | 3 |
| procedures[43].commission.amount | INTEGER | 30 | 1 |
| checkouts[20].type | VARCHAR | 30 | 1 |
| checkouts[20].base_due_date | VARCHAR | 30 | 25 |
| procedures[43].dentist_id | INTEGER | 29 | 19 |
| procedures[53].tooth | VARCHAR | 29 | 15 |
| procedures[53].id | VARCHAR | 29 | 28 |
| procedures[44].commission | OBJECT | 29 | 23 |
| procedures[53] | OBJECT | 29 | 28 |
| procedures[53].name | VARCHAR | 29 | 22 |
| procedures[44].commission.amount | INTEGER | 28 | 1 |
| procedure_commissions[40].amount | INTEGER | 28 | 1 |
| procedures[53].tooth_surfaces | ARRAY | 28 | 3 |
| procedures[48].procedure_type_id | INTEGER | 28 | 25 |
| checkouts[21].payment_method | VARCHAR | 28 | 5 |
| checkouts[21].base_due_date | VARCHAR | 28 | 24 |
| procedures[26].commission | NULL_VALUE | 28 | 1 |
| checkouts[21].financial_operations_quantity | INTEGER | 28 | 1 |
| procedures[43].dentist_name | VARCHAR | 28 | 18 |
| procedures[41].commission.dentist_id | INTEGER | 28 | 17 |
| checkouts[21].total_amount | INTEGER | 28 | 13 |
| procedure_commissions[40] | OBJECT | 28 | 26 |
| checkouts[21] | OBJECT | 28 | 28 |
| procedure_commissions[40].procedure_type_id | INTEGER | 28 | 26 |
| checkouts[21].type | VARCHAR | 28 | 1 |
| procedures[34].tooth_surfaces[0] | VARCHAR | 28 | 5 |
| procedures[42].commission.type | VARCHAR | 28 | 18 |
| procedures[23].tooth_surfaces[2] | VARCHAR | 28 | 6 |
| procedures[54].id | VARCHAR | 27 | 26 |
| procedures[44].dentist_id | INTEGER | 27 | 16 |
| procedures[54] | OBJECT | 27 | 26 |
| procedures[27].dentist_id | NULL_VALUE | 27 | 1 |
| procedures[51].amount | INTEGER | 27 | 17 |
| procedures[54].tooth | VARCHAR | 27 | 13 |
| procedures[54].name | VARCHAR | 27 | 19 |
| procedure_commissions[16].percentage | DECIMAL | 27 | 9 |
| procedures[13].tooth_surfaces[4] | VARCHAR | 26 | 6 |
| procedures[55].tooth | VARCHAR | 26 | 12 |
| procedures[25].dentist_name | NULL_VALUE | 26 | 1 |
| procedures[43].commission.procedure_type_id | INTEGER | 26 | 24 |
| procedures[55] | OBJECT | 26 | 25 |
| procedures[24].tooth_surfaces[2] | VARCHAR | 26 | 6 |
| procedures[25].commission.dentist_id | NULL_VALUE | 26 | 1 |
| procedures[55].name | VARCHAR | 26 | 20 |
| procedures[53].amount | INTEGER | 26 | 16 |
| procedure_commissions[37].dentist_id | INTEGER | 26 | 20 |
| procedures[5].amount | INTEGER | 26 | 23 |
| procedures[5].commission.amount | INTEGER | 26 | 1 |
| procedures[54].tooth_surfaces | ARRAY | 26 | 3 |
| procedures[44].dentist_name | VARCHAR | 26 | 15 |
| procedures[55].id | VARCHAR | 26 | 25 |
| procedures[29].tooth_surfaces[1] | VARCHAR | 25 | 6 |
| procedure_commissions[41] | OBJECT | 25 | 23 |
| procedure_commissions[41].procedure_type_id | INTEGER | 25 | 23 |
| procedure_commissions[41].amount | INTEGER | 25 | 1 |
| procedure_commissions[13].type | VARCHAR | 25 | 16 |
| procedures[52].amount | INTEGER | 25 | 17 |
| procedures[55].tooth_surfaces | ARRAY | 25 | 3 |
| procedures[26].tooth_surfaces[2] | VARCHAR | 25 | 6 |
| procedures[35].tooth_surfaces[0] | VARCHAR | 25 | 4 |
| checkouts[1].financial_operations_quantity | NULL_VALUE | 24 | 1 |
| procedures[55].amount | INTEGER | 24 | 14 |
| procedures[45].dentist_id | INTEGER | 24 | 14 |
| procedures[42].commission.dentist_id | INTEGER | 24 | 15 |
| procedures[32].amount | NULL_VALUE | 24 | 1 |
| procedures[14].tooth_surfaces[4] | VARCHAR | 24 | 6 |
| procedures[45].commission | OBJECT | 24 | 19 |
| procedures[43].commission.type | VARCHAR | 24 | 14 |
| checkouts[22].financial_operations_quantity | INTEGER | 23 | 1 |
| checkouts[22].payment_method | VARCHAR | 23 | 4 |
| checkouts[1].base_due_date | NULL_VALUE | 23 | 1 |
| procedures[45].commission.amount | INTEGER | 23 | 1 |
| checkouts[22].type | VARCHAR | 23 | 1 |
| checkouts[22].total_amount | INTEGER | 23 | 11 |
| checkouts[22].base_due_date | VARCHAR | 23 | 20 |
| procedures[45].dentist_name | VARCHAR | 23 | 13 |
| procedures[31].amount | NULL_VALUE | 23 | 1 |
| procedure_commissions[16].percentage | INTEGER | 23 | 2 |
| checkouts[22] | OBJECT | 23 | 23 |
| procedure_commissions[17].percentage | DECIMAL | 23 | 8 |
| procedures[49].procedure_type_id | INTEGER | 23 | 21 |
| procedures[54].amount | INTEGER | 23 | 15 |
| procedures[2].commission.amount | NULL_VALUE | 23 | 1 |
| procedure_commissions[38].dentist_id | INTEGER | 23 | 19 |
| procedures[44].commission.procedure_type_id | INTEGER | 23 | 21 |
| procedures[25].tooth_surfaces | NULL_VALUE | 22 | 1 |
| procedures[50].procedure_type_id | INTEGER | 22 | 20 |
| procedures[25].tooth_surfaces[2] | VARCHAR | 22 | 8 |
| procedures[26].commission.dentist_id | NULL_VALUE | 22 | 1 |
| procedure_commissions[4].dentist_id | NULL_VALUE | 22 | 1 |
| procedures[36].tooth_surfaces[0] | VARCHAR | 22 | 6 |
| checkouts[0].payment_method | NULL_VALUE | 22 | 1 |
| procedures[46].commission | OBJECT | 22 | 18 |
| procedures[27].commission | NULL_VALUE | 22 | 1 |
| procedures[28].dentist_id | NULL_VALUE | 22 | 1 |
| procedures[46].dentist_id | INTEGER | 22 | 15 |
| procedures[26].dentist_name | NULL_VALUE | 22 | 1 |
| checkouts[23].payment_method | VARCHAR | 21 | 4 |
| procedures[46].commission.amount | INTEGER | 21 | 1 |
| procedures[28].commission | NULL_VALUE | 21 | 1 |
| procedures[46].dentist_name | VARCHAR | 21 | 14 |
| procedure_commissions[42].amount | INTEGER | 21 | 1 |
| checkouts[23].financial_operations_quantity | INTEGER | 21 | 1 |
| checkouts[23].base_due_date | VARCHAR | 21 | 18 |
| checkouts[23] | OBJECT | 21 | 21 |
| checkouts[23].total_amount | INTEGER | 21 | 10 |
| procedures[43].commission.dentist_id | INTEGER | 21 | 14 |
| procedure_commissions[42] | OBJECT | 21 | 19 |
| procedure_commissions[43] | OBJECT | 21 | 19 |
| procedures[44].commission.type | VARCHAR | 21 | 12 |
| procedures[31].tooth_surfaces[1] | VARCHAR | 21 | 5 |
| procedure_commissions[43].procedure_type_id | INTEGER | 21 | 19 |
| procedures[8].tooth_surfaces[5] | VARCHAR | 21 | 7 |
| procedures[6].commission.amount | INTEGER | 21 | 1 |
| procedures[11].tooth_surfaces[4] | VARCHAR | 21 | 7 |
| procedure_commissions[42].procedure_type_id | INTEGER | 21 | 19 |
| procedure_commissions[43].amount | INTEGER | 21 | 1 |
| checkouts[23].type | VARCHAR | 21 | 1 |
| checkouts[24].base_due_date | VARCHAR | 20 | 18 |
| procedures[29].commission | NULL_VALUE | 20 | 1 |
| procedures[56].tooth | VARCHAR | 20 | 9 |
| procedures[12].tooth_surfaces[4] | VARCHAR | 20 | 5 |
| procedure_commissions[14].type | VARCHAR | 20 | 16 |
| checkouts[24].type | VARCHAR | 20 | 1 |
| procedure_commissions[39].dentist_id | INTEGER | 20 | 16 |
| checkouts[24].payment_method | VARCHAR | 20 | 4 |
| procedure_commissions[44].procedure_type_id | INTEGER | 20 | 18 |
| procedures[27].tooth_surfaces[2] | VARCHAR | 20 | 6 |
| procedure_commissions[44] | OBJECT | 20 | 18 |
| checkouts[24] | OBJECT | 20 | 20 |
| procedures[56].id | VARCHAR | 20 | 19 |
| procedure_commissions[44].amount | INTEGER | 20 | 1 |
| checkouts[24].total_amount | INTEGER | 20 | 9 |
| procedures[56].name | VARCHAR | 20 | 15 |
| procedures[56] | OBJECT | 20 | 19 |
| procedures[36].amount | NULL_VALUE | 20 | 1 |
| checkouts[24].financial_operations_quantity | INTEGER | 20 | 1 |
| procedures[56].tooth_surfaces | ARRAY | 20 | 1 |
| checkouts[25].type | VARCHAR | 19 | 1 |
| checkouts[25].payment_method | VARCHAR | 19 | 4 |
| procedures[27].commission.dentist_id | NULL_VALUE | 19 | 1 |
| checkouts[25] | OBJECT | 19 | 19 |
| procedures[44].commission.dentist_id | INTEGER | 19 | 11 |
| checkouts[25].base_due_date | VARCHAR | 19 | 18 |
| checkouts[25].total_amount | INTEGER | 19 | 8 |
| procedures[27].dentist_name | NULL_VALUE | 19 | 1 |
| checkouts[25].financial_operations_quantity | INTEGER | 19 | 1 |
| procedure_commissions[40].dentist_id | INTEGER | 19 | 16 |
| procedures[30].commission | NULL_VALUE | 18 | 1 |
| checkouts[27].total_amount | INTEGER | 18 | 8 |
| checkouts[26].total_amount | INTEGER | 18 | 8 |
| procedures[58] | OBJECT | 18 | 17 |
| procedures[51].procedure_type_id | INTEGER | 18 | 17 |
| checkouts[27].payment_method | VARCHAR | 18 | 4 |
| procedures[57].id | VARCHAR | 18 | 17 |
| checkouts[28].base_due_date | VARCHAR | 18 | 17 |
| checkouts[28] | OBJECT | 18 | 18 |
| checkouts[27] | OBJECT | 18 | 18 |
| procedures[9].tooth_surfaces[5] | VARCHAR | 18 | 4 |
| procedures[58].name | VARCHAR | 18 | 13 |
| checkouts[26].type | VARCHAR | 18 | 1 |
| procedures[46].commission.procedure_type_id | INTEGER | 18 | 17 |
| checkouts[26].financial_operations_quantity | INTEGER | 18 | 1 |
| checkouts[28].type | VARCHAR | 18 | 1 |
| checkouts[29].payment_method | VARCHAR | 18 | 4 |
| checkouts[28].total_amount | INTEGER | 18 | 8 |
| checkouts[29].total_amount | INTEGER | 18 | 8 |
| procedures[58].tooth_surfaces | ARRAY | 18 | 3 |
| procedures[58].id | VARCHAR | 18 | 17 |
| checkouts[29].financial_operations_quantity | INTEGER | 18 | 1 |
| checkouts[27].financial_operations_quantity | INTEGER | 18 | 1 |
| procedures[20].tooth_surfaces[3] | VARCHAR | 18 | 6 |
| checkouts[29].type | VARCHAR | 18 | 1 |
| checkouts[26] | OBJECT | 18 | 18 |
| procedures[10].tooth_surfaces[5] | VARCHAR | 18 | 3 |
| procedures[57].tooth_surfaces | ARRAY | 18 | 3 |
| checkouts[27].base_due_date | VARCHAR | 18 | 17 |
| checkouts[28].payment_method | VARCHAR | 18 | 4 |
| procedures[57].tooth | VARCHAR | 18 | 8 |
| procedures[57].name | VARCHAR | 18 | 13 |
| procedures[57] | OBJECT | 18 | 17 |
| procedure_commissions[17].percentage | INTEGER | 18 | 2 |
| procedures[45].commission.procedure_type_id | INTEGER | 18 | 18 |
| checkouts[27].type | VARCHAR | 18 | 1 |
| procedures[7].commission.amount | INTEGER | 18 | 1 |
| checkouts[26].base_due_date | VARCHAR | 18 | 17 |
| procedures[18].tooth_surfaces[3] | VARCHAR | 18 | 7 |
| checkouts[26].payment_method | VARCHAR | 18 | 4 |
| procedures[58].tooth | VARCHAR | 18 | 10 |
| checkouts[28].financial_operations_quantity | INTEGER | 18 | 1 |
| checkouts[29] | OBJECT | 18 | 18 |
| checkouts[29].base_due_date | VARCHAR | 18 | 17 |
| procedures[60] | OBJECT | 17 | 16 |
| procedure_commissions[5].dentist_id | NULL_VALUE | 17 | 1 |
| procedures[59].tooth_surfaces | ARRAY | 17 | 2 |
| procedures[52].procedure_type_id | INTEGER | 17 | 16 |
| procedure_commissions[18].percentage | INTEGER | 17 | 2 |
| procedures[59].name | VARCHAR | 17 | 13 |
| procedures[59].tooth | VARCHAR | 17 | 8 |
| procedures[56].amount | INTEGER | 17 | 9 |
| procedures[59] | OBJECT | 17 | 16 |
| procedures[60].tooth_surfaces | ARRAY | 17 | 4 |
| procedures[31].commission | NULL_VALUE | 17 | 1 |
| procedures[60].tooth | VARCHAR | 17 | 11 |
| procedures[47].commission | OBJECT | 17 | 13 |
| procedure_commissions[41].dentist_id | INTEGER | 17 | 15 |
| procedures[60].id | VARCHAR | 17 | 16 |
| procedures[60].name | VARCHAR | 17 | 14 |
| procedure_commissions[15].type | VARCHAR | 17 | 14 |
| procedures[59].id | VARCHAR | 17 | 16 |
| procedure_commissions[45] | OBJECT | 16 | 14 |
| procedures[47].commission.amount | INTEGER | 16 | 1 |
| procedures[35].amount | NULL_VALUE | 16 | 1 |
| procedures[46].commission.type | VARCHAR | 16 | 11 |
| procedure_commissions[45].procedure_type_id | INTEGER | 16 | 14 |
| procedures[47].dentist_id | INTEGER | 16 | 9 |
| procedures[8].amount | INTEGER | 16 | 15 |
| procedures[37].tooth_surfaces[0] | VARCHAR | 16 | 4 |
| procedures[46].commission.dentist_id | INTEGER | 16 | 11 |
| procedures[45].commission.dentist_id | INTEGER | 16 | 9 |
| procedure_commissions[45].amount | INTEGER | 16 | 1 |
| procedures[45].commission.type | VARCHAR | 16 | 12 |
| procedures[8].commission.amount | INTEGER | 16 | 1 |
| procedures[53].procedure_type_id | INTEGER | 16 | 15 |
| procedures[28].tooth_surfaces[2] | VARCHAR | 15 | 6 |
| procedures[61].id | VARCHAR | 15 | 14 |
| procedures[17].tooth_surfaces[4] | VARCHAR | 15 | 7 |
| procedures[21].tooth_surfaces[3] | VARCHAR | 15 | 7 |
| procedures[54].procedure_type_id | INTEGER | 15 | 14 |
| procedure_commissions[43].dentist_id | INTEGER | 15 | 13 |
| procedures[15].tooth_surfaces[4] | VARCHAR | 15 | 5 |
| procedures[61].name | VARCHAR | 15 | 13 |
| procedures[29].dentist_id | NULL_VALUE | 15 | 1 |
| procedures[61] | OBJECT | 15 | 14 |
| procedures[28].dentist_name | NULL_VALUE | 15 | 1 |
| procedures[28].commission.dentist_id | NULL_VALUE | 15 | 1 |
| procedures[3].commission.amount | NULL_VALUE | 15 | 1 |
| procedures[33].tooth_surfaces[1] | VARCHAR | 15 | 5 |
| procedures[48].dentist_id | INTEGER | 15 | 8 |
| procedures[48].commission | OBJECT | 15 | 11 |
| procedures[47].dentist_name | VARCHAR | 15 | 9 |
| procedure_commissions[16].type | VARCHAR | 15 | 12 |
| procedures[61].tooth | VARCHAR | 15 | 10 |
| procedures[39].amount | NULL_VALUE | 15 | 1 |
| procedures[19].tooth_surfaces[3] | VARCHAR | 15 | 5 |
| procedures[61].tooth_surfaces | ARRAY | 15 | 1 |
| procedures[57].amount | INTEGER | 14 | 10 |
| procedures[62].name | VARCHAR | 14 | 11 |
| procedures[9].commission.amount | INTEGER | 14 | 1 |
| procedures[62].tooth | VARCHAR | 14 | 6 |
| procedures[32].tooth_surfaces[1] | VARCHAR | 14 | 5 |
| procedures[55].procedure_type_id | INTEGER | 14 | 13 |
| procedures[9].amount | INTEGER | 14 | 12 |
| procedures[26].tooth_surfaces | NULL_VALUE | 14 | 1 |
| checkouts[30].base_due_date | VARCHAR | 14 | 13 |
| procedure_commissions[44].dentist_id | INTEGER | 14 | 12 |
| checkouts[30].payment_method | VARCHAR | 14 | 4 |
| procedures[38].amount | NULL_VALUE | 14 | 1 |
| procedures[48].dentist_name | VARCHAR | 14 | 8 |
| procedures[62].tooth_surfaces | ARRAY | 14 | 1 |
| checkouts[30] | OBJECT | 14 | 14 |
| checkouts[30].total_amount | INTEGER | 14 | 8 |
| procedures[62].id | VARCHAR | 14 | 13 |
| procedures[27].tooth_surfaces | NULL_VALUE | 14 | 1 |
| procedures[32].commission | NULL_VALUE | 14 | 1 |
| procedures[60].amount | INTEGER | 14 | 10 |
| procedures[62] | OBJECT | 14 | 13 |
| procedure_commissions[17].type | VARCHAR | 14 | 12 |
| procedures[59].amount | INTEGER | 14 | 10 |
| checkouts[30].financial_operations_quantity | INTEGER | 14 | 1 |
| procedures[48].commission.amount | INTEGER | 14 | 1 |
| procedure_commissions[42].dentist_id | INTEGER | 14 | 12 |
| checkouts[30].type | VARCHAR | 14 | 1 |
| procedures[58].amount | INTEGER | 14 | 9 |
| procedures[49].dentist_id | INTEGER | 14 | 9 |
| procedures[49].commission | OBJECT | 13 | 10 |
| procedure_commissions[46].amount | INTEGER | 13 | 1 |
| procedure_commissions[18].percentage | DECIMAL | 13 | 7 |
| procedures[50].commission | OBJECT | 13 | 10 |
| procedures[34].amount | NULL_VALUE | 13 | 1 |
| procedures[33].amount | NULL_VALUE | 13 | 1 |
| procedures[47].commission.procedure_type_id | INTEGER | 13 | 12 |
| procedure_commissions[46] | OBJECT | 13 | 12 |
| procedures[61].amount | INTEGER | 13 | 10 |
| procedures[22].tooth_surfaces[3] | VARCHAR | 13 | 6 |
| procedures[49].dentist_name | VARCHAR | 13 | 9 |
| procedures[30].dentist_id | NULL_VALUE | 13 | 1 |
| procedure_commissions[46].procedure_type_id | INTEGER | 13 | 12 |
| procedures[16].tooth_surfaces[4] | VARCHAR | 13 | 5 |
| procedures[37].amount | NULL_VALUE | 13 | 1 |
| procedures[50].commission.amount | INTEGER | 12 | 1 |
| procedures[41].amount | NULL_VALUE | 12 | 1 |
| procedures[31].dentist_id | NULL_VALUE | 12 | 1 |
| procedures[35].tooth_surfaces[1] | VARCHAR | 12 | 5 |
| procedures[14].tooth_surfaces[5] | VARCHAR | 12 | 4 |
| procedures[30].tooth_surfaces[1] | VARCHAR | 12 | 6 |
| procedures[49].commission.amount | INTEGER | 12 | 1 |
| procedures[40].amount | NULL_VALUE | 12 | 1 |
| procedures[33].commission | NULL_VALUE | 12 | 1 |
| procedures[50].dentist_id | INTEGER | 12 | 7 |
| procedures[62].amount | INTEGER | 12 | 9 |
| procedures[31].tooth_surfaces[2] | VARCHAR | 12 | 4 |
| procedure_commissions[45].dentist_id | INTEGER | 12 | 10 |
| checkouts[33].base_due_date | VARCHAR | 11 | 11 |
| checkouts[32].payment_method | VARCHAR | 11 | 4 |
| procedures[47].commission.type | VARCHAR | 11 | 8 |
| procedure_commissions[6].dentist_id | NULL_VALUE | 11 | 1 |
| checkouts[32].base_due_date | VARCHAR | 11 | 11 |
| checkouts[33].total_amount | INTEGER | 11 | 7 |
| checkouts[32].total_amount | INTEGER | 11 | 7 |
| checkouts[2].card_brand | VARCHAR | 11 | 4 |
| checkouts[31] | OBJECT | 11 | 11 |
| checkouts[1].payment_method | NULL_VALUE | 11 | 1 |
| checkouts[34].type | VARCHAR | 11 | 1 |
| procedure_commissions[47] | OBJECT | 11 | 10 |
| procedure_commissions[47].procedure_type_id | INTEGER | 11 | 10 |
| checkouts[31].total_amount | INTEGER | 11 | 7 |
| checkouts[32] | OBJECT | 11 | 11 |
| procedures[48].commission.procedure_type_id | INTEGER | 11 | 10 |
| checkouts[31].base_due_date | VARCHAR | 11 | 11 |
| checkouts[33].financial_operations_quantity | INTEGER | 11 | 1 |
| checkouts[34].base_due_date | VARCHAR | 11 | 11 |
| procedures[42].amount | NULL_VALUE | 11 | 1 |
| checkouts[34].financial_operations_quantity | INTEGER | 11 | 1 |
| checkouts[32].financial_operations_quantity | INTEGER | 11 | 1 |
| checkouts[34].total_amount | INTEGER | 11 | 7 |
| checkouts[34] | OBJECT | 11 | 11 |
| procedure_commissions[47].amount | INTEGER | 11 | 1 |
| checkouts[33].payment_method | VARCHAR | 11 | 4 |
| checkouts[31].payment_method | VARCHAR | 11 | 4 |
| checkouts[34].payment_method | VARCHAR | 11 | 4 |
| procedures[50].dentist_name | VARCHAR | 11 | 7 |
| checkouts[2].point_of_sale_id | VARCHAR | 11 | 11 |
| checkouts[31].financial_operations_quantity | INTEGER | 11 | 1 |
| checkouts[32].type | VARCHAR | 11 | 1 |
| checkouts[31].type | VARCHAR | 11 | 1 |
| checkouts[33] | OBJECT | 11 | 11 |
| checkouts[33].type | VARCHAR | 11 | 1 |
| checkouts[36].type | VARCHAR | 10 | 1 |
| procedures[63].id | VARCHAR | 10 | 9 |
| procedures[47].commission.dentist_id | INTEGER | 10 | 5 |
| procedures[64].name | VARCHAR | 10 | 7 |
| checkouts[36].total_amount | INTEGER | 10 | 7 |
| procedures[63].tooth | VARCHAR | 10 | 5 |
| checkouts[36].payment_method | VARCHAR | 10 | 3 |
| checkouts[35] | OBJECT | 10 | 10 |
| procedures[39].tooth_surfaces[0] | VARCHAR | 10 | 3 |
| procedures[63].tooth_surfaces | ARRAY | 10 | 1 |
| checkouts[35].total_amount | INTEGER | 10 | 6 |
| procedures[63] | OBJECT | 10 | 9 |
| procedure_commissions[18].type | VARCHAR | 10 | 9 |
| procedures[63].name | VARCHAR | 10 | 7 |
| procedures[52].commission | OBJECT | 10 | 9 |
| checkouts[35].financial_operations_quantity | INTEGER | 10 | 1 |
| procedures[48].commission.type | VARCHAR | 10 | 8 |
| procedures[64].tooth_surfaces | ARRAY | 10 | 4 |
| procedures[15].tooth_surfaces[5] | VARCHAR | 10 | 5 |
| procedure_commissions[8].dentist_id | NULL_VALUE | 10 | 1 |
| procedures[63].amount | INTEGER | 10 | 6 |
| procedures[64] | OBJECT | 10 | 9 |
| checkouts[36].financial_operations_quantity | INTEGER | 10 | 1 |
| procedures[65] | OBJECT | 10 | 9 |
| checkouts[36] | OBJECT | 10 | 10 |
| procedures[64].id | VARCHAR | 10 | 9 |
| procedures[13].tooth_surfaces[5] | VARCHAR | 10 | 3 |
| procedures[51].commission | OBJECT | 10 | 9 |
| checkouts[35].base_due_date | VARCHAR | 10 | 10 |
| procedures[65].tooth_surfaces | ARRAY | 10 | 4 |
| procedures[65].tooth | VARCHAR | 10 | 6 |
| procedures[56].procedure_type_id | INTEGER | 10 | 9 |
| procedure_commissions[46].dentist_id | INTEGER | 10 | 9 |
| procedures[64].tooth | VARCHAR | 10 | 6 |
| procedures[65].id | VARCHAR | 10 | 9 |
| procedure_commissions[19].type | VARCHAR | 10 | 8 |
| procedures[52].commission.amount | INTEGER | 10 | 1 |
| procedure_commissions[19].percentage | DECIMAL | 10 | 7 |
| checkouts[35].payment_method | VARCHAR | 10 | 3 |
| procedures[32].dentist_id | NULL_VALUE | 10 | 1 |
| procedures[65].name | VARCHAR | 10 | 7 |
| procedures[31].tooth_surfaces | NULL_VALUE | 10 | 1 |
| procedures[10].commission.amount | INTEGER | 10 | 1 |
| procedures[38].tooth_surfaces[0] | VARCHAR | 10 | 2 |
| procedure_commissions[19].percentage | INTEGER | 10 | 2 |
| checkouts[36].base_due_date | VARCHAR | 10 | 10 |
| procedures[34].commission | NULL_VALUE | 10 | 1 |
| checkouts[35].type | VARCHAR | 10 | 1 |
| procedures[34].tooth_surfaces[1] | VARCHAR | 10 | 5 |
| procedures[51].commission.amount | INTEGER | 10 | 1 |
| procedures[28].tooth_surfaces | NULL_VALUE | 10 | 1 |
| procedures[11].tooth_surfaces[5] | VARCHAR | 10 | 5 |
| procedures[35].commission | NULL_VALUE | 9 | 1 |
| procedures[61].procedure_type_id | INTEGER | 9 | 8 |
| procedures[52].dentist_id | INTEGER | 9 | 7 |
| procedures[53].commission.amount | INTEGER | 9 | 1 |
| procedures[32].tooth_surfaces | NULL_VALUE | 9 | 1 |
| procedure_commissions[48].amount | INTEGER | 9 | 1 |
| procedures[65].amount | INTEGER | 9 | 7 |
| procedures[53].commission | OBJECT | 9 | 8 |
| procedures[50].commission.type | VARCHAR | 9 | 8 |
| procedure_commissions[48].procedure_type_id | INTEGER | 9 | 8 |
| procedures[59].procedure_type_id | INTEGER | 9 | 8 |
| procedures[60].procedure_type_id | INTEGER | 9 | 8 |
| procedures[48].commission.dentist_id | INTEGER | 9 | 4 |
| procedures[49].commission.type | VARCHAR | 9 | 8 |
| procedure_commissions[48] | OBJECT | 9 | 8 |
| procedures[50].commission.procedure_type_id | INTEGER | 9 | 9 |
| procedures[58].procedure_type_id | INTEGER | 9 | 8 |
| procedures[64].amount | INTEGER | 9 | 6 |
| procedure_commissions[20].percentage | INTEGER | 9 | 2 |
| procedures[12].tooth_surfaces[5] | VARCHAR | 9 | 3 |
| procedures[62].procedure_type_id | INTEGER | 9 | 8 |
| procedures[57].procedure_type_id | INTEGER | 9 | 8 |
| procedures[49].commission.procedure_type_id | INTEGER | 9 | 9 |
| procedures[11].commission.amount | INTEGER | 9 | 1 |
| procedures[33].dentist_id | NULL_VALUE | 9 | 1 |
| procedures[34].dentist_id | NULL_VALUE | 8 | 1 |
| procedures[72].tooth | VARCHAR | 8 | 6 |
| procedures[29].commission.dentist_id | NULL_VALUE | 8 | 1 |
| procedures[68].tooth_surfaces | ARRAY | 8 | 1 |
| procedures[69].tooth | VARCHAR | 8 | 5 |
| procedures[67].name | VARCHAR | 8 | 6 |
| procedure_commissions[49].amount | INTEGER | 8 | 1 |
| procedures[51].commission.procedure_type_id | INTEGER | 8 | 8 |
| procedures[49].commission.dentist_id | INTEGER | 8 | 5 |
| procedures[68].name | VARCHAR | 8 | 6 |
| procedures[52].dentist_name | VARCHAR | 8 | 6 |
| procedures[73].name | VARCHAR | 8 | 6 |
| procedures[71].tooth_surfaces | ARRAY | 8 | 3 |
| procedures[74].tooth_surfaces | ARRAY | 8 | 2 |
| procedures[73].id | VARCHAR | 8 | 7 |
| procedures[70] | OBJECT | 8 | 7 |
| procedures[66].name | VARCHAR | 8 | 5 |
| procedures[74] | OBJECT | 8 | 7 |
| procedures[70].tooth | VARCHAR | 8 | 4 |
| procedures[70].amount | INTEGER | 8 | 5 |
| procedures[69].id | VARCHAR | 8 | 7 |
| procedures[67].tooth | VARCHAR | 8 | 5 |
| procedures[72].name | VARCHAR | 8 | 5 |
| procedures[68].tooth | VARCHAR | 8 | 5 |
| procedures[74].name | VARCHAR | 8 | 6 |
| procedures[72].tooth_surfaces | ARRAY | 8 | 2 |
| procedures[71].tooth | VARCHAR | 8 | 5 |
| procedures[70].tooth_surfaces | ARRAY | 8 | 1 |
| procedures[67].id | VARCHAR | 8 | 7 |
| procedures[66].tooth | VARCHAR | 8 | 4 |
| procedure_commissions[20].percentage | DECIMAL | 8 | 5 |
| procedures[29].dentist_name | NULL_VALUE | 8 | 1 |
| procedures[68].id | VARCHAR | 8 | 7 |
| procedures[54].commission.amount | INTEGER | 8 | 1 |
| procedure_commissions[20].type | VARCHAR | 8 | 7 |
| procedures[23].tooth_surfaces[3] | VARCHAR | 8 | 4 |
| procedures[68].amount | INTEGER | 8 | 4 |
| procedures[29].tooth_surfaces[2] | VARCHAR | 8 | 5 |
| checkouts[37].type | VARCHAR | 8 | 1 |
| procedures[70].id | VARCHAR | 8 | 7 |
| procedure_commissions[47].dentist_id | INTEGER | 8 | 7 |
| procedures[72] | OBJECT | 8 | 7 |
| procedures[71].id | VARCHAR | 8 | 7 |
| procedures[71].amount | INTEGER | 8 | 5 |
| procedures[21].tooth_surfaces[4] | VARCHAR | 8 | 6 |
| procedures[73] | OBJECT | 8 | 7 |
| checkouts[37] | OBJECT | 8 | 8 |
| procedures[66].tooth_surfaces | ARRAY | 8 | 2 |
| procedures[72].amount | INTEGER | 8 | 5 |
| procedures[29].tooth_surfaces | NULL_VALUE | 8 | 1 |
| checkouts[37].payment_method | VARCHAR | 8 | 3 |
| procedures[31].commission.dentist_id | NULL_VALUE | 8 | 1 |
| procedures[66] | OBJECT | 8 | 7 |
| procedure_commissions[49] | OBJECT | 8 | 7 |
| procedures[67].tooth_surfaces | ARRAY | 8 | 2 |
| procedure_commissions[7].dentist_id | NULL_VALUE | 8 | 1 |
| procedures[52].commission.procedure_type_id | INTEGER | 8 | 8 |
| procedures[72].id | VARCHAR | 8 | 7 |
| checkouts[37].base_due_date | VARCHAR | 8 | 8 |
| procedures[52].commission.type | VARCHAR | 8 | 7 |
| procedures[30].tooth_surfaces | NULL_VALUE | 8 | 1 |
| procedures[66].id | VARCHAR | 8 | 6 |
| procedures[71] | OBJECT | 8 | 7 |
| checkouts[37].total_amount | INTEGER | 8 | 6 |
| procedures[71].name | VARCHAR | 8 | 6 |
| procedures[37].tooth_surfaces | NULL_VALUE | 8 | 1 |
| procedures[74].tooth | VARCHAR | 8 | 5 |
| procedures[54].commission | OBJECT | 8 | 7 |
| checkouts[37].financial_operations_quantity | INTEGER | 8 | 1 |
| procedures[73].tooth | VARCHAR | 8 | 5 |
| procedures[51].commission.type | VARCHAR | 8 | 7 |
| procedures[74].id | VARCHAR | 8 | 7 |
| procedures[69] | OBJECT | 8 | 7 |
| procedure_commissions[49].procedure_type_id | INTEGER | 8 | 7 |
| procedures[70].name | VARCHAR | 8 | 6 |
| procedures[24].tooth_surfaces[3] | VARCHAR | 8 | 5 |
| procedures[51].dentist_id | INTEGER | 8 | 6 |
| procedures[73].tooth_surfaces | ARRAY | 8 | 2 |
| procedures[67] | OBJECT | 8 | 7 |
| procedures[68] | OBJECT | 8 | 7 |
| procedures[69].tooth_surfaces | ARRAY | 8 | 1 |
| procedures[31].dentist_name | NULL_VALUE | 8 | 1 |
| procedures[69].name | VARCHAR | 8 | 6 |
| procedures[76].tooth | VARCHAR | 7 | 5 |
| procedures[75].tooth | VARCHAR | 7 | 3 |
| procedures[76].name | VARCHAR | 7 | 6 |
| procedures[17].tooth_surfaces[5] | VARCHAR | 7 | 4 |
| checkouts[38] | OBJECT | 7 | 7 |
| procedures[35].dentist_id | NULL_VALUE | 7 | 1 |
| procedures[30].dentist_name | NULL_VALUE | 7 | 1 |
| procedures[75].tooth_surfaces | ARRAY | 7 | 1 |
| procedures[74].amount | INTEGER | 7 | 4 |
| checkouts[38].payment_method | VARCHAR | 7 | 3 |
| procedure_commissions[50].procedure_type_id | INTEGER | 7 | 6 |
| procedures[53].commission.type | VARCHAR | 7 | 6 |
| procedure_commissions[2].percentage | INTEGER | 7 | 2 |
| procedures[43].amount | NULL_VALUE | 7 | 1 |
| checkouts[38].financial_operations_quantity | INTEGER | 7 | 1 |
| checkouts[38].total_amount | INTEGER | 7 | 5 |
| procedure_commissions[50] | OBJECT | 7 | 6 |
| procedures[32].commission.dentist_id | NULL_VALUE | 7 | 1 |
| procedures[67].amount | INTEGER | 7 | 5 |
| checkouts[38].type | VARCHAR | 7 | 1 |
| procedure_commissions[50].amount | INTEGER | 7 | 1 |
| procedures[75] | OBJECT | 7 | 6 |
| procedures[52].commission.dentist_id | INTEGER | 7 | 5 |
| checkouts[38].base_due_date | VARCHAR | 7 | 7 |
| procedures[73].amount | INTEGER | 7 | 5 |
| procedures[76] | OBJECT | 7 | 6 |
| procedure_commissions[48].dentist_id | INTEGER | 7 | 6 |
| procedures[66].amount | INTEGER | 7 | 5 |
| procedures[53].dentist_id | INTEGER | 7 | 6 |
| procedures[30].commission.dentist_id | NULL_VALUE | 7 | 1 |
| procedures[32].dentist_name | NULL_VALUE | 7 | 1 |
| procedures[54].dentist_id | INTEGER | 7 | 7 |
| procedures[69].amount | INTEGER | 7 | 5 |
| procedures[75].amount | INTEGER | 7 | 4 |
| procedures[53].commission.procedure_type_id | INTEGER | 7 | 7 |
| procedures[76].tooth_surfaces | ARRAY | 7 | 2 |
| checkouts[2].base_due_date | NULL_VALUE | 7 | 1 |
| procedures[50].commission.dentist_id | INTEGER | 7 | 4 |
| procedures[55].commission | OBJECT | 7 | 6 |
| procedures[51].dentist_name | VARCHAR | 7 | 5 |
| procedures[75].id | VARCHAR | 7 | 6 |
| procedure_commissions[4].percentage | INTEGER | 7 | 2 |
| procedure_commissions[9].dentist_id | NULL_VALUE | 7 | 1 |
| procedures[75].name | VARCHAR | 7 | 6 |
| procedures[76].id | VARCHAR | 7 | 6 |
| procedures[32].tooth_surfaces[2] | VARCHAR | 6 | 4 |
| procedure_commissions[49].dentist_id | INTEGER | 6 | 5 |
| procedures[18].tooth_surfaces[4] | VARCHAR | 6 | 2 |
| procedures[45].amount | NULL_VALUE | 6 | 1 |
| checkouts[41].payment_method | VARCHAR | 6 | 3 |
| checkouts[39].type | VARCHAR | 6 | 1 |
| procedures[45].tooth_surfaces[0] | VARCHAR | 6 | 1 |
| procedures[52].amount | NULL_VALUE | 6 | 1 |
| checkouts[41].type | VARCHAR | 6 | 1 |
| checkouts[41].total_amount | INTEGER | 6 | 4 |
| checkouts[43] | OBJECT | 6 | 5 |
| checkouts[42].base_due_date | VARCHAR | 6 | 6 |
| checkouts[43].financial_operations_quantity | INTEGER | 6 | 1 |
| procedures[36].tooth_surfaces[1] | VARCHAR | 6 | 4 |
| checkouts[40].total_amount | INTEGER | 6 | 4 |
| checkouts[42] | OBJECT | 6 | 6 |
| checkouts[42].type | VARCHAR | 6 | 1 |
| procedures[54].commission.type | VARCHAR | 6 | 5 |
| procedures[47].amount | NULL_VALUE | 6 | 1 |
| procedure_commissions[3].percentage | INTEGER | 6 | 2 |
| procedures[33].commission.dentist_id | NULL_VALUE | 6 | 1 |
| checkouts[39] | OBJECT | 6 | 6 |
| procedures[51].amount | NULL_VALUE | 6 | 1 |
| procedure_commissions[6].percentage | INTEGER | 6 | 2 |
| checkouts[41].base_due_date | VARCHAR | 6 | 6 |
| procedures[54].commission.procedure_type_id | INTEGER | 6 | 6 |
| procedures[48].amount | NULL_VALUE | 6 | 1 |
| procedures[40].tooth_surfaces[0] | VARCHAR | 6 | 1 |
| procedure_commissions[5].percentage | INTEGER | 6 | 2 |
| checkouts[42].financial_operations_quantity | INTEGER | 6 | 1 |
| checkouts[39].total_amount | INTEGER | 6 | 4 |
| procedures[33].dentist_name | NULL_VALUE | 6 | 1 |
| checkouts[41].financial_operations_quantity | INTEGER | 6 | 1 |
| checkouts[40].payment_method | VARCHAR | 6 | 3 |
| procedures[44].amount | NULL_VALUE | 6 | 1 |
| procedures[76].amount | INTEGER | 6 | 4 |
| checkouts[40].type | VARCHAR | 6 | 1 |
| checkouts[39].base_due_date | VARCHAR | 6 | 6 |
| procedures[54].dentist_name | VARCHAR | 6 | 6 |
| procedure_commissions[22].percentage | DECIMAL | 6 | 3 |
| checkouts[43].payment_method | VARCHAR | 6 | 3 |
| checkouts[42].payment_method | VARCHAR | 6 | 3 |
| procedures[33].tooth_surfaces | NULL_VALUE | 6 | 1 |
| procedures[22].tooth_surfaces[4] | VARCHAR | 6 | 3 |
| procedures[65].procedure_type_id | INTEGER | 6 | 5 |
| checkouts[42].total_amount | INTEGER | 6 | 4 |
| checkouts[40].financial_operations_quantity | INTEGER | 6 | 1 |
| checkouts[43].type | VARCHAR | 6 | 1 |
| procedures[2].amount | VARCHAR | 6 | 5 |
| procedures[41].tooth_surfaces[0] | VARCHAR | 6 | 4 |
| procedures[64].procedure_type_id | INTEGER | 6 | 5 |
| checkouts[43].base_due_date | VARCHAR | 6 | 6 |
| procedures[53].dentist_name | VARCHAR | 6 | 5 |
| checkouts[40].base_due_date | VARCHAR | 6 | 6 |
| procedures[35].tooth_surfaces | NULL_VALUE | 6 | 1 |
| checkouts[40] | OBJECT | 6 | 6 |
| checkouts[39].financial_operations_quantity | INTEGER | 6 | 1 |
| procedures[30].tooth_surfaces[2] | VARCHAR | 6 | 4 |
| procedures[51].commission.dentist_id | INTEGER | 6 | 4 |
| procedure_commissions[1].percentage | INTEGER | 6 | 2 |
| checkouts[41] | OBJECT | 6 | 6 |
| procedures[55].commission.amount | INTEGER | 6 | 1 |
| procedures[4].commission.amount | NULL_VALUE | 6 | 1 |
| procedure_commissions[21].percentage | DECIMAL | 6 | 3 |
| procedure_commissions[21].type | VARCHAR | 6 | 5 |
| checkouts[43].total_amount | INTEGER | 6 | 4 |
| procedure_commissions[7].percentage | INTEGER | 6 | 2 |
| procedures[63].procedure_type_id | INTEGER | 6 | 5 |
| procedures[16].tooth_surfaces[5] | VARCHAR | 6 | 3 |
| checkouts[39].payment_method | VARCHAR | 6 | 3 |
| procedures[77].tooth_surfaces | ARRAY | 5 | 1 |
| procedures[6].commission.amount | NULL_VALUE | 5 | 1 |
| procedures[70].procedure_type_id | INTEGER | 5 | 4 |
| procedures[19].tooth_surfaces[4] | VARCHAR | 5 | 4 |
| procedures[20].tooth_surfaces[4] | VARCHAR | 5 | 4 |
| procedures[73].procedure_type_id | INTEGER | 5 | 4 |
| procedures[43].tooth_surfaces[0] | VARCHAR | 5 | 2 |
| procedures[55].dentist_id | INTEGER | 5 | 5 |
| procedure_commissions[21].percentage | INTEGER | 5 | 2 |
| procedures[40].commission | NULL_VALUE | 5 | 1 |
| procedures[71].procedure_type_id | INTEGER | 5 | 4 |
| procedures[56].commission | OBJECT | 5 | 4 |
| procedures[54].commission.dentist_id | INTEGER | 5 | 5 |
| procedure_commissions[13].dentist_id | NULL_VALUE | 5 | 1 |
| procedures[77].name | VARCHAR | 5 | 5 |
| procedures[39].commission | NULL_VALUE | 5 | 1 |
| procedures[78].name | VARCHAR | 5 | 5 |
| procedure_commissions[12].dentist_id | NULL_VALUE | 5 | 1 |
| procedures[36].dentist_id | NULL_VALUE | 5 | 1 |
| procedures[55].commission.type | VARCHAR | 5 | 4 |
| procedures[77].id | VARCHAR | 5 | 5 |
| procedures[34].dentist_name | NULL_VALUE | 5 | 1 |
| procedure_commissions[11].dentist_id | NULL_VALUE | 5 | 1 |
| procedures[37].dentist_id | NULL_VALUE | 5 | 1 |
| procedures[12].commission.amount | INTEGER | 5 | 1 |
| procedures[69].procedure_type_id | INTEGER | 5 | 4 |
| procedures[78].tooth_surfaces | ARRAY | 5 | 1 |
| procedures[18].tooth_surfaces[5] | VARCHAR | 5 | 2 |
| procedures[78].tooth | VARCHAR | 5 | 3 |
| procedures[66].procedure_type_id | INTEGER | 5 | 4 |
| procedure_commissions[22].type | VARCHAR | 5 | 4 |
| procedures[68].procedure_type_id | INTEGER | 5 | 4 |
| procedures[55].commission.procedure_type_id | INTEGER | 5 | 5 |
| procedure_commissions[8].percentage | INTEGER | 5 | 2 |
| procedures[78].id | VARCHAR | 5 | 5 |
| procedures[72].procedure_type_id | INTEGER | 5 | 4 |
| procedure_commissions[50].dentist_id | INTEGER | 5 | 4 |
| procedures[44].tooth_surfaces[0] | VARCHAR | 5 | 1 |
| procedure_commissions[10].dentist_id | NULL_VALUE | 5 | 1 |
| procedures[77].tooth | VARCHAR | 5 | 3 |
| procedures[37].commission | NULL_VALUE | 5 | 1 |
| procedures[38].commission | NULL_VALUE | 5 | 1 |
| procedures[53].commission.dentist_id | INTEGER | 5 | 4 |
| procedures[78] | OBJECT | 5 | 5 |
| procedures[74].procedure_type_id | INTEGER | 5 | 4 |
| procedures[77].amount | INTEGER | 5 | 3 |
| procedures[36].commission | NULL_VALUE | 5 | 1 |
| procedures[34].commission.dentist_id | NULL_VALUE | 5 | 1 |
| procedures[67].procedure_type_id | INTEGER | 5 | 4 |
| procedures[46].amount | NULL_VALUE | 5 | 1 |
| checkouts[1].total_amount | INTEGER | 5 | 4 |
| procedures[77] | OBJECT | 5 | 5 |
| procedures[27].tooth_surfaces[3] | VARCHAR | 5 | 5 |
| procedures[80].id | VARCHAR | 4 | 4 |
| procedure_commissions[56].procedure_type_id | INTEGER | 4 | 4 |
| procedure_commissions[51].procedure_type_id | INTEGER | 4 | 4 |
| procedure_commissions[56] | OBJECT | 4 | 4 |
| procedures[82].amount | INTEGER | 4 | 3 |
| procedures[62].commission | OBJECT | 4 | 3 |
| procedure_commissions[10].percentage | INTEGER | 4 | 2 |
| checkouts[44].payment_method | VARCHAR | 4 | 2 |
| procedure_commissions[52].amount | INTEGER | 4 | 1 |
| procedure_commissions[14].dentist_id | NULL_VALUE | 4 | 1 |
| procedures[7].commission.amount | NULL_VALUE | 4 | 1 |
| procedures[75].procedure_type_id | INTEGER | 4 | 3 |
| procedures[57].commission.amount | INTEGER | 4 | 1 |
| procedures[50].amount | NULL_VALUE | 4 | 1 |
| procedure_commissions[15].dentist_id | NULL_VALUE | 4 | 1 |
| procedures[59].commission | OBJECT | 4 | 3 |
| procedures[62].commission.amount | INTEGER | 4 | 1 |
| procedures[47].tooth_surfaces[0] | VARCHAR | 4 | 3 |
| procedures[59].commission.amount | INTEGER | 4 | 1 |
| procedures[46].tooth_surfaces[0] | VARCHAR | 4 | 2 |
| checkouts[44].base_due_date | VARCHAR | 4 | 4 |
| procedures[19].tooth_surfaces[5] | VARCHAR | 4 | 3 |
| procedures[61].commission.amount | INTEGER | 4 | 1 |
| procedures[57].amount | NULL_VALUE | 4 | 1 |
| procedures[81] | OBJECT | 4 | 4 |
| procedures[39].dentist_id | NULL_VALUE | 4 | 1 |
| procedures[5].commission.amount | NULL_VALUE | 4 | 1 |
| procedure_commissions[56].amount | INTEGER | 4 | 1 |
| procedures[82].name | VARCHAR | 4 | 4 |
| procedures[79].tooth_surfaces | ARRAY | 4 | 1 |
| procedure_commissions[53].amount | INTEGER | 4 | 1 |
| procedure_commissions[55] | OBJECT | 4 | 4 |
| checkouts[44].type | VARCHAR | 4 | 1 |
| procedure_commissions[22].percentage | INTEGER | 4 | 2 |
| procedures[81].id | VARCHAR | 4 | 4 |
| procedures[81].tooth | VARCHAR | 4 | 2 |
| procedures[82] | OBJECT | 4 | 4 |
| procedures[82].id | VARCHAR | 4 | 4 |
| procedures[61].commission | OBJECT | 4 | 3 |
| procedures[36].tooth_surfaces | NULL_VALUE | 4 | 1 |
| procedures[1].amount | VARCHAR | 4 | 3 |
| procedures[58].amount | NULL_VALUE | 4 | 1 |
| procedures[80].tooth_surfaces | ARRAY | 4 | 1 |
| procedures[79] | OBJECT | 4 | 4 |
| procedures[80].name | VARCHAR | 4 | 3 |
| procedures[57].commission | OBJECT | 4 | 3 |
| procedures[58].commission | OBJECT | 4 | 3 |
| procedures[60].tooth_surfaces[0] | VARCHAR | 4 | 2 |
| checkouts[44].financial_operations_quantity | INTEGER | 4 | 1 |
| procedure_commissions[54].procedure_type_id | INTEGER | 4 | 4 |
| procedures[56].commission.amount | INTEGER | 4 | 1 |
| procedures[58].commission.amount | INTEGER | 4 | 1 |
| procedures[60].commission | OBJECT | 4 | 3 |
| procedure_commissions[52].procedure_type_id | INTEGER | 4 | 4 |
| procedures[55].dentist_name | VARCHAR | 4 | 4 |
| procedures[49].amount | NULL_VALUE | 4 | 1 |
| procedures[81].tooth_surfaces | ARRAY | 4 | 1 |
| procedures[60].commission.amount | INTEGER | 4 | 1 |
| checkouts[44] | OBJECT | 4 | 4 |
| procedure_commissions[55].procedure_type_id | INTEGER | 4 | 4 |
| procedure_commissions[51] | OBJECT | 4 | 4 |
| procedure_commissions[54].amount | INTEGER | 4 | 1 |
| procedure_commissions[9].percentage | INTEGER | 4 | 2 |
| procedures[26].tooth_surfaces[3] | VARCHAR | 4 | 4 |
| procedures[78].amount | INTEGER | 4 | 3 |
| procedures[38].dentist_id | NULL_VALUE | 4 | 1 |
| procedures[76].procedure_type_id | INTEGER | 4 | 3 |
| procedures[81].amount | INTEGER | 4 | 1 |
| procedure_commissions[51].amount | INTEGER | 4 | 1 |
| procedure_commissions[53].procedure_type_id | INTEGER | 4 | 4 |
| procedures[82].tooth | VARCHAR | 4 | 3 |
| procedures[79].name | VARCHAR | 4 | 4 |
| procedures[80].tooth | VARCHAR | 4 | 3 |
| checkouts[44].total_amount | INTEGER | 4 | 3 |
| procedure_commissions[53] | OBJECT | 4 | 4 |
| procedures[38].tooth_surfaces | NULL_VALUE | 4 | 1 |
| procedure_commissions[52] | OBJECT | 4 | 4 |
| procedures[79].tooth | VARCHAR | 4 | 2 |
| procedures[37].tooth_surfaces[1] | VARCHAR | 4 | 2 |
| procedures[82].tooth_surfaces | ARRAY | 4 | 1 |
| procedure_commissions[55].amount | INTEGER | 4 | 1 |
| procedures[25].tooth_surfaces[3] | VARCHAR | 4 | 2 |
| procedure_commissions[54] | OBJECT | 4 | 4 |
| procedure_commissions[23].percentage | DECIMAL | 4 | 3 |
| procedures[35].dentist_name | NULL_VALUE | 4 | 1 |
| procedures[79].id | VARCHAR | 4 | 4 |
| procedures[33].tooth_surfaces[2] | VARCHAR | 4 | 2 |
| procedures[80] | OBJECT | 4 | 4 |
| procedure_commissions[23].type | VARCHAR | 4 | 3 |
| procedures[54].amount | NULL_VALUE | 4 | 1 |
| procedures[81].name | VARCHAR | 4 | 4 |
| procedure_commissions[24].type | VARCHAR | 4 | 3 |
| procedures[41].commission | NULL_VALUE | 4 | 1 |
| procedure_commissions[23].percentage | INTEGER | 4 | 2 |
| procedures[35].commission.dentist_id | NULL_VALUE | 4 | 1 |
| procedure_commissions[24].percentage | DECIMAL | 4 | 4 |
| procedures[51].tooth_surfaces[0] | VARCHAR | 4 | 3 |
| procedures[86] | OBJECT | 3 | 3 |
| procedures[116].tooth_surfaces | ARRAY | 3 | 1 |
| checkouts[0].total_amount | NULL_VALUE | 3 | 1 |
| procedures[112] | OBJECT | 3 | 3 |
| procedures[105].tooth | VARCHAR | 3 | 2 |
| procedure_commissions[58].amount | INTEGER | 3 | 1 |
| procedures[115] | OBJECT | 3 | 3 |
| procedures[126].id | VARCHAR | 3 | 3 |
| procedures[100].name | VARCHAR | 3 | 3 |
| procedures[42].tooth_surfaces[0] | VARCHAR | 3 | 2 |
| checkouts[45].financial_operations_quantity | INTEGER | 3 | 1 |
| procedures[114].amount | INTEGER | 3 | 2 |
| procedures[100].tooth | VARCHAR | 3 | 2 |
| procedures[116] | OBJECT | 3 | 3 |
| procedures[109].amount | INTEGER | 3 | 1 |
| procedures[83].tooth | VARCHAR | 3 | 2 |
| procedures[99] | OBJECT | 3 | 3 |
| procedures[118].tooth | VARCHAR | 3 | 2 |
| procedures[88].tooth | VARCHAR | 3 | 2 |
| procedures[128].name | VARCHAR | 3 | 3 |
| procedures[105] | OBJECT | 3 | 3 |
| checkouts[45].base_due_date | VARCHAR | 3 | 3 |
| procedures[121].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[118].id | VARCHAR | 3 | 3 |
| procedures[107].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[93].name | VARCHAR | 3 | 3 |
| procedures[88].tooth_surfaces | ARRAY | 3 | 1 |
| procedure_commissions[61].amount | INTEGER | 3 | 1 |
| procedures[112].tooth | VARCHAR | 3 | 2 |
| procedures[113] | OBJECT | 3 | 3 |
| procedures[118].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[111].name | VARCHAR | 3 | 3 |
| procedures[126].tooth_surfaces | ARRAY | 3 | 2 |
| procedures[37].commission.dentist_id | NULL_VALUE | 3 | 1 |
| procedures[113].name | VARCHAR | 3 | 3 |
| procedures[91].tooth | VARCHAR | 3 | 2 |
| checkouts[47].total_amount | INTEGER | 3 | 2 |
| procedures[103].tooth | VARCHAR | 3 | 1 |
| procedures[83].name | VARCHAR | 3 | 3 |
| procedures[83].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[121].tooth | VARCHAR | 3 | 1 |
| procedures[124] | OBJECT | 3 | 3 |
| procedures[118] | OBJECT | 3 | 3 |
| procedures[122].amount | INTEGER | 3 | 2 |
| procedures[87].id | VARCHAR | 3 | 3 |
| procedures[83].id | VARCHAR | 3 | 3 |
| procedures[127] | OBJECT | 3 | 3 |
| procedures[101].tooth | VARCHAR | 3 | 2 |
| procedures[120].amount | INTEGER | 3 | 1 |
| procedure_commissions[62].procedure_type_id | INTEGER | 3 | 3 |
| procedures[119].id | VARCHAR | 3 | 3 |
| procedures[130] | OBJECT | 3 | 3 |
| procedures[86].amount | INTEGER | 3 | 2 |
| procedures[89].tooth | VARCHAR | 3 | 2 |
| procedures[90].name | VARCHAR | 3 | 3 |
| procedures[120].tooth_surfaces | ARRAY | 3 | 2 |
| procedures[109].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[95] | OBJECT | 3 | 3 |
| procedures[115].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[108].id | VARCHAR | 3 | 3 |
| procedures[23].tooth_surfaces[4] | VARCHAR | 3 | 2 |
| procedures[98].tooth_surfaces | ARRAY | 3 | 2 |
| procedures[90].tooth | VARCHAR | 3 | 2 |
| procedures[92].id | VARCHAR | 3 | 3 |
| procedures[86].tooth | VARCHAR | 3 | 2 |
| procedures[130].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[128].tooth | VARCHAR | 3 | 3 |
| procedure_commissions[58] | OBJECT | 3 | 3 |
| procedures[85] | OBJECT | 3 | 3 |
| procedures[129].tooth_surfaces | ARRAY | 3 | 2 |
| procedures[123] | OBJECT | 3 | 3 |
| procedures[96].name | VARCHAR | 3 | 3 |
| procedures[95].tooth | VARCHAR | 3 | 2 |
| procedures[89].id | VARCHAR | 3 | 3 |
| procedures[56].amount | NULL_VALUE | 3 | 1 |
| procedures[94] | OBJECT | 3 | 3 |
| procedures[79].amount | INTEGER | 3 | 1 |
| procedures[85].name | VARCHAR | 3 | 3 |
| procedure_commissions[60].procedure_type_id | INTEGER | 3 | 3 |
| procedures[121].amount | INTEGER | 3 | 1 |
| procedures[114].tooth | VARCHAR | 3 | 2 |
| procedures[100] | OBJECT | 3 | 3 |
| procedures[94].id | VARCHAR | 3 | 3 |
| procedures[131].tooth_surfaces | ARRAY | 3 | 3 |
| procedures[101].amount | INTEGER | 3 | 2 |
| procedures[85].amount | INTEGER | 3 | 2 |
| procedures[22].tooth_surfaces[5] | VARCHAR | 3 | 3 |
| procedures[122].name | VARCHAR | 3 | 3 |
| procedures[123].amount | INTEGER | 3 | 2 |
| procedures[111].id | VARCHAR | 3 | 3 |
| procedures[84].name | VARCHAR | 3 | 3 |
| procedure_commissions[57].amount | INTEGER | 3 | 1 |
| procedures[124].amount | INTEGER | 3 | 2 |
| procedures[117].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[80].amount | INTEGER | 3 | 1 |
| procedures[88].id | VARCHAR | 3 | 3 |
| procedures[115].name | VARCHAR | 3 | 3 |
| procedures[123].name | VARCHAR | 3 | 3 |
| procedures[113].tooth | VARCHAR | 3 | 2 |
| procedures[113].amount | INTEGER | 3 | 1 |
| procedures[110].tooth_surfaces | ARRAY | 3 | 2 |
| procedures[121].id | VARCHAR | 3 | 3 |
| procedures[93].tooth | VARCHAR | 3 | 2 |
| procedures[117].name | VARCHAR | 3 | 3 |
| procedures[115].amount | INTEGER | 3 | 2 |
| procedures[106].id | VARCHAR | 3 | 3 |
| procedures[94].amount | INTEGER | 3 | 2 |
| procedures[130].id | VARCHAR | 3 | 3 |
| procedures[123].tooth | VARCHAR | 3 | 2 |
| procedures[95].id | VARCHAR | 3 | 3 |
| procedure_commissions[57].procedure_type_id | INTEGER | 3 | 3 |
| checkouts[45].type | VARCHAR | 3 | 1 |
| procedures[107].name | VARCHAR | 3 | 3 |
| procedures[99].tooth | VARCHAR | 3 | 2 |
| procedures[92] | OBJECT | 3 | 3 |
| procedure_commissions[58].procedure_type_id | INTEGER | 3 | 3 |
| procedures[103].name | VARCHAR | 3 | 3 |
| procedures[101].id | VARCHAR | 3 | 3 |
| checkouts[46].base_due_date | VARCHAR | 3 | 3 |
| procedures[92].tooth | VARCHAR | 3 | 2 |
| procedures[107].tooth | VARCHAR | 3 | 1 |
| procedures[129].id | VARCHAR | 3 | 3 |
| procedures[107] | OBJECT | 3 | 3 |
| procedures[92].amount | INTEGER | 3 | 2 |
| procedures[87].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[123].id | VARCHAR | 3 | 3 |
| procedures[108].amount | INTEGER | 3 | 2 |
| procedures[60].amount | NULL_VALUE | 3 | 1 |
| procedures[90].amount | INTEGER | 3 | 2 |
| procedures[87].tooth | VARCHAR | 3 | 1 |
| procedures[128] | OBJECT | 3 | 3 |
| procedures[91].id | VARCHAR | 3 | 3 |
| procedures[125].id | VARCHAR | 3 | 3 |
| procedures[105].tooth_surfaces | ARRAY | 3 | 2 |
| procedures[88].name | VARCHAR | 3 | 3 |
| checkouts[46] | OBJECT | 3 | 3 |
| procedures[112].tooth_surfaces | ARRAY | 3 | 2 |
| procedures[111].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[110].id | VARCHAR | 3 | 3 |
| procedures[110].amount | INTEGER | 3 | 2 |
| procedures[108].tooth_surfaces | ARRAY | 3 | 2 |
| procedures[92].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[84].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[56].commission.procedure_type_id | INTEGER | 3 | 3 |
| procedures[121] | OBJECT | 3 | 3 |
| procedures[96].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[127].amount | INTEGER | 3 | 2 |
| procedures[108].tooth | VARCHAR | 3 | 2 |
| procedures[102].amount | INTEGER | 3 | 1 |
| procedures[85].tooth | VARCHAR | 3 | 2 |
| procedures[89].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[89].amount | INTEGER | 3 | 2 |
| procedures[125].amount | INTEGER | 3 | 2 |
| procedures[107].amount | INTEGER | 3 | 2 |
| procedures[101] | OBJECT | 3 | 3 |
| procedures[94].tooth | VARCHAR | 3 | 2 |
| procedures[127].id | VARCHAR | 3 | 3 |
| procedures[98].id | VARCHAR | 3 | 3 |
| procedures[91].tooth_surfaces | ARRAY | 3 | 2 |
| procedure_commissions[26].type | VARCHAR | 3 | 2 |
| procedures[103].tooth_surfaces | ARRAY | 3 | 1 |
| checkouts[47].payment_method | VARCHAR | 3 | 2 |
| procedures[93].id | VARCHAR | 3 | 3 |
| procedures[97].tooth | VARCHAR | 3 | 2 |
| procedures[114].name | VARCHAR | 3 | 3 |
| procedures[129] | OBJECT | 3 | 3 |
| procedures[51].tooth_surfaces[1] | VARCHAR | 3 | 3 |
| procedures[84] | OBJECT | 3 | 3 |
| procedures[119].tooth_surfaces | ARRAY | 3 | 2 |
| procedures[129].name | VARCHAR | 3 | 3 |
| procedures[106] | OBJECT | 3 | 3 |
| procedures[116].tooth | VARCHAR | 3 | 2 |
| procedures[37].tooth_surfaces[2] | VARCHAR | 3 | 2 |
| procedure_commissions[27].type | VARCHAR | 3 | 2 |
| procedure_commissions[59] | OBJECT | 3 | 3 |
| procedures[124].name | VARCHAR | 3 | 3 |
| procedures[120] | OBJECT | 3 | 3 |
| procedures[106].name | VARCHAR | 3 | 3 |
| procedures[84].id | VARCHAR | 3 | 3 |
| procedures[107].id | VARCHAR | 3 | 3 |
| procedures[120].tooth | VARCHAR | 3 | 2 |
| procedures[119] | OBJECT | 3 | 3 |
| procedures[121].name | VARCHAR | 3 | 3 |
| procedures[40].dentist_id | NULL_VALUE | 3 | 1 |
| procedures[56].commission.type | VARCHAR | 3 | 2 |
| procedures[122] | OBJECT | 3 | 3 |
| procedures[119].amount | INTEGER | 3 | 2 |
| procedures[118].name | VARCHAR | 3 | 3 |
| checkouts[46].total_amount | INTEGER | 3 | 2 |
| procedures[95].amount | INTEGER | 3 | 1 |
| procedures[102].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[42].commission | NULL_VALUE | 3 | 1 |
| procedure_commissions[11].percentage | INTEGER | 3 | 1 |
| procedures[114] | OBJECT | 3 | 3 |
| procedures[112].id | VARCHAR | 3 | 3 |
| procedures[104].id | VARCHAR | 3 | 3 |
| procedures[97].amount | INTEGER | 3 | 2 |
| procedures[101].name | VARCHAR | 3 | 3 |
| procedures[122].id | VARCHAR | 3 | 3 |
| procedures[131].name | VARCHAR | 3 | 3 |
| procedure_commissions[25].type | VARCHAR | 3 | 2 |
| procedures[43].commission | NULL_VALUE | 3 | 1 |
| procedures[98].tooth | VARCHAR | 3 | 2 |
| procedures[96] | OBJECT | 3 | 3 |
| procedures[100].id | VARCHAR | 3 | 3 |
| procedures[102].id | VARCHAR | 3 | 3 |
| procedures[92].name | VARCHAR | 3 | 3 |
| procedures[131] | OBJECT | 3 | 3 |
| procedures[99].id | VARCHAR | 3 | 3 |
| procedures[102].name | VARCHAR | 3 | 3 |
| procedures[116].id | VARCHAR | 3 | 3 |
| procedures[125].tooth_surfaces | ARRAY | 3 | 1 |
| procedure_commissions[60].amount | INTEGER | 3 | 1 |
| procedures[123].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[127].name | VARCHAR | 3 | 3 |
| procedures[88].amount | INTEGER | 3 | 1 |
| procedures[96].tooth | VARCHAR | 3 | 2 |
| procedures[99].tooth_surfaces | ARRAY | 3 | 1 |
| procedure_commissions[13].percentage | INTEGER | 3 | 1 |
| procedures[108].name | VARCHAR | 3 | 3 |
| procedure_commissions[60] | OBJECT | 3 | 3 |
| procedure_commissions[14].percentage | INTEGER | 3 | 1 |
| procedures[89] | OBJECT | 3 | 3 |
| procedures[91].name | VARCHAR | 3 | 3 |
| procedures[85].id | VARCHAR | 3 | 3 |
| procedures[124].tooth | VARCHAR | 3 | 2 |
| procedures[99].name | VARCHAR | 3 | 3 |
| procedures[122].tooth | VARCHAR | 3 | 2 |
| procedures[110].name | VARCHAR | 3 | 3 |
| procedures[44].tooth_surfaces | NULL_VALUE | 3 | 1 |
| checkouts[45].payment_method | VARCHAR | 3 | 2 |
| procedures[106].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[117].tooth | VARCHAR | 3 | 2 |
| procedures[127].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[0].amount | VARCHAR | 3 | 3 |
| procedures[59].amount | NULL_VALUE | 3 | 1 |
| procedures[83].amount | INTEGER | 3 | 2 |
| procedures[88] | OBJECT | 3 | 3 |
| procedures[106].amount | INTEGER | 3 | 2 |
| checkouts[46].financial_operations_quantity | INTEGER | 3 | 1 |
| procedures[103] | OBJECT | 3 | 3 |
| procedures[109].tooth | VARCHAR | 3 | 2 |
| procedures[113].id | VARCHAR | 3 | 3 |
| procedures[109].name | VARCHAR | 3 | 3 |
| procedures[125] | OBJECT | 3 | 3 |
| procedures[111].tooth | VARCHAR | 3 | 2 |
| procedures[126].tooth | VARCHAR | 3 | 2 |
| procedures[131].id | VARCHAR | 3 | 3 |
| checkouts[45] | OBJECT | 3 | 3 |
| checkouts[46].type | VARCHAR | 3 | 1 |
| procedures[98] | OBJECT | 3 | 3 |
| procedures[104].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[105].amount | INTEGER | 3 | 2 |
| procedures[120].id | VARCHAR | 3 | 3 |
| procedures[104].amount | INTEGER | 3 | 2 |
| procedures[110] | OBJECT | 3 | 3 |
| procedures[53].amount | NULL_VALUE | 3 | 1 |
| procedure_commissions[59].procedure_type_id | INTEGER | 3 | 3 |
| procedures[37].dentist_name | NULL_VALUE | 3 | 1 |
| procedures[34].tooth_surfaces | NULL_VALUE | 3 | 1 |
| procedures[91].amount | INTEGER | 3 | 2 |
| procedures[102] | OBJECT | 3 | 3 |
| procedures[128].amount | INTEGER | 3 | 2 |
| procedures[126].name | VARCHAR | 3 | 3 |
| procedures[64].tooth_surfaces[0] | VARCHAR | 3 | 3 |
| procedures[124].id | VARCHAR | 3 | 3 |
| procedure_commissions[62] | OBJECT | 3 | 3 |
| procedures[130].name | VARCHAR | 3 | 2 |
| procedures[21].tooth_surfaces[5] | VARCHAR | 3 | 2 |
| checkouts[47].financial_operations_quantity | INTEGER | 3 | 1 |
| procedures[55].commission.dentist_id | INTEGER | 3 | 3 |
| procedures[96].amount | INTEGER | 3 | 1 |
| procedures[105].name | VARCHAR | 3 | 3 |
| procedures[125].name | VARCHAR | 3 | 3 |
| procedures[110].tooth | VARCHAR | 3 | 2 |
| procedure_commissions[57] | OBJECT | 3 | 3 |
| procedures[93].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[98].name | VARCHAR | 3 | 3 |
| procedures[117].amount | INTEGER | 3 | 1 |
| procedures[104].tooth | VARCHAR | 3 | 2 |
| procedures[111] | OBJECT | 3 | 3 |
| procedures[113].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[127].tooth | VARCHAR | 3 | 2 |
| procedures[128].tooth_surfaces | ARRAY | 3 | 2 |
| procedures[118].amount | INTEGER | 3 | 2 |
| procedures[90].id | VARCHAR | 3 | 3 |
| procedures[103].id | VARCHAR | 3 | 3 |
| procedures[94].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[86].name | VARCHAR | 3 | 3 |
| procedures[103].amount | INTEGER | 3 | 2 |
| procedures[115].tooth | VARCHAR | 3 | 2 |
| procedures[131].amount | INTEGER | 3 | 2 |
| checkouts[47].type | VARCHAR | 3 | 1 |
| procedures[96].id | VARCHAR | 3 | 3 |
| procedures[128].id | VARCHAR | 3 | 3 |
| procedures[130].tooth | VARCHAR | 3 | 3 |
| procedures[45].commission | NULL_VALUE | 3 | 1 |
| procedures[83] | OBJECT | 3 | 3 |
| procedures[93].amount | INTEGER | 3 | 2 |
| procedures[109].id | VARCHAR | 3 | 3 |
| procedures[84].tooth | VARCHAR | 3 | 2 |
| procedures[87] | OBJECT | 3 | 3 |
| procedures[117].id | VARCHAR | 3 | 3 |
| procedures[122].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[126] | OBJECT | 3 | 3 |
| procedures[126].amount | INTEGER | 3 | 1 |
| procedures[112].name | VARCHAR | 3 | 3 |
| procedures[130].amount | INTEGER | 3 | 2 |
| procedures[89].name | VARCHAR | 3 | 3 |
| procedures[95].tooth_surfaces | ARRAY | 3 | 2 |
| procedures[98].amount | INTEGER | 3 | 2 |
| procedure_commissions[15].percentage | INTEGER | 3 | 1 |
| procedures[115].id | VARCHAR | 3 | 3 |
| procedures[102].tooth | VARCHAR | 3 | 2 |
| procedure_commissions[61].procedure_type_id | INTEGER | 3 | 3 |
| procedures[95].name | VARCHAR | 3 | 3 |
| procedures[124].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[84].amount | INTEGER | 3 | 2 |
| procedures[108] | OBJECT | 3 | 3 |
| procedures[114].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[87].amount | INTEGER | 3 | 2 |
| procedures[90] | OBJECT | 3 | 3 |
| procedures[105].id | VARCHAR | 3 | 3 |
| procedures[90].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[100].amount | INTEGER | 3 | 2 |
| procedures[114].id | VARCHAR | 3 | 3 |
| procedures[97].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[65].tooth_surfaces[0] | VARCHAR | 3 | 2 |
| procedure_commissions[59].amount | INTEGER | 3 | 1 |
| procedures[112].amount | INTEGER | 3 | 2 |
| procedures[44].commission | NULL_VALUE | 3 | 1 |
| procedures[116].amount | INTEGER | 3 | 2 |
| procedures[109] | OBJECT | 3 | 3 |
| procedures[119].tooth | VARCHAR | 3 | 2 |
| procedures[97].name | VARCHAR | 3 | 3 |
| procedures[86].id | VARCHAR | 3 | 3 |
| procedures[87].name | VARCHAR | 3 | 3 |
| procedure_commissions[61] | OBJECT | 3 | 3 |
| procedures[42].dentist_id | NULL_VALUE | 3 | 1 |
| checkouts[47].base_due_date | VARCHAR | 3 | 3 |
| procedures[116].name | VARCHAR | 3 | 3 |
| procedures[104] | OBJECT | 3 | 3 |
| procedures[129].tooth | VARCHAR | 3 | 3 |
| procedures[99].amount | INTEGER | 3 | 1 |
| procedures[86].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[48].tooth_surfaces[0] | VARCHAR | 3 | 2 |
| procedures[31].tooth_surfaces[3] | VARCHAR | 3 | 3 |
| procedures[85].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[100].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[117] | OBJECT | 3 | 3 |
| checkouts[45].total_amount | INTEGER | 3 | 2 |
| procedures[120].name | VARCHAR | 3 | 3 |
| procedures[101].tooth_surfaces | ARRAY | 3 | 1 |
| procedures[94].name | VARCHAR | 3 | 3 |
| procedures[97].id | VARCHAR | 3 | 3 |
| checkouts[46].payment_method | VARCHAR | 3 | 2 |
| procedures[20].tooth_surfaces[5] | VARCHAR | 3 | 2 |
| procedures[125].tooth | VARCHAR | 3 | 2 |
| procedure_commissions[62].amount | INTEGER | 3 | 1 |
| procedures[131].tooth | VARCHAR | 3 | 3 |
| procedures[106].tooth | VARCHAR | 3 | 1 |
| procedures[97] | OBJECT | 3 | 3 |
| procedures[111].amount | INTEGER | 3 | 1 |
| procedures[104].name | VARCHAR | 3 | 3 |
| procedures[119].name | VARCHAR | 3 | 3 |
| checkouts[47] | OBJECT | 3 | 3 |
| procedures[129].amount | INTEGER | 3 | 2 |
| procedures[91] | OBJECT | 3 | 3 |
| procedures[93] | OBJECT | 3 | 3 |
| procedures[132].procedure_type_id | INTEGER | 2 | 2 |
| procedures[38].commission.dentist_id | NULL_VALUE | 2 | 1 |
| procedures[93].procedure_type_id | INTEGER | 2 | 2 |
| procedures[84].procedure_type_id | INTEGER | 2 | 2 |
| procedures[61].commission.type | VARCHAR | 2 | 2 |
| procedures[60].commission.type | VARCHAR | 2 | 2 |
| procedures[73].commission.amount | INTEGER | 2 | 1 |
| procedures[57].commission.type | VARCHAR | 2 | 2 |
| checkouts[49] | OBJECT | 2 | 2 |
| procedure_commissions[12].percentage | INTEGER | 2 | 1 |
| procedures[49].tooth_surfaces[0] | VARCHAR | 2 | 1 |
| procedures[66].commission | OBJECT | 2 | 2 |
| procedures[70].commission.amount | INTEGER | 2 | 1 |
| procedures[100].procedure_type_id | INTEGER | 2 | 2 |
| procedure_commissions[54].dentist_id | INTEGER | 2 | 2 |
| procedures[91].procedure_type_id | INTEGER | 2 | 2 |
| checkouts[3].point_of_sale_id | VARCHAR | 2 | 2 |
| procedures[24].tooth_surfaces[5] | VARCHAR | 2 | 1 |
| procedures[50].tooth_surfaces[0] | VARCHAR | 2 | 2 |
| procedure_commissions[56].dentist_id | INTEGER | 2 | 2 |
| procedures[123].procedure_type_id | INTEGER | 2 | 2 |
| procedures[112].procedure_type_id | INTEGER | 2 | 2 |
| procedures[27].tooth_surfaces[4] | VARCHAR | 2 | 1 |
| procedures[87].procedure_type_id | INTEGER | 2 | 2 |
| procedures[47].tooth_surfaces[1] | VARCHAR | 2 | 2 |
| procedure_commissions[55].dentist_id | INTEGER | 2 | 2 |
| procedures[25].tooth_surfaces[5] | VARCHAR | 2 | 2 |
| procedures[62].commission.type | VARCHAR | 2 | 2 |
| procedures[126].procedure_type_id | INTEGER | 2 | 2 |
| procedure_commissions[25].percentage | INTEGER | 2 | 1 |
| procedures[36].commission.dentist_id | NULL_VALUE | 2 | 1 |
| checkouts[49].financial_operations_quantity | INTEGER | 2 | 1 |
| checkouts[49].base_due_date | VARCHAR | 2 | 2 |
| procedures[58].commission.type | VARCHAR | 2 | 2 |
| checkouts[49].total_amount | INTEGER | 2 | 2 |
| procedures[103].procedure_type_id | INTEGER | 2 | 2 |
| procedures[105].procedure_type_id | INTEGER | 2 | 2 |
| procedures[131].tooth_surfaces[0] | VARCHAR | 2 | 2 |
| procedures[55].amount | NULL_VALUE | 2 | 1 |
| procedures[64].commission | OBJECT | 2 | 2 |
| procedures[122].procedure_type_id | INTEGER | 2 | 2 |
| checkouts[3].base_due_date | NULL_VALUE | 2 | 1 |
| procedures[43].tooth_surfaces | NULL_VALUE | 2 | 1 |
| procedures[74].commission | OBJECT | 2 | 2 |
| procedures[95].procedure_type_id | INTEGER | 2 | 2 |
| procedures[124].procedure_type_id | INTEGER | 2 | 2 |
| checkouts[48].base_due_date | VARCHAR | 2 | 2 |
| procedures[68].commission.amount | INTEGER | 2 | 1 |
| procedures[94].procedure_type_id | INTEGER | 2 | 2 |
| procedures[68].commission | OBJECT | 2 | 2 |
| procedures[99].procedure_type_id | INTEGER | 2 | 2 |
| procedures[97].procedure_type_id | INTEGER | 2 | 2 |
| procedures[90].procedure_type_id | INTEGER | 2 | 2 |
| procedures[77].procedure_type_id | INTEGER | 2 | 2 |
| procedures[86].procedure_type_id | INTEGER | 2 | 2 |
| procedures[92].procedure_type_id | INTEGER | 2 | 2 |
| procedures[25].tooth_surfaces[4] | VARCHAR | 2 | 2 |
| procedures[63].commission.amount | INTEGER | 2 | 1 |
| procedures[40].tooth_surfaces[2] | VARCHAR | 2 | 2 |
| checkouts[48].financial_operations_quantity | INTEGER | 2 | 1 |
| procedures[59].commission.procedure_type_id | INTEGER | 2 | 2 |
| procedures[61].amount | NULL_VALUE | 2 | 1 |
| procedures[82].procedure_type_id | INTEGER | 2 | 2 |
| procedures[83].procedure_type_id | INTEGER | 2 | 2 |
| procedures[88].procedure_type_id | INTEGER | 2 | 2 |
| procedures[56].dentist_id | INTEGER | 2 | 2 |
| procedures[121].procedure_type_id | INTEGER | 2 | 2 |
| procedures[56].dentist_name | VARCHAR | 2 | 2 |
| procedures[108].procedure_type_id | INTEGER | 2 | 2 |
| procedures[69].commission.amount | INTEGER | 2 | 1 |
| procedures[48].commission | NULL_VALUE | 2 | 1 |
| procedures[35].tooth_surfaces[2] | VARCHAR | 2 | 2 |
| procedures[104].procedure_type_id | INTEGER | 2 | 2 |
| procedures[129].procedure_type_id | INTEGER | 2 | 2 |
| procedures[73].commission | OBJECT | 2 | 2 |
| procedures[116].procedure_type_id | INTEGER | 2 | 2 |
| procedures[38].dentist_name | NULL_VALUE | 2 | 1 |
| procedures[118].procedure_type_id | INTEGER | 2 | 2 |
| procedure_commissions[51].dentist_id | INTEGER | 2 | 2 |
| procedures[65].commission.amount | INTEGER | 2 | 1 |
| procedures[89].procedure_type_id | INTEGER | 2 | 2 |
| procedures[102].procedure_type_id | INTEGER | 2 | 2 |
| procedures[132].id | VARCHAR | 2 | 2 |
| procedures[49].commission | NULL_VALUE | 2 | 1 |
| procedures[36].dentist_name | NULL_VALUE | 2 | 1 |
| procedure_commissions[53].dentist_id | INTEGER | 2 | 2 |
| procedures[111].procedure_type_id | INTEGER | 2 | 2 |
| procedures[119].procedure_type_id | INTEGER | 2 | 2 |
| procedures[70].commission | OBJECT | 2 | 2 |
| procedure_commissions[24].percentage | INTEGER | 2 | 1 |
| procedures[35].tooth_surfaces[3] | VARCHAR | 2 | 1 |
| procedures[69].commission | OBJECT | 2 | 2 |
| procedures[132].name | VARCHAR | 2 | 2 |
| procedures[57].tooth_surfaces[0] | VARCHAR | 2 | 2 |
| procedures[62].amount | NULL_VALUE | 2 | 1 |
| procedures[60].dentist_name | VARCHAR | 2 | 2 |
| procedures[114].procedure_type_id | INTEGER | 2 | 2 |
| checkouts[48].type | VARCHAR | 2 | 1 |
| procedures[52].tooth_surfaces[0] | VARCHAR | 2 | 2 |
| procedures[79].procedure_type_id | INTEGER | 2 | 2 |
| procedures[120].procedure_type_id | INTEGER | 2 | 2 |
| checkouts[3].card_brand | VARCHAR | 2 | 2 |
| procedures[65].commission | OBJECT | 2 | 2 |
| procedures[132].amount | INTEGER | 2 | 2 |
| procedures[98].procedure_type_id | INTEGER | 2 | 2 |
| procedures[46].commission | NULL_VALUE | 2 | 1 |
| procedures[132] | OBJECT | 2 | 2 |
| procedures[58].commission.procedure_type_id | INTEGER | 2 | 2 |
| checkouts[49].payment_method | VARCHAR | 2 | 1 |
| procedures[48].dentist_id | NULL_VALUE | 2 | 1 |
| procedures[54].tooth_surfaces[0] | VARCHAR | 2 | 2 |
| procedure_commissions[28].type | VARCHAR | 2 | 1 |
| procedures[66].commission.amount | INTEGER | 2 | 1 |
| procedures[80].procedure_type_id | INTEGER | 2 | 2 |
| procedures[101].procedure_type_id | INTEGER | 2 | 2 |
| procedures[130].procedure_type_id | INTEGER | 2 | 2 |
| procedures[128].procedure_type_id | INTEGER | 2 | 2 |
| procedures[39].commission.dentist_id | NULL_VALUE | 2 | 1 |
| procedures[110].procedure_type_id | INTEGER | 2 | 2 |
| procedures[107].procedure_type_id | INTEGER | 2 | 2 |
| procedures[96].procedure_type_id | INTEGER | 2 | 2 |
| procedures[47].dentist_id | NULL_VALUE | 2 | 1 |
| checkouts[48] | OBJECT | 2 | 2 |
| procedures[59].commission.type | VARCHAR | 2 | 2 |
| procedures[30].tooth_surfaces[3] | VARCHAR | 2 | 2 |
| procedure_commissions[29].type | VARCHAR | 2 | 1 |
| procedures[127].procedure_type_id | INTEGER | 2 | 2 |
| procedures[81].procedure_type_id | INTEGER | 2 | 2 |
| procedures[67].commission | OBJECT | 2 | 2 |
| procedures[71].commission.amount | INTEGER | 2 | 1 |
| procedures[132].tooth_surfaces | ARRAY | 2 | 1 |
| procedures[117].procedure_type_id | INTEGER | 2 | 2 |
| procedures[131].procedure_type_id | INTEGER | 2 | 2 |
| procedures[34].tooth_surfaces[2] | VARCHAR | 2 | 1 |
| procedures[65].tooth_surfaces[1] | VARCHAR | 2 | 2 |
| procedures[60].commission.procedure_type_id | INTEGER | 2 | 2 |
| procedures[58].tooth_surfaces[0] | VARCHAR | 2 | 2 |
| procedures[39].dentist_name | NULL_VALUE | 2 | 1 |
| procedures[115].procedure_type_id | INTEGER | 2 | 2 |
| procedures[125].procedure_type_id | INTEGER | 2 | 2 |
| procedures[71].tooth_surfaces[0] | VARCHAR | 2 | 2 |
| procedures[36].tooth_surfaces[2] | VARCHAR | 2 | 1 |
| checkouts[49].type | VARCHAR | 2 | 1 |
| procedures[113].procedure_type_id | INTEGER | 2 | 2 |
| procedures[85].procedure_type_id | INTEGER | 2 | 2 |
| procedures[78].procedure_type_id | INTEGER | 2 | 2 |
| procedures[72].commission | OBJECT | 2 | 2 |
| procedures[55].tooth_surfaces[0] | VARCHAR | 2 | 2 |
| procedures[63].commission | OBJECT | 2 | 2 |
| procedures[67].commission.amount | INTEGER | 2 | 1 |
| procedures[47].commission | NULL_VALUE | 2 | 1 |
| procedures[24].tooth_surfaces[4] | VARCHAR | 2 | 1 |
| procedures[61].commission.procedure_type_id | INTEGER | 2 | 2 |
| commission_amount | NULL_VALUE | 2 | 1 |
| procedure_commissions[52].dentist_id | INTEGER | 2 | 2 |
| procedures[30].tooth_surfaces[4] | VARCHAR | 2 | 2 |
| checkouts[48].total_amount | INTEGER | 2 | 2 |
| procedures[64].commission.amount | INTEGER | 2 | 1 |
| procedures[65].tooth_surfaces[2] | VARCHAR | 2 | 2 |
| procedures[60].dentist_id | INTEGER | 2 | 2 |
| procedures[106].procedure_type_id | INTEGER | 2 | 2 |
| procedures[33].tooth_surfaces[3] | VARCHAR | 2 | 2 |
| procedures[40].tooth_surfaces[1] | VARCHAR | 2 | 2 |
| procedures[132].tooth | VARCHAR | 2 | 2 |
| procedures[72].commission.amount | INTEGER | 2 | 1 |
| checkouts[48].payment_method | VARCHAR | 2 | 1 |
| procedures[109].procedure_type_id | INTEGER | 2 | 2 |
| procedures[71].commission | OBJECT | 2 | 2 |
| procedures[74].commission.amount | INTEGER | 2 | 1 |
| procedures[60].tooth_surfaces[1] | VARCHAR | 2 | 1 |
| procedures[62].commission.procedure_type_id | INTEGER | 2 | 2 |
| procedures[53].tooth_surfaces[0] | VARCHAR | 2 | 2 |
| procedures[43].dentist_id | NULL_VALUE | 2 | 1 |
| procedures[41].dentist_id | NULL_VALUE | 2 | 1 |
| procedures[57].commission.procedure_type_id | INTEGER | 2 | 2 |
| procedures[85].commission.type | VARCHAR | 1 | 1 |
| procedures[61].dentist_name | VARCHAR | 1 | 1 |
| procedures[84].commission.type | VARCHAR | 1 | 1 |
| procedures[64].dentist_name | VARCHAR | 1 | 1 |
| checkouts[57].payment_method | VARCHAR | 1 | 1 |
| procedures[13].commission.amount | NULL_VALUE | 1 | 1 |
| procedures[149].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[116].commission | OBJECT | 1 | 1 |
| procedures[103].commission | OBJECT | 1 | 1 |
| procedures[51].commission.dentist_id | NULL_VALUE | 1 | 1 |
| checkouts[50].payment_method | VARCHAR | 1 | 1 |
| procedures[141].dentist_id | INTEGER | 1 | 1 |
| procedures[66].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[119].commission.type | VARCHAR | 1 | 1 |
| procedures[119].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedure_commissions[69].procedure_type_id | INTEGER | 1 | 1 |
| checkouts[55].base_due_date | VARCHAR | 1 | 1 |
| procedures[122].dentist_name | VARCHAR | 1 | 1 |
| procedures[146].commission.procedure_type_id | INTEGER | 1 | 1 |
| checkouts[62] | OBJECT | 1 | 1 |
| checkouts[65].base_due_date | VARCHAR | 1 | 1 |
| procedure_commissions[66] | OBJECT | 1 | 1 |
| checkouts[59].financial_operations_quantity | INTEGER | 1 | 1 |
| procedures[76].dentist_id | INTEGER | 1 | 1 |
| procedures[80].amount | NULL_VALUE | 1 | 1 |
| procedures[141].commission.type | VARCHAR | 1 | 1 |
| procedures[46].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[63].commission.type | VARCHAR | 1 | 1 |
| procedures[148].id | VARCHAR | 1 | 1 |
| procedures[144].dentist_id | INTEGER | 1 | 1 |
| procedures[135].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[67].tooth_surfaces[2] | VARCHAR | 1 | 1 |
| procedures[137].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedures[71].dentist_id | INTEGER | 1 | 1 |
| procedures[132].commission.type | VARCHAR | 1 | 1 |
| procedures[141].name | VARCHAR | 1 | 1 |
| procedures[136].name | VARCHAR | 1 | 1 |
| procedures[136].tooth | VARCHAR | 1 | 1 |
| checkouts[56].payment_method | VARCHAR | 1 | 1 |
| procedures[143].id | VARCHAR | 1 | 1 |
| procedure_commissions[73] | OBJECT | 1 | 1 |
| procedure_commissions[74].amount | INTEGER | 1 | 1 |
| procedures[94].commission.amount | INTEGER | 1 | 1 |
| procedures[72].commission.type | VARCHAR | 1 | 1 |
| procedures[105].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[109].dentist_id | INTEGER | 1 | 1 |
| procedures[39].tooth_surfaces[1] | VARCHAR | 1 | 1 |
| procedures[138].commission.dentist_id | INTEGER | 1 | 1 |
| checkouts[67].financial_operations_quantity | INTEGER | 1 | 1 |
| checkouts[55].total_amount | INTEGER | 1 | 1 |
| procedures[142].name | VARCHAR | 1 | 1 |
| procedures[137].id | VARCHAR | 1 | 1 |
| procedures[109].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[19].commission.amount | NULL_VALUE | 1 | 1 |
| procedures[78].amount | NULL_VALUE | 1 | 1 |
| procedures[62].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedure_commissions[58].dentist_id | INTEGER | 1 | 1 |
| procedures[94].dentist_name | VARCHAR | 1 | 1 |
| procedures[78].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[70].commission.type | VARCHAR | 1 | 1 |
| checkouts[64].financial_operations_quantity | INTEGER | 1 | 1 |
| procedures[73].amount | NULL_VALUE | 1 | 1 |
| procedures[138].amount | INTEGER | 1 | 1 |
| procedure_commissions[65].amount | INTEGER | 1 | 1 |
| procedure_commissions[73].amount | INTEGER | 1 | 1 |
| procedures[124].commission | OBJECT | 1 | 1 |
| procedures[112].commission.amount | INTEGER | 1 | 1 |
| procedures[79].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[147] | OBJECT | 1 | 1 |
| procedures[147].name | VARCHAR | 1 | 1 |
| procedures[140].dentist_name | VARCHAR | 1 | 1 |
| procedures[146].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[142].tooth | VARCHAR | 1 | 1 |
| procedures[116].commission.amount | INTEGER | 1 | 1 |
| procedures[73].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[150].commission.amount | INTEGER | 1 | 1 |
| procedures[68].dentist_name | VARCHAR | 1 | 1 |
| procedures[144].amount | INTEGER | 1 | 1 |
| procedure_commissions[16].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[83].dentist_name | VARCHAR | 1 | 1 |
| procedures[96].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[120].commission | OBJECT | 1 | 1 |
| procedures[114].commission.amount | INTEGER | 1 | 1 |
| procedures[147].tooth | VARCHAR | 1 | 1 |
| checkouts[52].financial_operations_quantity | INTEGER | 1 | 1 |
| checkouts[56].financial_operations_quantity | INTEGER | 1 | 1 |
| procedures[67].commission.type | VARCHAR | 1 | 1 |
| procedures[149].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedure_commissions[59].dentist_id | INTEGER | 1 | 1 |
| checkouts[69].total_amount | INTEGER | 1 | 1 |
| procedure_commissions[69].amount | INTEGER | 1 | 1 |
| procedures[135].procedure_type_id | INTEGER | 1 | 1 |
| procedures[41].tooth_surfaces[1] | VARCHAR | 1 | 1 |
| procedures[117].commission.type | VARCHAR | 1 | 1 |
| procedures[89].dentist_name | VARCHAR | 1 | 1 |
| procedures[145].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[130].commission.type | VARCHAR | 1 | 1 |
| procedures[32].tooth_surfaces[3] | VARCHAR | 1 | 1 |
| procedures[140].amount | INTEGER | 1 | 1 |
| procedure_commissions[28].percentage | INTEGER | 1 | 1 |
| procedures[150].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[140].commission.amount | INTEGER | 1 | 1 |
| procedures[56].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[148].commission.dentist_id | INTEGER | 1 | 1 |
| checkouts[65].type | VARCHAR | 1 | 1 |
| procedures[64].tooth_surfaces[2] | VARCHAR | 1 | 1 |
| procedures[107].commission | OBJECT | 1 | 1 |
| procedures[87].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[79].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[114].commission.dentist_id | INTEGER | 1 | 1 |
| checkouts[69].financial_operations_quantity | INTEGER | 1 | 1 |
| procedures[142].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[136].amount | INTEGER | 1 | 1 |
| procedures[85].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[66].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedures[3].amount | VARCHAR | 1 | 1 |
| procedure_commissions[25].percentage | DECIMAL | 1 | 1 |
| procedure_commissions[62].dentist_id | INTEGER | 1 | 1 |
| procedures[147].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[149].procedure_type_id | INTEGER | 1 | 1 |
| procedures[141] | OBJECT | 1 | 1 |
| procedures[133].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[97].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[82].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[46].tooth_surfaces[1] | VARCHAR | 1 | 1 |
| procedure_commissions[68] | OBJECT | 1 | 1 |
| procedures[146].commission.amount | INTEGER | 1 | 1 |
| checkouts[68].financial_operations_quantity | INTEGER | 1 | 1 |
| checkouts[57].base_due_date | VARCHAR | 1 | 1 |
| procedures[126].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[88].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[70].dentist_name | VARCHAR | 1 | 1 |
| checkouts[62].payment_method | VARCHAR | 1 | 1 |
| checkouts[54].total_amount | INTEGER | 1 | 1 |
| procedures[145].procedure_type_id | INTEGER | 1 | 1 |
| procedures[141].procedure_type_id | INTEGER | 1 | 1 |
| procedures[115].dentist_name | VARCHAR | 1 | 1 |
| procedures[71].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[69].dentist_name | VARCHAR | 1 | 1 |
| procedures[69].dentist_id | INTEGER | 1 | 1 |
| procedures[55].tooth_surfaces | NULL_VALUE | 1 | 1 |
| procedures[61].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[72].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedure_commissions[64].amount | INTEGER | 1 | 1 |
| procedures[125].commission.dentist_id | NULL_VALUE | 1 | 1 |
| checkouts[63].financial_operations_quantity | INTEGER | 1 | 1 |
| procedures[150].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[150].commission | OBJECT | 1 | 1 |
| procedures[148].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[143].commission.amount | INTEGER | 1 | 1 |
| procedures[132].commission.amount | INTEGER | 1 | 1 |
| procedures[131].commission.type | VARCHAR | 1 | 1 |
| procedures[121].commission.type | VARCHAR | 1 | 1 |
| procedures[116].commission.type | VARCHAR | 1 | 1 |
| procedures[71].dentist_name | VARCHAR | 1 | 1 |
| procedures[63].dentist_name | VARCHAR | 1 | 1 |
| procedures[6].amount | VARCHAR | 1 | 1 |
| checkouts[63].type | VARCHAR | 1 | 1 |
| procedures[58].dentist_id | INTEGER | 1 | 1 |
| procedures[142] | OBJECT | 1 | 1 |
| procedures[139].id | VARCHAR | 1 | 1 |
| procedures[130].commission.amount | INTEGER | 1 | 1 |
| procedures[96].dentist_name | VARCHAR | 1 | 1 |
| procedures[70].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[126].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[125].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[85].dentist_name | VARCHAR | 1 | 1 |
| procedures[59].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[50].dentist_name | NULL_VALUE | 1 | 1 |
| checkouts[4].base_due_date | NULL_VALUE | 1 | 1 |
| procedures[9].commission.amount | NULL_VALUE | 1 | 1 |
| procedures[94].commission.dentist_id | INTEGER | 1 | 1 |
| procedure_commissions[0].amount | NULL_VALUE | 1 | 1 |
| procedures[37].tooth_surfaces[3] | VARCHAR | 1 | 1 |
| checkouts[57].type | VARCHAR | 1 | 1 |
| checkouts[53].total_amount | INTEGER | 1 | 1 |
| procedures[134].commission.amount | INTEGER | 1 | 1 |
| procedures[127].commission.type | VARCHAR | 1 | 1 |
| procedures[115].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[87].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[84].dentist_id | INTEGER | 1 | 1 |
| procedures[149].commission | OBJECT | 1 | 1 |
| procedures[137].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[136].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[125].commission | OBJECT | 1 | 1 |
| procedures[95].commission.type | VARCHAR | 1 | 1 |
| procedures[87].commission | OBJECT | 1 | 1 |
| procedures[74].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[68].dentist_id | INTEGER | 1 | 1 |
| procedures[63].dentist_id | INTEGER | 1 | 1 |
| procedure_commissions[27].percentage | INTEGER | 1 | 1 |
| checkouts[60].financial_operations_quantity | INTEGER | 1 | 1 |
| checkouts[68].base_due_date | VARCHAR | 1 | 1 |
| procedures[149].commission.amount | INTEGER | 1 | 1 |
| procedures[139].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[54].tooth_surfaces[1] | VARCHAR | 1 | 1 |
| procedures[82].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[102].dentist_name | VARCHAR | 1 | 1 |
| procedure_commissions[68].amount | INTEGER | 1 | 1 |
| procedures[57].dentist_id | INTEGER | 1 | 1 |
| procedures[149].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[130].dentist_name | NULL_VALUE | 1 | 1 |
| checkouts[67].total_amount | INTEGER | 1 | 1 |
| procedures[143] | OBJECT | 1 | 1 |
| procedures[135] | OBJECT | 1 | 1 |
| procedures[130].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[79].amount | NULL_VALUE | 1 | 1 |
| procedures[96].commission | OBJECT | 1 | 1 |
| procedures[83].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[88].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[94].dentist_id | INTEGER | 1 | 1 |
| checkouts[54] | OBJECT | 1 | 1 |
| procedures[146].amount | INTEGER | 1 | 1 |
| procedures[145].name | VARCHAR | 1 | 1 |
| procedures[142].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[140].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[66].amount | NULL_VALUE | 1 | 1 |
| procedures[119].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[112].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[83].commission.type | VARCHAR | 1 | 1 |
| procedures[78].commission | OBJECT | 1 | 1 |
| checkouts[57] | OBJECT | 1 | 1 |
| procedures[147].commission.amount | INTEGER | 1 | 1 |
| procedures[139].procedure_type_id | INTEGER | 1 | 1 |
| procedures[135].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[133].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[87].commission.type | VARCHAR | 1 | 1 |
| checkouts[59].total_amount | INTEGER | 1 | 1 |
| procedures[150].commission.type | VARCHAR | 1 | 1 |
| procedures[136].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[95].dentist_name | VARCHAR | 1 | 1 |
| procedures[72].dentist_name | NULL_VALUE | 1 | 1 |
| checkouts[59].type | VARCHAR | 1 | 1 |
| checkouts[51].total_amount | INTEGER | 1 | 1 |
| procedure_commissions[30].type | VARCHAR | 1 | 1 |
| procedures[136].id | VARCHAR | 1 | 1 |
| procedures[133].procedure_type_id | INTEGER | 1 | 1 |
| procedures[123].dentist_name | VARCHAR | 1 | 1 |
| procedures[104].dentist_name | VARCHAR | 1 | 1 |
| procedures[78].dentist_id | NULL_VALUE | 1 | 1 |
| procedure_commissions[64].procedure_type_id | INTEGER | 1 | 1 |
| checkouts[60] | OBJECT | 1 | 1 |
| procedures[148].procedure_type_id | INTEGER | 1 | 1 |
| procedures[76].amount | NULL_VALUE | 1 | 1 |
| procedures[141].commission | OBJECT | 1 | 1 |
| procedures[126].commission.type | VARCHAR | 1 | 1 |
| procedures[123].dentist_id | INTEGER | 1 | 1 |
| checkouts[65].total_amount | INTEGER | 1 | 1 |
| checkouts[53].base_due_date | VARCHAR | 1 | 1 |
| procedures[148].name | VARCHAR | 1 | 1 |
| procedures[108].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedures[138].name | VARCHAR | 1 | 1 |
| procedures[127].dentist_name | VARCHAR | 1 | 1 |
| procedures[101].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[40].commission.dentist_id | NULL_VALUE | 1 | 1 |
| checkouts[63].base_due_date | VARCHAR | 1 | 1 |
| procedures[144].procedure_type_id | INTEGER | 1 | 1 |
| procedures[144].name | VARCHAR | 1 | 1 |
| procedures[144].id | VARCHAR | 1 | 1 |
| procedures[88].commission | OBJECT | 1 | 1 |
| procedures[75].commission.type | VARCHAR | 1 | 1 |
| checkouts[55] | OBJECT | 1 | 1 |
| procedures[38].tooth_surfaces[2] | VARCHAR | 1 | 1 |
| procedures[38].tooth_surfaces[1] | VARCHAR | 1 | 1 |
| procedures[105].tooth_surfaces[1] | VARCHAR | 1 | 1 |
| procedures[70].dentist_id | INTEGER | 1 | 1 |
| procedures[134].id | VARCHAR | 1 | 1 |
| procedures[125].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[99].dentist_name | VARCHAR | 1 | 1 |
| procedures[59].dentist_id | INTEGER | 1 | 1 |
| procedures[57].dentist_name | VARCHAR | 1 | 1 |
| procedures[138].commission.amount | INTEGER | 1 | 1 |
| procedures[117].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[126].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedures[93].dentist_id | INTEGER | 1 | 1 |
| procedures[91].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedures[79].commission.type | VARCHAR | 1 | 1 |
| procedure_commissions[61].dentist_id | INTEGER | 1 | 1 |
| checkouts[67].type | VARCHAR | 1 | 1 |
| checkouts[55].financial_operations_quantity | INTEGER | 1 | 1 |
| checkouts[54].type | VARCHAR | 1 | 1 |
| procedures[146] | OBJECT | 1 | 1 |
| procedures[145].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[115].dentist_id | INTEGER | 1 | 1 |
| procedures[112].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[87].commission.amount | INTEGER | 1 | 1 |
| procedures[53].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[51].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[42].tooth_surfaces[2] | VARCHAR | 1 | 1 |
| procedure_commissions[67] | OBJECT | 1 | 1 |
| procedures[40].tooth_surfaces[3] | VARCHAR | 1 | 1 |
| procedures[149].amount | INTEGER | 1 | 1 |
| procedures[112].commission | OBJECT | 1 | 1 |
| procedures[119].commission | OBJECT | 1 | 1 |
| procedures[118].dentist_id | INTEGER | 1 | 1 |
| procedures[91].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[5].tooth_surfaces[6] | VARCHAR | 1 | 1 |
| procedures[125].commission.type | VARCHAR | 1 | 1 |
| procedures[107].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[104].commission | OBJECT | 1 | 1 |
| procedures[91].commission | OBJECT | 1 | 1 |
| procedures[88].dentist_name | VARCHAR | 1 | 1 |
| procedures[86].dentist_id | INTEGER | 1 | 1 |
| checkouts[67].base_due_date | VARCHAR | 1 | 1 |
| checkouts[56].type | VARCHAR | 1 | 1 |
| procedures[148].dentist_id | INTEGER | 1 | 1 |
| procedures[118].commission.type | VARCHAR | 1 | 1 |
| procedures[145].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[67].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[50].commission.dentist_id | NULL_VALUE | 1 | 1 |
| checkouts[54].base_due_date | VARCHAR | 1 | 1 |
| procedures[145] | OBJECT | 1 | 1 |
| procedures[128].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[121].commission.amount | INTEGER | 1 | 1 |
| procedures[75].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[55].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[7].amount | VARCHAR | 1 | 1 |
| procedures[28].tooth_surfaces[3] | VARCHAR | 1 | 1 |
| procedures[109].dentist_name | VARCHAR | 1 | 1 |
| procedures[104].dentist_id | INTEGER | 1 | 1 |
| procedures[89].dentist_id | INTEGER | 1 | 1 |
| procedures[89].commission.type | VARCHAR | 1 | 1 |
| procedures[110].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[134].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[150] | OBJECT | 1 | 1 |
| procedures[124].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[121].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[117].commission.amount | INTEGER | 1 | 1 |
| procedures[77].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[50].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[64].tooth_surfaces[1] | VARCHAR | 1 | 1 |
| procedure_commissions[69] | OBJECT | 1 | 1 |
| procedure_commissions[66].amount | INTEGER | 1 | 1 |
| checkouts[61].total_amount | INTEGER | 1 | 1 |
| procedures[137] | OBJECT | 1 | 1 |
| procedures[136].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[115].commission.type | VARCHAR | 1 | 1 |
| procedures[123].commission.amount | INTEGER | 1 | 1 |
| procedures[104].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[102].dentist_id | INTEGER | 1 | 1 |
| procedures[98].tooth_surfaces[1] | VARCHAR | 1 | 1 |
| procedures[93].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[89].commission.dentist_id | INTEGER | 1 | 1 |
| checkouts[68].total_amount | INTEGER | 1 | 1 |
| checkouts[61].payment_method | VARCHAR | 1 | 1 |
| procedures[124].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[133].amount | INTEGER | 1 | 1 |
| procedures[122].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[57].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[74].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedures[53].commission.dentist_id | NULL_VALUE | 1 | 1 |
| checkouts[59].base_due_date | VARCHAR | 1 | 1 |
| procedures[143].commission | OBJECT | 1 | 1 |
| procedures[97].commission | OBJECT | 1 | 1 |
| procedures[128].tooth_surfaces[1] | VARCHAR | 1 | 1 |
| checkouts[64].total_amount | INTEGER | 1 | 1 |
| checkouts[56].base_due_date | VARCHAR | 1 | 1 |
| checkouts[52].type | VARCHAR | 1 | 1 |
| procedures[132].commission | OBJECT | 1 | 1 |
| procedures[142].procedure_type_id | INTEGER | 1 | 1 |
| procedures[141].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[124].commission.type | VARCHAR | 1 | 1 |
| procedures[105].commission.amount | INTEGER | 1 | 1 |
| procedures[80].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[78].dentist_name | NULL_VALUE | 1 | 1 |
| procedure_commissions[63].procedure_type_id | INTEGER | 1 | 1 |
| checkouts[51].base_due_date | VARCHAR | 1 | 1 |
| checkouts[50].base_due_date | VARCHAR | 1 | 1 |
| procedures[101].commission | OBJECT | 1 | 1 |
| procedures[133].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[110].commission.type | VARCHAR | 1 | 1 |
| procedures[101].commission.amount | INTEGER | 1 | 1 |
| procedures[88].dentist_id | INTEGER | 1 | 1 |
| procedures[59].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedures[75].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[69].commission.type | VARCHAR | 1 | 1 |
| procedures[64].commission.type | VARCHAR | 1 | 1 |
| checkouts[67].payment_method | VARCHAR | 1 | 1 |
| procedures[147].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[141].amount | INTEGER | 1 | 1 |
| procedures[133].commission.amount | INTEGER | 1 | 1 |
| procedures[113].dentist_id | INTEGER | 1 | 1 |
| procedures[87].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[145].amount | INTEGER | 1 | 1 |
| procedures[92].dentist_name | VARCHAR | 1 | 1 |
| procedures[85].dentist_id | INTEGER | 1 | 1 |
| procedures[57].dentist_name | NULL_VALUE | 1 | 1 |
| procedure_commissions[26].percentage | INTEGER | 1 | 1 |
| checkouts[70].payment_method | VARCHAR | 1 | 1 |
| checkouts[58].payment_method | VARCHAR | 1 | 1 |
| procedures[59].dentist_name | VARCHAR | 1 | 1 |
| procedures[146].dentist_id | INTEGER | 1 | 1 |
| procedures[144].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[141].id | VARCHAR | 1 | 1 |
| procedures[93].dentist_name | VARCHAR | 1 | 1 |
| procedures[88].commission.amount | INTEGER | 1 | 1 |
| checkouts[63].payment_method | VARCHAR | 1 | 1 |
| procedures[148].dentist_name | VARCHAR | 1 | 1 |
| procedures[73].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[133].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[127].commission.amount | INTEGER | 1 | 1 |
| procedures[98].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedures[81].commission | OBJECT | 1 | 1 |
| procedures[69].amount | NULL_VALUE | 1 | 1 |
| procedures[142].commission.type | VARCHAR | 1 | 1 |
| procedures[130].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[108].commission.type | VARCHAR | 1 | 1 |
| procedures[106].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[98].commission | OBJECT | 1 | 1 |
| procedures[92].commission.amount | INTEGER | 1 | 1 |
| procedures[129].commission.amount | INTEGER | 1 | 1 |
| procedures[120].dentist_name | VARCHAR | 1 | 1 |
| procedures[106].dentist_name | NULL_VALUE | 1 | 1 |
| checkouts[65].payment_method | VARCHAR | 1 | 1 |
| procedures[102].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[98].dentist_id | INTEGER | 1 | 1 |
| procedures[83].dentist_id | INTEGER | 1 | 1 |
| procedures[40].dentist_name | NULL_VALUE | 1 | 1 |
| checkouts[66].type | VARCHAR | 1 | 1 |
| procedures[139].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedures[112].commission.type | VARCHAR | 1 | 1 |
| procedures[149] | OBJECT | 1 | 1 |
| procedures[133].id | VARCHAR | 1 | 1 |
| procedures[131].commission.amount | INTEGER | 1 | 1 |
| procedures[67].tooth_surfaces[1] | VARCHAR | 1 | 1 |
| procedures[59].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[58].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedure_commissions[72] | OBJECT | 1 | 1 |
| procedures[120].dentist_id | INTEGER | 1 | 1 |
| procedures[140].id | VARCHAR | 1 | 1 |
| procedures[144].commission.type | VARCHAR | 1 | 1 |
| procedures[136] | OBJECT | 1 | 1 |
| procedures[111].commission.type | VARCHAR | 1 | 1 |
| procedures[75].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[65].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[29].tooth_surfaces[4] | VARCHAR | 1 | 1 |
| checkouts[51] | OBJECT | 1 | 1 |
| procedures[144].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[136].commission.amount | INTEGER | 1 | 1 |
| procedures[108].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[103].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[95].commission.amount | INTEGER | 1 | 1 |
| procedures[91].dentist_name | VARCHAR | 1 | 1 |
| checkouts[59].payment_method | VARCHAR | 1 | 1 |
| procedure_commissions[71].amount | INTEGER | 1 | 1 |
| checkouts[50].total_amount | INTEGER | 1 | 1 |
| procedures[149].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[138].dentist_id | INTEGER | 1 | 1 |
| procedures[98].commission.type | VARCHAR | 1 | 1 |
| procedures[65].amount | NULL_VALUE | 1 | 1 |
| checkouts[68].type | VARCHAR | 1 | 1 |
| checkouts[67] | OBJECT | 1 | 1 |
| procedures[77].commission | OBJECT | 1 | 1 |
| procedures[134].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[93].commission | OBJECT | 1 | 1 |
| procedures[91].dentist_id | INTEGER | 1 | 1 |
| procedures[78].commission.procedure_type_id | INTEGER | 1 | 1 |
| checkouts[65].financial_operations_quantity | INTEGER | 1 | 1 |
| procedures[113].dentist_name | VARCHAR | 1 | 1 |
| checkouts[58].base_due_date | VARCHAR | 1 | 1 |
| procedures[104].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[130].commission | OBJECT | 1 | 1 |
| procedures[72].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[53].dentist_name | NULL_VALUE | 1 | 1 |
| procedure_commissions[72].procedure_type_id | INTEGER | 1 | 1 |
| procedures[115].commission.amount | INTEGER | 1 | 1 |
| procedures[118].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[105].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedures[32].tooth_surfaces[4] | VARCHAR | 1 | 1 |
| procedures[52].tooth_surfaces | NULL_VALUE | 1 | 1 |
| checkouts[61].base_due_date | VARCHAR | 1 | 1 |
| procedures[62].dentist_id | INTEGER | 1 | 1 |
| procedures[131].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[146].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[100].commission | OBJECT | 1 | 1 |
| procedures[91].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[82].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[77].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[65].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedure_commissions[67].procedure_type_id | INTEGER | 1 | 1 |
| procedures[144].dentist_name | VARCHAR | 1 | 1 |
| procedures[143].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[140].dentist_id | INTEGER | 1 | 1 |
| procedures[140].commission | OBJECT | 1 | 1 |
| procedures[94].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[90].dentist_name | VARCHAR | 1 | 1 |
| procedures[80].commission | OBJECT | 1 | 1 |
| procedure_commissions[31].percentage | DECIMAL | 1 | 1 |
| procedures[111].dentist_name | VARCHAR | 1 | 1 |
| procedures[129].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[128].commission.type | VARCHAR | 1 | 1 |
| procedures[110].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[95].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[42].tooth_surfaces[1] | VARCHAR | 1 | 1 |
| procedures[54].tooth_surfaces | NULL_VALUE | 1 | 1 |
| procedures[62].dentist_name | VARCHAR | 1 | 1 |
| procedures[58].dentist_name | VARCHAR | 1 | 1 |
| procedures[107].commission.type | VARCHAR | 1 | 1 |
| procedures[148].tooth | VARCHAR | 1 | 1 |
| procedures[139].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[138].dentist_name | VARCHAR | 1 | 1 |
| procedures[131].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[122].commission.amount | INTEGER | 1 | 1 |
| procedures[76].dentist_name | VARCHAR | 1 | 1 |
| procedures[139].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[122].dentist_id | INTEGER | 1 | 1 |
| procedures[122].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedure_commissions[0].amount | INTEGER | 1 | 1 |
| checkouts[69] | OBJECT | 1 | 1 |
| checkouts[53].financial_operations_quantity | INTEGER | 1 | 1 |
| procedures[137].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[135].commission.amount | INTEGER | 1 | 1 |
| procedures[104].commission.amount | INTEGER | 1 | 1 |
| procedures[79].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[56].commission.dentist_id | INTEGER | 1 | 1 |
| checkouts[68].payment_method | VARCHAR | 1 | 1 |
| procedures[136].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[145].commission.type | VARCHAR | 1 | 1 |
| procedures[140].tooth | VARCHAR | 1 | 1 |
| procedures[73].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[136].procedure_type_id | INTEGER | 1 | 1 |
| procedures[131].commission | OBJECT | 1 | 1 |
| procedures[123].commission.type | VARCHAR | 1 | 1 |
| procedures[87].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[83].commission.amount | INTEGER | 1 | 1 |
| procedures[76].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedure_commissions[70].procedure_type_id | INTEGER | 1 | 1 |
| checkouts[62].total_amount | INTEGER | 1 | 1 |
| checkouts[52].total_amount | INTEGER | 1 | 1 |
| checkouts[51].type | VARCHAR | 1 | 1 |
| procedures[138].tooth | VARCHAR | 1 | 1 |
| procedures[138].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[132].dentist_id | INTEGER | 1 | 1 |
| procedures[135].id | VARCHAR | 1 | 1 |
| procedures[82].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[85].commission | OBJECT | 1 | 1 |
| procedures[94].commission.type | VARCHAR | 1 | 1 |
| checkouts[70].financial_operations_quantity | INTEGER | 1 | 1 |
| procedures[77].commission.type | VARCHAR | 1 | 1 |
| procedures[61].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[10].amount | VARCHAR | 1 | 1 |
| checkouts[50].financial_operations_quantity | INTEGER | 1 | 1 |
| procedures[144] | OBJECT | 1 | 1 |
| procedures[140].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[132].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[89].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[43].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[111].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[108].commission.amount | INTEGER | 1 | 1 |
| procedures[107].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[7].tooth_surfaces[6] | VARCHAR | 1 | 1 |
| checkouts[66].payment_method | VARCHAR | 1 | 1 |
| procedures[23].tooth_surfaces[5] | VARCHAR | 1 | 1 |
| procedures[146].tooth | VARCHAR | 1 | 1 |
| procedures[145].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[109].commission.type | VARCHAR | 1 | 1 |
| procedures[75].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[66].commission.type | VARCHAR | 1 | 1 |
| checkouts[65] | OBJECT | 1 | 1 |
| procedures[143].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[97].commission.amount | INTEGER | 1 | 1 |
| procedures[64].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[48].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[123].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[126].commission.procedure_type_id | INTEGER | 1 | 1 |
| checkouts[52].payment_method | VARCHAR | 1 | 1 |
| procedures[84].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[70].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedure_commissions[71] | OBJECT | 1 | 1 |
| procedures[108].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[86].commission.amount | INTEGER | 1 | 1 |
| procedures[138] | OBJECT | 1 | 1 |
| procedures[137].commission.type | VARCHAR | 1 | 1 |
| procedures[136].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[135].tooth | VARCHAR | 1 | 1 |
| procedures[100].commission.amount | INTEGER | 1 | 1 |
| procedures[92].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[66].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[43].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[81].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[145].id | VARCHAR | 1 | 1 |
| procedures[128].commission | OBJECT | 1 | 1 |
| procedures[120].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedures[113].commission | OBJECT | 1 | 1 |
| procedures[90].commission.amount | INTEGER | 1 | 1 |
| procedures[66].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[58].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[38].tooth_surfaces[3] | VARCHAR | 1 | 1 |
| procedure_commissions[65].procedure_type_id | INTEGER | 1 | 1 |
| procedure_commissions[26].percentage | DECIMAL | 1 | 1 |
| procedures[137].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[135].commission.type | VARCHAR | 1 | 1 |
| procedures[109].commission.amount | INTEGER | 1 | 1 |
| procedures[124].commission.amount | INTEGER | 1 | 1 |
| checkouts[1].card_brand | NULL_VALUE | 1 | 1 |
| procedures[141].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[98].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[95].dentist_id | INTEGER | 1 | 1 |
| procedures[74].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[72].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedure_commissions[73].procedure_type_id | INTEGER | 1 | 1 |
| procedures[150].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[150].amount | INTEGER | 1 | 1 |
| procedures[147].amount | INTEGER | 1 | 1 |
| procedures[131].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[122].commission.type | VARCHAR | 1 | 1 |
| procedures[111].dentist_id | INTEGER | 1 | 1 |
| procedures[86].commission.dentist_id | INTEGER | 1 | 1 |
| procedure_commissions[70] | OBJECT | 1 | 1 |
| procedures[150].name | VARCHAR | 1 | 1 |
| checkouts[66].base_due_date | VARCHAR | 1 | 1 |
| checkouts[60].type | VARCHAR | 1 | 1 |
| checkouts[60].base_due_date | VARCHAR | 1 | 1 |
| procedures[150].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[67].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedure_commissions[63] | OBJECT | 1 | 1 |
| procedures[127].commission | OBJECT | 1 | 1 |
| procedures[118].commission.amount | INTEGER | 1 | 1 |
| procedures[110].dentist_name | VARCHAR | 1 | 1 |
| procedures[95].tooth_surfaces[1] | VARCHAR | 1 | 1 |
| procedures[91].commission.type | VARCHAR | 1 | 1 |
| procedures[90].dentist_id | INTEGER | 1 | 1 |
| procedures[62].dentist_id | NULL_VALUE | 1 | 1 |
| checkouts[51].financial_operations_quantity | INTEGER | 1 | 1 |
| procedures[97].commission.type | VARCHAR | 1 | 1 |
| procedures[84].dentist_name | VARCHAR | 1 | 1 |
| procedures[82].commission.type | VARCHAR | 1 | 1 |
| procedures[80].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[58].dentist_id | NULL_VALUE | 1 | 1 |
| procedure_commissions[70].amount | INTEGER | 1 | 1 |
| procedures[106].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[138].commission.type | VARCHAR | 1 | 1 |
| procedures[134].tooth | VARCHAR | 1 | 1 |
| procedures[81].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[64].dentist_id | INTEGER | 1 | 1 |
| procedure_commissions[74].procedure_type_id | INTEGER | 1 | 1 |
| procedures[26].tooth_surfaces[4] | VARCHAR | 1 | 1 |
| procedure_commissions[63].amount | INTEGER | 1 | 1 |
| procedures[149].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[127].commission.procedure_type_id | INTEGER | 1 | 1 |
| checkouts[64].base_due_date | VARCHAR | 1 | 1 |
| checkouts[64] | OBJECT | 1 | 1 |
| procedures[144].tooth | VARCHAR | 1 | 1 |
| procedures[143].dentist_id | INTEGER | 1 | 1 |
| procedures[135].dentist_id | INTEGER | 1 | 1 |
| procedures[92].commission.type | VARCHAR | 1 | 1 |
| procedures[89].commission | OBJECT | 1 | 1 |
| procedures[84].commission.amount | INTEGER | 1 | 1 |
| procedures[79].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[45].tooth_surfaces | NULL_VALUE | 1 | 1 |
| procedures[41].tooth_surfaces[2] | VARCHAR | 1 | 1 |
| procedures[99].commission.amount | INTEGER | 1 | 1 |
| procedures[28].tooth_surfaces[4] | VARCHAR | 1 | 1 |
| procedures[85].commission.amount | INTEGER | 1 | 1 |
| procedures[62].dentist_name | NULL_VALUE | 1 | 1 |
| checkouts[70].base_due_date | VARCHAR | 1 | 1 |
| procedures[139].commission.type | VARCHAR | 1 | 1 |
| procedures[139].amount | INTEGER | 1 | 1 |
| procedures[136].commission | OBJECT | 1 | 1 |
| procedures[120].commission.amount | INTEGER | 1 | 1 |
| procedures[114].commission.type | VARCHAR | 1 | 1 |
| procedures[117].commission | OBJECT | 1 | 1 |
| procedures[107].dentist_id | INTEGER | 1 | 1 |
| procedure_commissions[68].procedure_type_id | INTEGER | 1 | 1 |
| checkouts[52] | OBJECT | 1 | 1 |
| procedures[148].commission | OBJECT | 1 | 1 |
| procedure_commissions[30].percentage | DECIMAL | 1 | 1 |
| procedures[97].dentist_id | INTEGER | 1 | 1 |
| procedures[77].commission.amount | INTEGER | 1 | 1 |
| procedures[66].dentist_name | NULL_VALUE | 1 | 1 |
| procedure_commissions[66].procedure_type_id | INTEGER | 1 | 1 |
| checkouts[70] | OBJECT | 1 | 1 |
| checkouts[61].type | VARCHAR | 1 | 1 |
| procedures[149].name | VARCHAR | 1 | 1 |
| procedures[127].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[69].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[113].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[106].commission | OBJECT | 1 | 1 |
| procedures[102].commission | OBJECT | 1 | 1 |
| procedures[96].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[122].commission | OBJECT | 1 | 1 |
| procedures[133].tooth | VARCHAR | 1 | 1 |
| procedures[121].dentist_name | VARCHAR | 1 | 1 |
| procedures[68].commission.type | VARCHAR | 1 | 1 |
| procedures[67].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[63].commission.dentist_id | INTEGER | 1 | 1 |
| procedure_commissions[2].amount | NULL_VALUE | 1 | 1 |
| procedure_commissions[71].procedure_type_id | INTEGER | 1 | 1 |
| procedures[50].commission | NULL_VALUE | 1 | 1 |
| checkouts[50] | OBJECT | 1 | 1 |
| procedures[150].id | VARCHAR | 1 | 1 |
| procedures[146].name | VARCHAR | 1 | 1 |
| procedures[134].commission | OBJECT | 1 | 1 |
| procedures[126].commission | OBJECT | 1 | 1 |
| procedures[99].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[74].amount | NULL_VALUE | 1 | 1 |
| procedures[71].commission.type | VARCHAR | 1 | 1 |
| procedures[125].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[120].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[86].commission | OBJECT | 1 | 1 |
| procedures[72].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[129].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[124].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[51].tooth_surfaces | NULL_VALUE | 1 | 1 |
| procedures[105].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[85].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[80].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[75].commission.amount | INTEGER | 1 | 1 |
| procedures[141].commission.amount | INTEGER | 1 | 1 |
| procedures[41].tooth_surfaces[3] | VARCHAR | 1 | 1 |
| procedures[39].tooth_surfaces | NULL_VALUE | 1 | 1 |
| procedures[139].name | VARCHAR | 1 | 1 |
| procedures[139] | OBJECT | 1 | 1 |
| procedures[98].dentist_name | VARCHAR | 1 | 1 |
| procedures[96].commission.amount | INTEGER | 1 | 1 |
| procedures[86].dentist_name | VARCHAR | 1 | 1 |
| procedures[129].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| checkouts[69].base_due_date | VARCHAR | 1 | 1 |
| checkouts[62].base_due_date | VARCHAR | 1 | 1 |
| checkouts[58].total_amount | INTEGER | 1 | 1 |
| checkouts[54].financial_operations_quantity | INTEGER | 1 | 1 |
| procedure_commissions[10].amount | INTEGER | 1 | 1 |
| procedures[149].id | VARCHAR | 1 | 1 |
| procedures[42].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[132].dentist_name | VARCHAR | 1 | 1 |
| procedures[101].dentist_name | VARCHAR | 1 | 1 |
| procedures[81].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[134].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[119].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[96].dentist_id | INTEGER | 1 | 1 |
| procedures[82].commission | OBJECT | 1 | 1 |
| procedures[55].dentist_name | NULL_VALUE | 1 | 1 |
| checkouts[52].base_due_date | VARCHAR | 1 | 1 |
| procedures[140].commission.type | VARCHAR | 1 | 1 |
| procedures[139].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[128].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[126].commission.amount | INTEGER | 1 | 1 |
| procedures[124].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[45].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[115].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[105].commission | OBJECT | 1 | 1 |
| procedures[102].commission.type | VARCHAR | 1 | 1 |
| procedures[97].dentist_name | VARCHAR | 1 | 1 |
| procedures[128].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| checkouts[53].type | VARCHAR | 1 | 1 |
| checkouts[53] | OBJECT | 1 | 1 |
| procedures[150].tooth | VARCHAR | 1 | 1 |
| procedures[105].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[138].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[138].procedure_type_id | INTEGER | 1 | 1 |
| procedures[137].commission | OBJECT | 1 | 1 |
| procedures[118].dentist_name | VARCHAR | 1 | 1 |
| procedures[107].dentist_name | VARCHAR | 1 | 1 |
| procedures[74].commission.type | VARCHAR | 1 | 1 |
| procedures[116].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[109].commission | OBJECT | 1 | 1 |
| procedures[96].commission.type | VARCHAR | 1 | 1 |
| procedures[59].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[149].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[146].procedure_type_id | INTEGER | 1 | 1 |
| procedures[143].procedure_type_id | INTEGER | 1 | 1 |
| procedures[128].commission.amount | INTEGER | 1 | 1 |
| procedures[111].commission.amount | INTEGER | 1 | 1 |
| procedures[94].commission | OBJECT | 1 | 1 |
| procedures[68].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[98].commission.amount | INTEGER | 1 | 1 |
| procedures[86].commission.type | VARCHAR | 1 | 1 |
| procedures[67].amount | NULL_VALUE | 1 | 1 |
| procedures[47].commission.dentist_id | NULL_VALUE | 1 | 1 |
| checkouts[51].payment_method | VARCHAR | 1 | 1 |
| procedures[134].commission.type | VARCHAR | 1 | 1 |
| procedures[107].commission.amount | INTEGER | 1 | 1 |
| procedures[118].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[80].commission.type | VARCHAR | 1 | 1 |
| procedures[71].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[55].tooth_surfaces[1] | VARCHAR | 1 | 1 |
| procedures[29].tooth_surfaces[3] | VARCHAR | 1 | 1 |
| procedures[129].commission.type | VARCHAR | 1 | 1 |
| procedures[123].commission | OBJECT | 1 | 1 |
| procedures[102].commission.amount | INTEGER | 1 | 1 |
| procedures[92].dentist_id | INTEGER | 1 | 1 |
| procedures[95].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedures[90].commission | OBJECT | 1 | 1 |
| procedures[91].commission.amount | INTEGER | 1 | 1 |
| procedures[65].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[140].name | VARCHAR | 1 | 1 |
| procedures[134].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[133].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[125].commission.amount | INTEGER | 1 | 1 |
| procedures[111].commission | OBJECT | 1 | 1 |
| procedures[99].commission | OBJECT | 1 | 1 |
| procedures[148] | OBJECT | 1 | 1 |
| procedures[147].commission | OBJECT | 1 | 1 |
| procedures[143].commission.type | VARCHAR | 1 | 1 |
| procedures[142].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[93].commission.type | VARCHAR | 1 | 1 |
| procedures[51].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[53].tooth_surfaces | NULL_VALUE | 1 | 1 |
| procedures[148].commission.type | VARCHAR | 1 | 1 |
| procedures[76].commission.procedure_type_id | INTEGER | 1 | 1 |
| checkouts[60].payment_method | VARCHAR | 1 | 1 |
| procedures[148].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[134] | OBJECT | 1 | 1 |
| procedures[131].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[123].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[110].commission | OBJECT | 1 | 1 |
| procedures[121].commission | OBJECT | 1 | 1 |
| procedures[90].commission.type | VARCHAR | 1 | 1 |
| procedures[79].commission.amount | INTEGER | 1 | 1 |
| procedures[129].dentist_name | VARCHAR | 1 | 1 |
| procedures[110].dentist_id | INTEGER | 1 | 1 |
| procedures[92].commission | OBJECT | 1 | 1 |
| procedures[76].commission.amount | INTEGER | 1 | 1 |
| procedures[67].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedures[48].dentist_name | NULL_VALUE | 1 | 1 |
| procedure_commissions[65] | OBJECT | 1 | 1 |
| checkouts[61] | OBJECT | 1 | 1 |
| checkouts[53].payment_method | VARCHAR | 1 | 1 |
| procedures[137].commission.amount | INTEGER | 1 | 1 |
| procedures[141].tooth | VARCHAR | 1 | 1 |
| procedures[138].id | VARCHAR | 1 | 1 |
| procedures[135].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[142].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[88].commission.type | VARCHAR | 1 | 1 |
| procedures[63].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[41].tooth_surfaces[4] | VARCHAR | 1 | 1 |
| checkouts[56].total_amount | INTEGER | 1 | 1 |
| procedure_commissions[57].dentist_id | INTEGER | 1 | 1 |
| procedures[133].commission | OBJECT | 1 | 1 |
| procedures[143].dentist_name | VARCHAR | 1 | 1 |
| procedures[116].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[112].dentist_name | VARCHAR | 1 | 1 |
| procedure_commissions[17].dentist_id | NULL_VALUE | 1 | 1 |
| checkouts[64].payment_method | VARCHAR | 1 | 1 |
| checkouts[61].financial_operations_quantity | INTEGER | 1 | 1 |
| procedures[148].amount | INTEGER | 1 | 1 |
| procedures[147].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[119].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[117].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[95].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[78].commission.type | VARCHAR | 1 | 1 |
| checkouts[68] | OBJECT | 1 | 1 |
| procedures[149].tooth | VARCHAR | 1 | 1 |
| procedures[146].id | VARCHAR | 1 | 1 |
| procedures[143].name | VARCHAR | 1 | 1 |
| procedures[51].tooth_surfaces[2] | VARCHAR | 1 | 1 |
| procedures[73].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[69].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedure_commissions[72].amount | INTEGER | 1 | 1 |
| checkouts[62].type | VARCHAR | 1 | 1 |
| procedures[137].name | VARCHAR | 1 | 1 |
| procedures[121].dentist_id | INTEGER | 1 | 1 |
| procedures[76].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[42].dentist_name | NULL_VALUE | 1 | 1 |
| procedure_commissions[29].percentage | DECIMAL | 1 | 1 |
| procedures[147].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[146].commission.type | VARCHAR | 1 | 1 |
| procedures[113].commission.type | VARCHAR | 1 | 1 |
| procedures[106].commission.type | VARCHAR | 1 | 1 |
| procedures[103].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[84].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[60].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[77].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[144].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[126].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[129].dentist_id | INTEGER | 1 | 1 |
| procedures[147].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[143].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[114].dentist_id | INTEGER | 1 | 1 |
| procedures[90].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[84].commission | OBJECT | 1 | 1 |
| procedures[83].commission | OBJECT | 1 | 1 |
| procedures[47].dentist_name | NULL_VALUE | 1 | 1 |
| checkouts[2].payment_method | NULL_VALUE | 1 | 1 |
| procedures[142].amount | INTEGER | 1 | 1 |
| procedures[119].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[137].procedure_type_id | INTEGER | 1 | 1 |
| procedures[134].procedure_type_id | INTEGER | 1 | 1 |
| procedures[133] | OBJECT | 1 | 1 |
| procedures[80].commission.amount | INTEGER | 1 | 1 |
| procedures[142].id | VARCHAR | 1 | 1 |
| procedures[81].commission.amount | INTEGER | 1 | 1 |
| procedures[68].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[27].tooth_surfaces[5] | VARCHAR | 1 | 1 |
| checkouts[59] | OBJECT | 1 | 1 |
| procedures[129].commission | OBJECT | 1 | 1 |
| procedures[100].commission.type | VARCHAR | 1 | 1 |
| procedures[65].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[127].dentist_id | INTEGER | 1 | 1 |
| procedures[147].id | VARCHAR | 1 | 1 |
| procedures[116].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[116].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[106].commission.amount | INTEGER | 1 | 1 |
| procedures[86].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[147].procedure_type_id | INTEGER | 1 | 1 |
| procedures[75].commission | OBJECT | 1 | 1 |
| procedures[57].commission.dentist_id | NULL_VALUE | 1 | 1 |
| checkouts[66].financial_operations_quantity | INTEGER | 1 | 1 |
| checkouts[63].total_amount | INTEGER | 1 | 1 |
| procedures[140] | OBJECT | 1 | 1 |
| procedures[113].commission.amount | INTEGER | 1 | 1 |
| procedures[109].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[106].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[76].commission.type | VARCHAR | 1 | 1 |
| procedures[61].dentist_id | INTEGER | 1 | 1 |
| procedures[135].amount | INTEGER | 1 | 1 |
| procedures[119].commission.amount | INTEGER | 1 | 1 |
| procedures[100].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[133].name | VARCHAR | 1 | 1 |
| procedures[117].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[112].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedures[110].commission.amount | INTEGER | 1 | 1 |
| procedures[103].commission.amount | INTEGER | 1 | 1 |
| procedures[67].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[81].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[137].tooth_surfaces[1] | VARCHAR | 1 | 1 |
| procedures[134].name | VARCHAR | 1 | 1 |
| procedures[120].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[108].dentist_id | INTEGER | 1 | 1 |
| procedures[80].commission.procedure_type_id | INTEGER | 1 | 1 |
| checkouts[69].payment_method | VARCHAR | 1 | 1 |
| procedures[139].tooth | VARCHAR | 1 | 1 |
| procedures[78].commission.amount | INTEGER | 1 | 1 |
| procedures[79].commission | OBJECT | 1 | 1 |
| procedures[44].dentist_id | NULL_VALUE | 1 | 1 |
| procedure_commissions[28].percentage | DECIMAL | 1 | 1 |
| checkouts[70].type | VARCHAR | 1 | 1 |
| procedures[146].commission | OBJECT | 1 | 1 |
| procedures[145].commission.amount | INTEGER | 1 | 1 |
| procedures[113].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[82].commission.amount | INTEGER | 1 | 1 |
| checkouts[58].type | VARCHAR | 1 | 1 |
| checkouts[57].total_amount | INTEGER | 1 | 1 |
| procedure_commissions[60].dentist_id | INTEGER | 1 | 1 |
| procedures[135].dentist_name | VARCHAR | 1 | 1 |
| procedures[148].commission.amount | INTEGER | 1 | 1 |
| procedures[134].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[100].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[144].commission.amount | INTEGER | 1 | 1 |
| procedures[149].commission.type | VARCHAR | 1 | 1 |
| procedures[143].tooth | VARCHAR | 1 | 1 |
| procedures[105].commission.type | VARCHAR | 1 | 1 |
| procedures[103].commission.type | VARCHAR | 1 | 1 |
| procedures[99].dentist_id | INTEGER | 1 | 1 |
| procedures[76].commission | OBJECT | 1 | 1 |
| procedures[42].tooth_surfaces[3] | VARCHAR | 1 | 1 |
| checkouts[66].total_amount | INTEGER | 1 | 1 |
| checkouts[58].financial_operations_quantity | INTEGER | 1 | 1 |
| checkouts[55].payment_method | VARCHAR | 1 | 1 |
| procedures[114].commission | OBJECT | 1 | 1 |
| procedures[139].commission.amount | INTEGER | 1 | 1 |
| procedures[102].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[120].commission.type | VARCHAR | 1 | 1 |
| procedures[104].commission.type | VARCHAR | 1 | 1 |
| procedures[92].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[73].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| checkouts[57].financial_operations_quantity | INTEGER | 1 | 1 |
| procedures[140].procedure_type_id | INTEGER | 1 | 1 |
| procedures[137].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[128].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[74].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[142].commission.amount | INTEGER | 1 | 1 |
| procedures[139].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[134].amount | INTEGER | 1 | 1 |
| procedures[101].dentist_id | INTEGER | 1 | 1 |
| procedures[101].commission.type | VARCHAR | 1 | 1 |
| checkouts[69].type | VARCHAR | 1 | 1 |
| checkouts[64].type | VARCHAR | 1 | 1 |
| checkouts[58] | OBJECT | 1 | 1 |
| procedures[145].tooth | VARCHAR | 1 | 1 |
| procedures[130].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[118].commission | OBJECT | 1 | 1 |
| procedures[110].tooth_surfaces[0] | VARCHAR | 1 | 1 |
| procedures[65].commission.type | VARCHAR | 1 | 1 |
| checkouts[55].type | VARCHAR | 1 | 1 |
| procedures[147].commission.type | VARCHAR | 1 | 1 |
| procedures[139].commission | OBJECT | 1 | 1 |
| procedures[137].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[128].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[90].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[74].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[28].tooth_surfaces[5] | VARCHAR | 1 | 1 |
| procedures[144].commission | OBJECT | 1 | 1 |
| procedures[103].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[93].commission.amount | INTEGER | 1 | 1 |
| checkouts[54].payment_method | VARCHAR | 1 | 1 |
| procedures[150].procedure_type_id | INTEGER | 1 | 1 |
| procedures[145].commission | OBJECT | 1 | 1 |
| procedures[142].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[140].tooth_surfaces | ARRAY | 1 | 1 |
| procedures[137].tooth | VARCHAR | 1 | 1 |
| procedures[115].commission | OBJECT | 1 | 1 |
| procedures[108].commission | OBJECT | 1 | 1 |
| checkouts[60].total_amount | INTEGER | 1 | 1 |
| procedures[112].dentist_id | INTEGER | 1 | 1 |
| procedures[99].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[93].commission.procedure_type_id | INTEGER | 1 | 1 |
| checkouts[63] | OBJECT | 1 | 1 |
| checkouts[62].financial_operations_quantity | INTEGER | 1 | 1 |
| procedures[150].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[141].dentist_name | VARCHAR | 1 | 1 |
| procedures[133].commission.type | VARCHAR | 1 | 1 |
| procedures[103].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[77].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[56].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[55].dentist_id | NULL_VALUE | 1 | 1 |
| procedures[64].amount | NULL_VALUE | 1 | 1 |
| procedures[121].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[114].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[101].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[98].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedures[73].commission.type | VARCHAR | 1 | 1 |
| procedures[114].dentist_name | VARCHAR | 1 | 1 |
| procedures[89].commission.amount | INTEGER | 1 | 1 |
| procedures[83].commission.procedure_type_id | INTEGER | 1 | 1 |
| procedure_commissions[64] | OBJECT | 1 | 1 |
| procedures[135].name | VARCHAR | 1 | 1 |
| procedures[132].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[105].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[97].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[95].commission | OBJECT | 1 | 1 |
| procedures[100].dentist_name | VARCHAR | 1 | 1 |
| procedures[56].dentist_name | NULL_VALUE | 1 | 1 |
| checkouts[70].total_amount | INTEGER | 1 | 1 |
| checkouts[56] | OBJECT | 1 | 1 |
| procedures[40].tooth_surfaces | NULL_VALUE | 1 | 1 |
| procedures[145].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedures[141].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[138].commission | OBJECT | 1 | 1 |
| procedures[135].commission | OBJECT | 1 | 1 |
| procedures[117].dentist_name | NULL_VALUE | 1 | 1 |
| procedures[100].dentist_id | INTEGER | 1 | 1 |
| procedure_commissions[74] | OBJECT | 1 | 1 |
| procedure_commissions[27].percentage | DECIMAL | 1 | 1 |
| checkouts[50].type | VARCHAR | 1 | 1 |
| procedures[64].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[143].amount | INTEGER | 1 | 1 |
| procedures[136].commission.type | VARCHAR | 1 | 1 |
| procedures[108].dentist_name | VARCHAR | 1 | 1 |
| procedures[99].commission.type | VARCHAR | 1 | 1 |
| procedures[61].commission.dentist_id | NULL_VALUE | 1 | 1 |
| procedure_commissions[67].amount | INTEGER | 1 | 1 |
| procedures[146].dentist_name | VARCHAR | 1 | 1 |
| procedures[142].commission | OBJECT | 1 | 1 |
| procedures[111].commission.dentist_id | INTEGER | 1 | 1 |
| procedures[81].commission.type | VARCHAR | 1 | 1 |
| checkouts[66] | OBJECT | 1 | 1 |
| procedures[137].amount | INTEGER | 1 | 1 |
| procedures[133].tooth_surfaces[0] | VARCHAR | 1 | 1 |

## METADATA ??? top valores por path (mais frequentes)

### procedures
| VALUE | CNT |
|---|---|
| [] | 3185 |
| <NULL> | 494 |
| [{"amount":16000,"id":"929063","name":"Exodontia simples de permanente","tooth":"26","tooth_surfaces":[]},{"amount":12000,"id":"929120","name":"Restauração em resina fotopolimerizável  1 face","tooth":"13","tooth_surfaces":[]},{"amount":12000,"id":"929122","name":"Restauração em resina fotopolimerizável  1 face","tooth":"23","tooth_surfaces":[]},{"amount":12000,"id":"929128","name":"Restauração em resina fotopolimerizável  1 face","tooth":"36","tooth_surfaces":[]},{"amount":0,"id":"929131","name":"EXTRAÇÃO","tooth":"45","tooth_surfaces":[]},{"amount":95000,"id":"929133","name":"PRÓTESE FLEXIVÉL ","tooth":"","tooth_surfaces":[]}] | 32 |
| [{"amount":0,"id":"113253","name":"Alinhador da tatiana","tooth":"","tooth_surfaces":[]},{"amount":50000,"id":"96362","name":"Ajuste Oclusal por desgaste seletivo","tooth":"13","tooth_surfaces":[]},{"amount":20000,"id":"96360","name":"Ajuste Oclusal por acréscimo","tooth":"13","tooth_surfaces":["distal"]},{"amount":60000,"id":"96361","name":"alinhador","tooth":"12","tooth_surfaces":[]},{"amount":0,"id":"113340","name":"Arco lingual","tooth":"","tooth_surfaces":[]},{"amount":0,"id":"124808","name":"alinhador","tooth":"","tooth_surfaces":[]}] | 29 |
| [{"amount":45000,"id":"356278","name":"Pino Fibra de Vidro (pino, acesso,cimentação e preenchimento) PROMO","tooth":"25","tooth_surfaces":[]},{"amount":115000,"id":"356308","name":"Pino +coroa  metaloceramica","tooth":"14","tooth_surfaces":[]},{"amount":115000,"id":"356298","name":"Pino +coroa  metaloceramica","tooth":"22","tooth_surfaces":[]},{"amount":75000,"id":"356351","name":"PINO + COROA DE CERÔMERO","tooth":"35","tooth_surfaces":[]},{"amount":110000,"id":"356279","name":"Coroa total metalo cerâmica sobre implante","tooth":"15","tooth_surfaces":[]},{"amount":0,"id":"356311","name":"Retratamento endodôntico birradicular","tooth":"14","tooth_surfaces":[]},{"amount":0,"id":"356280","name":"Aumento de coroa clínica","tooth":"35","tooth_surfaces":[]},{"amount":0,"id":"356294","name":"Tratamento endodontico unirradicular","tooth":"22","tooth_surfaces":[]},{"amount":0,"id":"356313","name":"Aumento de coroa clínica","tooth":"14","tooth_surfaces":[]}] | 26 |
| [{"amount":10000,"id":"888692","name":"Restauração em resina fotopolimerizavel ","tooth":"48","tooth_surfaces":["occlusal"]},{"amount":10000,"id":"888691","name":"Restauração em resina fotopolimerizavel ","tooth":"47","tooth_surfaces":["occlusal"]},{"amount":10000,"id":"888690","name":"Restauração em resina fotopolimerizavel ","tooth":"46","tooth_surfaces":["occlusal"]},{"amount":10000,"id":"888689","name":"Restauração em resina fotopolimerizavel ","tooth":"45","tooth_surfaces":["occlusal"]},{"amount":10000,"id":"888688","name":"Restauração em resina fotopolimerizavel ","tooth":"44","tooth_surfaces":["occlusal"]},{"amount":10000,"id":"888687","name":"Restauração em resina fotopolimerizavel ","tooth":"37","tooth_surfaces":["occlusal","vestibular"]},{"amount":10000,"id":"888686","name":"Restauração em resina fotopolimerizavel ","tooth":"27","tooth_surfaces":["occlusal"]},{"amount":10000,"id":"888684","name":"Restauração em resina fotopolimerizavel ","tooth":"26","tooth_surfaces":["occlusal"]},{"amount":10000,"id":"888683","name":"Restauração em resina fotopolimerizavel ","tooth":"17","tooth_surfaces":["occlusal"]},{"amount":10000,"id":"888682","name":"Restauração em resina fotopolimerizavel ","tooth":"16","tooth_surfaces":["occlusal"]},{"amount":10000,"id":"888681","name":"Restauração em resina fotopolimerizavel ","tooth":"14","tooth_surfaces":["distal"]},{"amount":10000,"id":"888680","name":"Restauração em resina fotopolimerizavel ","tooth":"12","tooth_surfaces":["mesial"]},{"amount":10000,"id":"888679","name":"Restauração em resina fotopolimerizavel ","tooth":"11","tooth_surfaces":["mesial","distal"]},{"amount":40000,"id":"888667","name":"Siso","tooth":"38","tooth_surfaces":[]},{"amount":40000,"id":"888666","name":"Siso","tooth":"28","tooth_surfaces":[]},{"amount":40000,"id":"888665","name":"Siso","tooth":"18","tooth_surfaces":[]},{"amount":15000,"id":"888663","name":"Profilaxia: polimento coronário","tooth":"entire_arch","tooth_surfaces":null},{"amount":20000,"id":"888662","name":"Exodontia simples de permanente","tooth":"15","tooth_surfaces":[]}] | 24 |
| [{"amount":22000,"id":"358190","name":"Raspagem supra-gengival","tooth":"","tooth_surfaces":[]},{"amount":15000,"id":"358199","name":"Restauração em resina fotopolimerizável  1 face","tooth":"47","tooth_surfaces":["vestibular"]},{"amount":15000,"id":"358193","name":"Restauração em resina fotopolimerizável  1 face","tooth":"17","tooth_surfaces":["palatal"]},{"amount":15000,"id":"358194","name":"Restauração em resina fotopolimerizável  1 face","tooth":"27","tooth_surfaces":["palatal"]},{"amount":15000,"id":"358198","name":"Restauração em resina fotopolimerizável  1 face","tooth":"37","tooth_surfaces":["vestibular"]}] | 23 |
| [{"amount":11000,"id":"570836","name":"Restauração em resina fotopolimerizável  1 face","tooth":"16","tooth_surfaces":["mesial"]},{"amount":130000,"id":"570839","name":"emax","tooth":"14","tooth_surfaces":[]},{"amount":13000,"id":"570841","name":"Restauração em resina fotopolimerizável  1 face","tooth":"25","tooth_surfaces":["mesial","distal","occlusal"]},{"amount":11000,"id":"570838","name":"Restauração em resina fotopolimerizável  1 face","tooth":"15","tooth_surfaces":["distal"]},{"amount":11000,"id":"570840","name":"Restauração em resina fotopolimerizável  1 face","tooth":"24","tooth_surfaces":["distal"]},{"amount":13000,"id":"570846","name":"Restauração em resina fotopolimerizável  3 faces","tooth":"26","tooth_surfaces":["mesial","occlusal","palatal"]},{"amount":11000,"id":"570849","name":"Restauração em resina fotopolimerizável  1 face","tooth":"28","tooth_surfaces":["occlusal"]}] | 22 |
| [{"amount":8000,"id":"475793","name":"Aparelho ortodôntico fixo metálico","tooth":"entire_arch","tooth_surfaces":[]}] | 22 |
| [{"amount":150000,"id":"371356","name":"Faceta em cerâmica pura","tooth":"15","tooth_surfaces":[]},{"amount":150000,"id":"371372","name":"Faceta em cerâmica pura","tooth":"31","tooth_surfaces":[]},{"amount":150000,"id":"371358","name":"Faceta em cerâmica pura","tooth":"16","tooth_surfaces":[]},{"amount":150000,"id":"371364","name":"Coroa total em cerâmica pura","tooth":"25","tooth_surfaces":[]},{"amount":150000,"id":"371369","name":"Faceta em cerâmica pura","tooth":"27","tooth_surfaces":[]},{"amount":160000,"id":"371342","name":"Cirurgia de Implante ","tooth":"11","tooth_surfaces":[]},{"amount":150000,"id":"371360","name":"Coroa total em cerâmica pura","tooth":"21","tooth_surfaces":[]},{"amount":150000,"id":"371361","name":"Faceta em cerâmica pura","tooth":"22","tooth_surfaces":[]},{"amount":150000,"id":"371377","name":"Faceta em cerâmica pura","tooth":"43","tooth_surfaces":[]},{"amount":150000,"id":"371381","name":"Faceta em cerâmica pura","tooth":"36","tooth_surfaces":[]},{"amount":150000,"id":"371384","name":"Faceta em cerâmica pura","tooth":"37","tooth_surfaces":[]},{"amount":25000,"id":"376379","name":"Coroa provisória com pino","tooth":"46","tooth_surfaces":[]},{"amount":25000,"id":"376384","name":"Coroa provisória com pino","tooth":"12","tooth_surfaces":[]},{"amount":25000,"id":"376382","name":"Coroa provisória com pino","tooth":"26","tooth_surfaces":[]},{"amount":25000,"id":"376386","name":"Coroa provisória sobre implante","tooth":"11","tooth_surfaces":[]},{"amount":150000,"id":"371362","name":"Faceta em cerâmica pura","tooth":"24","tooth_surfaces":[]},{"amount":150000,"id":"371365","name":"Coroa total em cerâmica pura","tooth":"26","tooth_surfaces":[]},{"amount":150000,"id":"371380","name":"Faceta em cerâmica pura","tooth":"34","tooth_surfaces":[]},{"amount":150000,"id":"371350","name":"Coroa total em cerâmica pura","tooth":"12","tooth_surfaces":[]},{"amount":150000,"id":"371383","name":"Faceta em cerâmica pura","tooth":"47","tooth_surfaces":[]},{"amount":160000,"id":"371345","name":"Coroa total livre de metal (metalfree) sobre implante - cerâmica","tooth":"11","tooth_surfaces":[]},{"amount":160000,"id":"371355","name":"Coroa total livre de metal (metalfree) sobre implante - cerâmica","tooth":"14","tooth_surfaces":[]},{"amount":150000,"id":"371370","name":"Faceta em cerâmica pura","tooth":"17","tooth_surfaces":[]},{"amount":150000,"id":"371371","name":"Faceta em cerâmica pura","tooth":"41","tooth_surfaces":[]},{"amount":150000,"id":"371374","name":"Faceta em cerâmica pura","tooth":"42","tooth_surfaces":[]},{"amount":150000,"id":"371375","name":"Faceta em cerâmica pura","tooth":"32","tooth_surfaces":[]},{"amount":150000,"id":"371376","name":"Faceta em cerâmica pura","tooth":"33","tooth_surfaces":[]},{"amount":150000,"id":"371378","name":"Faceta em cerâmica pura","tooth":"44","tooth_surfaces":[]},{"amount":150000,"id":"371382","name":"Coroa total em cerâmica pura","tooth":"46","tooth_surfaces":[]}] | 21 |

### procedures[0]
| VALUE | CNT |
|---|---|
| <NULL> | 3679 |
| {"amount":0,"id":"113253","name":"Alinhador da tatiana","tooth":"","tooth_surfaces":[]} | 33 |
| {"amount":16000,"id":"929063","name":"Exodontia simples de permanente","tooth":"26","tooth_surfaces":[]} | 33 |
| {"amount":45000,"id":"356278","name":"Pino Fibra de Vidro (pino, acesso,cimentação e preenchimento) PROMO","tooth":"25","tooth_surfaces":[]} | 27 |
| {"amount":40000,"id":"682471","name":"Raspagem supra-gengival","tooth":"","tooth_surfaces":[]} | 25 |
| {"amount":22000,"id":"358190","name":"Raspagem supra-gengival","tooth":"","tooth_surfaces":[]} | 25 |
| {"amount":10000,"id":"888692","name":"Restauração em resina fotopolimerizavel ","tooth":"48","tooth_surfaces":["occlusal"]} | 24 |
| {"amount":11000,"id":"570836","name":"Restauração em resina fotopolimerizável  1 face","tooth":"16","tooth_surfaces":["mesial"]} | 23 |
| {"amount":8000,"id":"475793","name":"Aparelho ortodôntico fixo metálico","tooth":"entire_arch","tooth_surfaces":[]} | 22 |
| {"amount":150000,"id":"371356","name":"Faceta em cerâmica pura","tooth":"15","tooth_surfaces":[]} | 22 |

### procedures[0].tooth
| VALUE | CNT |
|---|---|
|  | 174527 |
| entire_arch | 58410 |
| upper_arch | 15142 |
| 46 | 12486 |
| 11 | 11721 |
| 36 | 11160 |
| 26 | 9714 |
| 16 | 9703 |
| lower_arch | 9670 |
| 47 | 8676 |

### procedures[0].name
| VALUE | CNT |
|---|---|
| Manutenção de aparelho ortodôntico - aparelho fixo | 40930 |
| Restauração em resina fotopolimerizável  1 face | 24526 |
| Restauração em resina fotopolimerizável  2 faces | 10739 |
| Raspagem supra-gengival | 10141 |
| Exodontia simples de permanente | 8419 |
| Profilaxia: polimento coronário | 7137 |
| Restauração em resina fotopolimerizável  3 faces | 4441 |
| Clareamento dentário de consultório | 4109 |
| Faceta direta em resina fotopolimerizável | 4076 |
| Implante ósseo integrado | 3978 |

### procedures[0].id
| VALUE | CNT |
|---|---|
| <NULL> | 3714 |
| 274321 | 36 |
| 929063 | 33 |
| 113253 | 33 |
| 356278 | 27 |
| 358190 | 25 |
| 682471 | 25 |
| 888692 | 24 |
| 570836 | 23 |
| 475793 | 22 |

### procedures[0].amount
| VALUE | CNT |
|---|---|
| 10000.00000000000000 | 23778 |
| 15000.00000000000000 | 22237 |
| 20000.00000000000000 | 18034 |
| 25000.00000000000000 | 13541 |
| 8000.00000000000000 | 12319 |
| 12000.00000000000000 | 11253 |
| 10000 | 9345 |
| 30000.00000000000000 | 9313 |
| 18000.00000000000000 | 9137 |
| 15000 | 8849 |

### procedures[0].tooth_surfaces
| VALUE | CNT |
|---|---|
| [] | 378065 |
| <NULL> | 29628 |
| ["occlusal"] | 9925 |
| ["vestibular"] | 5553 |
| ["mesial"] | 3302 |
| ["distal"] | 3192 |
| ["occlusal","distal"] | 2582 |
| ["occlusal","mesial"] | 1919 |
| ["cervical"] | 1716 |
| ["incisal"] | 1493 |

### procedure_commissions
| VALUE | CNT |
|---|---|
| [] | 211430 |
| <NULL> | 98019 |
| [{"amount":0,"dentist_id":19365,"procedure_type_id":4778264}] | 529 |
| [{"amount":0,"dentist_id":29430,"procedure_type_id":6435213}] | 500 |
| [{"amount":0,"dentist_id":30873,"procedure_type_id":7273009}] | 477 |
| [{"amount":0,"dentist_id":45763,"procedure_type_id":9940735}] | 433 |
| [{"amount":0,"dentist_id":14398,"procedure_type_id":3589220}] | 432 |
| [{"amount":0,"dentist_id":19051,"procedure_type_id":2562857}] | 382 |
| [{"amount":0,"dentist_id":27370,"procedure_type_id":5999373}] | 378 |
| [{"amount":0,"dentist_id":33123,"procedure_type_id":7833036}] | 359 |

### procedures[0].procedure_type_id
| VALUE | CNT |
|---|---|
| <NULL> | 101207 |
| 4778264 | 1457 |
| 6435213 | 1332 |
| 5999373 | 1274 |
| 7273009 | 1261 |
| 11326192 | 1207 |
| 3589220 | 1175 |
| 6757233 | 1073 |
| 2562857 | 1023 |
| 7833036 | 1005 |

### procedures[0].commission
| VALUE | CNT |
|---|---|
| <NULL> | 192548 |
| {"amount":0} | 20266 |
| {"amount":0,"type":"amount"} | 2735 |
| {"amount":0,"dentist_id":30770,"procedure_type_id":7246811,"type":"7246811"} | 642 |
| {"amount":0,"dentist_id":29430,"procedure_type_id":6435213,"type":"6435213"} | 496 |
| {"amount":0,"dentist_id":30873,"procedure_type_id":7273009,"type":"7273009"} | 422 |
| {"amount":0,"dentist_id":45763,"procedure_type_id":9940735,"type":"amount"} | 414 |
| {"amount":0,"dentist_id":33123,"procedure_type_id":7833036,"type":"7833036"} | 385 |
| {"amount":0,"dentist_id":0,"procedure_type_id":3734903,"type":"3734903"} | 336 |
| {"amount":0,"dentist_id":19365,"procedure_type_id":4778264,"type":"4778264"} | 325 |

### procedures[0].dentist_id
| VALUE | CNT |
|---|---|
| <NULL> | 195670 |
| 0 | 63063 |
| 26919 | 1762 |
| 33123 | 1748 |
| 19365 | 1718 |
| 30873 | 1527 |
| 18724 | 1282 |
| 29430 | 1250 |
| 14957 | 1167 |
| 42109 | 1111 |

### procedures[0].commission.procedure_type_id
| VALUE | CNT |
|---|---|
| <NULL> | 215965 |
| 4778264 | 1053 |
| 6435213 | 976 |
| 7273009 | 899 |
| 7246811 | 811 |
| 7833036 | 738 |
| 2562857 | 707 |
| 3734903 | 696 |
| 9161838 | 657 |
| 6757233 | 637 |

### procedures[0].dentist_name
| VALUE | CNT |
|---|---|
| <NULL> | 219260 |
|  | 63083 |
| Ricardo Correa Rossy | 1643 |
|  01-Dr. JAKSON LUIZ DO VALE PEREIRA | 1548 |
| Lucas Augusto Ballero | 1526 |
| Hanna Sabrina Trindade Rosa  | 1441 |
| Nidia Maria de Oliveira  | 1320 |
| Dr. Luiz Eduardo de Lima | 1156 |
| DR. FRANCISCO MÁRIO DE CARVALHO NETO | 1135 |
| Dra Thayna Katriny  | 1106 |

### procedures[0].commission.amount
| VALUE | CNT |
|---|---|
| 0.00000000000000000 | 221648 |
| <NULL> | 219266 |
| 4000.00000000000000000 | 583 |
| 6000.00000000000000000 | 536 |
| 3000.00000000000000000 | 425 |
| 2000.00000000000000000 | 374 |
| 5000.00000000000000000 | 317 |
| 7200.00000000000000000 | 302 |
| 3500.00000000000000000 | 270 |
| 7500.00000000000000000 | 242 |

### checkouts
| VALUE | CNT |
|---|---|
| <NULL> | 219662 |
| [] | 121453 |
| [{"base_due_date":"30/04/2025","financial_operations_quantity":12,"payment_method":"cash","total_amount":108000,"type":"remaining_balance"}] | 43 |
| [{"base_due_date":"07/03/2025","financial_operations_quantity":1,"payment_method":"cash","total_amount":10000,"type":"remaining_balance"}] | 30 |
| [{"base_due_date":"29/08/2025","financial_operations_quantity":1,"payment_method":"cash","total_amount":10000,"type":"remaining_balance"}] | 27 |
| [{"base_due_date":"05/09/2025","financial_operations_quantity":1,"payment_method":"pix","total_amount":10000,"type":"remaining_balance"}] | 27 |
| [{"base_due_date":"04/07/2025","financial_operations_quantity":1,"payment_method":"pix","total_amount":10000,"type":"remaining_balance"}] | 26 |
| [{"base_due_date":"29/04/2025","financial_operations_quantity":1,"payment_method":"pix","total_amount":10000,"type":"remaining_balance"}] | 26 |
| [{"base_due_date":"29/08/2025","financial_operations_quantity":1,"payment_method":"pix","total_amount":10000,"type":"remaining_balance"}] | 26 |
| [{"base_due_date":"05/12/2025","financial_operations_quantity":1,"payment_method":"cash","total_amount":10000,"type":"remaining_balance"}] | 26 |

---

## OUTSTANDING_BALANCE (saldo em aberto)
Definicao operacional (inferida):
- **Saldo remanescente** do orcamento (valor ainda em aberto).
- **> 0** indica saldo pendente; **= 0** quitado; **< 0** ajustes/estornos.

Comportamento temporal:
- **Alta nulidade** ate 2025-08; queda forte a partir de 2025-09 (mudanca de preenchimento).
- **Positivos** dominam; negativos existem mas sao raros.
- **Rangos** observados: min **-600.000**, max **264.000.000** (centavos).

Por status:
- `finished` tem alta nulidade e media menor (~77k).
- `pending/draft/created` possuem medias mais altas (~294k–394k), coerente com saldo em aberto.

---

## Consistencia: TOTAL_AMOUNT vs soma de METADATA.procedures.amount
Comparacao entre `budgets.total_amount` e a soma de `metadata:procedures.amount` (centavos):
- budgets analisados: **449.220**
- com soma computada: **449.182** (38 sem soma)
- `total_amount` zero: **5.552**
- match exato: **448.887**
- mismatch: **295** (~**0,07%**)
- razao soma/total (apenas total > 0): p50 **1,0**, p90 **1,0**, p99 **1,0**

Conclusao: a soma das procedures do METADATA **bate quase sempre** com `total_amount`; divergencias sao residuais.

### Nota sobre comparacao de procedures
Para comparacoes de `amount` por procedimento, usar a view tratada:
- `BUDGETS_METADATA_PROCEDURES_V1` (ver `queries/views/financial_ops/`)

## Visao geral
- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
