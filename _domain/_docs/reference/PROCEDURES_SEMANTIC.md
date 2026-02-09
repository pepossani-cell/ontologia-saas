---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: PROCEDURES
domain: CLÍNICO
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2022-08-05"
  end: "2026-01-29"
  status: ACTIVE
total_records: 7679963

direct_dependencies:
  - PATIENTS            # patient_id
  - USERS               # user_id
  - PROCEDURE_TYPES     # procedure_type_id
  - TIME_SLOTS          # time_slot_id (muito esparso ~2.25%)

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents:
  - PROCEDURE_COMMISSIONS
  - PROCEDURE_CHECKOUTS

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents:
  - BUDGETS_METADATA_PROCEDURES_V1   # View em POSSANI_SANDBOX

failure_modes:
  - drift_temporal_volume      # Saltos de volume indicam migrações/importações
  - amounts_in_centavos        # AMOUNT em centavos (dividir por 100)
  - done_at_inverted           # done_at < created_at é comum (importação)
  - done_at_sentinel           # done_at = 0001-02-24 (valor sentinela)
  - time_slot_very_sparse      # time_slot_id ~97.75% NULL
  - user_id_sparse             # user_id ~67.57% NULL
  - import_spikes              # Picos de criação = importação de sistema legado

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/PROCEDURES.md"
drill_down_triggers:
  - "domínios de TOOTH e TOOTH_SURFACES"
  - "drift temporal mensal"
  - "query de detecção de spikes de importação"
  - "consistência com BUDGETS_METADATA_PROCEDURES_V1"
---

# PROCEDURES

> **Registros clínicos de procedimentos odontológicos.** Grão por procedure_id (não existe "plano de tratamento" como entidade separada).

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `procedures` |
| Query canônica | `queries/origin/dash_production_procedures.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por `procedure_id` (`procedures.id`)
- **O que é**: registro clínico associado a um paciente (não é orçamento — para isso, use BUDGETS)
- **Lifecycle (STATUS)**:
  - `pending` → procedimento a fazer
  - `done` → procedimento realizado
  - `existed` → histórico importado de sistema legado

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `clinic_id` | NUMBER | N | 0% | FK para clínica |
| `patient_id` | NUMBER | Y | ~0% | FK para paciente |
| `procedure_type_id` | NUMBER | N | 0% | FK para tipo de procedimento |
| `status` | TEXT | N | 0% | `pending`, `done`, `existed` |
| `amount` | NUMBER | Y | 0.14% | Valor **em centavos** |
| `done_at` | TIMESTAMP_NTZ | Y | ~8% preenchido | Data de realização |
| `time_slot_id` | NUMBER | Y | **97.75%** | Link com agenda (muito esparso!) |
| `user_id` | NUMBER | Y | **67.57%** | Profissional responsável (esparso) |

---

## Armadilhas / Guardrails

> [!CAUTION]
> **SEMPRE segmentar importado vs natural:**
> Picos de criação em dias específicos = importação de sistema legado. Usar flag `is_imported` em análises.

> [!WARNING]
> **`done_at` pode ser ANTES de `created_at`:**
> Isso indica importação (procedimento realizado no passado, importado depois).
> Para análises de produção, preferir `done_at` (quando válido) em vez de `created_at`.

> [!WARNING]
> **`done_at` tem sentinela:**
> Valor `0001-02-24` é sentinela. Filtrar `done_at >= '2000-01-01'` em análises de conclusão.

> [!WARNING]
> **`time_slot_id` é MUITO esparso (~98% NULL):**
> NÃO use para reconstruir agenda. Para agenda, use `TIME_SLOTS` diretamente.

> [!WARNING]
> **AMOUNT em centavos:**
> Dividir por 100 para obter valor em reais. Zeros (~44% dos não-nulos) = sem preço cadastrado.

---

## Distribuição de STATUS

| Status | Contagem | % |
|--------|----------|---|
| done | 3.912.570 | 52% |
| pending | 3.579.665 | 48% |
| existed | 18.252 | 0.2% |

---

## Detecção de Importação

Para separar dados **importados** (migração) vs **naturais** (uso orgânico):

```sql
-- Heurística simplificada
is_imported = IFF(
  status = 'existed'
  OR (done_at IS NOT NULL AND done_at >= '2000-01-01'
      AND DATEDIFF('day', done_at, created_at) > 30),
  TRUE, FALSE
)
```

Para método robusto, usar: `queries/audit/procedures_import_spikes_by_clinic.sql`

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de registros | ~7.68M |
| Período | 2022-08-05 → 2026-01-29 |
| Nulls em `patient_id` | ~0% (16 registros) |
| Nulls em `clinic_id` | 0% |
| Nulls em `time_slot_id` | 97.75% |
| Nulls em `user_id` | 67.57% |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação inicial via Snowflake. Janelas temporais e stats confirmados. |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [PROCEDURES.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/PROCEDURES.md).

Consulte o original se você precisar:
- [ ] **Domínios de TOOTH e TOOTH_SURFACES**: top-30 valores
- [ ] **Drift temporal mês-a-mês**: tabela com volume, clínicas, pacientes, amounts
- [ ] **Query de detecção de spikes de importação**: SQL robusto por clínica
- [ ] **Consistência com BUDGETS_METADATA_PROCEDURES_V1**: match rates
- [ ] **METADATA paths**: chaves observadas e cobertura
