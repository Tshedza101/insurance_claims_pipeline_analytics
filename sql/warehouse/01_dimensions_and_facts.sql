-- Stage 3 / script 1: schemas, tables, keys. Run in the InsuranceDW warehouse (InsuranceDev workspace).
CREATE SCHEMA stg;
GO

-- ---------- staging (copies of the lakehouse tables) ----------
CREATE TABLE stg.policies  (PolicyId INT, CustomerId INT, Product VARCHAR(50), BranchId INT, StartDate DATE, EndDate DATE,
                            AnnualPremium DECIMAL(12,2), SumInsured DECIMAL(14,2), Status VARCHAR(20), PaymentFrequency VARCHAR(20));
CREATE TABLE stg.claims    (ClaimId INT, PolicyId INT, LossDate DATE, ReportedDate DATE, ClaimType VARCHAR(50),
                            ClaimedAmount DECIMAL(14,2), PaidAmount DECIMAL(14,2), Status VARCHAR(20), SettledDate DATE,
                            DaysToSettle INT, FraudFlag INT);
CREATE TABLE stg.customers (CustomerId INT, FirstName VARCHAR(50), LastName VARCHAR(50), Email VARCHAR(100), Phone VARCHAR(20),
                            City VARCHAR(50), BranchId INT, RiskCategory VARCHAR(10), JoinDate DATE);
CREATE TABLE stg.branches  (BranchId INT, BranchName VARCHAR(50), Province VARCHAR(50), ManagerEmail VARCHAR(100));
CREATE TABLE stg.products  (Product VARCHAR(50), Category VARCHAR(50));
GO

-- ---------- dimensions ----------
CREATE TABLE dbo.dim_date (
  DateKey INT NOT NULL, [Date] DATE NOT NULL, [Year] INT, Quarter INT, MonthNumber INT,
  MonthName VARCHAR(20), DayOfMonth INT, DayName VARCHAR(20), IsWeekend BIT);

CREATE TABLE dbo.dim_product (ProductKey INT NOT NULL, Product VARCHAR(50), Category VARCHAR(50));

CREATE TABLE dbo.dim_branch (BranchKey INT NOT NULL, BranchId INT, BranchName VARCHAR(50), Province VARCHAR(50), ManagerEmail VARCHAR(100));

-- SCD Type 2 on RiskCategory and City
CREATE TABLE dbo.dim_customer (
  CustomerKey INT NOT NULL, CustomerId INT NOT NULL, FirstName VARCHAR(50), LastName VARCHAR(50),
  Email VARCHAR(100), Phone VARCHAR(20), City VARCHAR(50), BranchId INT, RiskCategory VARCHAR(10), JoinDate DATE,
  EffectiveFrom DATE NOT NULL, EffectiveTo DATE NOT NULL, IsCurrent BIT NOT NULL);

-- ---------- facts ----------
CREATE TABLE dbo.fact_policy (
  PolicyId INT NOT NULL, CustomerKey INT, ProductKey INT, BranchKey INT, StartDateKey INT, EndDateKey INT,
  AnnualPremium DECIMAL(12,2), SumInsured DECIMAL(14,2), Status VARCHAR(20), PaymentFrequency VARCHAR(20));

CREATE TABLE dbo.fact_claims (
  ClaimId INT NOT NULL, PolicyId INT, CustomerKey INT, ProductKey INT, BranchKey INT,
  LossDateKey INT, ReportedDateKey INT, SettledDateKey INT, ClaimType VARCHAR(50),
  ClaimedAmount DECIMAL(14,2), PaidAmount DECIMAL(14,2), Status VARCHAR(20), DaysToSettle INT, FraudFlag INT);
GO

-- ---------- keys (not enforced in Fabric Warehouse, but they document the model and help Power BI) ----------
ALTER TABLE dbo.dim_date     ADD CONSTRAINT pk_dim_date     PRIMARY KEY NONCLUSTERED (DateKey) NOT ENFORCED;
ALTER TABLE dbo.dim_product  ADD CONSTRAINT pk_dim_product  PRIMARY KEY NONCLUSTERED (ProductKey) NOT ENFORCED;
ALTER TABLE dbo.dim_branch   ADD CONSTRAINT pk_dim_branch   PRIMARY KEY NONCLUSTERED (BranchKey) NOT ENFORCED;
ALTER TABLE dbo.dim_customer ADD CONSTRAINT pk_dim_customer PRIMARY KEY NONCLUSTERED (CustomerKey) NOT ENFORCED;
ALTER TABLE dbo.fact_policy  ADD CONSTRAINT pk_fact_policy  PRIMARY KEY NONCLUSTERED (PolicyId) NOT ENFORCED;
ALTER TABLE dbo.fact_claims  ADD CONSTRAINT pk_fact_claims  PRIMARY KEY NONCLUSTERED (ClaimId) NOT ENFORCED;

ALTER TABLE dbo.fact_policy ADD CONSTRAINT fk_pol_cust FOREIGN KEY (CustomerKey) REFERENCES dbo.dim_customer (CustomerKey) NOT ENFORCED;
ALTER TABLE dbo.fact_policy ADD CONSTRAINT fk_pol_prod FOREIGN KEY (ProductKey)  REFERENCES dbo.dim_product (ProductKey)  NOT ENFORCED;
ALTER TABLE dbo.fact_policy ADD CONSTRAINT fk_pol_br   FOREIGN KEY (BranchKey)   REFERENCES dbo.dim_branch (BranchKey)    NOT ENFORCED;
ALTER TABLE dbo.fact_policy ADD CONSTRAINT fk_pol_date FOREIGN KEY (StartDateKey) REFERENCES dbo.dim_date (DateKey)       NOT ENFORCED;
ALTER TABLE dbo.fact_claims ADD CONSTRAINT fk_clm_cust FOREIGN KEY (CustomerKey) REFERENCES dbo.dim_customer (CustomerKey) NOT ENFORCED;
ALTER TABLE dbo.fact_claims ADD CONSTRAINT fk_clm_prod FOREIGN KEY (ProductKey)  REFERENCES dbo.dim_product (ProductKey)  NOT ENFORCED;
ALTER TABLE dbo.fact_claims ADD CONSTRAINT fk_clm_br   FOREIGN KEY (BranchKey)   REFERENCES dbo.dim_branch (BranchKey)    NOT ENFORCED;
ALTER TABLE dbo.fact_claims ADD CONSTRAINT fk_clm_date FOREIGN KEY (LossDateKey) REFERENCES dbo.dim_date (DateKey)        NOT ENFORCED;
