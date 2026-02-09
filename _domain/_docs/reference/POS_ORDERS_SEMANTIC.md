# POS_ORDERS — Semantic Documentation

**Entity**: `CAPIM_DATA.CAPIM_PRODUCTION.POS_ORDERS`  
**Layer**: SOURCE (Hevo pipeline)  
**Owner**: Data Engineering  
**Last Updated**: 2026-02-06  
**Status**: ✅ Production (updated hourly)

---

## 1. Purpose

Tabela transacional **source** que registra cada pedido de maquininha (POS) feito por clínicas Capim.

**Fonte**: Production database (via Hevo CDC pipeline)  
**Refresh**: Near real-time (Hevo ingestion)  
**Consumers**: `CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS_ORDERS` (enriquecimento)

---

## 2. Grain

**Primary Key**: `id` (POS order ID)

**Granularity**: Uma linha por pedido de maquininha.

**Cardinality**: 2.332 orders (2026-02-06)

---

## 3. Schema Overview (22 columns)

| Column Group | Columns | Purpose |
|:---|:---|:---|
| **Identidade** | `id`, `retail_id`, `finance_accreditation_id` | IDs do pedido, clínica (retail_id), credenciamento |
| **Endereço Entrega** | `address`, `zipcode`, `address_number`, `neighborhood`, `city`, `uf` | Destino logístico |
| **Status & Quantidade** | `status`, `quantity` | Estado do pedido e qtd de maquininhas |
| **Timestamps** | `created_at`, `updated_at` | Criação e última atualização |
| **Metadados** | `receipt_name`, `dash_pos_created`, `delivery_logistics`, `pos_serial_numbers` | Razão social, flags auxiliares, seriais |
| **Hevo Metadata** | `__hevo__*` | Timestamps de ingestão CDC |

---

## 4. Key Columns (Semantic)

### 4.1. IDs (Join Keys)

```sql
id                        INT      PRIMARY KEY
retail_id                 INT      FK → CLINICS.clinic_id (em SAAS domain)
finance_accreditation_id  INT      FK → Credenciamento PayFac
```

**Caveats**:
- `retail_id` mapeia para `clinic_id` na tabela `CLINICS`
- Um `retail_id` pode ter múltiplos `id` (pedidos) se fez reposição/novo pedido

---

### 4.2. Status (Domínio)

```sql
status  TEXT  -- pending, sent, delivered, canceled
```

**Valores observados**:
- `pending`: Pedido criado, aguardando processamento
- `sent`: Enviado para logística
- `delivered`: Entregue na clínica
- `canceled`: Cancelado

**Observação**: Campo textual simples, sem timestamps separados nesta tabela. Timestamps vêm de `CAPIM_POS_ORDERS`.

---

### 4.3. Endereço de Entrega

| Campo | Tipo | Fill | Exemplo |
|:---|:---|:---|:---|
| `address` | TEXT | 100% | "Rua Campinas" |
| `zipcode` | TEXT | 100% | "35700-314" |
| `address_number` | TEXT | 100% | "393" |
| `address_additional_info` | TEXT | ~0% | "Apto 201" (raramente preenchido) |
| `neighborhood` | TEXT | 100% | "Canaã" |
| `city` | TEXT | 100% | "Sete Lagoas" |
| `uf` | TEXT | 100% | "MG" |

**Uso**: Integração com correios/logística para tracking de entrega.

---

### 4.4. Metadados Operacionais

```sql
quantity            INT   -- Quantidade de maquininhas no pedido (geralmente 1)
receipt_name        TEXT  -- Razão social para emissão de nota fiscal
dash_pos_created    BOOL  -- Flag: pedido criado via dashboard Capim?
delivery_logistics  TEXT  -- Provider de logística (NULL na maioria)
pos_serial_numbers  TEXT  -- Números de série das maquininhas entregues (NULL se não entregue)
```

**Caveats**:
- `pos_serial_numbers` só é populado APÓS entrega
- `delivery_logistics` raramente preenchido (integração pendente?)

---

### 4.5. Hevo CDC Metadata

```sql
__hevo__ingested_at  BIGINT  -- Unix timestamp (ms) de ingestão no Hevo
__hevo__loaded_at    BIGINT  -- Unix timestamp (ms) de load no Snowflake
```

**Uso**: Auditoria de latência de pipeline.

---

## 5. Known Issues & Caveats

### 5.1. Nenhum Timestamp Explícito de Status Transition

- `created_at` / `updated_at` são genéricos
- Timestamps detalhados (sent_at, delivered_at, canceled_at) estão em `CAPIM_POS_ORDERS` (downstream)

### 5.2. retail_id vs clinic_id

