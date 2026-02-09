# Referencia — `SOURCE_DASH_CANCELLATION_REQUESTS_CORRECTED_V1`

Fonte: `CAPIM_DATA_DEV.POSSANI_SANDBOX.SOURCE_DASH_CANCELLATION_REQUESTS_CORRECTED_V1`
DDL: `queries/views/create_view_source_dash_cancellation_requests_corrected_v1.sql`

## O que e
View de consumo que **corrige** o motivo de cancelamento no periodo anomalo em que `other` foi registrado como `price`.

## Regra de correcao (confirmada)
- **Janela**: `cancellation_created_at` < **2025-09-03**
- **Transformacao**: substituir `"price"` e `"preco"` por `"other"` em `cancellation_reasons`.
- **Campos adicionais**:
  - `cancellation_reason_fix_applied` (BOOLEAN)
  - `cancellation_reasons_corrected` (TEXT)

## Uso recomendado
- Analises de distribuicao de motivos devem usar `cancellation_reasons_corrected`.
- Para auditoria/linha crua, use `SOURCE_DASH_CANCELLATION_REQUESTS` (sem correcao).
