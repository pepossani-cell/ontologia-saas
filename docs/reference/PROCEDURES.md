# PROCEDURES

Fonte: `capim_data.DASH_PRODUCTION.procedures`
Query canônica: `queries/origin/dash_production_procedures.sql`

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| TOOTH | TEXT | YES | 2 |
| TOOTH_SURFACES | TEXT | YES | 3 |
| OBSERVATIONS | TEXT | YES | 4 |
| AMOUNT | NUMBER | YES | 5 |
| STATUS | TEXT | YES | 6 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 7 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 8 |
| CLINIC_ID | NUMBER | YES | 9 |
| PATIENT_ID | NUMBER | YES | 10 |
| PROCEDURE_TYPE_ID | NUMBER | YES | 11 |
| USER_ID | NUMBER | YES | 12 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 13 |
| DONE_AT | TIMESTAMP_NTZ | YES | 18 |
| METADATA | VARIANT | YES | 19 |
| TIME_SLOT_ID | NUMBER | YES | 20 |
| OUTSTANDING_BALANCE | NUMBER | YES | 21 |

## Visao geral
- linhas: **7.510.487** (ids distintos = **7.510.487**)
- janela `created_at`: **2022-08-05** → **2026-01-15**
- janela `updated_at`: **2022-08-05** → **2026-01-15**
- `done_at` minimo em **0001-02-24** (valor sentinela), maximo em **2026-01-14**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Semântica (negócio ↔ técnico)
- **O que é**: um **registro clínico** associado a um paciente (não existe “plano de tratamento” como entidade; o `BUDGETS` faz o papel de agrupador de procedimentos, misturando responsabilidades clínicas e financeiras).
- **Grão**: 1 linha por `procedure_id` (`procedures.id`).
- **Relações principais**:
  - `clinic_id` (obrigatório)
  - `patient_id` (quase 100% preenchido)
  - `procedure_type_id` (obrigatório; tipos podem ser **customizados** por clínica/usuário → cuidado com padronizações globais/temporais)
  - `time_slot_id` (muito raro; ~2,25% não-nulo) → ligação com agenda é recente; não assumir join por default
- **`status` (lifecycle clínico)**:
  - `existed`: procedimento **já existente** (registro/estado histórico)
  - `pending`: procedimento **pendente** (a fazer)
  - `done`: procedimento **realizado**
  - fluxo padrão: `pending → done`
- **Presença/comparecimento**:
  - `attended` **não existe** em `procedures` (é de agenda em `TIME_SLOTS`), mas o **registro/mudança de status** de procedimentos pode ser uma proxy útil de comparecimento quando `TIME_SLOTS.attended` é pouco preenchido (ver seção “Proxy de comparecimento”).
- **Removidos**: inferir por `discarded_at IS NOT NULL`.

## Guardrails / armadilhas (uso analítico)
- **Timestamps podem “inverter”**: há muitos casos em que `done_at < created_at`, sugerindo **importações/migrações** (o procedimento foi realizado no passado e só foi criado/importado depois).
  - Reprodução (SQL): `queries/audit/procedures_done_at_consistency.sql`
  - Consequência: para “produção realizada”, prefira `done_at` (quando válido) em vez de `created_at`.
- **`done_at` tem sentinela** (`0001-02-24`): para análises de conclusão, filtre `done_at >= '2000-01-01'`.
- **`time_slot_id` é extremamente esparso** (~97,75% nulo): não dá para reconstruir agenda a partir de `procedures`; quando precisar de agenda, use `TIME_SLOTS`.
- **`user_id` é majoritariamente nulo** (~67,6%): não use como chave obrigatória sem checar cobertura por período/segmento.
- **`outstanding_balance` é majoritariamente nulo** (~91,3%): para análises financeiras, preferir tabelas/Views financeiras (e/ou `BUDGETS`/`FINANCIAL_*`) e tratar `outstanding_balance` como sinal incompleto.
- **`metadata` existe, mas é esparso** e com poucos campos úteis (ver seção METADATA no doc).

## Proxy de comparecimento (quando `TIME_SLOTS.attended` é esparso)
Motivação: `TIME_SLOTS.attended` é pouco preenchido; já `procedures` é um registro clínico que tende a existir quando houve contato/consulta.

Heurísticas possíveis (depende do objetivo):
- **Proxy mínima (clínica-mês)**: usar `COUNT(DISTINCT patient_id)` com procedimentos `status IN ('pending','done')` como proxy de pacientes atendidos/engajados no mês.
- **Proxy por consulta (agenda)**: para cada `time_slot` (appointment), considerar “houve procedimentos” se existir ao menos um `procedure` do mesmo `(clinic_id, patient_id)` com `created_at` ou `updated_at` dentro de uma janela em torno do `start_date` (ex.: \(\pm\) 1–3 dias).  
  Guardrail: filtrar outliers de datas (migração) e considerar que `existed` pode inflar se vier de import.

## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0.00 |
| tooth | 0 | 0.00 |
| tooth_surfaces | 298.879 | 3.98 |
| observations | 4.035.017 | 53.73 |
| amount | 10.276 | 0.14 |
| status | 0 | 0.00 |
| clinic_id | 0 | 0.00 |
| patient_id | 16 | 0.00 |
| procedure_type_id | 0 | 0.00 |
| user_id | 5.074.587 | 67.57 |
| discarded_at | 6.902.191 | 91.90 |
| metadata | 2.288.183 | 30.47 |
| time_slot_id | 7.341.419 | 97.75 |
| outstanding_balance | 6.856.636 | 91.29 |

## Perfil por coluna (nao nulos)
| column | non_null_pct |
|---|---|
| id | 100.00 |
| tooth | 100.00 |
| tooth_surfaces | 96.02 |
| observations | 46.27 |
| amount | 99.86 |
| status | 100.00 |
| clinic_id | 100.00 |
| patient_id | 100.00 |
| procedure_type_id | 100.00 |
| user_id | 32.43 |
| discarded_at | 8.10 |
| metadata | 69.53 |
| time_slot_id | 2.25 |
| outstanding_balance | 8.71 |

## Dominios (TEXT)

### STATUS
| VALUE | CNT |
|---|---|
| done | 3.912.570 |
| pending | 3.579.665 |
| existed | 18.252 |

### TOOTH (top 30)
| VALUE | CNT |
|---|---|
| <EMPTY> | 3.779.424 |
| entire_arch | 249.952 |
| 46 | 179.863 |
| 36 | 178.832 |
| 16 | 177.058 |
| 11 | 173.938 |
| 26 | 172.801 |
| 21 | 147.019 |
| 15 | 141.810 |
| 14 | 140.555 |
| 37 | 135.224 |
| 25 | 134.062 |
| 47 | 132.233 |
| 24 | 129.674 |
| 12 | 118.850 |
| 27 | 114.359 |
| 17 | 111.143 |
| 22 | 108.354 |
| 45 | 99.242 |
| 35 | 97.636 |
| 13 | 86.444 |
| 23 | 80.473 |
| 34 | 69.029 |
| 44 | 68.347 |
| 18 | 63.713 |
| 38 | 62.736 |
| 28 | 62.675 |
| 48 | 60.774 |
| upper_arch | 56.111 |
| lower_arch | 41.668 |

### TOOTH_SURFACES (top 30)
| VALUE | CNT |
|---|---|
| [] | 6.293.849 |
| ["occlusal"] | 243.506 |
| ["vestibular"] | 130.849 |
| ["occlusal", "distal"] | 53.882 |
| ["mesial"] | 50.822 |
| ["distal"] | 45.210 |
| ["occlusal", "mesial"] | 42.687 |
| ["cervical"] | 30.776 |
| ["incisal"] | 22.645 |
| ["occlusal", "mesial", "distal"] | 20.721 |
| ["palatal"] | 19.721 |
| ["occlusal", "vestibular"] | 17.163 |
| ["vestibular", "occlusal"] | 14.513 |
| ["mesial", "occlusal"] | 12.616 |
| ["occlusal", "palatal"] | 10.606 |
| ["distal", "occlusal"] | 9.696 |
| ["mesial", "distal"] | 9.156 |
| ["mesial", "occlusal", "distal"] | 7.916 |
| ["vestibular", "mesial"] | 6.796 |
| ["occlusal", "incisal"] | 5.826 |
| ["mesial", "palatal"] | 5.623 |
| ["lingual"] | 5.327 |
| ["vestibular", "distal"] | 4.869 |
| ["vestibular", "incisal"] | 4.798 |
| ["mesial", "vestibular"] | 4.327 |
| ["distal", "palatal"] | 4.210 |
| ["entire_arch"] | 3.932 |
| ["vestibular", "occlusal", "mesial"] | 3.774 |
| ["vestibular", "occlusal", "distal"] | 3.505 |
| ["occlusal", "lingual"] | 3.242 |

Observacao: `tooth_surfaces` parece um array serializado em texto (ex.: `[]`, `["occlusal"]`), com comprimento mediano **2** e p90 **12**.

