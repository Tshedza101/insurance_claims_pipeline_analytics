# Stage 1: Ingest

Goal: raw CSVs in a lakehouse, and bronze and reference tables ready for the cleaning notebook.

## Steps
1. Create workspaces `InsuranceDev` and `InsuranceProd` (Fabric or Trial capacity).
2. In `InsuranceDev`: New item > Lakehouse > `InsuranceLH` (schemas on).
3. Create folder `Files/bronze` and upload `policies.csv`, `claims.csv`, `customers.csv`.
4. Load to Tables > New table: `bronze_policies`, `bronze_claims`, `bronze_customers` (use header, comma).
5. Dataflow Gen2 for `branches.csv` and `products.csv`: set types, trim text, destination InsuranceLH tables `branches` and `products`.
6. Verify counts: bronze_policies 5,120; bronze_claims 1,852; bronze_customers 1,500; branches 5; products 5.

## Notes / what went wrong
(Write problems and fixes here.)
