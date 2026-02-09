# PRESCRIPTIONS

Fonte: `capim_data.DASH_PRODUCTION.prescriptions`
Query canonica: `queries/origin/dash_production_prescriptions.sql`

## O que e
Prescricoes medicas emitidas no SaaS para pacientes.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `prescription_id`.
- **Chave primaria**: `prescription_id` (origem: `prescriptions.id`).
- **Relacionamentos**:
  - `clinic_id`
  - `patient_id`
  - `user_id` (autor)
- **Timestamps**:
  - `created_at`, `updated_at`
- **Exclusao logica**: inferir por `discarded_at` (mantem historico).
- **Data clinica**: `prescription_date` e a data da prescricao (mais adequada que `created_at` para analises clinicas).
- **Evidencia**: `prescription_date` = `created_at::DATE` em **98,06%** das linhas; ha pequena parcela divergente (possivel data de validade).

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| CLINIC_ID | NUMBER | YES | 2 |
| USER_ID | NUMBER | YES | 3 |
| PATIENT_ID | NUMBER | YES | 4 |
| PRESCRIPTION_DATE | DATE | YES | 5 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 6 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 7 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 8 |

## Visao geral
- linhas: **124.808** (ids distintos = **124.808**)
- clinicas distintas: **4.893**
- janela `created_at`: **2023-09-12** -> **2026-01-21**
- janela `updated_at`: **2023-09-12** -> **2026-01-21**
- descartados (`discarded_at`): **7.837** (**6,28%**)

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| clinic_id | 0 | 0,00 |
| patient_id | 0 | 0,00 |
| user_id | 0 | 0,00 |
| prescription_date | 0 | 0,00 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |
| discarded_at | 116.971 | 93,72 |