## Amounts
### AMOUNT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE |
|---|---|---|---|---|---|---|---|
| -55.000 | 1.804.600.000 | 25.531,99 | 149,89 | 48.131,81 | 277.624,06 | 3.275.168 | 14 |

Observacoes:
- **Indício forte de centavos**: a maioria dos valores é múltipla de 100 (~**87%**) e de 10 (~**93%**) entre não-nulos (padrão típico de precificação em reais, armazenada como centavos).
  - Reprodução (SQL): `queries/audit/procedures_amount_quality.sql`
- zeros representam **43,67%** dos não nulos e, do ponto de vista clínico, costumam significar “sem preço padrão cadastrado” e/ou “preço não informado” (não necessariamente erro).
- Regra canonica consolidada em `docs/plans/AMOUNTS_CANONICAL_MAPPING_FINANCIAL_OPS.md`.

Decisao recomendada:
- **Normalizar escala**: tratar `amount` como **centavos** e expor `amount_reais = amount / 100`, para manter coerência com outros amounts do projeto.
- **Zeros**: nao converter automaticamente em `NULL`. Sao numerosos e podem representar procedimentos sem cobranca ou fases do fluxo. Usar **flag** (ex.: `is_amount_zero`) quando precisar filtrar.
- **Nulos**: manter `NULL` como ausencia real de dado e tratar em regras de qualidade/analise.

### OUTSTANDING_BALANCE (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE |
|---|---|---|---|---|---|---|---|
| -420.000 | 1.804.600.000 | 44.785,96 | 15.000 | 113.078,84 | 350.000 | 196.747 | 45 |

Observacoes:
- nulos em **91,29%** das linhas (apenas **653.851** nao nulos).
- zeros representam **30,09%** dos nao nulos.

### Consistencia com view tratada (BUDGETS_METADATA_PROCEDURES_V1)
Join `BUDGETS_METADATA_PROCEDURES_V1.procedure_id` → `procedures.id`:
- linhas de join: **1.433.848**
- `view.amount_raw` nulo: **4.132**
- `procedures.amount` nulo: **1.091**
- match exato de amount: **1.190.825**
- mismatch: **237.923**
- diferenca absoluta: p50 **0**, p90 **11.009,75**, p99 **150.000,00**

Conclusao: maioria bate, mas ha divergencias relevantes em ~**17%** dos casos comparaveis.

## METADATA (VARIANT)
Cobertura:
- `METADATA` como `OBJECT`: **5.222.304** (**69,53%**)
- `METADATA` nulo: **2.288.183** (**30,47%**)

Chaves observadas e cobertura (muito esparsas):
| KEY | ROWS |
|---|---|
| ai_generated | 552 |
| source | 552 |
| confidence | 552 |
| matching_success | 42 |
| debug_matching | 40 |
| original_procedure | 39 |
| original_transcription | 2 |
| extracted_fields | 2 |

Detalhes por campo:
- `ai_generated`: apenas **True** (552)
- `source`: `procedimento` (356), `whatsapp` (191), `evolucao` (5)
- `confidence`: `high` (478), `medium` (46), `partial` (14), `low` (8), `exact` (6)
- `matching_success`: apenas **True** (42)
- `debug_matching`: array com tamanho entre **9** e **22** (p50 = 12)

### Query base para extracao (campos ricos)
```sql
SELECT
    id AS procedure_id,
    metadata:ai_generated::BOOLEAN AS ai_generated,
    metadata:source::VARCHAR AS source,
    metadata:confidence::VARCHAR AS confidence,
    metadata:matching_success::BOOLEAN AS matching_success,
    metadata:debug_matching AS debug_matching,
    metadata:original_procedure::VARCHAR AS original_procedure,
    metadata:original_transcription::VARCHAR AS original_transcription,
    metadata:extracted_fields AS extracted_fields
FROM capim_data.DASH_PRODUCTION.procedures
WHERE metadata IS NOT NULL;
```

### Aprofundamento (campos aninhados)
- `metadata:extracted_fields` (apenas **2** linhas):
  - chaves observadas: `data_mencionada`, `dentes_especificados`, `faces_especificadas`, `observacoes_mencionadas`, `valor_mencionado` (todas BOOLEAN).
- `metadata:debug_matching` (apenas **40** linhas):
  - array de **strings** com mensagens de debug (sem estrutura de objeto).
- `metadata:original_procedure`:
  - tamanho entre **7** e **22** caracteres (p50 = **18**).

Conclusao: o METADATA em `procedures` e **muito esparso** e, ate o momento, os campos ricos sao **apenas estes**.

## Drift temporal (todos os meses)
Reprodução (SQL): `queries/audit/procedures_drift_profile.sql`

