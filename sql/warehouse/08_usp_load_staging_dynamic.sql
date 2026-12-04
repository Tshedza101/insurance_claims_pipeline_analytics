-- Stage 7: make stg.usp_load_staging deployable.
-- The deployment build resolves the three-part names (InsuranceLH.dbo.*) at deploy time and fails
-- when the target lakehouse has no tables yet. Dynamic SQL is resolved at run time instead.
-- Run this in InsuranceDev (Warehouse) as ONE batch, then redeploy.

ALTER PROCEDURE stg.usp_load_staging AS
BEGIN
  DECLARE @sql NVARCHAR(MAX) = N'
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
    SELECT Product, Category FROM InsuranceLH.dbo.products;';
  EXEC (@sql);
END;
