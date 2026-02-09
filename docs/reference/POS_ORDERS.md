# POS_ORDERS

**Database**: `CAPIM_DATA.CAPIM_PRODUCTION.POS_ORDERS`  
**Type**: TABLE (SOURCE)  
**Grain**: `id` (order)

## Quick Reference

- **Purpose**: Pedidos de maquininha (transacional, source via Hevo CDC)
- **Rows**: ~2.300
- **Primary Key**: `id`
- **Foreign Keys**: `retail_id` → `CLINICS.clinic_id`, `finance_accreditation_id`
- **Update Frequency**: Near real-time (Hevo)

## Schema

| Column | Type | Null | Description |
|--------|------|------|-------------|
| `id` | INT | NOT NULL | PK: Order ID |
| `retail_id` | INT | NOT NULL | FK: Clinic ID (maps to CLINICS.clinic_id) |
| `finance_accreditation_id` | INT | NOT NULL | FK: Accreditation ID |
| `status` | TEXT | NOT NULL | Order status: pending, sent, delivered, canceled |
| `quantity` | INT | NOT NULL | Number of POS devices in order |
| `address` | TEXT | NOT NULL | Delivery address (street) |
| `address_number` | TEXT | NOT NULL | Delivery address number |
| `address_additional_info` | TEXT | NULL | Complement (rarely filled) |
| `neighborhood` | TEXT | NOT NULL | Neighborhood |
| `city` | TEXT | NOT NULL | City |
| `uf` | TEXT | NOT NULL | State (2-letter code) |
| `zipcode` | TEXT | NOT NULL | CEP |
| `receipt_name` | TEXT | NOT NULL | Business name for invoicing |
| `dash_pos_created` | BOOL | NOT NULL | Created via Capim dashboard? |
| `delivery_logistics` | TEXT | NULL | Logistics provider (rarely filled) |
| `pos_serial_numbers` | TEXT | NULL | Serial numbers (filled after delivery) |
| `created_at` | TIMESTAMP | NOT NULL | Order creation timestamp |
| `updated_at` | TIMESTAMP | NOT NULL | Last update timestamp |
| `__hevo__ingested_at` | BIGINT | NOT NULL | Hevo ingestion unix timestamp (ms) |
| `__hevo__loaded_at` | BIGINT | NOT NULL | Snowflake load unix timestamp (ms) |
| `__hevo__database_name` | TEXT | NOT NULL | Hevo source DB identifier |
| `__hevo__schema_name` | TEXT | NOT NULL | Hevo source schema |

## Common Queries

### Orders by status
```sql
SELECT status, COUNT(*) as n_orders
FROM CAPIM_DATA.CAPIM_PRODUCTION.POS_ORDERS
GROUP BY 1;
```

### Pending orders (action needed)
```sql
SELECT id, retail_id, city, uf, 
       DATEDIFF('day', created_at, CURRENT_TIMESTAMP()) as days_pending
FROM CAPIM_DATA.CAPIM_PRODUCTION.POS_ORDERS
WHERE status = 'pending'
ORDER BY days_pending DESC;
```

### Clinics with multiple orders
```sql
SELECT retail_id, COUNT(*) as n_orders
FROM CAPIM_DATA.CAPIM_PRODUCTION.POS_ORDERS
GROUP BY 1
HAVING COUNT(*) > 1;
```

## Downstream

- `CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS_ORDERS` (enriched per-order)
- `CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS` (aggregated per-clinic)

## Quality Checks

- `id` must be unique
- `retail_id` must exist in CLINICS
- `status` must be in {pending, sent, delivered, canceled}

## See Also

- [Semantic Documentation](POS_ORDERS_SEMANTIC.md) — Detailed semantics for humans
- [CAPIM_POS](CAPIM_POS.md) — Aggregated per-clinic view
