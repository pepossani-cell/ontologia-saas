# TIME_SLOTS

Fonte: `capim_data.DASH_PRODUCTION.time_slots`
Query canônica: `queries/origin/source_dash_time_slots.sql`

## O que é
Entidade de agenda (slot/evento). Cada linha representa um *time slot* associado a uma clínica, com janela de tempo (`start_date` → `end_date`), estado (`status`) e tipo de evento (`event_kind`).

> Observação: o mirror canônico `source_dash_time_slots.sql` já aplica normalização de timestamps com `dateadd('hour', -3, ...)` e cria colunas derivadas (ex.: duração em minutos e flags por status).

## Semântica (negócio ↔ técnico)
- **`event_kind`**:
  - `appointment`: consulta/atendimento agendado.
  - `birthday`: evento automático de calendário do paciente, derivado da data de nascimento.
  - `blocked`: bloqueio de agenda da clínica/profissional.
- **`status`**: confirmação de presença.
  - pode ser registrado/editado pelo usuário do SaaS;
  - também muda automaticamente quando o paciente confirma/desconfirma via WhatsApp.
- **`attended`**:
  - `NULL`: a clínica não marcou (em `birthday/blocked` pode ser “não aplicável” na prática).
  - `FALSE`: no-show.
  - `TRUE`: compareceu.
- **Datas sentinela**: valores extremos (`0001-...` e `8888-...`) em `start_date/end_date` devem ser tratados como inválidos.

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| START_DATE | TIMESTAMP_NTZ | YES | 2 |
| END_DATE | TIMESTAMP_NTZ | YES | 3 |
| STATUS | TEXT | YES | 4 |
| ALL_DAY | BOOLEAN | YES | 5 |
| OBSERVATIONS | TEXT | YES | 6 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 7 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 8 |
| USER_ID | NUMBER | YES | 9 |
| PATIENT_ID | NUMBER | YES | 10 |
| TITLE | TEXT | YES | 11 |
| CLINIC_ID | NUMBER | YES | 12 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 13 |
| EVENT_KIND | TEXT | YES | 18 |
| CREATED_BY | TEXT | YES | 19 |
| ATTENDED | BOOLEAN | YES | 20 |
| SHOULD_GENERATE_REMINDER | BOOLEAN | YES | 21 |
| DEAL_ID | NUMBER | YES | 22 |
| SELF_APPOINTMENT_LINK_ID | NUMBER | YES | 23 |
| RECURRING_EVENT_ID | NUMBER | YES | 24 |
| RECURRENCE_METADATA | VARIANT | YES | 25 |

## Visão geral (perfil rápido)
- linhas: **16.662.406**
- janela `created_at`: **2022-07-28** → **2026-01-20**
- janela `updated_at`: **2022-12-02** → **2026-01-20**
- janela `start_date`: **0001-01-25** → **8888-02-25** *(há valores sentinela; ver guardrails)*
- janela `end_date`: **0001-01-25** → **8888-02-25** *(há valores sentinela; ver guardrails)*
- janela `discarded_at`: **2022-07-29** → **2026-01-20** *(apenas para slots descartados)*

## Domínios (principais)

### STATUS
| VALUE | CNT | SHARE |
|---|---:|---:|
| confirmed | 11.613.549 | 69,70% |
| pending | 4.046.592 | 24,29% |
| canceled | 1.002.265 | 6,02% |

### EVENT_KIND
| VALUE | CNT | SHARE |
|---|---:|---:|
| appointment | 8.942.889 | 53,67% |
| birthday | 7.274.713 | 43,66% |
| blocked | 444.804 | 2,67% |

### CREATED_BY
| VALUE | CNT | SHARE |
|---|---:|---:|
| dentist | 16.640.996 | 99,87% |
| patient | 10.173 | 0,06% |
| artificial_intelligence | 7.168 | 0,04% |
| <NULL> | 3.096 | 0,02% |
| mobile | 973 | 0,01% |

## Nulos (principais)
| column | null_pct |
|---|---:|
| clinic_id | 0,00% |
| event_kind | 0,00% |
| status | 0,00% |
| created_by | 0,02% |
| patient_id | 6,42% |
| should_generate_reminder | 15,89% |
| user_id | 43,67% |
| attended | 87,60% |
| recurring_event_id | 97,81% |
| recurrence_metadata | 97,84% |

