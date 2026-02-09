---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: BUDGETED_PROCEDURES
domain: ORÇAMENTO
grain: id
trust_level: DEPRECATED_AS_SOURCE # Preferir METADATA_PROCEDURES
last_verified: 2026-01-29
temporal_window:
  start: "2022-09-16"
  end: "2026-01-29"
  status: ACTIVE
total_records: 1178124

direct_dependencies:
  - BUDGETS           # budget_id
  - PROCEDURES        # procedure_id
  - CLINICS           # clinic_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents:
  - BUDGETS_METADATA_PROCEDURES_V1 # View recomendada (substituta)

failure_modes:
  - low_coverage             # Apenas 83.2% dos budgets com procedimentos estão nesta tabela
  - legacy_code_column       # Campo CODE é 100% nulo (descontinuado)
  - metadata_superiority     # Metadata em BUDGETS tem 99.9% de cobertura e mais atributos

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/BUDGETED_PROCEDURES.md"
drill_down_triggers:
  - "reconciliação de itens de orçamento vs procedimentos técnicos"
  - "análise de face dos dentes (tooth/tooth_surfaces)"
---

# BUDGETED_PROCEDURES

> **Itens de Linha do Orçamento.** Representa os procedimentos planejados dentro de um plano de tratamento.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `budgeted_procedures` |
| Query canônica | `queries/origin/dash_production_budgeted_procedures.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por item orçado.
- **Relacionamento**: Liga um orçamentos (`budget_id`) aos procedimentos técnicos correspondentes (`procedure_id`).
- **Anatomia**: Contém as informações de dente (`tooth`) e faces dentárias (`tooth_surfaces`) informadas no momento do planejamento.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `budget_id` | NUMBER | Y | 0% | FK para o orçamento pai |
| `procedure_id` | NUMBER | Y | 0% | FK para a entidade PROCEDURES |
| `amount` | NUMBER | Y | 0.3% | Valor do item em centavos |
| `tooth` | TEXT | Y | 22% (vazio) | Identificação do dente (FDI) |
| `tooth_surfaces` | TEXT | Y | 2.7% | Faces dentárias (M, O, D, V, L) |

---

## Armadilhas / Guardrails

> [!DANGER]
> **BAIXA COBERTURA (83.2%):**
> Esta tabela possui um gap significativo de dados em relação à realidade dos orçamentos. Não a utilize para cálculos de faturamento ou volumetria de planos de tratamento.

> [!IMPORTANT]
> **FONTE RECOMENDADA:**
> Use a view `BUDGETS_METADATA_PROCEDURES_V1`. Ela extrai os itens diretamente do JSON de metadata do orçamento, garantindo 99.9% de cobertura e maior fidelidade aos dados atuais.

---

## Anatomia Dentária (Valores Comuns)

- `entire_arch`: Arco completo.
- `upper_arch` / `lower_arch`: Arcos superior/inferior.
- `11`, `46`, `36`: Notação FDI para dentes específicos.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de Itens | ~1.17M |
| Budgets Alcançados | ~381K |
| Janela Temporal | Set/2022 → Jan/2026 |

---

## Histórico de Validação

| Data | Observação |
|------|------------|
| 2026-01-29 | Validação de cobertura confirmou a superioridade da extração via metadata. |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [BUDGETED_PROCEDURES.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/BUDGETED_PROCEDURES.md).

Consulte o original se você precisar:
- [ ] **Lista completa de Top 30 `tooth`**: frequências por dente
- [ ] **Estatísticas de drift mensal**: evolução da volumetria de itens
- [ ] **Queries de Reconciliação**: SQL para bater `amount` vs `budgets.total_amount`
