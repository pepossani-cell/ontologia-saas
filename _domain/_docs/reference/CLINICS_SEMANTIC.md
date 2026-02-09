# CLINICS — Contrato Canônico Mínimo (ECOSYSTEM.CLINICS)

> **Related Reference**: [`CLINICS.md`](../../../docs/reference/CLINICS.md)

```yaml
---
entity: ECOSYSTEM.CLINICS
domain: SAAS
trust_level: VERIFY
last_verified: 2026-02-09
grain: 1 row per clinic_id
primary_key: clinic_id
join_keys:
  - clinic_id
source_of_truth:
  owner_domain: SAAS
  snowflake_table: CAPIM_DATA.CAPIM_ANALYTICS.CLINICS
scope:
  contract_type: canonical_minimum
  non_goals:
    - "não é contrato de atributos BNPL/risk"
    - "não é snapshot de estado operacional atual (MRI)"
dependencies: []
failure_modes:
  - wide_table
  - pii_presence
  - semantic_drift_in_attributes
---
```

## Definição

`ECOSYSTEM.CLINICS` define **o contrato canônico mínimo** de “clínica” no ecossistema Capim, com foco em:

- **Identidade**: o que é uma clínica e como identificá-la.
- **Chave universal**: `clinic_id` como join key entre domínios.
- **Caveats**: o que este contrato **não** garante.

Este contrato é **SAAS-owned** para preservar a autonomia de cada projeto e reduzir acoplamento semântico.

## Grain (perspectiva de negócio)

- **1 linha por clínica** (por `clinic_id`).

## Invariantes do contrato

- **Join key cross-domain**: `clinic_id` é a chave universal para joins SAAS ↔ FINTECH.
- **Unicidade**: `clinic_id` deve ser único na entidade.
- **Estabilidade**: campos “amplamente estáveis” podem existir, mas não são garantidos como invariantes (podem ter drift).

## O que NÃO é (non-goals)

- **Não é** um contrato de **atributos de risco/BNPL**: isso é FINTECH-owned (ex.: `FINTECH.CLINIC_MOST_RELEVANT_INFO`, `FINTECH.CLINICS.*`).
- **Não é** “estado operacional atual” (snapshot): para estado atual/curado, prefira entidades como `ECOSYSTEM.CLINIC_DIM_V1` (quando aplicável).
- **Não é** uma entidade “livre de PII”: pode conter campos sensíveis.

## Sensibilidade (PII)

Por conter atributos de cadastro/contato/documentos, o consumo deve respeitar minimização:

- Preferir `city/uf` para recortes agregados.
- Evitar “endereços completos” e “documentos” salvo necessidade explícita.

## Relações recomendadas

| Entidade | Tipo | Por quê |
|---------|------|---------|
| `ECOSYSTEM.CLINIC_DIM_V1` | Derivada / curada | Para análises estáveis e consumo padrão |
| `FINTECH.CLINIC_MOST_RELEVANT_INFO` | Projeção FINTECH | Para atributos BNPL/risk e estado relevante ao crédito |

