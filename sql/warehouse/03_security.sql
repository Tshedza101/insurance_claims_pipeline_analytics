-- Stage 5 / warehouse security. Run each BLOCK separately in the InsuranceDW query editor
-- (select the block, then Run). As a workspace admin you still see unmasked data.

-- ===== Block 1: dynamic data masking on customer PII =====
ALTER TABLE dbo.dim_customer ALTER COLUMN Email     ADD MASKED WITH (FUNCTION = 'email()');
ALTER TABLE dbo.dim_customer ALTER COLUMN Phone     ADD MASKED WITH (FUNCTION = 'default()');
ALTER TABLE dbo.dim_customer ALTER COLUMN FirstName ADD MASKED WITH (FUNCTION = 'partial(1,"XXXXXXX",0)');

-- ===== Block 2: roles =====
CREATE ROLE ClaimsAnalyst;
CREATE ROLE CustomerService;
GRANT SELECT ON SCHEMA::dbo TO ClaimsAnalyst;
GRANT SELECT ON SCHEMA::dbo TO CustomerService;

-- ===== Block 3: column-level security =====
DENY SELECT ON dbo.dim_customer(LastName) TO ClaimsAnalyst;
-- if rejected: DENY SELECT ON OBJECT::dbo.dim_customer(LastName) TO ClaimsAnalyst;

-- ===== Block 4 (optional): let customer service see unmasked values =====
-- GRANT UNMASK ON SCHEMA::dbo TO CustomerService;
-- the editor may not accept UNMASK; skip it if so and note it in the README

-- ===== Block 5: review =====
SELECT name, is_masked FROM sys.masked_columns WHERE object_id = OBJECT_ID('dbo.dim_customer');
SELECT name, type_desc FROM sys.database_principals WHERE type = 'R' AND name IN ('ClaimsAnalyst','CustomerService');
