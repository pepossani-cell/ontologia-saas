## Leads study — Queries (Snowflake-first)

### Objetivo
Centralizar as **queries canônicas** do estudo de leads (v1/v2/v2b/v3) e deixar claro:
- **O que cada query mede**
- **Parâmetros-chave**
- **Guardrails** (importação/migração)

> Fonte única (esta EDA): `eda/leads_study/scratchpad.sql` (EDA centralizada; sem SQLs temporários).

---

## v1 — Lead = 1º appointment natural → conversão para procedure/budget

### Bloco
- `BEGIN_EDA_LEADS_STUDY_V1` / `END_EDA_LEADS_STUDY_V1`

### Definição operacional
- **Lead (v1)**: 1º `TIME_SLOTS` com `event_kind='appointment'` **não importado** (spike-based) por `(clinic_id, patient_id)`.

### Guardrail de importação (agenda)
- Marca `is_imported` via spikes por `clinic_id × created_day` (mediana + MAD; `cnt >= 50` e `robust_z >= 10` ou `ratio_to_baseline >= 20`).

### Parâmetros (no topo do bloco)
- `start_date`: início da série
- `conv_days_30/60/90`: janelas de conversão a partir de `lead_created_at`

### Saída
- **1 resultset** com `section`:
  - `section='monthly'`: volume e conversões (%)
  - `section='sample'`: amostra de leads recentes (debug)

### Observação importante
- `BUDGETS` não possui `finished_at`; usamos **proxy v1**:
  - `budget_finished_at = updated_at` quando `status='finished'`.

---

## v2 — Paciente criado → 1º appointment natural (7/14/30d)

### Bloco
- `BEGIN_EDA_LEADS_STUDY_V2_PATIENT_CREATED_TO_APPOINTMENT` / `END_EDA_LEADS_STUDY_V2_PATIENT_CREATED_TO_APPOINTMENT`

### O que mede
Captação “pura”: pacientes criados na clínica e a conversão para 1º appointment natural em 7/14/30 dias.

### Guardrail de importação (agenda)
Mesmo spike-based da v1, aplicado ao `TIME_SLOTS` para filtrar `is_imported=FALSE`.

---

## v2b — v2 com breakdown por `patient_creation_channel`

### Bloco
- `BEGIN_EDA_LEADS_STUDY_V2_BREAKDOWN_BY_CREATION_CHANNEL` / `END_EDA_LEADS_STUDY_V2_BREAKDOWN_BY_CREATION_CHANNEL`

### Por que existe
Para não “misturar bananas com laranjas”:
- `agenda`: paciente nasce quase sempre junto do agendamento → conversão ~100%
- `patients_module`: cadastro manual fora da agenda → conversão intermediária
- `import`: `csv_upload` → não representa captação orgânica

---

## v3 — Orgânico-only (excluir import/migração)

### Bloco
- `BEGIN_EDA_LEADS_STUDY_V3_ORGANIC_ONLY_PATIENTS_TO_APPOINTMENT` / `END_EDA_LEADS_STUDY_V3_ORGANIC_ONLY_PATIENTS_TO_APPOINTMENT`

### O que muda vs v2
Além de filtrar appointment “natural” na agenda, filtra **pacientes não-orgânicos** na captação com 3 sinais:
1. **Canal**: `patient_creation_channel='import'` (proxy de `creation_source='csv_upload'`)
2. **Spike de criação de pacientes** por `clinic_id × created_day`
   - corte v1: `cnt >= 200` (conservador; pacientes têm volume maior)
3. **Janela de migração** (por clínica) via:
   - `CAPIM_DATA.DASH_PRODUCTION.MIGRATION_SOLICITATIONS`
   - `CAPIM_DATA.DASH_PRODUCTION.MIGRATION_SOLICITATION_FILES`
   - Marca dias dentro de ±`migration_window_days` (default **14**)

### Saída
Por `month × patient_creation_channel`:
- `patients_created`
- `patients_created_organic`
- `pct_non_organic_filtered_out`
- `pct_org_patient_to_appt_7d/14d/30d` (denominador: orgânico)

---

## Como rodar
- **Snowflake Worksheet**: copiar e executar o bloco desejado do `eda/leads_study/scratchpad.sql`.
- **Local (apenas para plots)**: `eda/leads_study/plot_leads_study_findings.py`.