## Guardrails / armadilhas
- **Datas sentinela em `start_date`/`end_date`**: existem valores extremos (`0001-...` e `8888-...`). Trate como **inválidos/sentinela** antes de análises temporais.
- **Duração inconsistente**:
  - há slots com duração **negativa** (min = **-1140** min);
  - há valores **absurdos** (max = **28.487.220** min).
  - recomendação: ao calcular duração, aplicar filtros como `end_date >= start_date` e janela máxima razoável (ex.: \(\le\) 24h, dependendo do caso).
- **`attended` é tri-state na prática**: maioria é `NULL` (não informado). Evitar tratar `NULL` como `FALSE`.
- **Fuso horário**: o mirror `source_dash_time_slots.sql` ajusta timestamps em -3h (provável normalização para `America/Sao_Paulo`). Para análises “as stored”, use colunas originais; para consumo analítico, preferir as colunas `time_slot_*_at` do mirror e manter consistência com o resto do dataset.

## Drift temporal (sinais observados)
Reprodução (SQL): `queries/audit/time_slots_drift_profile.sql`

Sinais relevantes:
- **Sazonalidade forte de `birthday`**: meses de dezembro concentram muito `event_kind='birthday'` (ex.: **2024-12 ~82,8%**; **2025-12 ~80,0%**), o que distorce métricas de agenda se você misturar `appointment` e `birthday` no mesmo denominador.
- **Crescimento de `blocked` no tempo**: `event_kind='blocked'` passa a aparecer a partir de **2024-08** e cresce bastante até **2026-01 (~17,7%)**.
- **Mudança de preenchimento em `should_generate_reminder`**: até **2024-06** havia nulidade relevante; a partir de **2024-07** o campo fica praticamente **100% preenchido** (nulos ~0%).
- **Recorrência (“recurrence”) começa a ganhar cobertura no fim de 2025**: `recurring_event_id/recurrence_metadata` eram quase sempre nulos e passam a ter preenchimento material a partir de **2025-10** (e segue em 2026-01).

> Regra prática: para análises de “agenda clínica”, quase sempre faz sentido filtrar `event_kind='appointment'` (e tratar `blocked/birthday` separadamente).

## Como modelar “remarcação” (inferência)
Não há um identificador explícito de remarcação em `TIME_SLOTS`. Ainda assim, dá para inferir **candidatos** com heurísticas.

Reprodução (SQL): `queries/audit/time_slots_reschedule_candidates_v1.sql`

Heurística sugerida (v1):
- Restrinja a `event_kind='appointment'`.
- Para cada slot `status='canceled'`, use `updated_at` como proxy do “momento do cancelamento”.
- Busque um novo slot (`pending/confirmed`) com o mesmo `(clinic_id, patient_id)`:
  - criado até **7 dias** após o cancelamento;
  - com `start_date` próximo ao start original (ex.: entre **-3 e +60 dias** do start original).
- Marque como “reschedule candidate” se existir match.

Limites (importantes):
- Pode haver **falsos positivos** (ex.: paciente com várias consultas independentes no período).
- Pode haver **falsos negativos** (remarcações feitas com antecedência grande, ou com mudanças de paciente/identificadores).
- `updated_at` é um proxy; sem `canceled_at` explícito, a ordem temporal pode ficar ruidosa.

## Detecção de importação em massa (por clínica)

Importações/migrações de sistemas legados geram **picos anormais** de criação em dias específicos por clínica.

Reprodução (SQL): `queries/audit/time_slots_import_spikes_by_clinic.sql`

**Método (robusto, clinic-level)**:
- Grão: `clinic_id × created_day`
- Baseline: mediana diária e MAD (mediana do desvio absoluto) por clínica
- Score: `robust_z = 0.6745 * (cnt - median_cnt) / mad_cnt` (quando `mad_cnt > 0`)
- Filtro de spike: `cnt >= 50 AND (robust_z >= 10 OR ratio_to_baseline >= 20)`

