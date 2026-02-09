# CLINIC_ACCREDITATIONS

Fonte: `capim_data.CAPIM_ANALYTICS.CLINIC_ACCREDITATIONS`  
Query canonica: `queries/origin/capim_analytics_clinic_accreditations.sql`

## Schema
| COLUMN_NAME | DATA_TYPE |
|---|---|
| CLINIC_ACCREDITATION_ID | TEXT |
| CLINIC_ID | NUMBER |
| CLINIC_ACCREDITATION_CREATED_AT | TIMESTAMP_NTZ |
| CLINIC_ACCREDITATION_UPDATED_AT | TIMESTAMP_NTZ |
| CLINIC_ACCREDITATION_STATUS_UPDATED_AT | TIMESTAMP_NTZ |
| REQUEST_FINISHED_AT | TIMESTAMP_NTZ |
| ACCREDITATION_REQUESTED_AT | TIMESTAMP_NTZ |
| ACCREDITATION_APPROVED_AT | TIMESTAMP_NTZ |
| ACCREDITATION_REJECTED_AT | TIMESTAMP_NTZ |
| ACCREDITATION_BANK_DATA_FILLED_AT | TIMESTAMP_NTZ |
| CLINIC_INFO_FINISHED_AT | TIMESTAMP_NTZ |
| PERSONAL_INFO_FINISHED_AT | TIMESTAMP_NTZ |
| KYC_DOCUMENTS_FINISHED_AT | TIMESTAMP_NTZ |
| ACCREDITATION_ORIGIN | TEXT |
| FINANCE_ACCREDITATION_ORIGIN | TEXT |
| CLINIC_ACCREDITATION_STATUS | TEXT |
| FRIENDLY_ACCREDITATION_STATUS | TEXT |
| REJECTION_REASON | TEXT |
| REJECTION_REASON_GROUPED | TEXT |
| CLINIC_ACCREDITATION_CREATED_BY | TEXT |
| REFERRAL | TEXT |
| IS_ACCREDITATION_APPROVED | BOOLEAN |
| IS_ACCREDITATION_REPROVED | BOOLEAN |
| ACCREDITATION_STEP | TEXT |
| ACCREDITATION_PENDING_STEP | TEXT |
| PENDING_ACCREDITATION_PROGRESSION | TEXT |
| ACCOUNT_INFORMATION | TEXT |
| OBSERVATIONS | TEXT |
| HAS_CLINIC_ID | BOOLEAN |
| CLINIC_NAME | TEXT |
| CLINIC_GROUP | TEXT |
| CLINIC_GROUP_ID | NUMBER |
| REFORMULATED_GROUP | TEXT |
| CLINIC_CREATED_AT | TIMESTAMP_NTZ |
| CLINIC_ORIGIN | TEXT |
| IS_INDEPENDENT_CLINIC | BOOLEAN |
| IS_CHAIN_CLINIC | BOOLEAN |
| HAS_FINANCE_ENABLED | BOOLEAN |
| HAS_MANAGEMENT_ENABLED | BOOLEAN |
| WEBSITE | TEXT |
| SPECIALTIES_LIST | TEXT |
| CLINIC_INCOME_RANGE | TEXT |
| EMPLOYEE_NUMBER_TEXT | TEXT |
| HAS_REAL_ESTATE | BOOLEAN |
| TIME_ON_GEOLOCATION_TEXT | TEXT |
| HAS_OTHER_FINANCIAL_PARTNERS | BOOLEAN |
| FINANCIAL_PARTNERS_LIST | TEXT |
| OPERATORS_LIST | VARIANT |
| REFERENCE_PERCENTAGE | NUMBER |
| IS_FROM_SAAS | BOOLEAN |
| GROUP_INFO_FROM_CLINIC | TEXT |
| GROUP_INFO_CUSTOM | TEXT |
| UNIT_INFO_FROM_CLINIC | TEXT |
| VERIFICATION_SERASA_CLINIC | BOOLEAN |
| VERIFICATION_QSA | BOOLEAN |
| VERIFICATION_CLINIC_REGISTRATION_DATA | BOOLEAN |
| VERIFICATION_CNPJ_PUBLIC_CONSUTATION | BOOLEAN |
| VERIFICATION_GEOLOCATION | BOOLEAN |
| VERIFICATION_WEBSITE | BOOLEAN |
| VERIFICATION_PARTNER_CREDIT | BOOLEAN |
| VERIFICATION_PARTNER_IDENTITY | BOOLEAN |
| VERIFICATION_PARTNER_REGISTRATION_DATA | BOOLEAN |
| VERIFICATION_CLINIC_PUBLIC_SITUATION | BOOLEAN |
| VERIFICATION_CREDIT_RESULT | BOOLEAN |
| HAS_OPT_IN | BOOLEAN |
| FILE_ADDRESS_SERASA_CHECK | TEXT |
| FILE_ADDRESS_GEOLOCAION | TEXT |
| FILE_ADDRESS_QSA | TEXT |
| FILE_ADDRESS_FEDERAL_SITUATION_CHECK | TEXT |
| RESTRICTION_TEC_VALUE | TEXT |
| RESTRICTION_PARTNER_VALUE | TEXT |
| RESTRICTION_CNPJ_VALUE | TEXT |
| CLINIC_ACCREDITATION_ORDER_DESC | NUMBER |
| IS_MOST_RECENT_ACCREDITATION | BOOLEAN |
| LEGAL_NAME | TEXT |
| ACCREDITATION_CLINIC_NAME | TEXT |
| CLINIC_DOCUMENT_TYPE | TEXT |
| CNPJ | TEXT |
| CLEAN_CNPJ | TEXT |
| CPF | TEXT |
| CLEAN_CPF | TEXT |
| CLINIC_CEP | TEXT |
| EMAIL | TEXT |
| PHONE_NUMBER | TEXT |
| TEC_MANAGER_CPF | TEXT |
| CLEAN_TEC_MANAGER_CPF | TEXT |
| REPRESENTATIVE_FIRST_NAME | TEXT |
| REPRESENTATIVE_LAST_NAME | TEXT |
| REPRESENTATIVE_CPF | TEXT |
| REPRESENTATIVE_CLEAN_CPF | TEXT |
| REPRESENTATIVE_BOARD_NAME | TEXT |
| REPRESENTATIVE_BOARD_REGISTRY_NUMBER | TEXT |
| REPRESENTATIVE_BOARD_EMISSION_DATE_TEXT | TEXT |
| REPRESENTATIVE_EMAIL | TEXT |
| REPRESENTATIVE_PHONE_NUMBER | TEXT |
| FOCAL_POINT_NAME | TEXT |
| FOCAL_POINT_EMAIL | TEXT |
| FOCAL_POINT_PHONE_NUMBER | TEXT |
| BANK_NUMBER | TEXT |
| BANK_AGENCY | TEXT |
| BANK_ACCOUNT | TEXT |
| BANK_ACCOUNT_DIGIT | TEXT |
| BANK_ACCOUNT_TYPE | TEXT |
| DECLARED_ADDRESS_STREET | TEXT |
| DECLARED_ADDRESS_NUMBER | TEXT |
| DECLARED_ADDRESS_COMPLEMENT | TEXT |
| DECLARED_ADDRESS_DISTRICT | TEXT |
| DECLARED_ADDRESS_CITY | TEXT |
| DECLARED_ADDRESS_STATE | TEXT |

