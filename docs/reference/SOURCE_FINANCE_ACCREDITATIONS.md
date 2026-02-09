# SOURCE_FINANCE_ACCREDITATIONS

Fonte: `capim_data.SOURCE_STAGING.SOURCE_FINANCE_ACCREDITATIONS`  
Query canonica: `queries/origin/source_staging_source_finance_accreditations.sql`

## Schema
| COLUMN_NAME | DATA_TYPE |
|---|---|
| FINANCE_ACCREDITATION_ID | NUMBER |
| CLINIC_ID | NUMBER |
| IDENTITY_VERIFICATION_ID | NUMBER |
| FINANCE_ACCREDITATION_CREATED_AT | TIMESTAMP_NTZ |
| FINANCE_ACCREDITATION_UPDATED_AT | TIMESTAMP_NTZ |
| SCR_CONSULTING_APPROVED_AT | TIMESTAMP_NTZ |
| TECHNICAL_MEMBER_REGISTER_CREATED_AT | TIMESTAMP_NTZ |
| TERMS_OF_USE_ACCEPTED_AT | TIMESTAMP_NTZ |
| IDENTITY_VERIFICATION_CREATED_AT | TIMESTAMP_NTZ |
| IDENTITY_VERIFICATION_UPDATED_AT | TIMESTAMP_NTZ |
| IDENTITY_VERIFICATION_EXPIRES_AT | TIMESTAMP_NTZ |
| FINANCE_ACCREDITATION_ORIGIN | TEXT |
| STATE | TEXT |
| OBSERVATIONS | TEXT |
| STEP | TEXT |
| CAPIM_SCORE | TEXT |
| REJECTION_REASON | TEXT |
| FINANCE_PRODUCTS | TEXT |
| IS_POS_ACCREDITATION | BOOLEAN |
| IS_BNPL_ACCREDITATION | BOOLEAN |
| IS_SINGLE_FLOW | BOOLEAN |
| IS_ACCREDITATION_SENT | BOOLEAN |
| MONTHLY_BILLING | TEXT |
| POS_ACCREDITATION_STATE | TEXT |
| POS_SCORE | TEXT |
| POS_PLD_SCORE | NUMBER |
| POS_REJECTION_REASON | TEXT |
| DECLARED_AVERAGE_PROCEDURE_AMOUNT | FLOAT |
| CARD_MONTHLY_BILLING | TEXT |
| IDENTITY_VERIFICATION_WORKFLOW_ID | TEXT |
| IDENTITY_VERIFICATION_EXTERNAL_ID | TEXT |
| IDENTITY_VERIFICATION_STATUS | TEXT |
| IDENTITY_VERIFICATION_SCORE | TEXT |
| IDENTITY_VERIFICATION_ADDITIONAL_SCORE_INFO | TEXT |
| IDENTITY_VERIFICATION_URL | TEXT |
| LEGAL_MEMBER_CPF | TEXT |
| CLEAN_LEGAL_MEMBER_CPF | TEXT |
| LEGAL_MEMBER_EMAIL | TEXT |
| LEGAL_MEMBER_PHONE | TEXT |
| TECHNICAL_MEMBER_NAME | TEXT |
| TECHNICAL_MEMBER_CPF | TEXT |
| CLEAN_TECHNICAL_MEMBER_CPF | TEXT |
| TECHNICAL_MEMBER_REGISTER_TYPE | TEXT |
| TECHNICAL_MEMBER_REGISTER_TYPE_DESCRIPTION | TEXT |
| TECHNICAL_MEMBER_REGISTER_NUMBER | TEXT |
| RESTRICTION_CNPJ_VALUE | NUMBER |
| RESTRICTION_TEC_VALUE | NUMBER |
| RESTRICTION_PARTNER_VALUE | NUMBER |
| LEGAL_MEMBER_NAME | TEXT |
| CONTACT_MEMBER_NAME | TEXT |
| CONTACT_MEMBER_EMAIL | TEXT |
| CONTACT_MEMBER_PHONE | TEXT |
| LEGAL_MEMBER_RESTRICTIONS | TEXT |
| ACCOUNT_INFORMATION | TEXT |

