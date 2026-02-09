---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: SIGNED_DOCUMENTS
domain: DOCUMENTOS
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2023-05-08"
  end: "2026-01-21"
  status: ACTIVE
total_records: 118922

direct_dependencies:
  - DOCUMENTS         # document_id
  - CLINICS           # clinic_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents:
  - DOCUMENT_SIGNERS  # signed_document_id

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - external_status_sync     # Status 'running' pode ficar "pendurado" se o webhook falhar
  - generation_failure       # generation_status='failed' (~2.1%) indica erro na criação do PDF assinável
  - loose_coupling_docs      # ~1.2% não tem link com DOCUMENTS (documentos órfãos ou legados)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/SIGNED_DOCUMENTS.md"
drill_down_triggers:
  - "taxa de sucesso de assinaturas (closed vs canceled)"
  - "distribuição por tipo (Anamnesis vs Document)"
  - "integração com provedor (Docksign)"
---

# SIGNED_DOCUMENTS

> **Envelope de Assinatura.** Representa o processo de coleta de assinaturas digitais para um documento. Gerencia o estado do "envelope" no provedor externo (Docksign).

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `signed_documents` |
| Query canônica | `queries/origin/dash_production_signed_documents.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por envelope de assinatura.
- **Provedor**: Docksign.
- **Relacionamento**: Linka um objeto `DOCUMENT` ao processo de assinatura externa.
- **Tipos**:
  - `Anamnesis`: Fichas de anamnese.
  - `Document`: Contratos e termos gerais.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `document_id` | NUMBER | Y | 0% | FK para o documento original |
| `clinic_id` | NUMBER | Y | 0% | FK para a clínica |
| `external_status` | TEXT | Y | 0.2% | Status no provedor (`closed`, `running`, `canceled`) |
| `generation_status` | TEXT | Y | 0% | Status da geração do arquivo (`finished`, `failed`) |
| `document_type` | TEXT | Y | 0% | Tipo de negócio (`Anamnesis`, `Document`) |

---

## Status do Envelope

| Status | Significado |
|--------|-------------|
| `closed` | Todos assinaram. Processo concluído. |
| `running`| Em aberto. Aguardando assinaturas. |
| `canceled`| Cancelado ou invalidado. |

---

## Armadilhas / Guardrails

> [!WARNING]
> **Generation Failed:**
> Se `generation_status` for `failed`, o envelope nem chegou a ser enviado corretamente para assinatura. Filtrar esses casos em análises de conversão.

> [!NOTE]
> **Link com Documento:**
> 98.8% dos registros apontam para uma linha válida em `DOCUMENTS`. A quebra geralmente ocorre em tipos de documento não persistidos ou fluxos de teste.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de Envelopes | ~119K |
| Taxa de Sucesso (Closed) | ~54% |
| Taxa de Cancelamento | ~30% |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [SIGNED_DOCUMENTS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/SIGNED_DOCUMENTS.md).

Consulte o original se você precisar:
- [ ] **Análise detalhada de Status**: contagens exatas de running/canceled
- [ ] **Mapeamento de Tipos**: como Anamnesis se relaciona com UploadFile
- [ ] **Drift Temporal**: crescimento mensal de envelopes