## Visao geral
- linhas: **20.316** (ids distintos = **20.316**)
- clinics distintos: **18.441**
- janela `clinic_accreditation_created_at`: **2022-03-03** → **2026-01-22**
- janela `clinic_accreditation_updated_at`: **2022-04-22** → **2026-01-22**
- status de populacao (heuristica, base `clinic_accreditation_updated_at`): **ativa** (max=2026-01-22)
- distribuicao por clinica: **17.343** com 1 credenciamento (94,0%), **868** com 2, **235** com 3+ (p50=1, p90=1, max=37)

## Normalizacao 1:1 por clinica (opcoes)
- **Flag `is_most_recent_accreditation`**: 1 por clinica (18.446 clinicas, sem duplicidade). Bate com o ultimo `created_at` em **18.445/18.446**; difere do ultimo `updated_at` em **169** clinicas (updates tardios em registros antigos).
- **Ultimo por `clinic_accreditation_created_at`**: praticamente equivalente ao flag (apenas 1 clinica difere).
- **Ultimo por `clinic_accreditation_updated_at`**: captura revisoes tardias de registros antigos; nao e o mesmo que “credenciamento mais recente” em ~0,9% das clinicas.
- **Ultimo aprovado (`accreditation_approved_at`)**: difere do ultimo `created_at` em **463** clinicas (2,5%).

