# MEDICINE_TYPES

Fonte: `capim_data.DASH_PRODUCTION.medicine_types`
Query canonica: `queries/origin/dash_production_medicine_types.sql`

## O que e
Catalogo de medicamentos configurados por clinica para uso em prescricoes.

## Semantica (negocio <-> tecnico)
- **Grao**: 1 linha por `medicine_type_id`.
- **Chave primaria**: `medicine_type_id` (origem: `medicine_types.id`).
- **Relacionamentos**:
  - `clinic_id`
- **Timestamps**:
  - `created_at`, `updated_at`
- **Exclusao logica**: inferir por `discarded_at` (mantem historico).
- **Posologia**: campos `posology`, `measurement_qty`, `measurement_type` e `special_prescription_required`.
- **Default**: campo `default` indica medicamento padrao da clinica (a validar).
  - distribuicao: **0,25%** `true` vs **99,75%** `false`.

## Schema (exclui __HEVO__)
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| ID | NUMBER | NO | 1 |
| NAME | TEXT | YES | 2 |
| POSOLOGY | TEXT | YES | 3 |
| SPECIAL_PRESCRIPTION_REQUIRED | BOOLEAN | YES | 4 |
| MEASUREMENT_TYPE | TEXT | YES | 5 |
| MEASUREMENT_QTY | NUMBER | YES | 6 |
| CLINIC_ID | NUMBER | YES | 7 |
| DEFAULT | BOOLEAN | YES | 8 |
| DISCARDED_AT | TIMESTAMP_NTZ | YES | 9 |
| CREATED_AT | TIMESTAMP_NTZ | YES | 10 |
| UPDATED_AT | TIMESTAMP_NTZ | YES | 11 |

## Visao geral
- linhas: **17.853** (ids distintos = **17.853**)
- clinicas distintas: **2.178**
- janela `created_at`: **2023-09-18** -> **2026-01-21**
- janela `updated_at`: **2023-09-20** -> **2026-01-21**
- descartados (`discarded_at`): **3.788** (**21,23%**)

- status de populacao (heuristica, base `UPDATED_AT`): **ativa** (max=2026-01-21)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| id | 0 | 0,00 |
| clinic_id | 45 | 0,25 |
| name | 0 | 0,00 |
| created_at | 0 | 0,00 |
| updated_at | 0 | 0,00 |
| discarded_at | 14.065 | 78,78 |

## Dominios (TEXT)
### NAME (top 30)
| VALUE | CNT |
|---|---|
| NIMESULIDA 100 MG | 512 |
| NIMESULIDA 100MG | 415 |
| DIPIRONA 500MG | 231 |
| IBUPROFENO 600 MG | 216 |
| Dipirona 1g | 207 |
| Amoxicilina 500mg | 178 |
| Periogard | 173 |
| Amoxicilina 500 mg | 166 |
| AMOXCILINA 500 MG | 165 |
| AMOXICILINA 500 MG | 163 |
| Dipirona 500mg | 149 |
| Decadron 4mg | 126 |
| Metronidazol 400mg | 122 |
| DEXAMETASONA 4MG | 119 |
| Arflex 200mg | 117 |
| IBUPROFENO  600 MG | 113 |
| periogard | 110 |
| Toragesic  10mg | 109 |
| Deocil 10mg | 105 |
| PARACETAMOL 750 MG | 101 |
| Periogard 0,12% | 101 |
| PerioGard Clorexidina 0,2% | 93 |
| Aciclovir | 85 |
| Tylex 30 mg | 84 |
| Metronidazol 250mg | 83 |
| Nimesulida (100mg) | 82 |
| DIPIRONA 500 MG | 76 |
| Dexametasona   4mg | 74 |
| Nimesulida 100mg | 71 |
| Ibuprofeno 600 Mg | 70 |

## Observacoes
- `default` e raramente `true` (**0,25%**).
