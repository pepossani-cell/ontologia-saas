-- diagnostics__debtor_dict_search_ton_v1.sql
-- Categoria: diagnostics
-- Descrição: Procurar ocorrências de "Ton" no dicionário de devedores (TAG)

SELECT
  cnpj::TEXT AS debtor,
  debtor_name
FROM CAPIM_DATA.SOURCE_STAGING.SOURCE_RECEIVABLE_DEBTORS
WHERE LOWER(debtor_name) LIKE '%ton%'
   OR LOWER(debtor_name) LIKE '%stone%'
ORDER BY debtor_name
;

