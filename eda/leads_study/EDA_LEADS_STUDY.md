## EDA — Leads (captação → agenda → tratamento → negociação)

### Objetivo
Estudar o comportamento temporal de **leads** no SaaS da Capim, com metodologia **Snowflake-first** e guardrails de **migração/importação**.

Este estudo responde:
- **Quantos leads** temos por mês?
- Qual o **mix de origem** (ex.: paciente criado via agenda vs fora da agenda)?
- Qual a **conversão** em janelas de 30/60/90 dias para:
  - 1º `procedure` (tratamento)
  - 1º `budget` criado (negociação)
  - 1º `budget finished` (fechamento) *(proxy v1; ver abaixo)*

### Fontes canônicas (Snowflake)
- `CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS` (agenda; `event_kind='appointment'`)
- `CAPIM_DATA.DASH_PRODUCTION.PATIENTS` (captação; `creation_source`)
- `CAPIM_DATA.DASH_PRODUCTION.PROCEDURES` (tratamento)
- `CAPIM_DATA.DASH_PRODUCTION.BUDGETS` (negociação/fechamento)

### Guardrails mandatórios
- **Importado vs natural (TIME_SLOTS)**:
  - Canônico: spikes por `clinic_id × created_day` via mediana + MAD (robust_z).
  - A EDA marca `is_imported` e define lead apenas em dados **naturais**.
- **Filtrar distorção de agenda**:
  - Usar `event_kind='appointment'` (excluir `birthday`, `blocked`).
- **Fuso horário**:
  - Normalização analítica com `DATEADD('hour', -3, ...)` (proxy de `America/Sao_Paulo`).

### Definições operacionais
- **Lead (v1)**: 1º `time_slot` **appointment natural** (não importado) por `(clinic_id, patient_id)`.
  - Timestamp principal: `time_slot.created_at` (momento do agendamento).
  - Timestamp alternativo: `time_slot.start_date` (momento da consulta) — a explorar.
- **Budget finished (proxy v1)**: `BUDGETS` não possui `finished_at`; usamos `updated_at` quando `status='finished'`.

### Como reproduzir
Tudo está centralizado no `eda/leads_study/scratchpad.sql`:
- `BEGIN_EDA_LEADS_STUDY_V1` / `END_EDA_LEADS_STUDY_V1`
- `BEGIN_EDA_LEADS_STUDY_V2_PATIENT_CREATED_TO_APPOINTMENT` / `END_EDA_LEADS_STUDY_V2_PATIENT_CREATED_TO_APPOINTMENT`
- `BEGIN_EDA_LEADS_STUDY_V2_BREAKDOWN_BY_CREATION_CHANNEL` / `END_EDA_LEADS_STUDY_V2_BREAKDOWN_BY_CREATION_CHANNEL`
- `BEGIN_EDA_LEADS_STUDY_V3_ORGANIC_ONLY_PATIENTS_TO_APPOINTMENT` / `END_EDA_LEADS_STUDY_V3_ORGANIC_ONLY_PATIENTS_TO_APPOINTMENT`

Detalhes das queries e parâmetros: `LEADS_STUDY_QUERIES.md`.

### Gráficos (reprodutíveis)
Gerar/atualizar as figuras:
- `python eda/leads_study/plot_leads_study_findings.py`

Figuras geradas em `eda/leads_study/plots/`.

### O que já vimos (primeiros resultados)
Rodando `LEADS_STUDY_V1`:
- Série mensal de **2023-01 → 2026-01**.
- Em 2025, ordem de grandeza: **~67k a ~95k leads/mês** e **~2,2k a ~3,0k clínicas/mês**.
- Mix “paciente criado via agenda” cresce e fica majoritário (ex.: ~51% em 2025-02 → ~61% em 2025-10).
- Conversões (média ponderada por leads; meses de 2025 com janela completa de 90d):
  - `procedure`: **~26,8% (30d)** → **~29,6% (90d)**
  - `budget criado`: **~9,2% (30d)** → **~10,4% (90d)**
  - `budget finished`: **~4,35% (30d)** → **~5,31% (90d)**

> Atenção: meses muito recentes sofrem **right-censoring** (não há 90 dias completos de acompanhamento).

#### v2 — “paciente criado” → 1º appointment natural (7/14/30d)
Leitura: mede “captação pura” (inclusive cadastros que **não** viram agenda).

Média ponderada (2025):
- **~20,9%** convertem em **7d**
- **~21,6%** convertem em **14d**
- **~22,6%** convertem em **30d**

#### v2b — a chave é o `patient_creation_channel`
Em 2025, a conversão em 30d muda radicalmente por canal:
- **`agenda`**: ~**92,9%** (esperado: paciente nasce “junto” do agendamento)
- **`patients_module`**: ~**37,1%** (cadastro manual fora da agenda; parte vira consulta)
- **`import`**: ~**3,4%** (csv/migração; não representa captação orgânica)

Implicação metodológica: para métricas de “leads orgânicos”, **excluir `import`**
e reportar `agenda` vs `patients_module` separadamente.

#### v3 — orgânico-only (excluir import/migração)
Além de excluir `patient_creation_channel='import'`, o v3 tenta remover “nascidos de migração” com dois guardrails adicionais:
- **spikes de criação de pacientes por clínica/dia** (importação em massa)
- **janela de migração** por clínica via `MIGRATION_SOLICITATIONS` e `MIGRATION_SOLICITATION_FILES` (±14 dias do evento)

Resultados 2025 (ponderado por volume orgânico):
- **orgânico total**: ~**935k** pacientes (não importados/migração), com **~69,3%** convertendo em appointment natural em **30d**
- por canal (orgânico):
  - `agenda`: **~93,2%** em 30d (esperado)
  - `patients_module`: **~38,4%** em 30d

---

## Figuras

### v1 — Lead por appointment natural (volume e conversões)
![Leads v1](plots/01__leads_v1_monthly.png)

### v2 — Paciente criado → appointment natural (7/14/30d)
![Captação v2](plots/02__patients_to_appointment_v2.png)

### v2b — Por canal de criação do paciente (agenda vs patients_module vs import)
![Captação v2b](plots/03__patients_to_appointment_by_channel_v2b.png)

### v3 — Orgânico-only (remove import/migração) e impacto no denominador
![Captação v3](plots/04__organic_only_v3.png)