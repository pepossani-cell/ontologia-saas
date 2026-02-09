# CLINICS (ECOSYSTEM.CLINICS) — Referência Técnica (SAAS-owned)

> **Related Semantic**: [`CLINICS_SEMANTIC.md`](../../_domain/_docs/reference/CLINICS_SEMANTIC.md)

## Objetivo

Referência técnica (agentic) para a entidade **`ECOSYSTEM.CLINICS`** sob governança do domínio **SAAS**.

Esta referência é **intencionalmente mínima**: o objetivo é fornecer um ponto estável de consulta (PK, colunas-chave, origem) sem acoplar o FINTECH a detalhes voláteis.

## Fonte (Snowflake)

- **Tabela principal**: `CAPIM_DATA.CAPIM_ANALYTICS.CLINICS`
- **PK**: `CLINIC_ID`
- **Timestamp principal (ingest/cadastro)**: `CLINIC_CREATED_AT`

## Campos canônicos mínimos (contrato)

> Nota: a lista exata de colunas pode ser extensa (tabela wide). O “contrato mínimo” é o conjunto de chaves/invariantes e atributos amplamente estáveis.

- `CLINIC_ID` (PK / join key cross-domain)
- `CLINIC_CREATED_AT` (contexto temporal de criação/cadastro; não é “evento de negócio” universal)
- `CLINIC_NAME` (texto; pode variar)
- `CLINIC_CITY`, `CLINIC_UF` (localização agregada; preferir evitar endereço completo fora de necessidade explícita)
- `CLINIC_DOCUMENT` / `CLINIC_DOCUMENT_TYPE` (sensível; usar com cuidado)

## Observações de sensibilidade (PII)

- A entidade pode conter **PII** (ex.: documento, emails, telefones, nomes).
- Para consumo analítico padrão, preferir dimensões já “curadas” (ex.: `ECOSYSTEM.CLINIC_DIM_V1`) quando existirem.