Recomendacao pratica: usar **`is_most_recent_accreditation`** como 1:1 oficial; se precisar de “ultimo evento” use `created_at`. Evitar `updated_at` como proxy de recencia.

## Contexto (negocio)
- Fluxo de KYC de clinicas/dentistas interessados em produtos financeiros (BNPL e, mais recente, POS).
- Fluxo historico e anterior ao SaaS; etapas e interface mudaram ao longo do tempo.
- Existe alto abandono no funil; quebras de etapa sao importantes para analise.
- Com o POS, o credenciamento tornou-se unico (mesmos dados para aprovar BNPL e POS), com origem do fluxo (BNPL vs POS) como proxy de interesse.
- Aprovacao pode ocorrer apenas para um dos produtos financeiros apos o fluxo unico.

## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| clinic_accreditation_id | 0 | 0.00 |
| clinic_id | 414 | 2.04 |
| clinic_accreditation_created_at | 0 | 0.00 |
| clinic_accreditation_updated_at | 0 | 0.00 |
| clinic_accreditation_status_updated_at | 14.633 | 72.03 |
| request_finished_at | 4.238 | 20.86 |
| accreditation_requested_at | 4.070 | 20.03 |
| accreditation_approved_at | 7.241 | 35.64 |
| accreditation_rejected_at | 17.217 | 84.75 |
| accreditation_bank_data_filled_at | 7.999 | 39.37 |
| clinic_info_finished_at | 5.911 | 29.10 |
| personal_info_finished_at | 10.156 | 49.99 |
| kyc_documents_finished_at | 12.374 | 60.91 |
| accreditation_origin | 0 | 0.00 |
| finance_accreditation_origin | 0 | 0.00 |
| clinic_accreditation_status | 1 | 0.00 |
| friendly_accreditation_status | 14.406 | 70.91 |
| rejection_reason | 17.361 | 85.45 |
| rejection_reason_grouped | 17.644 | 86.85 |
| clinic_accreditation_created_by | 14.428 | 71.02 |
| referral | 14.701 | 72.36 |
| is_accreditation_approved | 0 | 0.00 |
| is_accreditation_reproved | 0 | 0.00 |
| accreditation_step | 6.308 | 31.05 |
| accreditation_pending_step | 9.849 | 48.48 |
| pending_accreditation_progression | 7.099 | 34.94 |
| account_information | 17.140 | 84.37 |
| observations | 4.433 | 21.82 |
| has_clinic_id | 0 | 0.00 |
| clinic_name | 2.060 | 10.14 |
| clinic_group | 7.538 | 37.10 |
| clinic_group_id | 7.538 | 37.10 |
| reformulated_group | 0 | 0.00 |
| clinic_created_at | 2.060 | 10.14 |
| clinic_origin | 20.196 | 99.41 |
| is_independent_clinic | 2.060 | 10.14 |
| is_chain_clinic | 2.060 | 10.14 |
| has_finance_enabled | 2.060 | 10.14 |
| has_management_enabled | 2.060 | 10.14 |
| website | 17.613 | 86.70 |
| specialties_list | 17.022 | 83.79 |
| clinic_income_range | 554 | 2.73 |
| employee_number_text | 14.406 | 70.91 |
| has_real_estate | 16.889 | 83.13 |
| time_on_geolocation_text | 17.174 | 84.53 |
| has_other_financial_partners | 16.889 | 83.13 |
| financial_partners_list | 18.627 | 91.69 |
| operators_list | 20.211 | 99.48 |
| reference_percentage | 15.286 | 75.24 |
| is_from_saas | 0 | 0.00 |
| group_info_from_clinic | 17.837 | 87.80 |
| group_info_custom | 15.518 | 76.38 |
| unit_info_from_clinic | 17.837 | 87.80 |
| verification_serasa_clinic | 19.746 | 97.19 |
| verification_qsa | 19.725 | 97.09 |
| verification_clinic_registration_data | 19.883 | 97.87 |
| verification_cnpj_public_consutation | 19.744 | 97.18 |
| verification_geolocation | 19.760 | 97.26 |
| verification_website | 19.791 | 97.42 |
| verification_partner_credit | 19.952 | 98.21 |
| verification_partner_identity | 19.866 | 97.78 |
| verification_partner_registration_data | 19.883 | 97.87 |
| verification_clinic_public_situation | 19.744 | 97.18 |
| verification_credit_result | 19.726 | 97.10 |
| has_opt_in | 14.951 | 73.59 |
| file_address_serasa_check | 15.243 | 75.03 |
| file_address_geolocaion | 17.065 | 84.00 |
| file_address_qsa | 18.313 | 90.14 |
| file_address_federal_situation_check | 18.828 | 92.68 |
| restriction_tec_value | 19.921 | 98.06 |
| restriction_partner_value | 18.591 | 91.51 |
| restriction_cnpj_value | 19.938 | 98.14 |
| clinic_accreditation_order_desc | 414 | 2.04 |
| is_most_recent_accreditation | 414 | 2.04 |
| legal_name | 4.019 | 19.78 |
| accreditation_clinic_name | 3.570 | 17.57 |
| clinic_document_type | 1 | 0.00 |
| cnpj | 5.385 | 26.51 |
| clean_cnpj | 5.385 | 26.51 |
| cpf | 1.300 | 6.40 |
| clean_cpf | 1.300 | 6.40 |
| clinic_cep | 1.368 | 6.73 |
| email | 779 | 3.83 |
| phone_number | 1.300 | 6.40 |
| tec_manager_cpf | 4.807 | 23.66 |
| clean_tec_manager_cpf | 4.807 | 23.66 |
| representative_first_name | 1.301 | 6.40 |
| representative_last_name | 14.627 | 72.00 |
| representative_cpf | 1.300 | 6.40 |
| representative_clean_cpf | 1.300 | 6.40 |
| representative_board_name | 14.625 | 71.99 |
| representative_board_registry_number | 14.625 | 71.99 |
| representative_board_emission_date_text | 14.625 | 71.99 |
| representative_email | 778 | 3.83 |
| representative_phone_number | 1.391 | 6.85 |
| focal_point_name | 1.517 | 7.47 |
| focal_point_email | 1.480 | 7.28 |
| focal_point_phone_number | 1.489 | 7.33 |
| bank_number | 14.475 | 71.25 |
| bank_agency | 14.475 | 71.25 |
| bank_account | 14.475 | 71.25 |
| bank_account_digit | 14.702 | 72.37 |
| bank_account_type | 14.475 | 71.25 |
| declared_address_street | 4.431 | 21.81 |
| declared_address_number | 4.644 | 22.86 |
| declared_address_complement | 5.820 | 28.65 |
| declared_address_district | 4.431 | 21.81 |
| declared_address_city | 4.431 | 21.81 |
| declared_address_state | 4.355 | 21.44 |

