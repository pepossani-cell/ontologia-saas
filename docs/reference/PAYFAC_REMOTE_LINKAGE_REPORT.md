# PAYFAC ↔ REMOTE linkage (report v1)

Fonte:
- `CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS`
- `DASH_PRODUCTION.REMOTE_TRANSACTIONS`
- Query canônica (auditoria): `queries/audit/relationships/payfac_remote_linkage_v1.sql`
- view: `PAYFAC_REMOTE_LINKAGE_V1`
- View DDL: `queries/views/financial_ops/create_view_payfac_remote_linkage_v1.sql`

## Visao geral
- status de populacao (heuristica, fontes): **ativa**
  - max `PAYFAC_TRANSACTIONS.payfac_transaction_created_at`: **2026-01-20**
  - max `REMOTE_TRANSACTIONS.updated_at`: **2026-01-21**
- para analises historicas, o report continua util mesmo se houver descontinuidade futura.

## Objetivo
Construir um pareamento probabilistico entre payfac e remote, dado que nao existe ID compartilhado.

## Quando usar (e quando NÃO usar) — contexto novo
Por alinhamento desta thread: `CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS` é **Capininha-only** (Capim como subcredenciadora). Logo:
- **Não use este linkage** para decidir “se uma clínica tem/teve Capininha” ou para definir “atividade Capininha” em janela.  
  Para isso, `PAYFAC_TRANSACTIONS` já é canônico.
- **Use este linkage** apenas quando você precisa **amarrar Payfac ao mundo SaaS**:
  - obter `remote_transaction_id` / `point_of_sale_id`
  - conectar a `POINTS_OF_SALE.source` e trilha `financial_ops` (quando existir)

> Nota de arquitetura (Metabase/BI): a view `CAPIM_DATA_DEV.POSSANI_SANDBOX.PAYFAC_REMOTE_LINKAGE_V1` pode não ser um bom contrato de BI. Se esse join virar dependência de painel, prefira portar/materializar o linkage para um schema governado/estável.

## Fontes canônicas (recomendação)
- **Payfac (transações)**: prefira `CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS` (ver `docs/reference/PAYFAC_TRANSACTIONS.md`).
  - `SOURCE_STAGING.SOURCE_PAYFAC_TRANSACTIONS` é mirror de ingestão (útil para debugging; contém `_DLT_*`).
- **Remote (transações remotas)**: `CAPIM_DATA.DASH_PRODUCTION.REMOTE_TRANSACTIONS` (ver `docs/reference/REMOTE_TRANSACTIONS.md`).
- **Clínicas (enriquecimento)**:
  - BI-safe: `CAPIM_DATA.CAPIM_ANALYTICS.CLINICS` (spells SaaS, flags como `has_capim_pos`, etc.)
  - (opcional) snapshots em `CAPIM_DATA_DEV.POSSANI_SANDBOX.*` são úteis para exploração, mas evitar como dependência de BI.

## Regra de linkage (score)
Regras usadas:
- mesma `clinic_id`
- data igual ou +/- 1 dia
- `amount` compatível assumindo **payfac em reais** e **remote em centavos** (x100)
- score:
  - amount exato = +3 (tolerancia 1 centavo = +2; 5 centavos = +1)
  - method match = +2
  - brand match = +2
  - mesma data = +1

Escolha final: melhor par por `payfac_transaction_id` (maior score, menor diff, menor date_diff).

## Resultados (best match por payfac)
- matches: **35.645**
- payfac ids cobertos: **35.645** (**99,18%** do total payfac)
- remote ids cobertos: **31.107** (**31,54%** do total remote)
- matches 1:1 (bidirecional): **31.071**
- score >= 6: **34.346**
- score >= 5: **35.092**
- score >= 4: **35.324**

## Como isso conecta Payfac ↔ POS ↔ Financial Ops
Não existe join determinístico entre Payfac e o “mundo POS” (SaaS) por ID. O caminho recomendado é:

1) **Payfac → Remote (linkage heurístico)**  
`PAYFAC_REMOTE_LINKAGE_V1` entrega `remote_transaction_id` para cada `payfac_transaction_id` (quando há match).

2) **Remote → POS (determinístico)**  
`DASH_PRODUCTION.REMOTE_TRANSACTIONS.point_of_sale_id = DASH_PRODUCTION.POINTS_OF_SALE.id`

3) **Remote → financial_ops (parcial, mas determinístico quando existe)**  
`DASH_PRODUCTION.FINANCIAL_REGISTRIES.remote_transaction_id = DASH_PRODUCTION.REMOTE_TRANSACTIONS.id`  
e então:
- `DASH_PRODUCTION.FINANCIAL_OPERATIONS.financial_registry_id = DASH_PRODUCTION.FINANCIAL_REGISTRIES.id`
- `DASH_PRODUCTION.PAYMENT_STATEMENTS.financial_operation_id = DASH_PRODUCTION.FINANCIAL_OPERATIONS.id`

4) **POS → taxas por bandeira (se necessário)**  
Via `CARD_BRAND_FEES.point_of_sale_id = POINTS_OF_SALE.id` (ver `docs/reference/CARD_BRAND_FEES.md`).

> Guardrail: para análises que exigem alta precisão (ex.: auditoria), use somente pares com `IS_BIDIRECTIONAL_BEST = TRUE AND MATCH_QUALITY = 'high'`.

## Como usar
High confidence:
```sql
SELECT *
FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.PAYFAC_REMOTE_LINKAGE_V1
WHERE IS_BIDIRECTIONAL_BEST
  AND MATCH_QUALITY = 'high';
```

Exploratorio:
```sql
SELECT *
FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.PAYFAC_REMOTE_LINKAGE_V1;
```