## Visao geral
- linhas: **15.230** (ids distintos = **15.230**)
- clinics distintos: **14.110**
- janela `finance_accreditation_created_at`: **2023-06-19** → **2026-01-22**
- janela `finance_accreditation_updated_at`: **2023-06-26** → **2026-01-22**
- status de populacao (heuristica, base `finance_accreditation_updated_at`): **ativa** (max=2026-01-22)

## Contexto (negocio)
- Fluxo de KYC de clinicas/dentistas interessados em produtos financeiros (BNPL e POS).
- Com o POS, o credenciamento passou a ser unico: um fluxo valida dados para ambos os produtos.
- Origem do fluxo importa: `finance_accreditation_origin` indica se o credenciamento iniciou via BNPL, POS ou evento comercial.
- Aprovacao pode ocorrer para apenas um produto financeiro apos o fluxo unico.

## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| finance_accreditation_id | 0 | 0.00 |
| clinic_id | 0 | 0.00 |
| identity_verification_id | 12.152 | 79.79 |
| finance_accreditation_created_at | 0 | 0.00 |
| finance_accreditation_updated_at | 0 | 0.00 |
| scr_consulting_approved_at | 15.230 | 100.00 |
| technical_member_register_created_at | 5.123 | 33.64 |
| terms_of_use_accepted_at | 4.664 | 30.62 |
| identity_verification_created_at | 12.152 | 79.79 |
| identity_verification_updated_at | 12.152 | 79.79 |
| identity_verification_expires_at | 12.164 | 79.87 |
| finance_accreditation_origin | 0 | 0.00 |
| state | 0 | 0.00 |
| observations | 4.451 | 29.23 |
| step | 517 | 3.39 |
| capim_score | 4.451 | 29.23 |
| rejection_reason | 13.491 | 88.58 |
| finance_products | 78 | 0.51 |
| is_pos_accreditation | 78 | 0.51 |
| is_bnpl_accreditation | 78 | 0.51 |
| is_single_flow | 78 | 0.51 |
| is_accreditation_sent | 517 | 3.39 |
| monthly_billing | 741 | 4.87 |
| pos_accreditation_state | 78 | 0.51 |
| pos_score | 12.269 | 80.56 |
| pos_pld_score | 12.506 | 82.11 |
| pos_rejection_reason | 14.606 | 95.90 |
| declared_average_procedure_amount | 10.993 | 72.18 |
| card_monthly_billing | 10.866 | 71.35 |
| identity_verification_workflow_id | 12.152 | 79.79 |
| identity_verification_external_id | 12.164 | 79.87 |
| identity_verification_status | 12.152 | 79.79 |
| identity_verification_score | 12.453 | 81.77 |
| identity_verification_additional_score_info | 13.391 | 87.93 |
| identity_verification_url | 12.164 | 79.87 |
| legal_member_cpf | 1.531 | 10.05 |
| clean_legal_member_cpf | 1.531 | 10.05 |
| legal_member_email | 860 | 5.65 |
| legal_member_phone | 1.531 | 10.05 |
| technical_member_name | 1.619 | 10.63 |
| technical_member_cpf | 1.620 | 10.64 |
| clean_technical_member_cpf | 1.620 | 10.64 |
| technical_member_register_type | 6.938 | 45.55 |
| technical_member_register_type_description | 6.938 | 45.55 |
| technical_member_register_number | 2.722 | 17.87 |
| restriction_cnpj_value | 15.054 | 98.84 |
| restriction_tec_value | 15.093 | 99.10 |
| restriction_partner_value | 14.019 | 92.05 |
| legal_member_name | 1.530 | 10.05 |
| contact_member_name | 1.586 | 10.41 |
| contact_member_email | 1.586 | 10.41 |
| contact_member_phone | 1.592 | 10.45 |
| legal_member_restrictions | 4.451 | 29.23 |
| account_information | 12.025 | 78.96 |

## Dominios (TEXT)

### STATE
| VALUE | CNT |
|---|---|
| finished | 8.000 |
| incomplete | 4.459 |
| rejected | 1.550 |
| bank_account_incomplete | 426 |
| analysis | 285 |
| inconsistent | 279 |
| lost | 172 |
| external_validation_rejected | 43 |
| bank_account_manual_validation | 12 |
| external_validation_pending | 4 |

