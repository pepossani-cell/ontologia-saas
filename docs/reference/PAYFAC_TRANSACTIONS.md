# PAYFAC_TRANSACTIONS

Fonte: `capim_data.CAPIM_ANALYTICS.payfac_transactions`
Query canônica: `queries/origin/capim_analytics_payfac_transactions.sql`

## Escopo do dataset (contexto novo)
Por definição de negócio (alinhamento desta thread), `CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS` armazena **apenas transações da Capininha** (Capim atuando como **subcredenciadora**).  
Implicação:
- Para “**atividade Capininha**” em uma janela, **Payfac é fonte canônica** (cada linha já é Capininha).
- Para “**vínculo** com Capininha” (snapshot), use `CAPIM_DATA.CAPIM_ANALYTICS.CLINICS.has_capim_pos` (não é temporal).

## Fonte canônica e uso
- **Canônica (recomendada)**: `CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS` (este doc).
- **Mirror de ingestão (debugging)**: `CAPIM_DATA.SOURCE_STAGING.SOURCE_PAYFAC_TRANSACTIONS` (ver `docs/reference/SOURCE_PAYFAC_TRANSACTIONS.md`).
  - Observação: os datasets são (até onde observado) equivalentes em conteúdo; o staging contém colunas `_DLT_*`.

## Schema
| COLUMN_NAME | DATA_TYPE | IS_NULLABLE | ORDINAL_POSITION |
|---|---|---|---|
| PAYFAC_TRANSACTION_ID | NUMBER | YES | 1 |
| CLINIC_ID | NUMBER | YES | 2 |
| PAYFAC_TRANSACTION_CREATED_AT | TIMESTAMP_NTZ | YES | 3 |
| PAYFAC_TRANSACTION_DATE | DATE | YES | 4 |
| CARD_BRAND | TEXT | YES | 5 |
| CARD_HOLDER | TEXT | YES | 6 |
| PAYMENT_METHOD | TEXT | YES | 7 |
| TRANSACTION_AMOUNT | NUMBER | YES | 8 |
| INSTALLMENTS | NUMBER | YES | 9 |
| STATUS | TEXT | YES | 10 |

## Visao geral
- linhas: **75.292** (ids distintos = **75.267**)
- janela `payfac_transaction_created_at`: **2025-05-02** → **2026-01-25**
- janela `payfac_transaction_date`: **2025-05-02** → **2026-01-25**

- status de populacao (heuristica, base `PAYFAC_TRANSACTION_CREATED_AT`): **ativa** (max=2026-01-25)
## Perfil por coluna (nulos)
| column | null_count | null_pct |
|---|---|---|
| payfac_transaction_id | 0 | 0.00 |
| clinic_id | 0 | 0.00 |
| payfac_transaction_created_at | 0 | 0.00 |
| payfac_transaction_date | 0 | 0.00 |
| card_brand | 0 | 0.00 |
| card_holder | 0 | 0.00 |
| payment_method | 0 | 0.00 |
| transaction_amount | 0 | 0.00 |
| installments | 0 | 0.00 |
| status | 0 | 0.00 |

## Dominios (TEXT)

### CARD_BRAND
| VALUE | CNT |
|---|---|
| MASTERCARD | 13.903 |
| VISA | 8.089 |
| MASTERCARD DEBITO | 4.113 |
| VISA ELECTRON NACIO | 2.808 |
| PIX | 2.088 |
| ELO CREDITO | 1.521 |
| ELO DEBITO | 1.351 |
| VISA ELECTRON | 1.124 |
| MAESTROCP | 709 |
| AMEX | 143 |
| ELO VISA DEBITO | 69 |
| ELO VISA CREDITO | 29 |
| VERDECARD CREDITO | 1 |
| CABAL DEBITO | 1 |
| HIPERCARD | 1 |

### PAYMENT_METHOD
| VALUE | CNT |
|---|---|
| credit | 23.686 |
| debit | 10.176 |
| pix | 2.088 |

### STATUS
| VALUE | CNT |
|---|---|
| processed | 32.422 |
| denied | 2.993 |
| canceled | 453 |
| undone | 80 |
| pending | 2 |

## Amounts
### TRANSACTION_AMOUNT (raw)
| MIN | MAX | AVG | P50 | P90 | P99 | ZERO | NEGATIVE | FRACTIONAL |
|---|---|---|---|---|---|---|---|---|
| 0,00 | 5.000.000,00 | 990,59 | 250,00 | 2.000,00 | 8.947,91 | 116 | 0 | 2.247 |

Observacoes:
- valores fracionarios existem (2.247 linhas), indicando escala possivelmente nao-centavos.
- `payfac_transaction_id` nao e totalmente unico (35.941 distintos em 35.950 linhas).

## Duplicidade de IDs
- **9 IDs duplicados**, com **2 linhas cada** (duplicatas exatas).
- A duplicidade **se repete** em `SOURCE_STAGING.SOURCE_PAYFAC_TRANSACTIONS`.
- Nao ha variacao nos campos entre as linhas duplicadas (mesmo `clinic_id`, datas, amount, status, etc.).

## Regra sugerida de deduplicacao
Se a base de origem for a `CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS`, deduplicar por `payfac_transaction_id` mantendo a linha mais recente por `payfac_transaction_created_at`:

```sql
SELECT *
FROM (
    SELECT
        t.*,
        ROW_NUMBER() OVER (
            PARTITION BY t.PAYFAC_TRANSACTION_ID
            ORDER BY t.PAYFAC_TRANSACTION_CREATED_AT DESC
        ) AS rn
    FROM capim_data.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS t
)
WHERE rn = 1;
```

