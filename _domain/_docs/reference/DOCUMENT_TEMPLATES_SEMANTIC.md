---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: DOCUMENT_TEMPLATES
domain: DOCUMENTOS
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2024-07-30"
  end: "2026-01-21"
  status: ACTIVE
total_records: 9383

direct_dependencies:
  - CLINICS           # clinic_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents:
  - DOCUMENTS         # Gera documentos (CustomDocument) baseados no template

failure_modes:
  - high_discard_rate        # ~23% de descarte (templates temporários ou erros de edição)
  - content_bloat            # Campo 'content' armazena HTML/Texto grande (avg ~2.8k chars, max 17k)
  - indirect_linkage         # Não há FK direta nos DOCUMENTS gerados; vínculo é lógico/implícito

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/DOCUMENT_TEMPLATES.md"
drill_down_triggers:
  - "análise semântica de templates (atestados vs contratos)"
  - "uso de variáveis dinâmicas (placeholders)"
  - "volumetria de criação de modelos personalizados"
---

# DOCUMENT_TEMPLATES

> **Modelos de Documento.** Gabaritos configurados pela clínica para gerar documentos padronizados.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `document_templates` |
| Query canônica | `queries/origin/dash_production_document_templates.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por modelo.
- **Propósito**: Segurança Jurídica e Instrução Clínica.
- **Categorias Principais** (Deep Dive Text Mining):
  1. **Segurança Jurídica**: Termos de Consentimento (`TCLE`) e Contratos de Prestação de Serviço.
  2. **Instrução**: Recomendações Pós-Operatórias, Cuidados.
  3. **Rotina**: Atestados, Receituários, Encaminhamentos.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `name` | TEXT | Y | 0% | Nome interno |
| `title` | TEXT | Y | 0% | Título impresso (ex: "Atestado Médico") |
| `content` | TEXT | Y | 0% | HTML rico com Placeholders ({{nome}}, etc.) |
| `default` | BOOLEAN | Y | 0% | Flag de modelo padrão |

---

## Análise de Conteúdo (Deep Dive)

- **Formato**: HTML rico (tags `<p>`, `&nbsp;`).
- **Tamanho**: Média de 2.800 caracteres. Contratos chegam a 17.000 caracteres.
- **Termos Frequentes**:
  - `termo`, `consentimento` (Top 1)
  - `contrato`, `prestação`, `serviço`
  - `atestado`, `afastamento`
  - `orientações`, `cuidados`

---

## Armadilhas / Guardrails

> [!CAUTION]
> **Payload Pesado:**
> O campo `content` é extenso. Evite `SELECT *` em grandes volumes.

> [!NOTE]
> **Variáveis Dinâmicas:**
> Os templates usam sintaxe de chaves duplas (`{{patient.name}}`) ou placeholders legados para injeção de dados. O parser de documentos utiliza essas marcações para gerar o PDF final.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de Templates | ~9.4K |
| Taxa de Descarte | ~23% |
| Clínicas com Templates | ~1.3K |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [DOCUMENT_TEMPLATES.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/DOCUMENT_TEMPLATES.md).

Consulte o original se você precisar:
- [ ] **Estatísticas Detalhadas de Texto**: contagem de palavras e tokens
- [ ] **Lista de Placeholders**: variáveis mais utilizadas