**Sinais típicos de importação** (observados nos picos detectados):
- **Volume anormal**: `cnt` muito acima do baseline da clínica (ex.: 20x+ a mediana diária).
- **Status mix**: alta concentração de `confirmed` (importações costumam trazer histórico já confirmado).
- **`created_by`**: quase sempre `dentist` (não `patient`).
- **Janela temporal dos `start_date`**: importações frequentemente trazem `start_date` no passado (ex.: `min_start_date` e `max_start_date` abrangem meses/anos anteriores ao `created_day`).
- **Gap `created_at → start_date`**: percentis de `days_created_to_start` negativos ou muito grandes (ex.: `p50 < 0` indica que a maioria dos slots foi criada **depois** da data de início, típico de importação de histórico).

**Achados observados**:
- Picos detectados costumam ter `share_confirmed` alto (ex.: >80%), `share_created_by_patient` muito baixo (<1%), e `days_created_to_start_p50` negativo ou muito grande (ex.: >365 dias), indicando importação de histórico.

## Como separar importado vs natural (padrão canônico)

> **Regra mandatória**: em **qualquer análise** de `TIME_SLOTS`, sempre segmentar dados **importados** vs **naturais** para evitar distorções.

**Padrão canônico (recomendado)**:

1. **Identificar dias de importação por clínica**:
   - Execute `queries/audit/time_slots_import_spikes_by_clinic.sql` para obter a lista de `(clinic_id, created_day)` classificados como spikes.
   - Crie uma CTE/tabela de referência: `import_spikes` com `(clinic_id, created_day)`.

2. **Flag de importação**:
   ```sql
   WITH import_spikes AS (
     -- resultado de time_slots_import_spikes_by_clinic.sql
     SELECT clinic_id, created_day FROM ...
   ),
   flagged AS (
     SELECT
       t.*,
       IFF(
         EXISTS (
           SELECT 1 FROM import_spikes s
           WHERE s.clinic_id = t.clinic_id
             AND s.created_day = DATE_TRUNC('day', t.created_at)::DATE
         ),
         TRUE,
         FALSE
       ) AS is_imported
     FROM CAPIM_DATA.DASH_PRODUCTION.TIME_SLOTS t
     WHERE event_kind = 'appointment'  -- ou outro filtro relevante
   )
   SELECT * FROM flagged
   ```

3. **Segmentação em análises**:
   - **Sempre** inclua `GROUP BY ..., is_imported` (ou `WHERE is_imported = FALSE` se quiser apenas naturais).
   - **Interpretação**: dados importados representam histórico migrado; dados naturais representam uso orgânico do SaaS.

**Alternativa (heurística simplificada, sem query de spikes)**:
- Se não tiver acesso à query de spikes, use heurística conservadora:
  ```sql
  is_imported = IFF(
    -- gap muito grande entre created_at e start_date (ex.: >365 dias no passado)
    (start_date IS NOT NULL AND created_at IS NOT NULL 
     AND DATEDIFF('day', created_at, start_date) < -365)
    OR
    -- volume anormal no dia (ex.: >100 slots no mesmo dia para a mesma clínica)
    (COUNT(*) OVER (PARTITION BY clinic_id, DATE_TRUNC('day', created_at)::DATE) > 100),
    TRUE,
    FALSE
  )
  ```
  > **Atenção**: esta heurística é menos precisa que usar a query de spikes; prefira o padrão canônico quando possível.

## Distribuição de agendas por dia por clínica (appointment)

Base: `event_kind='appointment'`, últimos 12 meses.  
Objetivo: apoiar definição de corte para importação.

### Percentis (slots/dia por clínica)
- p50: **5**
- p75: **11**
- p90: **19**
- p95: **25**
- p99: **~46**
- p99.5: **~61**
- p99.9: **~455**
- max: **118.972**

### Distribuição por faixas (clinic-days)
- `<=5`: **262.003**
- `6–10`: **117.193**
- `11–20`: **89.474**
- `21–30`: **26.476**
- `31–40`: **8.429**
- `41–50`: **3.176**
- `51–75`: **2.313**
- `76–100`: **583**
- `101–150`: **298**
- `151–200`: **69**
- `201–300`: **83**
- `>300`: **660**

> Interpretação: `>25` coincide com o p95; cortes mais conservadores podem usar `>46` (p99).


## Visao geral
- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