Se a origem for `SOURCE_STAGING.SOURCE_PAYFAC_TRANSACTIONS`, a mesma regra se aplica.

## Drift temporal (todos os meses)
| MONTH | CNT | AMOUNT_P50 | AMOUNT_P90 | AMOUNT_P99 |
|---|---|---|---|---|
| 2025-05-01 | 35 | 1,00 | 1,00 | 65,52 |
| 2025-06-01 | 179 | 80,00 | 456,00 | 2.658,24 |
| 2025-07-01 | 897 | 175,00 | 1.300,00 | 7.252,00 |
| 2025-08-01 | 1.995 | 200,00 | 1.584,00 | 7.500,00 |
| 2025-09-01 | 6.086 | 220,85 | 1.900,00 | 10.000,00 |
| 2025-10-01 | 12.184 | 250,00 | 1.997,14 | 8.925,72 |
| 2025-11-01 | 14.574 | 300,00 | 2.102,00 | 8.716,71 |

## Relacao com REMOTE_TRANSACTIONS (exploratorio)
Hipotese de escala: `remote_transactions.amount` em centavos e `payfac_transactions.transaction_amount` em reais.

### Tests de match (clinic_id + data + amount)
| match_type | matches | payfac_ids | remote_ids |
|---|---|---|---|
| date + amount (sem escala) | 213 | 204 | 188 |
| date + amount * 100 | 50.863 | 34.256 | 32.613 |
| date + amount * 100 + payment_method | 3.106 | 2.055 | 2.061 |
| date + amount * 100 + card_brand | 25.158 | 20.816 | 20.667 |

Cobertura (date + amount * 100):
- payfac ids cobertos: **95,31%**
- remote ids cobertos: **33,06%**

### Ambiguidade
Mesmo com `payment_method` ou `card_brand`, o join segue **N:N**:
- `payment_method`: **1.558** matches univocos (1:1)
- `card_brand`: **17.383** matches univocos (1:1)

Conclusao: ha **forte sinal de escala x100**, mas a chave composta ainda e ambigua sem um identificador transacional compartilhado.

## Linkage com score (payfac ↔ remote)
Heuristica (ver `queries/audit/relationships/payfac_remote_linkage_v1.sql`):
- candidatos: mesma `clinic_id` e data (±1 dia), comparando `amount*100`
- score por match:  
  - amount exato = +3 (tolerancia 1 centavo = +2; 5 centavos = +1)  
  - method match = +2  
  - brand match = +2  
  - mesma data = +1
- melhor par por `payfac_transaction_id` = maior score, menor diff, menor `date_diff`.

Resultados (best match por payfac):
- matches: **35.645**
- payfac ids cobertos: **35.645**
- remote ids cobertos: **31.107**
- matches bidirecionais (1:1): **31.071**
- score >= 6: **34.346** | score >= 5: **35.092** | score >= 4: **35.324**

Observacao:
- Ainda ha **colisao N:N**, mas o score gera um pareamento consistente para analises exploratorias.

## Joins recomendados (amarrar Payfac ↔ POS / SaaS)
Como `PAYFAC_TRANSACTIONS` não compartilha um ID transacional com o SaaS, a ligação com o “mundo POS” (SaaS) é **opcional** e deve passar por linkage heurístico **apenas se** você precisar de `point_of_sale_id` / trilha `REMOTE_TRANSACTIONS` / reconciliação com `financial_ops`.

> Para dashboard no Metabase: evite depender de objetos em `CAPIM_DATA_DEV.POSSANI_SANDBOX` (pode ser instável). Se precisar do linkage em BI, materialize/porte o artefato para um schema governado/estável.

- **Payfac → Remote (heurístico)**: `CAPIM_DATA_DEV.POSSANI_SANDBOX.PAYFAC_REMOTE_LINKAGE_V1` por `payfac_transaction_id`
- **Remote → POS (determinístico)**: `remote_transactions.point_of_sale_id = points_of_sale.id`
- **Remote → financial_ops (parcial, determinístico quando existe)**:
  - `financial_registries.remote_transaction_id = remote_transactions.id`
  - `financial_operations.financial_registry_id = financial_registries.id`
  - `payment_statements.financial_operation_id = financial_operations.id`
- **Enriquecimento por clínica (BI-safe)**:
  - `CAPIM_DATA.CAPIM_ANALYTICS.CLINICS` por `clinic_id` (inclui `has_capim_pos`, spells SaaS, etc.)

Exemplo (alta confiança, enriquecendo com POS):
```sql
WITH payfac AS (
  SELECT *
  FROM CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY PAYFAC_TRANSACTION_ID
    ORDER BY PAYFAC_TRANSACTION_CREATED_AT DESC
  ) = 1
),
link AS (
  SELECT *
  FROM CAPIM_DATA_DEV.POSSANI_SANDBOX.PAYFAC_REMOTE_LINKAGE_V1
  WHERE IS_BIDIRECTIONAL_BEST
    AND MATCH_QUALITY = 'high'
)
SELECT
  p.*,
  r.ID AS remote_transaction_id,
  r.POINT_OF_SALE_ID,
  pos.SOURCE AS point_of_sale_source,
  pos.SAME_FEE_FOR_BRANDS
FROM payfac p
JOIN link l
  ON l.PAYFAC_TRANSACTION_ID = p.PAYFAC_TRANSACTION_ID
JOIN CAPIM_DATA.DASH_PRODUCTION.REMOTE_TRANSACTIONS r
  ON r.ID = l.REMOTE_TRANSACTION_ID
LEFT JOIN CAPIM_DATA.DASH_PRODUCTION.POINTS_OF_SALE pos
  ON pos.ID = r.POINT_OF_SALE_ID;
```
