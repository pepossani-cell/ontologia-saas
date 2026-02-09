# PATIENTS

Fonte: `capim_data.DASH_PRODUCTION.patients`
Query canônica: `queries/origin/source_dash_patients.sql`

## O que é
Cadastro de pacientes por clínica. Cada linha representa um paciente no contexto de uma clínica (`clinic_id`).

## Semântica (negócio ↔ técnico)
- **Grão**: 1 linha por `patient_id` (na prática, ID é único na tabela inteira; ver “Visão geral”).
- **Relacionamentos**:
  - 1 paciente pode ter múltiplos `TIME_SLOTS` e `PROCEDURES` (via `patient_id`).
- **Campos opcionais**:
  - `birthdate` e `gender` **não são obrigatórios** → nulos esperados.
- **LGPD / PII (crítico)**:
  - Campos de contato/identificação (`cpf`, `email`, `phone` etc.) podem estar **mascarados** na fonte canônica.
  - **Definição operacional (por enquanto)**: vamos considerar “preenchido” como **diferente de vazio** (`TRIM(campo) <> ''`), mesmo que mascarado.

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---:|---:|
| ID | NUMBER | NO | 1 |
| NAME | TEXT | YES | 2 |
| EMAIL | TEXT | YES | 3 |
| PHONE | TEXT | YES | 4 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 5 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 6 |
| BIRTHDATE | DATE | YES | 7 |
| CPF | TEXT | YES | 8 |
| IDENTITY_DOCUMENT | TEXT | YES | 9 |
| GENDER | TEXT | YES | 10 |
| MARITAL_STATUS | TEXT | YES | 11 |
| HEALTH_PLAN | TEXT | YES | 12 |
| HEALTH_PLAN_NUMBER | TEXT | YES | 13 |
| ADDRESS1 | TEXT | YES | 14 |
| ADDRESS2 | TEXT | YES | 15 |
| ZIPCODE | TEXT | YES | 16 |
| ADDRESS_NUMBER | TEXT | YES | 17 |
| STATE | TEXT | YES | 18 |
| CITY | TEXT | YES | 19 |
| DISTRICT | TEXT | YES | 20 |
| IDENTITY_DOCUMENT_EMISSOR | TEXT | YES | 21 |
| CLINIC_ID | NUMBER | YES | 22 |
| CONTACT_NAME | TEXT | YES | 23 |
| CONTACT_PHONE | TEXT | YES | 24 |
| CONTACT_RELATIONSHIP | TEXT | YES | 25 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 26 |
| SOURCE | TEXT | YES | 31 |
| CONTACT_CPF | TEXT | YES | 32 |
| MEDICAL_RECORD_ID | TEXT | YES | 33 |
| LOCAL_PHONE | TEXT | YES | 34 |
| EXTERNAL_SIGNER_ID | TEXT | YES | 35 |
| NOTIFICATIONS_PHONE | TEXT | YES | 36 |
| OCCUPATION | TEXT | YES | 37 |
| CREATION_SOURCE | TEXT | YES | 38 |
| APPROVED_PRELIMINARY_SIMULATION_AMOUNT | NUMBER | YES | 39 |

## Visão geral (perfil rápido)
- linhas: **6.945.318** (ids distintos = **6.945.318**)
- clínicas distintas: **19.632**
- janela `created_at`: **2022-07-28** → **2026-01-21**
- janela `updated_at`: **2022-08-12** → **2026-01-21**
- descartados (`discarded_at`): **342.576** (**4,93%**)

## Preenchimento (definição operacional: `TRIM(campo) <> ''`)
Reprodução (SQL): `queries/audit/patients_masked_fields_fill_rate.sql`

> Nota: estes percentuais medem “campo preenchido (não-vazio)” na tabela — **mesmo que mascarado**.

| Campo | Preenchidos | Share preenchidos |
|---|---:|---:|
| `cpf` | 3.066.560 | 44,15% |
| `cpf` (placeholder `*****`) | 3.066.560 | 44,15% |
| `cpf` (vazio) | 3.878.758 | 55,85% |
| `contact_cpf` | 148.894 | 2,14% |
| `email` | 5.893.727 | 84,86% |
| `phone` | 6.778.329 | 97,60% |
| `local_phone` | 621.998 | 8,96% |
| `notifications_phone` | 1.364.481 | 19,65% |
| `contact_phone` | 5.871.304 | 84,54% |
| `identity_document` | 6.030.659 | 86,83% |
| `external_signer_id` | 73.868 | 1,06% |

## Visao geral
- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
