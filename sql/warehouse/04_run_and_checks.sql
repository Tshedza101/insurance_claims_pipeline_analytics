-- Stage 3 / script 3: run the load and check it.
EXEC dbo.usp_run_load @EffectiveDate = '2026-11-30';

-- 1) Row counts. Expected: dim_date 1826, dim_product 5, dim_branch 5, dim_customer 1500, fact_policy 4863, fact_claims 1529
SELECT 'dim_date' t, COUNT(*) n FROM dbo.dim_date UNION ALL
SELECT 'dim_product', COUNT(*) FROM dbo.dim_product UNION ALL
SELECT 'dim_branch', COUNT(*) FROM dbo.dim_branch UNION ALL
SELECT 'dim_customer', COUNT(*) FROM dbo.dim_customer UNION ALL
SELECT 'fact_policy', COUNT(*) FROM dbo.fact_policy UNION ALL
SELECT 'fact_claims', COUNT(*) FROM dbo.fact_claims;

-- 2) Prove the SCD Type 2 works: change 5 customers to High risk in staging, then run only the customer load.
UPDATE stg.customers SET RiskCategory = 'High' WHERE CustomerId IN (1, 2, 3, 4, 5) AND RiskCategory <> 'High';
EXEC dbo.usp_load_dim_customer @EffectiveDate = '2026-12-01';

-- Customers that changed now have two rows: one expired (IsCurrent = 0), one current.
SELECT CustomerId, RiskCategory, EffectiveFrom, EffectiveTo, IsCurrent
FROM dbo.dim_customer WHERE CustomerId IN (1, 2, 3, 4, 5) ORDER BY CustomerId, EffectiveFrom;

-- 3) Rebuild the facts with the new dimension versions, then a first business query.
EXEC dbo.usp_load_facts;

SELECT pr.Product,
       SUM(fp.AnnualPremium) AS PremiumWritten,
       (SELECT SUM(fc.PaidAmount) FROM dbo.fact_claims fc WHERE fc.ProductKey = pr.ProductKey) AS ClaimsPaid,
       (SELECT SUM(fc.PaidAmount) FROM dbo.fact_claims fc WHERE fc.ProductKey = pr.ProductKey) / SUM(fp.AnnualPremium) AS LossRatio
FROM dbo.fact_policy fp JOIN dbo.dim_product pr ON pr.ProductKey = fp.ProductKey
GROUP BY pr.Product, pr.ProductKey ORDER BY LossRatio DESC;