## Dominios (TEXT)

### CLINIC_ACCREDITATION_STATUS
| VALUE | CNT |
|---|---|
| Concluido | 12.428 |
| Incompleta | 4.351 |
| Reprovado | 2.441 |
| Concluido - faltam dados bancarios | 424 |
| Com pendencia (fase 1) | 233 |
| Com pendencia (fase 2) | 204 |
| Concluido - dados bancarios perdidos | 172 |
| Validacao externa rejeitada | 41 |
| Concluido - requer validacao bancaria manual | 11 |
| Em analise (fase 2) | 4 |
| Validacao externa pendente | 2 |
| Em analise (fase 1) | 2 |
| Aguardando envio | 1 |
| None | 1 |
| Em analise (fase 1)\\n | 1 |

### FRIENDLY_ACCREDITATION_STATUS
| VALUE | CNT |
|---|---|
| None | 14.406 |
| Credenciamento Concluido | 4.435 |
| Credenciamento Reprovado | 1.237 |
| Com pendencia (fase 1) | 233 |
| Em analise (fase 1) | 2 |
| Aguardando envio | 1 |
| Com pendencia (fase 2) | 1 |
| Em analise (fase 1)\\n | 1 |

### ACCREDITATION_ORIGIN
| VALUE | CNT |
|---|---|
| dash | 14.405 |
| bubble | 5.911 |