Sinais relevantes (leitura rápida):
- Há **saltos de volume** (ex.: 2023-09 vs 2023-08) que indicam mudanças de adoção/migração/integração e impactam comparações “antes vs depois”.
- A distribuição de `amount` muda no tempo (p50 sai de 0 e passa a ter valores pequenos em certos períodos), então métricas de valor devem ser acompanhadas por percentis (p50/p90) e filtros de qualidade.

| MONTH | CNT | CLINICS | PATIENTS | AMOUNT_P50 | AMOUNT_P90 | OB_P50 |
|---|---|---|---|---|---|---|
| 2022-08-01 | 165 | 10 | 34 | 5000.000000 | 40000.000000 | <NULL> |
| 2022-09-01 | 78 | 10 | 20 | 0.000000 | 40296.200000 | <NULL> |
| 2022-10-01 | 374 | 25 | 162 | 0.000000 | 20000.000000 | <NULL> |
| 2022-11-01 | 173 | 19 | 45 | 0.000000 | 70000.000000 | <NULL> |
| 2022-12-01 | 322 | 15 | 119 | 0.000000 | 4420.000000 | <NULL> |
| 2023-01-01 | 617 | 78 | 169 | 0.000000 | 50800.000000 | <NULL> |
| 2023-02-01 | 1.175 | 62 | 271 | 0.000000 | 36500.000000 | <NULL> |
| 2023-03-01 | 2.499 | 77 | 600 | 0.000000 | 16525.000000 | <NULL> |
| 2023-04-01 | 1.148 | 134 | 401 | 0.000000 | 30000.000000 | <NULL> |
| 2023-05-01 | 3.129 | 193 | 1.150 | 0.000000 | 35000.000000 | 140000.000000 |
| 2023-06-01 | 3.476 | 167 | 1.146 | 0.000000 | 35000.000000 | <NULL> |
| 2023-07-01 | 7.109 | 299 | 2.373 | 0.000000 | 34960.000000 | <NULL> |
| 2023-08-01 | 11.862 | 345 | 3.733 | 107.801190 | 25000.000000 | 12000.000000 |
| 2023-09-01 | 52.951 | 408 | 10.052 | 65.000000 | 4984.377968 | 0.000000 |
| 2023-10-01 | 52.644 | 511 | 10.412 | 119.981041 | 13655.163125 | 10000.000000 |
| 2023-11-01 | 54.969 | 749 | 13.199 | 80.000000 | 15000.000000 | 10000.000000 |
| 2023-12-01 | 105.404 | 550 | 17.526 | 65.000000 | 1282.069009 | 10000.000000 |
| 2024-01-01 | 68.870 | 762 | 16.720 | 80.000000 | 15000.000000 | 15000.000000 |
| 2024-02-01 | 140.219 | 810 | 37.144 | 85.000000 | 4693.331665 | 30000.000000 |
| 2024-03-01 | 93.696 | 921 | 22.619 | 123.489971 | 15000.000000 | 18000.000000 |
| 2024-04-01 | 167.975 | 970 | 36.119 | 25.960627 | 10000.000000 | 16000.000000 |
| 2024-05-01 | 107.428 | 963 | 25.937 | 0.000000 | 20000.000000 | 10000.000000 |
| 2024-06-01 | 177.545 | 1.012 | 33.274 | 0.000000 | 13000.000000 | 15000.000000 |
| 2024-07-01 | 231.639 | 1.139 | 43.858 | 0.000000 | 12000.000000 | 15000.000000 |
| 2024-08-01 | 161.035 | 1.259 | 38.730 | 150.000000 | 26320.191439 | 20000.000000 |
| 2024-09-01 | 167.613 | 1.321 | 39.421 | 41.026080 | 37665.032669 | 22000.000000 |
| 2024-10-01 | 208.157 | 1.378 | 44.302 | 619.733867 | 61659.218811 | 20000.000000 |
| 2024-11-01 | 227.158 | 1.542 | 53.137 | 7000.000000 | 58797.033852 | 14000.000000 |
| 2024-12-01 | 156.136 | 1.389 | 36.929 | 2049.668877 | 80000.000000 | 15000.000000 |
| 2025-01-01 | 376.467 | 1.758 | 63.163 | 186.858237 | 28000.000000 | 20000.000000 |
| 2025-02-01 | 389.011 | 1.913 | 128.275 | 2385.739708 | 100000.000000 | 12500.000000 |
| 2025-03-01 | 215.707 | 2.089 | 67.259 | 7000.000000 | 70102.183054 | 10000.000000 |
| 2025-04-01 | 443.507 | 2.085 | 88.828 | 0.000000 | 45000.544156 | 5700.000000 |
| 2025-05-01 | 306.442 | 2.137 | 68.248 | 9000.000000 | 64932.566194 | 10000.000000 |
| 2025-06-01 | 229.340 | 2.097 | 63.590 | 11990.607404 | 86155.990378 | 0.000000 |
| 2025-07-01 | 256.618 | 2.220 | 74.500 | 13041.241062 | 90058.842225 | 0.000000 |
| 2025-08-01 | 329.725 | 2.313 | 87.473 | 12000.000000 | 89143.424954 | 0.000000 |
| 2025-09-01 | 623.214 | 2.419 | 108.464 | 3000.000000 | 50000.308429 | 13000.000000 |
| 2025-10-01 | 995.290 | 2.491 | 109.869 | 0.000000 | 24223.951295 | 15000.000000 |
| 2025-11-01 | 640.248 | 2.616 | 126.010 | 3507.851414 | 45000.000000 | 15000.000000 |
| 2025-12-01 | 350.773 | 2.503 | 89.640 | 10000.000000 | 120000.000000 | 15000.000000 |
| 2026-01-01 | 148.579 | 2.198 | 45.846 | 10004.228436 | 109786.725732 | 15974.948373 |

