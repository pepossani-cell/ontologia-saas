# Execucoes — financial_ops
> Objetivo: registrar SQLs e resultados resumidos para reproducao por humanos e agentes.
> Data da rodada: 2026-01-14.

## Visao geral
- status de populacao: **ativa** na data da rodada (max observado ate **2026-01-14**). Para analises historicas, os resultados continuam validos ate essa data.

Queries organizadas em: `queries/audit/financial_ops/` (ver `README.md`).
Query canônica (geração): `queries/audit/financial_ops/financial_ops_executions.sql`

## 1) Inventario de schema (INFORMATION_SCHEMA)
```sql
SELECT column_name, data_type, is_nullable, ordinal_position
FROM capim_data.INFORMATION_SCHEMA.COLUMNS
WHERE table_schema = 'DASH_PRODUCTION'
  AND table_name = 'FINANCIAL_OPERATIONS'
ORDER BY ordinal_position;
```
```sql
SELECT column_name, data_type, is_nullable, ordinal_position
FROM capim_data.INFORMATION_SCHEMA.COLUMNS
WHERE table_schema = 'DASH_PRODUCTION'
  AND table_name = 'FINANCIAL_REGISTRIES'
ORDER BY ordinal_position;
```
```sql
SELECT column_name, data_type, is_nullable, ordinal_position
FROM capim_data.INFORMATION_SCHEMA.COLUMNS
WHERE table_schema = 'DASH_PRODUCTION'
  AND table_name = 'BUDGETS'
ORDER BY ordinal_position;
```

> Observacao: `DESCRIBE TABLE` falhou com "Unknown error"; usar INFORMATION_SCHEMA como alternativa.

---

## 2) Volume e janela temporal
```sql
SELECT COUNT(*) AS row_count,
       MIN(CREATED_AT) AS min_created_at,
       MAX(CREATED_AT) AS max_created_at,
       MIN(UPDATED_AT) AS min_updated_at,
       MAX(UPDATED_AT) AS max_updated_at
FROM capim_data.DASH_PRODUCTION.financial_operations;
```
Resultado: **6.397.895 linhas**; created_at **2022-09-14 → 2026-01-14**.

```sql
SELECT COUNT(*) AS row_count,
       MIN(CREATED_AT) AS min_created_at,
       MAX(CREATED_AT) AS max_created_at,
       MIN(UPDATED_AT) AS min_updated_at,
       MAX(UPDATED_AT) AS max_updated_at
FROM capim_data.DASH_PRODUCTION.financial_registries;
```
Resultado: **5.945.661 linhas**; created_at **2022-11-11 → 2026-01-14**.

```sql
SELECT COUNT(*) AS row_count,
       MIN(CREATED_AT) AS min_created_at,
       MAX(CREATED_AT) AS max_created_at,
       MIN(UPDATED_AT) AS min_updated_at,
       MAX(UPDATED_AT) AS max_updated_at,
       MIN(VALID_UNTIL) AS min_valid_until,
       MAX(VALID_UNTIL) AS max_valid_until
FROM capim_data.DASH_PRODUCTION.budgets;
```
Resultado: **451.942 linhas**; created_at **2022-08-05 → 2026-01-14**; valid_until max **2825-07-29**.

---

## 3) Dominios (valores possiveis)
Exemplos:
```sql
SELECT STATUS, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.financial_operations
GROUP BY STATUS ORDER BY cnt DESC;
```
```sql
SELECT CATEGORY, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.financial_registries
GROUP BY CATEGORY ORDER BY cnt DESC;
```
```sql
SELECT STATUS, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.budgets
GROUP BY STATUS ORDER BY cnt DESC;
```

---

