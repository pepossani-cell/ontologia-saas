# PRESCRIPTION_MEDICINES

Fonte: `capim_data.DASH_PRODUCTION.prescription_medicines`
Query canonica: `queries/origin/dash_production_prescription_medicines.sql`

## O que e
Itens de medicamento associados a prescricoes.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `prescription_medicine_id`.
- **Chave primaria**: `prescription_medicine_id` (origem: `prescription_medicines.id`).
- **Relacionamentos**:
  - `prescription_id`
  - `medicine_type_id`
  - `clinic_id`
- **Timestamps**:
  - `created_at`, `updated_at`
- **Posologia**: campos `posology`, `measurement_qty`, `measurement_type` e `special_prescription_required`.
- **Medicine_name**: campo livre; documentar nomes mais frequentes (abaixo).
- **Conflito de nomes**: quando `medicine_type_id` existe, priorizar `medicine_name` (texto prescrito).

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| CLINIC_ID | NUMBER | YES | 2 |
| PRESCRIPTION_ID | NUMBER | YES | 3 |
| POSOLOGY | TEXT | YES | 4 |
| MEASUREMENT_QTY | NUMBER | YES | 5 |
| MEASUREMENT_TYPE | TEXT | YES | 6 |
| SPECIAL_PRESCRIPTION_REQUIRED | BOOLEAN | YES | 7 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 8 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 9 |
| MEDICINE_TYPE_ID | NUMBER | YES | 10 |
| MEDICINE_NAME | TEXT | YES | 11 |

## Visao geral
- linhas: **231.137** (ids distintos = **231.137**)
- janela `created_at`: **2023-09-20** -> **2026-01-21**
- janela `updated_at`: **2023-09-20** -> **2026-01-21**

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)

## Posologia (dominios)
### MEASUREMENT_TYPE
| VALUE | CNT |
|---|---:|
| capsules | 99.573 |
| box | 68.380 |
| pills | 38.211 |
| bottles | 19.011 |
| tubes | 3.546 |
| ampoule | 1.319 |
| packages | 1.097 |

### MEASUREMENT_QTY (resumo)
- p50: **1**
- p90: **10**
- min: **0**
- max: **5.000**

### POSOLOGY (top 15)
| VALUE | CNT | PCT |
|---|---:|---:|
| tomar 1 comprimido de 8 em 8 horas por 7 dias | 32.338 | 13,99 |
| tomar 1 comprimido de 12 em 12 horas por 5 dias | 17.124 | 7,41 |
| tomar 1 comprimido de 12 em 12 horas por 3 dias | 15.273 | 6,61 |
| tomar 01 cp a cada 08 horas, enquanto houver caso de dor | 11.885 | 5,14 |
| tomar 1 comprimido de 6 em 6 horas por 3 dias enquanto houver dor | 9.979 | 4,32 |
| tomar 1 comprimido de 8 em 8 horas por 3 dias | 7.185 | 3,11 |
| 1 comprimido de 8/8 horas por 7 dias | 6.182 | 2,67 |
| bochechar com 10ml da solução por 1 minuto, 2 vezes ao dia. não engolir | 3.413 | 1,48 |
| tomar 1 comprimido por dia por 3 dias | 3.259 | 1,41 |
| tomar 1 comprimido de 8 em 8 horas por 5 dias | 2.766 | 1,20 |
| tomar 1 comprimido a cada 6 a 8 horas conforme a necessidade. não exceder 3 comprimidos em 24 hours | 2.156 | 0,93 |
| tomar 1 comprimido por dia por 5 dias | 2.035 | 0,88 |
| tomar 01 cp a cada 06 horas, enquanto houver caso de dor | 1.599 | 0,69 |
| tomar 1 comprimido 6 em 6 horas por 3 dias enquanto houver dor | 1.137 | 0,49 |
| tomar 1 comprimido a cada 4 a 6 hours. não exceder 4 comprimidos em 24 hours | 911 | 0,39 |
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| prescription_id | 0 | 0,00 |
| medicine_type_id | 0 | 0,00 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |

## Dominios (TEXT)
### MEDICINE_NAME (top 30)
| VALUE | CNT | PCT |
|---|---:|---:|
| Amoxicilina 500mg | 40.105 | 17,35 |
| Dexametasona 4mg | 22.888 | 9,90 |
| Dipirona Sódica 1g | 18.092 | 7,83 |
| Nimesulida 100mg | 15.777 | 6,83 |
| Dipirona 500mg | 13.021 | 5,63 |
| Ibuprofeno 600mg | 8.147 | 3,52 |
| Amoxicilina 500 mg + clavulanato de potássio 125mg | 6.772 | 2,93 |
| Azitromicina 500mg | 6.716 | 2,91 |
| Clorexidina 0,12% | 5.780 | 2,50 |
| Toragesic 10mg | 4.514 | 1,95 |
| NIMESULIDA 100 MG | 2.992 | 1,29 |
| Paracetamol 750mg | 2.281 | 0,99 |
| Dipirona 1g | 2.018 | 0,87 |
| Dexametasona 4mg (antes da consulta) | 1.802 | 0,78 |
| Amoxicilina 875mg | 1.686 | 0,73 |
| Amoxicilina 250mg/5ml | 1.683 | 0,73 |
| Tylex 30mg | 1.637 | 0,71 |
| Spidufen 600mg | 1.568 | 0,68 |
| Amoxicilina 500mg (antes da consulta) | 1.518 | 0,66 |
| Cetoprofeno 150mg | 1.441 | 0,62 |
| Cetoprofeno 100mg | 1.425 | 0,62 |
| DIPIRONA 500MG | 1.400 | 0,61 |
| AMOXCILINA 500 MG | 1.289 | 0,56 |
| IBUPROFENO  600 MG | 1.163 | 0,50 |
| Ibuprofeno 400mg | 1.155 | 0,50 |
| Periogard | 1.106 | 0,48 |
| Cefalexina 500mg | 1.048 | 0,45 |
| NIMESULIDA 100MG | 1.001 | 0,43 |
| DIPIRONA 1G | 994 | 0,43 |
| AMOXICILINA 500 MG | 966 | 0,42 |
