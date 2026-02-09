---
# === METADADOS ESTRUTURADOS (para retrieval otimizado) ===
entity: DOCUMENT_SIGNERS
domain: DOCUMENTOS
grain: id
trust_level: CANONICAL
last_verified: 2026-01-29
temporal_window:
  start: "2023-05-08"
  end: "2026-01-21"
  status: ACTIVE
total_records: 140990

direct_dependencies:
  - SIGNED_DOCUMENTS  # signed_document_id
  - CLINICS           # clinic_id
  - PATIENTS          # signer_id (se signer_type='Patient')
  - USERS             # signer_id (se signer_type='User')

# Entidades dependentes NATIVAS (tabelas Snowflake origin)
native_dependents: []

# Entidades dependentes DERIVADAS (views/tabelas criadas pelo projeto)
derived_dependents: []

failure_modes:
  - auth_uncertainty         # Semântica de 'auth' (with/without certificate) ainda não validada 100%
  - status_nulls             # ~21% com status nulo (provável estado inicial de criação)
  - optimistic_signature     # 'signed' só é verdade se 'signed_at' estiver preenchido (validação cruzada necessária)

# Referência completa (Long-Term Archive)
full_reference: "docs/reference/DOCUMENT_SIGNERS.md"
drill_down_triggers:
  - "taxa de conversão de assinaturas (pending -> signed)"
  - "perfil de signatários (Paciente vs Usuário)"
  - "tempo médio para assinatura"
---

# DOCUMENT_SIGNERS

> **Participantes da Assinatura.** Registra quem deve assinar (ou já assinou) um determinado documento (`SIGNED_DOCUMENT`).

## Origem Snowflake

| Atributo | Valor |
|----------|-------|
| Database | `CAPIM_DATA` |
| Schema | `DASH_PRODUCTION` |
| Table | `document_signers` |
| Query canônica | `queries/origin/dash_production_document_signers.sql` |

---

## Semântica de Negócio

- **Grão**: 1 linha por signatário no envelope.
- **Participantes**: Podem ser Pacientes (`Patient`) ou Usuários da clínica (`User`).
- **Estados**:
  - `pending`: Aguardando ação.
  - `signed`: Assinatura coletada.
  - `refused`: Signatário recusou assinar.

---

## Campos Críticos

| Campo | Tipo | Nullable | Null % | Descrição |
|-------|------|----------|--------|-----------|
| `id` | NUMBER | N | 0% | PK |
| `signed_document_id` | NUMBER | Y | 0% | FK para o envelope |
| `signer_type` | TEXT | Y | 0% | Tipo (`Patient` ou `User`) |
| `signer_id` | NUMBER | Y | 0% | ID da entidade signatária |
| `status` | TEXT | Y | 20.8% | Estado da assinatura |
| `signed_at` | TIMESTAMP | Y | 63.4% | Data da assinatura (se houver) |

---

## Armadilhas / Guardrails

> [!WARNING]
> **Status inconsistente:**
> Registros com `status` nulo geralmente são criações recentes ou falhas de inicialização. Sempre cheque `signed_at` para confirmar se houve assinatura de fato.

> [!NOTE]
> **Polimorfismo:**
> O campo `signer_id` aponta para tabelas diferentes dependendo de `signer_type`.
> - Se `Patient` -> Join com `PATIENTS`
> - Se `User` -> Join com `USERS`

---

## Métricas de Cobertura (2026-01-29)

| Métrica | Valor |
|---------|-------|
| Total de Signatários | ~141K |
| Pacientes (Patient) | ~77% |
| Usuários (User) | ~23% |
| Assinados (Signed) | ~36.5% |

---

## Quando Consultar o Original

> [!NOTE]
> Este doc é um **índice estruturado**. Para detalhes completos, consulte [DOCUMENT_SIGNERS.md](file:///c:/Users/pedro.possani_capim/ontologia-cf/docs/reference/DOCUMENT_SIGNERS.md).

Consulte o original se você precisar:
- [ ] **Detalhes de Auth**: estatísticas de `without_certificate`
- [ ] **Drift Temporal**: volume mensal
- [ ] **Consistência de Status**: regras de negócio para `refused`