## 4) Estatisticas numericas
```sql
SELECT MIN(AMOUNT) AS min_amount, MAX(AMOUNT) AS max_amount, AVG(AMOUNT) AS avg_amount,
       MIN(INTEGER_AMOUNT) AS min_integer_amount, MAX(INTEGER_AMOUNT) AS max_integer_amount, AVG(INTEGER_AMOUNT) AS avg_integer_amount,
       MIN(FEE) AS min_fee, MAX(FEE) AS max_fee, AVG(FEE) AS avg_fee,
       SUM(CASE WHEN AMOUNT < 0 THEN 1 ELSE 0 END) AS cnt_negative_amount
FROM capim_data.DASH_PRODUCTION.financial_operations;
```
```sql
SELECT MIN(AMOUNT) AS min_amount, MAX(AMOUNT) AS max_amount, AVG(AMOUNT) AS avg_amount,
       MIN(INTEGER_AMOUNT) AS min_integer_amount, MAX(INTEGER_AMOUNT) AS max_integer_amount, AVG(INTEGER_AMOUNT) AS avg_integer_amount,
       MIN(FEE) AS min_fee, MAX(FEE) AS max_fee, AVG(FEE) AS avg_fee,
       MIN(OUTSTANDING_BALANCE) AS min_outstanding_balance, MAX(OUTSTANDING_BALANCE) AS max_outstanding_balance, AVG(OUTSTANDING_BALANCE) AS avg_outstanding_balance,
       SUM(CASE WHEN AMOUNT < 0 THEN 1 ELSE 0 END) AS cnt_negative_amount
FROM capim_data.DASH_PRODUCTION.financial_registries;
```
```sql
SELECT MIN(TOTAL_AMOUNT) AS min_total_amount, MAX(TOTAL_AMOUNT) AS max_total_amount, AVG(TOTAL_AMOUNT) AS avg_total_amount,
       MIN(DISCOUNT_AMOUNT) AS min_discount_amount, MAX(DISCOUNT_AMOUNT) AS max_discount_amount, AVG(DISCOUNT_AMOUNT) AS avg_discount_amount,
       MIN(OUTSTANDING_BALANCE) AS min_outstanding_balance, MAX(OUTSTANDING_BALANCE) AS max_outstanding_balance, AVG(OUTSTANDING_BALANCE) AS avg_outstanding_balance
FROM capim_data.DASH_PRODUCTION.budgets;
```

---

## 5) Nulos em colunas-chave
```sql
SELECT COUNT(*) AS row_count,
       SUM(CASE WHEN FINANCIAL_REGISTRY_ID IS NULL THEN 1 ELSE 0 END) AS null_financial_registry_id,
       SUM(CASE WHEN PATIENT_ID IS NULL THEN 1 ELSE 0 END) AS null_patient_id,
       SUM(CASE WHEN CLINIC_ID IS NULL THEN 1 ELSE 0 END) AS null_clinic_id,
       SUM(CASE WHEN DUE_DATE IS NULL THEN 1 ELSE 0 END) AS null_due_date,
       SUM(CASE WHEN STATUS IS NULL THEN 1 ELSE 0 END) AS null_status,
       SUM(CASE WHEN PAY_MEAN IS NULL THEN 1 ELSE 0 END) AS null_pay_mean,
       SUM(CASE WHEN PAYMENT_METHOD IS NULL THEN 1 ELSE 0 END) AS null_payment_method,
       SUM(CASE WHEN AMOUNT IS NULL THEN 1 ELSE 0 END) AS null_amount,
       SUM(CASE WHEN INTEGER_AMOUNT IS NULL THEN 1 ELSE 0 END) AS null_integer_amount,
       SUM(CASE WHEN FEE IS NULL THEN 1 ELSE 0 END) AS null_fee,
       SUM(CASE WHEN PAYMENT_STATEMENT_ID IS NULL THEN 1 ELSE 0 END) AS null_payment_statement_id
FROM capim_data.DASH_PRODUCTION.financial_operations;
```
```sql
SELECT COUNT(*) AS row_count,
       SUM(CASE WHEN DENTIST_ID IS NULL THEN 1 ELSE 0 END) AS null_dentist_id,
       SUM(CASE WHEN BUDGET_ID IS NULL THEN 1 ELSE 0 END) AS null_budget_id,
       SUM(CASE WHEN CLINIC_ID IS NULL THEN 1 ELSE 0 END) AS null_clinic_id,
       SUM(CASE WHEN COMPETENCY_DATE IS NULL THEN 1 ELSE 0 END) AS null_competency_date,
       SUM(CASE WHEN STATUS IS NULL THEN 1 ELSE 0 END) AS null_status,
       SUM(CASE WHEN CATEGORY IS NULL THEN 1 ELSE 0 END) AS null_category,
       SUM(CASE WHEN KIND IS NULL THEN 1 ELSE 0 END) AS null_kind,
       SUM(CASE WHEN SOURCE IS NULL THEN 1 ELSE 0 END) AS null_source,
       SUM(CASE WHEN PAYMENT_MEAN_ID IS NULL THEN 1 ELSE 0 END) AS null_payment_mean_id,
       SUM(CASE WHEN AMOUNT IS NULL THEN 1 ELSE 0 END) AS null_amount,
       SUM(CASE WHEN FEE IS NULL THEN 1 ELSE 0 END) AS null_fee,
       SUM(CASE WHEN REGISTRY_TYPE IS NULL THEN 1 ELSE 0 END) AS null_registry_type,
       SUM(CASE WHEN INSTALLMENTS_NUMBER IS NULL THEN 1 ELSE 0 END) AS null_installments_number,
       SUM(CASE WHEN OUTSTANDING_BALANCE IS NULL THEN 1 ELSE 0 END) AS null_outstanding_balance
FROM capim_data.DASH_PRODUCTION.financial_registries;
```
```sql
SELECT COUNT(*) AS row_count,
       SUM(CASE WHEN CLINIC_ID IS NULL THEN 1 ELSE 0 END) AS null_clinic_id,
       SUM(CASE WHEN PATIENT_ID IS NULL THEN 1 ELSE 0 END) AS null_patient_id,
       SUM(CASE WHEN STATUS IS NULL THEN 1 ELSE 0 END) AS null_status,
       SUM(CASE WHEN TOTAL_AMOUNT IS NULL THEN 1 ELSE 0 END) AS null_total_amount,
       SUM(CASE WHEN DISCOUNT_AMOUNT IS NULL THEN 1 ELSE 0 END) AS null_discount_amount,
       SUM(CASE WHEN DISPLAY_TOTAL_AMOUNT IS NULL THEN 1 ELSE 0 END) AS null_display_total_amount,
       SUM(CASE WHEN INSTALLMENTABLE_TYPE IS NULL THEN 1 ELSE 0 END) AS null_installmentable_type,
       SUM(CASE WHEN COMMISSION_FORMAT IS NULL THEN 1 ELSE 0 END) AS null_commission_format,
       SUM(CASE WHEN DISCOUNT_TYPE IS NULL THEN 1 ELSE 0 END) AS null_discount_type,
       SUM(CASE WHEN CREATION_SOURCE IS NULL THEN 1 ELSE 0 END) AS null_creation_source,
       SUM(CASE WHEN VALID_UNTIL IS NULL THEN 1 ELSE 0 END) AS null_valid_until,
       SUM(CASE WHEN OUTSTANDING_BALANCE IS NULL THEN 1 ELSE 0 END) AS null_outstanding_balance,
       SUM(CASE WHEN FINANCIAL_REGISTRY_ID IS NULL THEN 1 ELSE 0 END) AS null_financial_registry_id
FROM capim_data.DASH_PRODUCTION.budgets;
```