- `retail_id` é o ID histórico da clínica (sistema legado)
- Mapeia 1:1 para `clinic_id` em `CLINICS` via join

### 5.3. address_additional_info Raramente Preenchido

- ~0% fill rate
- Clínicas não fornecem complemento no cadastro

---

## 6. Relationships

### 6.1. Downstream (Enrichment)

```sql
-- CAPIM_POS_ORDERS (enriquecido com timestamps de status + scoring)
SELECT
    po.id AS pos_order_id,
    po.retail_id AS clinic_id,
    po.status AS pos_order_status,
    po.quantity,
    po.created_at AS pos_order_created_at,
    -- + timestamps de sent/delivered/canceled (de outra fonte)
    -- + CAPIM_SCORE, ANTICIPATION_TYPE (de CLINICS)
FROM CAPIM_DATA.CAPIM_PRODUCTION.POS_ORDERS po
```

### 6.2. Join com CLINICS

```sql
-- Obter nome da clínica e scoring
SELECT
    po.id AS order_id,
    c.clinic_id,
    c.clinic_name,
    c.capim_score,
    po.status,
    po.created_at
FROM CAPIM_DATA.CAPIM_PRODUCTION.POS_ORDERS po
JOIN CAPIM_DATA.CAPIM_ANALYTICS.CLINICS c
  ON c.clinic_id = po.retail_id;
```

---

## 7. Usage Patterns

### 7.1. Contagem de Pedidos por Status

```sql
SELECT
    status,
    COUNT(*) AS n_orders,
    COUNT(DISTINCT retail_id) AS n_clinics
FROM CAPIM_DATA.CAPIM_PRODUCTION.POS_ORDERS
GROUP BY 1
ORDER BY 2 DESC;
```

### 7.2. Pedidos Pendentes (Ação Operacional)

```sql
SELECT
    id AS order_id,
    retail_id AS clinic_id,
    receipt_name,
    city || '/' || uf AS location,
    created_at,
    DATEDIFF('day', created_at, CURRENT_TIMESTAMP()) AS days_pending
FROM CAPIM_DATA.CAPIM_PRODUCTION.POS_ORDERS
WHERE status = 'pending'
ORDER BY days_pending DESC;
```

### 7.3. Clínicas com Múltiplos Pedidos

```sql
-- Identificar clínicas que pediram reposição/novo POS
SELECT
    retail_id AS clinic_id,
    COUNT(*) AS n_orders,
    LISTAGG(DISTINCT status, ', ') AS statuses
FROM CAPIM_DATA.CAPIM_PRODUCTION.POS_ORDERS
GROUP BY 1
HAVING COUNT(*) > 1
ORDER BY 2 DESC;
```

---

## 8. Quality Checks

### 8.1. Grain Validation

```sql
-- ✅ id deve ser unique
SELECT COUNT(*) = COUNT(DISTINCT id) AS grain_ok
FROM CAPIM_DATA.CAPIM_PRODUCTION.POS_ORDERS;
-- Expected: TRUE
```

### 8.2. retail_id Preenchimento

```sql
-- ✅ retail_id (FK) deve estar 100% preenchido
SELECT COUNT(*) - COUNT(retail_id) AS nulls
FROM CAPIM_DATA.CAPIM_PRODUCTION.POS_ORDERS;
-- Expected: 0
```

### 8.3. Status Válido

```sql
-- Listar valores fora do domínio esperado
SELECT DISTINCT status
FROM CAPIM_DATA.CAPIM_PRODUCTION.POS_ORDERS
WHERE status NOT IN ('pending', 'sent', 'delivered', 'canceled');
-- Expected: empty result
```

---

## 9. Data Lineage

```
Production DB (orders table)
  ↓ [Hevo CDC pipeline]
CAPIM_DATA.CAPIM_PRODUCTION.POS_ORDERS (SOURCE — esta tabela)
  ↓ [dbt transformation: enrich + join CLINICS]
CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS_ORDERS (DERIVED — enriquecida)
  ↓ [dbt aggregation: GROUP BY clinic_id]
CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS (DERIVED — agregada por clínica)
```

---

## 10. Changelog

| Date | Change | Author |
|:---|:---|:---|
| 2026-02-06 | Initial semantic documentation | Agent (profiling via Snowflake) |

---

## 11. Next Steps

- [ ] Confirmar valores completos do domínio `status` (há outros estados?)
- [ ] Documentar `finance_accreditation_id` (FK para qual tabela?)
- [ ] Investigar `delivery_logistics` (integração futura ou deprecated?)
- [ ] Criar alert para `status = 'pending' AND days_pending > 5`
- [ ] Validar se `retail_id` tem 100% de match em `CLINICS.clinic_id`