### FINANCE_ACCREDITATION_ORIGIN
| VALUE | CNT |
|---|---|
| bnpl | 12.902 |
| pos | 2.187 |
| event | 141 |

### STEP
| VALUE | CNT |
|---|---|
| kyc_documents | 7.280 |
| personal_informations | 2.549 |
| liveness | 2.316 |
| clinic_informations | 808 |
| bank_details | 670 |
| None | 517 |
| contact_member | 495 |
| phone_number | 174 |
| social_media | 128 |
| procedures_amount | 90 |
| legal_person_check | 62 |
| address | 49 |
| legal_member | 41 |
| legal_member_address | 17 |
| monthly_billing | 16 |
| card_monthly_billing | 13 |
| technical_member | 5 |

### POS_ACCREDITATION_STATE
| VALUE | CNT |
|---|---|
| incomplete | 12.078 |
| approved | 2.453 |
| rejected | 530 |
| None | 78 |
| bank_account_incomplete | 69 |
| external_validation_rejected | 13 |
| bank_account_manual_validation | 4 |
| lost | 2 |
| external_validation_pending | 2 |
| "" | 1 |

### IDENTITY_VERIFICATION_STATUS
| VALUE | CNT |
|---|---|
| None | 12.152 |
| completed | 2.777 |
| pending | 301 |

### FINANCE_PRODUCTS
| VALUE | CNT |
|---|---|
| ["BNPL"] | 10.119 |
| ["BNPL", "POS"] | 4.351 |
| ["POS"] | 673 |
| None | 78 |
| ["POS", "BNPL"] | 9 |

### REJECTION_REASON
| VALUE | CNT |
|---|---|
| None | 13.491 |
| high_partner_restrictions | 671 |
| invalid_registration_data | 360 |
| cnpj_high_restriction | 120 |
| other | 116 |
| is_not_odontological_company | 95 |
| newly_opened_company | 71 |
| already_registered_clinic | 60 |
| no_reason_defined | 34 |
| high_responsible_technician_restrictions | 30 |
| test | 25 |
| banned_users_documents | 24 |
| criminal_record | 24 |
| clinic_not_located | 24 |
| partners_enrolled_in_lawsuits | 19 |
| invalid_documents | 15 |
| rt_different_from_rl | 9 |
| irs_status | 8 |
| cro_less_than_1_year | 8 |
| suspicion_of_fraud | 8 |
| judicial_actions | 7 |
| expired_documents | 4 |
| public_calamity | 4 |
| politically exposed partners | 3 |

### POS_REJECTION_REASON
| VALUE | CNT |
|---|---|
| None | 14.606 |
| newly_opened_company | 228 |
| is_not_odontological_company | 84 |
| other | 70 |
| high_partner_restrictions | 61 |
| already_registered_clinic | 25 |
| secondary_cnae_dentistry | 22 |
| cro_less_than_1_year | 17 |
| cnpj_high_restriction | 17 |
| rt_different_from_rl | 10 |
| politically exposed partners | 10 |
| expired_documents | 10 |
| clinic_not_located | 10 |
| invalid_documents | 9 |
| judicial_actions | 8 |
| irs_status | 8 |
| partners_enrolled_in_lawsuits | 7 |
| banned_users_documents | 6 |
| test | 6 |
| invalid_registration_data | 6 |
| criminal_record | 3 |
| suspicion_of_fraud | 3 |
| no_reason_defined | 2 |
| high_responsible_technician_restrictions | 2 |

## Dominios (BOOLEAN)
| column | true | false | null |
|---|---|---|---|
| is_pos_accreditation | 5.033 | 10.119 | 78 |
| is_bnpl_accreditation | 14.479 | 673 | 78 |
| is_single_flow | 4.360 | 10.792 | 78 |
| is_accreditation_sent | 14.713 | 0 | 517 |

