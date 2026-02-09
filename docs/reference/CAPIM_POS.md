# CAPIM_POS

> **Domain**: SAAS  
> **Related Reference**: [CAPIM_POS_SEMANTIC.md](../../_domain/_docs/reference/CAPIM_POS_SEMANTIC.md)

**Database**: `CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS`  
**Type**: TABLE (DERIVED)  
**Grain**: `clinic_id` (clinic)

## Quick Reference

- **Purpose**: Agregação de métricas POS + PayFac + TAG por clínica
- **Rows**: ~2.200
- **Primary Key**: `clinic_id`
- **Update Frequency**: Daily (dbt)

## Schema (60 columns)

### Identity (3)
| Column | Type | Description |
|--------|------|-------------|
| `clinic_id` | INT | PK: Clinic ID |
| `clinic_name` | TEXT | Clinic name |
| `clinic_document_type` | TEXT | PF or PJ |

### Interest Flags (5)
| Column | Type | Description |
|--------|------|-------------|
| `interest_category` | TEXT | Product interest combination |
| `has_interest_point_of_sale` | BOOL | Interested in POS? |
| `has_interest_saas` | BOOL | Interested in SaaS? |
| `has_interest_bnpl` | BOOL | Interested in BNPL? |
| `has_interest_ai_assistant` | BOOL | Interested in AI? |

### POS Status (4)
| Column | Type | Description |
|--------|------|-------------|
| `clinic_pos_status` | TEXT | active, sent, delivered, created, canceled |
| `n_pos_orders` | INT | Total orders |
| `n_pos_orders_delivered` | INT | Delivered orders |
| `n_pos_orders_canceled` | INT | Canceled orders |

### Timeline (16 timestamps)
| Column | Type | Fill | Description |
|--------|------|------|-------------|
| `clinic_created_at` | TIMESTAMP | 100% | Clinic registration |
| `first_subscription_start_date` | DATE | 80% | First SaaS subscription |
| `pos_contract_accepted_at` | TIMESTAMP | 87% | POS contract acceptance |
| `first_pos_order_created_at` | TIMESTAMP | 100% | First POS order |
| `most_recent_pos_order_created_at` | TIMESTAMP | 100% | Most recent order |
| `first_pos_order_sent_at` | TIMESTAMP | 82% | First order sent |
| `first_pos_order_delivered_at` | TIMESTAMP | 85% | First order delivered |
| `first_accreditation_requested_at` | TIMESTAMP | 73% | Accreditation requested |
| `first_accreditation_approved_at` | TIMESTAMP | 73% | Accreditation approved |
| `first_pos_accreditation_approved_at` | TIMESTAMP | 100% | POS-specific accreditation |
| `first_pos_transaction_at` | TIMESTAMP | 77% | First PayFac transaction |
| `pos_activation_transaction_at` | TIMESTAMP | 68% | Activation (2nd transaction) |
| `last_pos_transaction_at` | TIMESTAMP | 77% | Last transaction |
| ... | | | (more timestamps for sent/delivery/cancel) |

### PayFac Transactions (8)
| Column | Type | Fill | Description |
|--------|------|------|-------------|
| `total_transacted_amount` | FLOAT | 77% | Lifetime TPV |
| `transacted_amount_current_month` | FLOAT | 77% | TPV current month |
| `transacted_amount_previous_month` | FLOAT | 77% | TPV previous month |
| `transacted_amount_two_months_ago` | FLOAT | 77% | TPV 2 months ago |
| `transacted_amount_three_months_ago` | FLOAT | 77% | TPV 3 months ago |
| ... | | | (similar for TAG amounts) |

### TAG Settlements (10)
| Column | Type | Fill | Description |
|--------|------|------|-------------|
| `most_recent_tag_settlement_date_in_capim_pos` | DATE | 54% | Last settlement (Capim debtor) |
| `transacted_tag_amount_current_month_in_capim_pos` | FLOAT | 54% | TAG Capim (current month) |
| `most_recent_tag_settlement_date_not_in_capim_pos` | DATE | 49% | Last settlement (non-Capim) |
| `transacted_tag_amount_current_month_not_in_capim_pos` | FLOAT | 49% | TAG non-Capim (current month) |
| ... | | | (similar for prev months) |

### Timing Metrics (2)
| Column | Type | Fill | Description |
|--------|------|------|-------------|
| `days_from_delivery_to_activate` | FLOAT | 65% | Days from delivery to 2nd tx |
| `days_since_last_transaction` | FLOAT | 65% | Days since last tx (churn proxy) |