### FINANCE_ACCREDITATION_ORIGIN
| VALUE | CNT |
|---|---|
| bnpl | 18.687 |
| pos | 1.488 |
| event | 141 |

### ACCREDITATION_STEP
| VALUE | CNT |
|---|---|
| kyc_documents | 7.182 |
| None | 6.308 |
| personal_informations | 2.500 |
| liveness | 2.058 |
| clinic_informations | 785 |
| bank_details | 601 |
| contact_member | 415 |
| social_media | 116 |
| phone_number | 99 |
| procedures_amount | 73 |
| legal_person_check | 58 |
| address | 44 |
| legal_member | 36 |
| legal_member_address | 15 |
| monthly_billing | 11 |
| card_monthly_billing | 10 |
| technical_member | 5 |

### ACCREDITATION_PENDING_STEP
| VALUE | CNT |
|---|---|
| None | 9.849 |
| kyc_documents | 9.682 |
| personal_informations | 785 |

### CLINIC_ORIGIN
| VALUE | CNT |
|---|---|
| None | 20.201 |
| straumann | 59 |
| ciosp | 49 |
| Lead da Berith | 8 |
| giolaser | 2 |
| grupoconectah | 1 |
| brunakitamura | 1 |

### CLINIC_DOCUMENT_TYPE
| VALUE | CNT |
|---|---|
| CNPJ | 19.779 |
| CPF | 536 |
| None | 1 |

### REJECTION_REASON_GROUPED
| VALUE | CNT |
|---|---|
| None | 17.644 |
| Cadastro Invalido | 1.128 |
| CPFs com restricoes | 1.112 |
| CNPJ com restricoes | 207 |
| Outros | 171 |
| Comportamento suspeito | 32 |
| Processos Judiciais | 22 |

### REJECTION_REASON
| VALUE | CNT |
|---|---|
| None | 17.361 |
| Restricoes elevadas dos socios/rep legal | 1.082 |
| Dados cadastrais em branco ou invalidos | 597 |
| Clinica ja cadastrada | 422 |
| Restricao elevada da PJ | 207 |
| Outros | 171 |
| Nao e clinica odontologica | 95 |
| Empresa recentemente aberta | 78 |
| Teste | 77 |
| Clinica nao localizada (espaco fisico) | 31 |
| Restricao elevada do resp tecnico | 30 |
| no_reason_defined | 29 |
| Usuario banido | 24 |
| Registro Criminal | 24 |
| Socios em processos judiciais | 19 |
| Documentos Invalidos | 15 |
| rt_different_from_rl | 9 |
| cro_less_than_1_year | 8 |
| Suspeita de Fraude | 8 |
| Acoes Judiciais | 7 |
| Status da Receita Federal | 7 |
| Calamidade Publica | 5 |
| expired_documents | 4 |
| CNPJ/ Socios arrolados em processos judiciais | 3 |
| politically exposed partners | 3 |