## Semantica (negocio ↔ tecnico)
- **Grao**: 1 linha por credenciamento financeiro; `clinic_id` pode ter multiplos.
- **Produtos**: `finance_products` indica escopo do credenciamento (BNPL/POS). Quando ha `["BNPL","POS"]`, e o fluxo unico. Se a clinica ja era BNPL, a combinacao pode indicar interesse POS. `is_pos_accreditation` e `is_bnpl_accreditation` funcionam como flags por produto.
- **Status**: evidencia sugere `state` como status global (mais proximo de BNPL) e `pos_accreditation_state` como status do POS. Ha muitos casos com `state=finished` e `pos_accreditation_state=incomplete` (BNPL aprovado, POS pendente).
- **Etapas**: `step` representa o passo corrente do fluxo (muito similar ao de `CLINIC_ACCREDITATIONS`).
- **Identidade/KYC**: campos `identity_verification_*` indicam etapas e resultados de verificacao de identidade.
- **Single flow**: `is_single_flow` indica credenciamento focado em um produto (BNPL ou POS), nao o fluxo unico BNPL+POS.

## Observacoes
- `scr_consulting_approved_at` esta 100% nulo (campo possivelmente descontinuado).
- `restriction_*` tem cobertura muito baixa (>=92% nulo).
- `identity_verification_*` e `pos_score` sao majoritariamente nulos (fluxos parciais ou dados legados).
- Em `finance_products` ha duas ordens para o array (`["BNPL", "POS"]` e `["POS", "BNPL"]`).
- Scores observados: `capim_score` 0-10, `pos_score` 0-9, `pos_pld_score` 1-4.

## Combinacoes mais frequentes ao longo do tempo

### Finance products (por ano)
- 2023-2024: domina `["BNPL"]` (fluxo antigo).
- 2025: `["BNPL","POS"]` passa a dominar; `["POS"]` aparece com volume relevante.
- 2026: `["BNPL","POS"]` segue dominante (janela parcial).

### State x POS state (por ano)
- 2023-2024: `state=finished` com `pos_accreditation_state=incomplete` e `state=incomplete` com `pos_accreditation_state=incomplete` dominam.
- 2025: cresce `state=finished` com `pos_accreditation_state=approved`; ainda ha volume de `finished/incomplete` (BNPL concluido com POS pendente).

## Quebras de funil (proxy por etapa)
- `kyc_documents` (7.282) e `personal_informations` (2.549) concentram grande parte dos casos.
- `liveness` (2.317) cresce como etapa relevante no fluxo.
- `clinic_informations` (808) e `bank_details` (669) aparecem como passos posteriores com queda forte de volume.

## Relacao com `CLINIC_ACCREDITATIONS`
- `CLINIC_ACCREDITATIONS` registra sinais do fluxo financeiro (`finance_accreditation_origin`), mas nao substitui esta fonte.
- Match temporal (janela +-30 dias, pos 2023-06):
  - `SOURCE_FINANCE_ACCREDITATIONS` -> `CLINIC_ACCREDITATIONS`: **14.448/15.232** (94,8%) tem pareamento por `clinic_id` e data.
  - `CLINIC_ACCREDITATIONS` -> `SOURCE_FINANCE_ACCREDITATIONS`: **14.455/15.898** (90,9%) tem pareamento por `clinic_id` e data.
- Ha sobreposicao alta, mas nao total: existem credenciamentos financeiros sem registro clinico proximo (e vice-versa).

## Drift temporal (todos os meses)
| MONTH | CNT |
|---|---|
| 2023-06-01 | 75 |
| 2023-07-01 | 300 |
| 2023-08-01 | 426 |
| 2023-09-01 | 471 |
| 2023-10-01 | 482 |
| 2023-11-01 | 472 |
| 2023-12-01 | 242 |
| 2024-01-01 | 422 |
| 2024-02-01 | 417 |
| 2024-03-01 | 436 |
| 2024-04-01 | 510 |
| 2024-05-01 | 462 |
| 2024-06-01 | 421 |
| 2024-07-01 | 430 |
| 2024-08-01 | 465 |
| 2024-09-01 | 451 |
| 2024-10-01 | 401 |
| 2024-11-01 | 449 |
| 2024-12-01 | 238 |
| 2025-01-01 | 533 |
| 2025-02-01 | 617 |
| 2025-03-01 | 578 |
| 2025-04-01 | 509 |
| 2025-05-01 | 611 |
| 2025-06-01 | 476 |
| 2025-07-01 | 516 |
| 2025-08-01 | 757 |
| 2025-09-01 | 841 |
| 2025-10-01 | 612 |
| 2025-11-01 | 808 |
| 2025-12-01 | 421 |
| 2026-01-01 | 381 |