### Scoring (8)
| Column | Type | Description |
|--------|------|-------------|
| `anticipation_type` | TEXT | automatic, manual, no_anticipation |
| `anticipation_offset` | INT | Anticipation offset days |
| `capim_score` | TEXT | Risk/quality score |
| `monthly_billing` | TEXT | Monthly billing range |
| `clinic_income_range` | TEXT | Income range |
| `clinic_income_numeric_upper` | INT | Income upper bound |
| `card_monthly_billing` | TEXT | Card billing range |
| `card_income_numeric_upper` | INT | Card income upper bound |

## Common Queries

### Activation funnel
```sql
SELECT
    COUNT(*) as total,
    COUNT_IF(clinic_pos_status IN ('sent','delivered','active')) as sent,
    COUNT_IF(clinic_pos_status IN ('delivered','active')) as delivered,
    COUNT_IF(pos_activation_transaction_at IS NOT NULL) as activated
FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS;
```

### Divide balcão (clinics using competitors)
```sql
-- Critério ESTRITO: valor > 0 no período atual
SELECT
    clinic_id,
    transacted_tag_amount_current_month_in_capim_pos as capim_amount,
    transacted_tag_amount_current_month_not_in_capim_pos as other_amount,
    IFF(other_amount > 0, TRUE, FALSE) as divide_balcao_strict
FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
WHERE capim_amount IS NOT NULL;

-- Critério LENIENTE: evidência histórica (mesmo que valor atual = 0)
SELECT
    clinic_id,
    most_recent_tag_settlement_date_not_in_capim_pos,
    IFF(most_recent_tag_settlement_date_not_in_capim_pos IS NOT NULL, TRUE, FALSE) as divide_balcao_evidence
FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS;
```

### Churn detection (probabilistic threshold TBD)
```sql
-- NOTE: Threshold não oficial ainda (requer análise de sobrevivência)
-- Usar como exploratório, não como definição rígida
SELECT
    clinic_id,
    clinic_name,
    last_pos_transaction_at,
    days_since_last_transaction,
    CASE
        WHEN days_since_last_transaction <= 30 THEN 'active'
        WHEN days_since_last_transaction <= 60 THEN 'at_risk'
        WHEN days_since_last_transaction <= 90 THEN 'high_risk'
        ELSE 'likely_churned'
    END as churn_risk_segment
FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
WHERE last_pos_transaction_at IS NOT NULL
ORDER BY days_since_last_transaction DESC;

-- TODO: Substituir por threshold baseado em P(reactivation | days_inactive)
```

## Upstream

1. `CAPIM_DATA.CAPIM_PRODUCTION.POS_ORDERS` (source)
2. `CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS_ORDERS` (enriched per-order)
3. `CAPIM_DATA.CAPIM_ANALYTICS.PAYFAC_TRANSACTIONS` (tx data)
4. `CAPIM_DATA_DEV.POSSANI_SANDBOX.DLT_TAG_RECEIVABLES_ENRICHED_V1` (TAG)
5. `CAPIM_DATA.CAPIM_ANALYTICS.CLINICS` (metadata)

## Quality Checks

- `clinic_id` must be unique
- `first_pos_order_delivered_at` <= `first_pos_transaction_at` (temporal consistency)
- `n_pos_orders` >= `n_pos_orders_delivered` + `n_pos_orders_canceled`
- `first_accreditation_approved_at` <= `first_pos_accreditation_approved_at` (BNPL antes de POS)

## Investigation Queries

### Credenciamento: BNPL vs POS timing
```sql
SELECT
    DATEDIFF('day', first_accreditation_approved_at, first_pos_accreditation_approved_at) as days_between,
    COUNT(*) as clinics
FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
WHERE first_accreditation_approved_at IS NOT NULL
  AND first_pos_accreditation_approved_at IS NOT NULL
GROUP BY 1
ORDER BY 1;
```

### anticipation_type NULL investigation
```sql
SELECT
    anticipation_type,
    COUNT(*) as n,
    COUNT_IF(pos_activation_transaction_at IS NOT NULL) as n_activated,
    AVG(days_from_delivery_to_activate) as avg_days_to_activate
FROM CAPIM_DATA.CAPIM_ANALYTICS.CAPIM_POS
GROUP BY 1
ORDER BY 2 DESC;
```

## See Also

- [Semantic Documentation](CAPIM_POS_SEMANTIC.md) — Detailed semantics for humans
- [POS_ORDERS](POS_ORDERS.md) — Source table (per-order level)