---

## 6) Perfil por coluna (exclui __HEVO__)
Perfis executados para todas as colunas (exceto `__HEVO__*`) com queries por tipo.

### NUMBER
```sql
SELECT
    COUNT(*) AS row_count,
    SUM(CASE WHEN <COL> IS NULL THEN 1 ELSE 0 END) AS null_count,
    APPROX_COUNT_DISTINCT(<COL>) AS approx_distinct,
    MIN(<COL>) AS min_value,
    MAX(<COL>) AS max_value,
    AVG(<COL>) AS avg_value,
    SUM(CASE WHEN <COL> < 0 THEN 1 ELSE 0 END) AS cnt_negative
FROM <TABLE>;
```

### TEXT
```sql
SELECT
    COUNT(*) AS row_count,
    SUM(CASE WHEN <COL> IS NULL THEN 1 ELSE 0 END) AS null_count,
    APPROX_COUNT_DISTINCT(<COL>) AS approx_distinct
FROM <TABLE>;
```

### DATE / TIMESTAMP
```sql
SELECT
    COUNT(*) AS row_count,
    SUM(CASE WHEN <COL> IS NULL THEN 1 ELSE 0 END) AS null_count,
    APPROX_COUNT_DISTINCT(<COL>) AS approx_distinct,
    MIN(<COL>) AS min_value,
    MAX(<COL>) AS max_value
FROM <TABLE>;
```

### BOOLEAN
```sql
SELECT
    COUNT(*) AS row_count,
    SUM(CASE WHEN <COL> IS NULL THEN 1 ELSE 0 END) AS null_count,
    SUM(CASE WHEN <COL> = TRUE THEN 1 ELSE 0 END) AS cnt_true,
    SUM(CASE WHEN <COL> = FALSE THEN 1 ELSE 0 END) AS cnt_false
FROM <TABLE>;
```

### VARIANT (ex.: METADATA)
```sql
SELECT
    COUNT(*) AS row_count,
    SUM(CASE WHEN <COL> IS NULL THEN 1 ELSE 0 END) AS null_count
FROM <TABLE>;
```

