-- Stage 3 / script 2: load procedures. Run each CREATE as its own batch (GO separates them).
-- Lakehouse tables are read with three-part names: InsuranceLH.dbo.<table> (same workspace).

CREATE PROCEDURE stg.usp_load_staging AS
BEGIN
  TRUNCATE TABLE stg.policies;  INSERT INTO stg.policies
    SELECT PolicyId, CustomerId, Product, BranchId, StartDate, EndDate, AnnualPremium, SumInsured, Status, PaymentFrequency
    FROM InsuranceLH.dbo.silver_policies;

  TRUNCATE TABLE stg.claims;    INSERT INTO stg.claims
    SELECT ClaimId, PolicyId, LossDate, ReportedDate, ClaimType, ClaimedAmount, PaidAmount, Status, SettledDate, DaysToSettle, FraudFlag
    FROM InsuranceLH.dbo.silver_claims;

  TRUNCATE TABLE stg.customers; INSERT INTO stg.customers
    SELECT CAST(CustomerId AS INT), FirstName, LastName, Email, Phone, City, CAST(BranchId AS INT), RiskCategory, CAST(JoinDate AS DATE)
    FROM InsuranceLH.dbo.bronze_customers;

  TRUNCATE TABLE stg.branches;  INSERT INTO stg.branches
    SELECT CAST(BranchId AS INT), BranchName, Province, ManagerEmail FROM InsuranceLH.dbo.branches;

  TRUNCATE TABLE stg.products;  INSERT INTO stg.products
    SELECT Product, Category FROM InsuranceLH.dbo.products;
END;
GO

CREATE PROCEDURE dbo.usp_load_dim_static AS
BEGIN
  -- DELETE, not TRUNCATE: Fabric blocks TRUNCATE on tables referenced by a foreign key
  -- date dimension 2022-01-01 to 2026-12-31 (1,826 rows)
  DELETE FROM dbo.dim_date;
  WITH d(x) AS (SELECT x FROM (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) v(x)),
  n AS (SELECT a.x + 10*b.x + 100*c.x + 1000*e.x AS i FROM d a CROSS JOIN d b CROSS JOIN d c CROSS JOIN d e)
  INSERT INTO dbo.dim_date
  SELECT YEAR(dt)*10000 + MONTH(dt)*100 + DAY(dt), dt, YEAR(dt), DATEPART(quarter, dt), MONTH(dt),
         DATENAME(month, dt), DAY(dt), DATENAME(weekday, dt),
         CASE WHEN DATENAME(weekday, dt) IN ('Saturday','Sunday') THEN 1 ELSE 0 END
  FROM (SELECT DATEADD(day, i, CAST('2022-01-01' AS DATE)) AS dt FROM n
        WHERE i <= DATEDIFF(day, '2022-01-01', '2026-12-31')) t;

  DELETE FROM dbo.dim_product;
  INSERT INTO dbo.dim_product SELECT ROW_NUMBER() OVER (ORDER BY Product), Product, Category FROM stg.products;

  DELETE FROM dbo.dim_branch;
  INSERT INTO dbo.dim_branch SELECT ROW_NUMBER() OVER (ORDER BY BranchId), BranchId, BranchName, Province, ManagerEmail FROM stg.branches;
END;
GO

-- SCD Type 2: when RiskCategory or City changes, expire the current row and insert a new version.
CREATE PROCEDURE dbo.usp_load_dim_customer @EffectiveDate DATE AS
BEGIN
  UPDATE dbo.dim_customer
  SET EffectiveTo = @EffectiveDate, IsCurrent = 0
  WHERE IsCurrent = 1
    AND EXISTS (SELECT 1 FROM stg.customers s
                WHERE s.CustomerId = dim_customer.CustomerId
                  AND (s.RiskCategory <> dim_customer.RiskCategory OR s.City <> dim_customer.City));

  INSERT INTO dbo.dim_customer
  SELECT (SELECT ISNULL(MAX(CustomerKey), 0) FROM dbo.dim_customer) + ROW_NUMBER() OVER (ORDER BY s.CustomerId),
         s.CustomerId, s.FirstName, s.LastName, s.Email, s.Phone, s.City, s.BranchId, s.RiskCategory, s.JoinDate,
         CASE WHEN EXISTS (SELECT 1 FROM dbo.dim_customer x WHERE x.CustomerId = s.CustomerId)
              THEN @EffectiveDate ELSE CAST('1900-01-01' AS DATE) END,
         CAST('9999-12-31' AS DATE), 1
  FROM stg.customers s
  WHERE NOT EXISTS (SELECT 1 FROM dbo.dim_customer d WHERE d.CustomerId = s.CustomerId AND d.IsCurrent = 1);
END;
GO

-- Facts are rebuilt each run. Customer is looked up point-in-time (the version valid on the policy start / loss date).
CREATE PROCEDURE dbo.usp_load_facts AS
BEGIN
  TRUNCATE TABLE dbo.fact_policy;
  INSERT INTO dbo.fact_policy
  SELECT p.PolicyId, c.CustomerKey, pr.ProductKey, b.BranchKey,
         YEAR(p.StartDate)*10000 + MONTH(p.StartDate)*100 + DAY(p.StartDate),
         YEAR(p.EndDate)*10000 + MONTH(p.EndDate)*100 + DAY(p.EndDate),
         p.AnnualPremium, p.SumInsured, p.Status, p.PaymentFrequency
  FROM stg.policies p
  JOIN dbo.dim_customer c ON c.CustomerId = p.CustomerId AND p.StartDate >= c.EffectiveFrom AND p.StartDate < c.EffectiveTo
  JOIN dbo.dim_product pr ON pr.Product = p.Product
  JOIN dbo.dim_branch b   ON b.BranchId = p.BranchId;

  TRUNCATE TABLE dbo.fact_claims;
  INSERT INTO dbo.fact_claims
  SELECT cl.ClaimId, cl.PolicyId, c.CustomerKey, pr.ProductKey, b.BranchKey,
         YEAR(cl.LossDate)*10000 + MONTH(cl.LossDate)*100 + DAY(cl.LossDate),
         YEAR(cl.ReportedDate)*10000 + MONTH(cl.ReportedDate)*100 + DAY(cl.ReportedDate),
         CASE WHEN cl.SettledDate IS NULL THEN NULL
              ELSE YEAR(cl.SettledDate)*10000 + MONTH(cl.SettledDate)*100 + DAY(cl.SettledDate) END,
         cl.ClaimType, cl.ClaimedAmount, cl.PaidAmount, cl.Status, cl.DaysToSettle, cl.FraudFlag
  FROM stg.claims cl
  JOIN stg.policies p     ON p.PolicyId = cl.PolicyId
  JOIN dbo.dim_customer c ON c.CustomerId = p.CustomerId AND cl.LossDate >= c.EffectiveFrom AND cl.LossDate < c.EffectiveTo
  JOIN dbo.dim_product pr ON pr.Product = p.Product
  JOIN dbo.dim_branch b   ON b.BranchId = p.BranchId;
END;
GO

CREATE PROCEDURE dbo.usp_run_load @EffectiveDate DATE AS
BEGIN
  EXEC stg.usp_load_staging;
  EXEC dbo.usp_load_dim_static;
  EXEC dbo.usp_load_dim_customer @EffectiveDate;
  EXEC dbo.usp_load_facts;
END;
GO
