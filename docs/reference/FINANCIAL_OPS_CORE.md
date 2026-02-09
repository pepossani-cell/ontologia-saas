# FINANCIAL_OPS (core) — resumo executivo
> Escopo: operacoes financeiras, registros financeiros e orcamentos.  
> Fonte: `CAPIM_DATA.DASH_PRODUCTION.*` (Snowflake).  
> Execucoes: `EXECUTIONS_FINANCIAL_OPS.md`.

## 1) Onde estao os detalhes por tabela
- `FINANCIAL_OPERATIONS.md`
- `FINANCIAL_REGISTRIES.md`
- `BUDGETS.md` (inclui METADATA)
- `../plans/AMOUNTS_CANONICAL_MAPPING_FINANCIAL_OPS.md`
- `../plans/BUDGETS_METADATA_EXTRACTION_PLAN.md`

---

## 2) Achados criticos (para humanos e executivos)
- **Escala de amounts**: validar se os valores estao em centavos (ver secao \"Escala dos amounts\" nos docs por tabela).
- **Campos numericos nulos**: `INTEGER_AMOUNT` e `FEE` com alta nulidade sugerem schema legado/migracao incompleta.
- **Categorias livres** em `FINANCIAL_REGISTRIES.CATEGORY` exigem normalizacao antes de uso analitico.
- **`VALID_UNTIL`** em `BUDGETS` tem datas muito no futuro (ate 2825), possivel drift/migracao.
- **`FINANCIAL_REGISTRY_ID` em `BUDGETS`** esta 100% nulo no periodo historico.
- **Saldo em aberto** (`OUTSTANDING_BALANCE`): alta nulidade ate 2025-08/09, com queda abrupta depois (mudanca de preenchimento). Positivos dominam; negativos sao raros.

---

## 3) Guardrails
- **Snowflake-first**: auditoria e perfis completos feitos via SQL no Snowflake.
- **Periodo completo**: todas as analises cobrindo historico total (sem recortes recentes).