## Dominios (BOOLEAN)
| column | true | false | null |
|---|---|---|---|
| is_accreditation_approved | 12.852 | 7.464 | 0 |
| is_accreditation_reproved | 2.724 | 17.592 | 0 |
| has_clinic_id | 18.102 | 2.214 | 0 |
| is_independent_clinic | 15.905 | 2.351 | 2.060 |
| is_chain_clinic | 2.351 | 15.905 | 2.060 |
| has_finance_enabled | 12.717 | 5.539 | 2.060 |
| has_management_enabled | 15.433 | 2.823 | 2.060 |
| has_real_estate | 443 | 2.984 | 16.889 |
| has_other_financial_partners | 1.743 | 1.684 | 16.889 |
| is_from_saas | 15.256 | 5.060 | 0 |
| verification_serasa_clinic | 567 | 3 | 19.746 |
| verification_qsa | 590 | 1 | 19.725 |
| verification_clinic_registration_data | 433 | 0 | 19.883 |
| verification_cnpj_public_consutation | 568 | 4 | 19.744 |
| verification_geolocation | 548 | 8 | 19.760 |
| verification_website | 520 | 5 | 19.791 |
| verification_partner_credit | 358 | 6 | 19.952 |
| verification_partner_identity | 448 | 2 | 19.866 |
| verification_partner_registration_data | 433 | 0 | 19.883 |
| verification_clinic_public_situation | 568 | 4 | 19.744 |
| verification_credit_result | 589 | 1 | 19.726 |
| has_opt_in | 5.269 | 96 | 14.951 |
| is_most_recent_accreditation | 18.441 | 1.461 | 414 |

## Semantica (negocio ↔ tecnico)
- **Grao**: 1 linha por credenciamento de clinica; na pratica, 94% das clinicas tem 1 credenciamento (p90=1), mas ha casos de 3+ (max=37). `is_most_recent_accreditation` indica o mais recente por clinica.
- **Origem do fluxo**: `accreditation_origin` (dash/bubble) e `finance_accreditation_origin` (bnpl/pos/event). `event` indica credenciamento feito em evento comercial.
- **Status**: `clinic_accreditation_status` e `friendly_accreditation_status` representam o estado do credenciamento (friendly e muito incompleto).
- **Etapas**: evidencias indicam `accreditation_step` como etapa corrente e `accreditation_pending_step` como pendencia anterior/faltante (ex.: `personal_informations` com `pending_step=kyc_documents`). Em muitos casos ambos estao em `kyc_documents`.
- **Documento da clinica**: `clinic_document_type` diferencia pessoa juridica (CNPJ) e fisica (CPF).
- **Status "zumbi"**: `Concluido - faltam dados bancarios` e `Concluido - dados bancarios perdidos` indicam aprovacao sem validacao bancaria (BNPL so habilita apos validar titularidade).
- **Operators**: `operators_list` e do tipo ARRAY, quase sempre nulo (99,48%), tamanho 0-6 quando preenchido. Nao foram inspecionados IDs (diretriz).

## Observacoes
- `clinic_origin` e quase todo nulo (99,41%). Quando preenchido, parece referenciar campanhas/eventos (ex.: `straumann`, `ciosp`).
- Campos `verification_*` tem cobertura muito baixa (>=97% nulo).
- Ha valores com quebra de linha em alguns dominios (ex.: `Em analise (fase 1)\\n`).

## Combinacoes mais frequentes (step x pending) por ano
- 2022: predomina `None/None`.
- 2023: `None/None` e `kyc_documents/kyc_documents` passam a liderar; `personal_informations/kyc_documents` e `clinic_informations/personal_informations` surgem.
- 2024: `kyc_documents/kyc_documents` domina; `personal_informations/kyc_documents` e `clinic_informations/personal_informations` continuam relevantes.
- 2025: grande salto de `liveness/None` e aumento de `bank_details/None` e `contact_member/None` (mudanca de fluxo).
- 2026: `liveness/None` e `bank_details/None` seguem dominantes (janela parcial).

