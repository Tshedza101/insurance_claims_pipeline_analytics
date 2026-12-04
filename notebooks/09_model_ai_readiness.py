# Stage 8: AI-readiness hygiene for InsuranceModel that needs no Copilot capacity.
# Run in a notebook in InsuranceDev. Writes descriptions and hides technical key columns.
# %pip install semantic-link-labs   (run once, then restart the kernel)
from sempy_labs.tom import connect_semantic_model

DATASET, WORKSPACE = "InsuranceModel", "InsuranceDev"

measure_desc = {
    "Premium Written":     "Total annual premium written on policies. Rand.",
    "Claims Paid":         "Total amount paid on claims. Rand.",
    "Loss Ratio":          "Simplified loss ratio: Claims Paid divided by Premium Written (not earned premium, not incurred claims).",
    "Policy Count":        "Number of policies.",
    "Claim Count":         "Number of claims.",
    "Claim Frequency":     "Claim Count divided by Policy Count.",
    "Avg Claim Severity":  "Average amount paid per claim. Rand.",
    "Avg Days to Settle":  "Average days from loss date to settlement, settled claims only.",
    "Lapse Rate":          "Share of policies that lapsed.",
}
table_desc = {
    "dim_branch":   "Branch and province. Synthetic data.",
    "dim_customer": "Customer with risk category. Slowly changing dimension (Type 2): history kept as versions.",
    "dim_product":  "Insurance product and category.",
    "dim_date":     "Calendar date table, 2022 to 2026.",
    "fact_policy":  "One row per policy. Synthetic data.",
    "fact_claims":  "One row per claim. Synthetic data.",
}

with connect_semantic_model(dataset=DATASET, workspace=WORKSPACE, readonly=False) as tom:
    for t in tom.model.Tables:
        if t.Name in table_desc:
            t.Description = table_desc[t.Name]
        for m in t.Measures:
            if m.Name in measure_desc:
                m.Description = measure_desc[m.Name]
        for c in t.Columns:
            if c.Name.endswith("Key") or c.Name.endswith("Id"):
                c.IsHidden = True
print("done: descriptions set, key columns hidden")