---

## 7) METADATA (BUDGETS) — paths e valores
```sql
SELECT
    f.path AS path,
    TYPEOF(f.value) AS value_type,
    COUNT(*) AS cnt,
    APPROX_COUNT_DISTINCT(f.value) AS approx_distinct
FROM capim_data.DASH_PRODUCTION.budgets,
LATERAL FLATTEN(input => METADATA, recursive => TRUE) f
GROUP BY 1, 2
ORDER BY cnt DESC;
```

```sql
SELECT COALESCE(TO_VARCHAR(METADATA:<PATH>), '<NULL>') AS value, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.budgets
GROUP BY 1
ORDER BY cnt DESC
LIMIT 10;
```

---

## 8) Drift temporal (todo historico)
```sql
SELECT DATE_TRUNC('month', CREATED_AT) AS month, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.financial_operations
GROUP BY 1 ORDER BY 1;
```
```sql
SELECT DATE_TRUNC('month', CREATED_AT) AS month, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.financial_registries
GROUP BY 1 ORDER BY 1;
```
```sql
SELECT DATE_TRUNC('month', CREATED_AT) AS month, COUNT(*) AS cnt
FROM capim_data.DASH_PRODUCTION.budgets
GROUP BY 1 ORDER BY 1;
```

---

## 9) Mapeamento canonico de amounts (escala)
```sql
SELECT
    COUNT(*) AS row_count,
    SUM(CASE WHEN <COL> IS NULL THEN 1 ELSE 0 END) AS null_count,
    SUM(CASE WHEN <COL> IS NOT NULL AND <COL> != TRUNC(<COL>) THEN 1 ELSE 0 END) AS cnt_fractional,
    SUM(CASE WHEN <COL> IS NOT NULL AND MOD(<COL>, 100) = 0 THEN 1 ELSE 0 END) AS cnt_divisible_100,
    SUM(CASE WHEN <COL> IS NOT NULL AND MOD(<COL>, 10) = 0 THEN 1 ELSE 0 END) AS cnt_divisible_10,
    SUM(CASE WHEN <COL> IS NOT NULL AND MOD(<COL>, 1) = 0 THEN 1 ELSE 0 END) AS cnt_integer,
    MIN(<COL>) AS min_value,
    MAX(<COL>) AS max_value,
    AVG(<COL>) AS avg_value,
    APPROX_PERCENTILE(<COL>, 0.5) AS p50,
    APPROX_PERCENTILE(<COL>, 0.9) AS p90,
    APPROX_PERCENTILE(<COL>, 0.99) AS p99,
    MIN(<COL>/100) AS min_value_div_100,
    MAX(<COL>/100) AS max_value_div_100,
    AVG(<COL>/100) AS avg_value_div_100,
    APPROX_PERCENTILE(<COL>/100, 0.5) AS p50_div_100,
    APPROX_PERCENTILE(<COL>/100, 0.9) AS p90_div_100,
    APPROX_PERCENTILE(<COL>/100, 0.99) AS p99_div_100
FROM <TABLE>;
```

---

## 10) METADATA (BUDGETS) — cobertura e top-level
```sql
SELECT
    COUNT(*) AS row_count,
    SUM(CASE WHEN METADATA IS NULL THEN 1 ELSE 0 END) AS null_metadata,
    SUM(CASE WHEN METADATA IS NOT NULL AND ARRAY_SIZE(OBJECT_KEYS(METADATA)) = 0 THEN 1 ELSE 0 END) AS empty_metadata
FROM capim_data.DASH_PRODUCTION.budgets;
```

```sql
SELECT
    f.key AS key,
    TYPEOF(f.value) AS value_type,
    COUNT(*) AS cnt,
    APPROX_COUNT_DISTINCT(f.value) AS approx_distinct
FROM capim_data.DASH_PRODUCTION.budgets,
LATERAL FLATTEN(input => METADATA) f
GROUP BY 1, 2
ORDER BY cnt DESC;
```

```sql
SELECT
    f.path AS path,
    TYPEOF(f.value) AS value_type,
    COUNT(*) AS cnt,
    APPROX_COUNT_DISTINCT(f.value) AS approx_distinct
FROM capim_data.DASH_PRODUCTION.budgets,
LATERAL FLATTEN(input => METADATA, recursive => TRUE) f
GROUP BY 1, 2
ORDER BY cnt DESC;
```