## Combinacoes mais frequentes (step x pending) por mes
- 2022: praticamente so `None/None` em todos os meses.
- 2023 H1: `None/None` domina; a partir de 2023-07, `kyc_documents/kyc_documents` e `personal_informations/kyc_documents` passam a liderar.
- 2024: padrao consistente de `kyc_documents/kyc_documents` como #1, `personal_informations/kyc_documents` #2 e `clinic_informations/personal_informations` #3.
- 2025 Q1: ainda domina `kyc_documents/kyc_documents`.
- 2025 Q2: entra `liveness/None` e passa a disputar o topo.
- 2025 Q3-Q4: `liveness/None` vira #1; `bank_details/None` e `contact_member/None` ganham peso.

## Quebras de funil (proxy por etapa)
- `kyc_documents` (7.179) e `None` (6.308) sao os maiores volumes.
- `personal_informations` (2.500) e `liveness` (2.061) indicam gargalos relevantes.
- `clinic_informations` (785) e `bank_details` (605) aparecem como etapas seguintes com queda acentuada.

## Relacao com `SOURCE_FINANCE_ACCREDITATIONS` (unificacao)
- `finance_accreditation_origin` em `CLINIC_ACCREDITATIONS` indica o canal do credenciamento financeiro (bnpl/pos/event), mas **nao** carrega todos os campos financeiros.
- A presenca de `pos`/`event` no `finance_accreditation_origin` so aparece a partir de **2025-06**, sugerindo a fase do fluxo unico.
- Match temporal (janela +-30 dias, pos 2023-06):
  - `CLINIC_ACCREDITATIONS` -> `SOURCE_FINANCE_ACCREDITATIONS`: **14.455/15.898** (90,9%) tem pareamento por `clinic_id` e data.
  - `SOURCE_FINANCE_ACCREDITATIONS` -> `CLINIC_ACCREDITATIONS`: **14.448/15.232** (94,8%) tem pareamento por `clinic_id` e data.
- Interpretacao: ha forte sobreposicao entre os fluxos, mas **nao e uma unificacao perfeita**; existem registros financeiros sem contraparte clinica (e vice-versa) na janela considerada.

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2022-03-01 | 85 |
| 2022-04-01 | 199 |
| 2022-05-01 | 402 |
| 2022-06-01 | 814 |
| 2022-07-01 | 432 |
| 2022-08-01 | 255 |
| 2022-09-01 | 471 |
| 2022-10-01 | 239 |
| 2022-11-01 | 164 |
| 2022-12-01 | 114 |
| 2023-01-01 | 171 |
| 2023-02-01 | 165 |
| 2023-03-01 | 167 |
| 2023-04-01 | 258 |
| 2023-05-01 | 330 |
| 2023-06-01 | 310 |
| 2023-07-01 | 381 |
| 2023-08-01 | 526 |
| 2023-09-01 | 542 |
| 2023-10-01 | 595 |
| 2023-11-01 | 575 |
| 2023-12-01 | 301 |
| 2024-01-01 | 485 |
| 2024-02-01 | 452 |
| 2024-03-01 | 482 |
| 2024-04-01 | 554 |
| 2024-05-01 | 513 |
| 2024-06-01 | 449 |
| 2024-07-01 | 467 |
| 2024-08-01 | 496 |
| 2024-09-01 | 469 |
| 2024-10-01 | 428 |
| 2024-11-01 | 468 |
| 2024-12-01 | 254 |
| 2025-01-01 | 560 |
| 2025-02-01 | 653 |
| 2025-03-01 | 603 |
| 2025-04-01 | 543 |
| 2025-05-01 | 544 |
| 2025-06-01 | 422 |
| 2025-07-01 | 487 |
| 2025-08-01 | 650 |
| 2025-09-01 | 834 |
| 2025-10-01 | 549 |
| 2025-11-01 | 752 |
| 2025-12-01 | 376 |
| 2026-01-01 | 330 |
