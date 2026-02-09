-- 03) Estatisticas numericas
SELECT MIN(AMOUNT) AS min_amount, MAX(AMOUNT) AS max_amount, AVG(AMOUNT) AS avg_amount,
       MIN(INTEGER_AMOUNT) AS min_integer_amount, MAX(INTEGER_AMOUNT) AS max_integer_amount, AVG(INTEGER_AMOUNT) AS avg_integer_amount,
       MIN(FEE) AS min_fee, MAX(FEE) AS max_fee, AVG(FEE) AS avg_fee,
       SUM(CASE WHEN AMOUNT < 0 THEN 1 ELSE 0 END) AS cnt_negative_amount
FROM capim_data.DASH_PRODUCTION.financial_operations;

SELECT MIN(AMOUNT) AS min_amount, MAX(AMOUNT) AS max_amount, AVG(AMOUNT) AS avg_amount,
       MIN(INTEGER_AMOUNT) AS min_integer_amount, MAX(INTEGER_AMOUNT) AS max_integer_amount, AVG(INTEGER_AMOUNT) AS avg_integer_amount,
       MIN(FEE) AS min_fee, MAX(FEE) AS max_fee, AVG(FEE) AS avg_fee,
       MIN(OUTSTANDING_BALANCE) AS min_outstanding_balance, MAX(OUTSTANDING_BALANCE) AS max_outstanding_balance, AVG(OUTSTANDING_BALANCE) AS avg_outstanding_balance,
       SUM(CASE WHEN AMOUNT < 0 THEN 1 ELSE 0 END) AS cnt_negative_amount
FROM capim_data.DASH_PRODUCTION.financial_registries;

SELECT MIN(TOTAL_AMOUNT) AS min_total_amount, MAX(TOTAL_AMOUNT) AS max_total_amount, AVG(TOTAL_AMOUNT) AS avg_total_amount,
       MIN(DISCOUNT_AMOUNT) AS min_discount_amount, MAX(DISCOUNT_AMOUNT) AS max_discount_amount, AVG(DISCOUNT_AMOUNT) AS avg_discount_amount,
       MIN(OUTSTANDING_BALANCE) AS min_outstanding_balance, MAX(OUTSTANDING_BALANCE) AS max_outstanding_balance, AVG(OUTSTANDING_BALANCE) AS avg_outstanding_balance
FROM capim_data.DASH_PRODUCTION.budgets;
