"""Synthetic short-term insurance data for the end-to-end Fabric project.
Run:  python generate_data.py   ->  writes CSVs into ./data
Everything is fictional. Deliberately includes dirty rows so the Bronze -> Silver
notebook has real cleaning and business-rule work to do.
"""
import csv, random, os
from datetime import date, timedelta

random.seed(7)
os.makedirs("data", exist_ok=True)

BRANCHES = [(1, "Johannesburg", "Gauteng"), (2, "Cape Town", "Western Cape"),
            (3, "Durban", "KwaZulu-Natal"), (4, "Polokwane", "Limpopo"),
            (5, "Gqeberha", "Eastern Cape")]
# product: (name, category, premium range, sum insured range, claim prob, claim types, avg severity share)
PRODUCTS = {
    "Motor":      ("Personal",   (6000, 24000),  (80000, 450000),  0.26, ["Accident", "Theft", "Windscreen", "Hijacking"]),
    "Home":       ("Personal",   (3000, 14000),  (300000, 1800000), 0.12, ["Burglary", "Fire", "Storm Damage", "Water Damage"]),
    "Household Contents": ("Personal", (1800, 9000), (80000, 500000), 0.14, ["Burglary", "Fire", "Water Damage"]),
    "Funeral":    ("Life",       (700, 3600),    (15000, 80000),   0.04, ["Death Benefit"]),
    "Commercial": ("Commercial", (12000, 90000), (500000, 6000000), 0.15, ["Fire", "Theft", "Business Interruption"]),
}
PNAMES = list(PRODUCTS)

def w(name, header, rows):
    with open(f"data/{name}.csv", "w", newline="") as f:
        cw = csv.writer(f); cw.writerow(header); cw.writerows(rows)

# branches (SalesRep = branch manager email, used for row-level security)
w("branches", ["BranchId", "BranchName", "Province", "ManagerEmail"],
  [[i, c, p, f"manager{i}@safeguard-demo.co.za"] for i, c, p in BRANCHES])
# products reference
w("products", ["Product", "Category"], [[k, v[0]] for k, v in PRODUCTS.items()])

# customers (PII: email, phone) - no ID numbers on purpose
first = ["Thabo", "Lerato", "Sipho", "Naledi", "Pieter", "Ayesha", "Kabelo", "Zanele", "Johan", "Nomsa", "Tebogo", "Fatima"]
last = ["Mokoena", "Dlamini", "Naidoo", "Botha", "Khumalo", "Pillay", "Sithole", "van Wyk", "Mahlangu", "Nkosi", "Molefe"]
customers = []
for cid in range(1, 1501):
    fn, ln = random.choice(first), random.choice(last)
    b = random.choice(BRANCHES)
    customers.append([cid, fn, ln, f"{fn.lower()}.{ln.lower().replace(' ','')}{cid}@example.com",
                      f"07{random.randint(10000000, 99999999)}", b[1], b[0],
                      random.choice(["Low", "Medium", "High"]),
                      (date(2022, 1, 1) + timedelta(days=random.randint(0, 900))).isoformat()])
w("customers", ["CustomerId", "FirstName", "LastName", "Email", "Phone", "City", "BranchId", "RiskCategory", "JoinDate"], customers)

# policies
policies, pid = [], 10000
for _ in range(5000):
    pid += 1
    c = random.choice(customers)
    prod = random.choice(PNAMES)
    cat, prem, si, prob, types = PRODUCTS[prod]
    start = date(2024, 1, 1) + timedelta(days=random.randint(0, 700))
    end = start + timedelta(days=364)
    status = random.choices(["Active", "Lapsed", "Cancelled"], [0.78, 0.15, 0.07])[0]
    policies.append([pid, c[0], prod, c[6], start.isoformat(), end.isoformat(),
                     round(random.uniform(*prem), 2), round(random.uniform(*si), -3), status,
                     random.choice(["Monthly", "Monthly", "Annual"])])

# claims (only inside the cover period, valid at first)
claims, clid = [], 500000
for p in policies:
    prod = p[2]; prob = PRODUCTS[prod][3]; types = PRODUCTS[prod][4]
    if random.random() < min(0.9, prob * 2.5):
        clid += 1
        s, e = date.fromisoformat(p[4]), date.fromisoformat(p[5])
        loss = s + timedelta(days=random.randint(1, 360))
        rep = loss + timedelta(days=random.choice([0, 0, 1, 2, 3, 7, 14]))
        claimed = round(min(p[7], random.lognormvariate(10.0, 1.0)), 2)
        status = random.choices(["Settled", "Rejected", "Open"], [0.68, 0.12, 0.20])[0]
        paid = round(claimed * random.uniform(0.7, 1.0), 2) if status == "Settled" else 0
        settled = (rep + timedelta(days=random.randint(3, 60))).isoformat() if status == "Settled" else ""
        claims.append([clid, p[0], loss.isoformat(), rep.isoformat(), random.choice(types),
                       claimed, paid, status, settled, random.choices([0, 1], [0.95, 0.05])[0]])

# ---- inject dirt ----
pol = [r[:] for r in policies]
dups_p = [random.choice(pol)[:] for _ in range(120)]                                  # duplicate policies
for r in random.sample(pol, 70): r[1] = ""                                             # null customer
for r in random.sample(pol, 40): r[5] = r[4][:4] + "-01-01"; r[4] = r[4][:4] + "-12-31"  # end before start
for r in random.sample(pol, 30): r[6] = -abs(r[6])                                     # negative premium
pol += dups_p; random.shuffle(pol)
w("policies", ["PolicyId", "CustomerId", "Product", "BranchId", "StartDate", "EndDate", "AnnualPremium", "SumInsured", "Status", "PaymentFrequency"], pol)

cl = [r[:] for r in claims]
dups_c = [random.choice(cl)[:] for _ in range(100)]                                    # duplicate claims
for r in random.sample(cl, 60): r[1] = 99999999                                        # orphan policy
for r in random.sample(cl, 50): r[2] = (date.fromisoformat(r[2]) - timedelta(days=500)).isoformat()  # loss before cover
for r in random.sample(cl, 40): r[3] = (date.fromisoformat(r[2]) - timedelta(days=5)).isoformat()    # reported before loss
for r in random.sample(cl, 40): r[5] = -abs(r[5])                                      # negative claimed
cl += dups_c; random.shuffle(cl)
w("claims", ["ClaimId", "PolicyId", "LossDate", "ReportedDate", "ClaimType", "ClaimedAmount", "PaidAmount", "Status", "SettledDate", "FraudFlag"], cl)
print(f"policies={len(pol)} claims={len(cl)} customers={len(customers)}")
