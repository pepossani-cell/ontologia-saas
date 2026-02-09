---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: ANNOTATIONS
domain: CLÍNICO
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2022-09-21"
  end: "2026-01-29"
  status: ACTIVE
total_records: 1531936

direct_dependencies:
  - CLINICS           # clinic_id
  - PATIENTS          # patient_id
  - USERS             # user_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - sentinel_created_at      # created_at possui valores 0001-... e 7201-...
  - substitute_observations  # Substituiu a entidade OBSERVATIONS gradualmente
  - content_overlap          # Mistura clínico, financeiro e agenda
  - html_encoding_noise      # comments contém entidades HTML (ex: &#43; = +)
  - unbilled_services_proxy  # 45% dos pacientes com 'limpeza' NÃO possuem procedimentos oficiais (manutenção informal)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/ANNOTATIONS.md"
drill_down_triggers:
  - "classificação heurística de temas (conteúdo)"
  - "termos usados na busca de categorias"
  - "relação histórica com OBSERVATIONS"
---

# ANNOTATIONS

> **Anotações de pacientes em texto livre.** Notas genéricas registradas por profissionais.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `annotations` |
| Query canônica | `queries/origin/dash_production_annotations.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por `id`
- **Conteúdo**: Campo aberto (`comments`). 100% preenchido. Contem ruído de encoding HTML (ex: `&#43;`).
- **Faces Dentárias**: Principal fonte de mapeamento anatômico manual (ex: "mesial", "oclusal").
- **Transição Temporal**: Substituiu gradualmente a entidade `OBSERVATIONS` a partir de 2025.
- **Categorização Heurística**:
  - 49% Clínico/Procedimento
  - 10% Agenda/Comparecimento
  - 6.6% Financeiro/Orçamento

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `clinic_id` | NUMBER | Y | 0% | FK para clínica |
| `patient_id` | NUMBER | Y | 0% | FK para paciente |
| `user_id` | NUMBER | Y | 0% | FK para autor (profissional) |
| `comments` | TEXT | Y | 0% | Conteúdo da anotação (incluído ruído HTML e faces de dentes) |
| `updated_at` | TIMESTAMP_NTZ | Y | 0% | Melhor proxy temporal (devido a sentinelas no created_at) |

---

## Armadilhas / Guardrails

> [!CAUTION]
> **Sentinelas em `created_at`:**
> `created_at` possui valores inválidos (`0001-...`, `7201-...`). **Use `updated_at` como proxy temporal principal** para análises cronológicas.

> [!NOTE]
> **Propósito Amplo:**
> Assim como EVOLUTIONS, anotações não são estritamente clínicas. Podem conter avisos sobre dívidas ou agendamentos.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de registros | ~1.53M |
| Clínicas distintas | ~4.5K |
| Período (via updated) | 2022-09-21 → 2026-01-29 |
| Descartados (`discarded_at` IS NOT NULL) | 10.29% |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação inicial via Snowflake. Janelas temporais e stats confirmados. |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [ANNOTATIONS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/ANNOTATIONS.md).

Consulte o original se você precisar:
- [ ] **Classificação heurística completa**: temas por período
- [ ] **Lista de termos/keywords**: para replicar filtros de conteúdo
- [ ] **Contexto histórico**: relação técnica com a tabela `observations`
- [ ] **Audit de Faturamento**: query de match rate com PROCEDURES

---

## Queries de Auditoria

### Match Rate: ANNOTATIONS vs PROCEDURES
Auditando inconsistência de faturamento para pacientes com registro de "limpeza".

```sql
WITH patients_with_limpeza AS (
    SELECT DISTINCT patient_id
    FROM CAPIM_DATA.DASH_PRODUCTION.annotations
    WHERE comments ILIKE '%limpeza%'
      AND patient_id IS NOT NULL
),
patient_stats AS (
    SELECT 
        l.patient_id,
        EXISTS (SELECT 1 FROM CAPIM_DATA.DASH_PRODUCTION.procedures p WHERE p.patient_id = l.patient_id) as has_procedure
    FROM patients_with_limpeza l
)
SELECT 
    COUNT(*) as total_patients_limpeza,
    COUNT(CASE WHEN has_procedure THEN 1 END) as patients_with_proc,
    ROUND(100.0 * COUNT(CASE WHEN has_procedure THEN 1 END) / COUNT(*), 2) as pct_coverage
FROM patient_stats
```