## Detecção de importação em massa (por clínica)

Importações/migrações de sistemas legados geram **picos anormais** de criação em dias específicos por clínica.

Reprodução (SQL): `queries/audit/procedures_import_spikes_by_clinic.sql`

**Método (robusto, clinic-level)**:
- Grão: `clinic_id × created_day`
- Baseline: mediana diária e MAD (mediana do desvio absoluto) por clínica
- Score: `robust_z = 0.6745 * (cnt - median_cnt) / mad_cnt` (quando `mad_cnt > 0`)
- Filtro de spike: `cnt >= 50 AND (robust_z >= 10 OR ratio_to_baseline >= 20)`

**Sinais típicos de importação** (observados nos picos detectados):
- **Volume anormal**: `cnt` muito acima do baseline da clínica (ex.: 20x+ a mediana diária).
- **Status mix**: alta concentração de `status='existed'` (importações costumam trazer procedimentos já existentes no sistema legado).
- **`done_at` no passado**: alta proporção de `done_at < created_at` (procedimentos realizados antes de serem criados no SaaS, típico de migração de histórico).
- **Mix de status**: importações frequentemente trazem mix de `existed` (histórico) e `done` (já realizados), com poucos `pending` (a fazer).

**Achados observados**:
- Picos detectados costumam ter `share_existed` alto (ex.: >50%) e/ou `share_done_at_before_created` alto (ex.: >80%), indicando importação de histórico clínico.

## Como separar importado vs natural (padrão canônico)

> **Regra mandatória**: em **qualquer análise** de `PROCEDURES`, sempre segmentar dados **importados** vs **naturais** para evitar distorções.

**Padrão canônico (recomendado)**:

1. **Identificar dias de importação por clínica**:
   - Execute `queries/audit/procedures_import_spikes_by_clinic.sql` para obter a lista de `(clinic_id, created_day)` classificados como spikes.
   - Crie uma CTE/tabela de referência: `import_spikes` com `(clinic_id, created_day)`.

2. **Flag de importação**:
   ```sql
   WITH import_spikes AS (
     -- resultado de procedures_import_spikes_by_clinic.sql
     SELECT clinic_id, created_day FROM ...
   ),
   flagged AS (
     SELECT
       p.*,
       IFF(
         EXISTS (
           SELECT 1 FROM import_spikes s
           WHERE s.clinic_id = p.clinic_id
             AND s.created_day = DATE_TRUNC('day', p.created_at)::DATE
         ),
         TRUE,
         FALSE
       ) AS is_imported
     FROM CAPIM_DATA.DASH_PRODUCTION.PROCEDURES p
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
    -- status='existed' é quase sempre importação
    status = 'existed'
    OR
    -- done_at no passado relativo ao created_at (ex.: >30 dias antes)
    (done_at IS NOT NULL AND done_at >= '2000-01-01'::TIMESTAMP_NTZ
     AND created_at IS NOT NULL
     AND DATEDIFF('day', done_at, created_at) > 30)
    OR
    -- volume anormal no dia (ex.: >100 procedimentos no mesmo dia para a mesma clínica)
    (COUNT(*) OVER (PARTITION BY clinic_id, DATE_TRUNC('day', created_at)::DATE) > 100),
    TRUE,
    FALSE
  )
  ```
  > **Atenção**: esta heurística é menos precisa que usar a query de spikes; prefira o padrão canônico quando possível.
