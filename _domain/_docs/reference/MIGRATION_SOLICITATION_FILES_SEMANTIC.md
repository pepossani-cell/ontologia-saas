---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: MIGRATION_SOLICITATION_FILES
domain: ONBOARDING
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2024-11-04"
  end: "2026-01-21"
  status: ACTIVE
total_records: 7599

direct_dependencies:
  - CLINICS           # clinic_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents:
  - MIGRATION_SOLICITATIONS # clinic_id (relação lógica)

failure_modes:
  - analysis_limbo           # Categoria 'other_categories' fica presa em 'analyzing' (99% de taxa de não-processamento)
  - silent_errors            # 'analyzing' pode mascarar arquivos corrompidos ou não mapeados
  - short_retention          # Janela histórica curta (começa em Nov/2024)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/MIGRATION_SOLICITATION_FILES.md"
drill_down_triggers:
  - "taxa de sucesso por categoria (Pacientes > Financeiro)"
  - "gargalo de 'other_categories'"
  - "classificação de erros (error_file)"
---

# MIGRATION_SOLICITATION_FILES

> **Arquivos de Migração.** Detalhe técnico dos pacotes de dados processados.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `migration_solicitation_files` |
| Query canônica | `queries/origin/dash_production_migration_solicitation_files.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por arquivo.
- **Categorias Críticas**:
  1. `patients`: Alta taxa de sucesso (~67%). O dado mais básico.
  2. `financial_registries`: Sucesso moderado (~55%). Mais complexo.
  3. `other_categories`: **Buraco Negro**. 1292 arquivos presos em `analyzing` contra apenas 7 finalizados.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `clinic_id` | NUMBER | Y | 0% | FK para a clínica |
| `category` | TEXT | Y | 0% | Tipo de dado |
| `status` | TEXT | Y | 0.08% | `analyzing`, `finished`, `canceled` |
| `problem_type` | TEXT | Y | 90% | `error_file`, `contact_required` |

---

## Armadilhas / Guardrails

> [!DANGER]
> **Categoria 'Other':**
> Arquivos classificados como `other_categories` praticamente não são processados. Ideal para investigar oportunidades de novos importadores.

> [!WARNING]
> **Erro Genérico:**
> O tipo `error_file` é o erro mais comum (529 casos), mas é genérico. Exige investigação manual do arquivo.

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [MIGRATION_SOLICITATION_FILES.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/MIGRATION_SOLICITATION_FILES.md).

Consulte o original se você precisar:
- [ ] **Estatísticas de Erro**: detalhamento de tipos de falha
- [ ] **Métricas de Cancelamento**: razões declaradas
