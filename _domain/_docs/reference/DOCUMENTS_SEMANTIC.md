---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: DOCUMENTS
domain: DOCUMENTOS
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2022-08-05"
  end: "2026-01-21"
  status: ACTIVE
total_records: 1494299

direct_dependencies:
  - CLINICS           # clinic_id
  - PATIENTS          # patient_id
  - USERS             # user_id (optional author)

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents:
  - SIGNED_DOCUMENTS  # document_id

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - high_author_nulls        # user_id é nulo em 85% dos casos
  - unstructured_names       # Nomes de arquivo são livres e variados (origem WhatsApp, Scans, etc.)
  - polymorphic_complexity   # documentable_type define a semântica real do arquivo

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/DOCUMENTS.md"
drill_down_triggers:
  - "análise de mídia clínica (fotos e raios-x)"
  - "fluxo de digitalização de legados (scans)"
  - "origem de arquivos (WhatsApp vs Upload direto)"
---

# DOCUMENTS

> **Repositório de Arquivos.** Centraliza documentos gerados (PDFs de sistema) e uploads (Mídia Clínica e Scans).

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `documents` |
| Query canônica | `queries/origin/dash_production_documents.sql` |

---

## Semântica de Negócio (Deep Dive)

- **Grão**: 1 linha por arquivo.
- **Tipos de Upload (Análise de 20k amostras):**
  1. **Mídia Clínica (88%)**: Fotos intraorais, Panorâmicas, Periapicais. Extensões `jpg`, `jpeg`, `png` dominam.
  2. **Origem WhatsApp**: Grande volume de nomes padrão `image-20...` ou `whatsapp...`, indicando fluxo informal de captura.
  3. **Arquivo Morto / Adm**: Scans de contratos antigos (`contrato assinado`), documentos pessoais (`cnh`, `rg`) e fichas de anamnese (`anamnese`).

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `name` | TEXT | Y | 0% | Nome do arquivo (Rico semanticamente) |
| `documentable_type` | TEXT | Y | 0.04% | `UploadFile`, `Budget`, `Prescription` |
| `user_id` | NUMBER | Y | **84.9%** | Autor (Baixa confiabilidade) |

---

## Armadilhas / Guardrails

> [!NOTE]
> **Inferência por Nome:**
> O campo `name` é a melhor fonte para classificar uploads, já que não há um campo estruturado "categoria de imagem". Procure por termos como "raio", "pano", "foto", "contrato".

> [!WARNING]
> **Autoria:**
> `user_id` é pouco confiável. Para saber quem fez o upload, muitas vezes é necessário cruzar logs de auditoria (não presentes nesta tabela).

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de Documentos | ~1.5M |
| Uploads (UploadFile) | ~47% |
| Imagens (Est.) | ~88% dos Uploads |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [DOCUMENTS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/DOCUMENTS.md).

Consulte o original se você precisar:
- [ ] **Lista de Extensões**: distribuição detalhada de tipos de arquivo
- [ ] **Top Termos em Nomes**: nuvem de palavras de uploads
