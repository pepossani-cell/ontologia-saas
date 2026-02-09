---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: CARD_BRAND_FEES
domain: FINANCEIRO
grain: "(point_of_sale_id, brand)"
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2023-10-20"
  end: "2026-01-29"
  status: ACTIVE
total_records: 21359

direct_dependencies:
  - POINTS_OF_SALE     # point_of_sale_id
  - CLINICS            # clinic_id

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents:
  - PAYMENT_STATEMENTS # Validação de MDR (Match 99.99%)

failure_modes:
  - manual_entry_error       # Taxas são cadastradas pelo usuário (risco de erro humano)
  - brand_variation_missing  # ~58% das POS têm taxas iguais para todas as bandeiras (simplificação do usuário)
  - snapshot_nature          # Não possui histórico de mudanças; reflete o "estado agora"

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/CARD_BRAND_FEES.md"
drill_down_triggers:
  - "cálculo de MDR (Merchant Discount Rate) por bandeira"
  - "análise de taxas por número de parcelas (per_installment)"
---

# CARD_BRAND_FEES

> **Taxas de Adquirência.** Define as taxas de débito e crédito (parcelado) configuradas para cada terminal POS e bandeira.

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `card_brand_fees` |
| Query canônica | `queries/origin/dash_production_card_brand_fees.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por combinação de Terminal (`point_of_sale_id`) + Bandeira (`brand`).
- **Escopo**: É um cadastro de referência usado para calcular o valor líquido a receber. 
- **Veracidade**: Os valores em `PAYMENT_STATEMENTS.fee_amount` batem 99.99% com as taxas aqui cadastradas.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `point_of_sale_id` | NUMBER | Y | 0% | FK para o terminal |
| `brand` | TEXT | Y | 0% | Bandeira (visa, mastercard, elo, etc.) |
| `debit` | NUMBER | Y | 6.3% | Taxa de débito (fator 0-1) |
| `per_installment` | VARIANT | Y | 0% | Taxas por parcela (JSON 1 a 24) |

---

## Estrutura de Parcelas (`per_installment`)

O campo armazena um mapa onde a chave é o número da parcela e o valor é o fator de taxa.
Exemplo: `{"1": 0.035, "2": 0.042, ...}`

---

## Armadilhas / Guardrails

> [!CAUTION]
> **Cadastro Manual:**
> O sistema não preenche estas taxas automaticamente. Uma divergência entre o recebido no banco e o esperado no SaaS geralmente é causada por erro de digitação neste cadastro ou mudança na tabela da adquirente não atualizada aqui.

> [!WARNING]
> **Drift de Bandeiras:**
> Embora o sistema suporte taxas diferentes por bandeira, muitos usuários configuram a mesma taxa para todas para simplificar. Isso pode gerar pequenas imprecisões no cálculo de margem.

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de Regras | ~21K |
| Janela Temporal | Out/2023 → Jan/2026 |
| Match c/ Payments | 99.99% |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [CARD_BRAND_FEES.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/CARD_BRAND_FEES.md).

Consulte o original se você precisar:
- [ ] **Estatísticas de Flatten**: taxas P50/P90 por número de parcelas
- [ ] **Lista de Bandeiras**: as 16 marcas suportadas (amex, diners, credz, etc.)
- [ ] **Links de Adquirentes**: referências externas para calculadoras de taxas (Pagar.me, etc.)
