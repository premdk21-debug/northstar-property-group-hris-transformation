"""Test the NPG files against HR business rules. Reads only; changes nothing.

Corrected files:  python python/validation/validate_npg_data.py
Original files:   python python/validation/validate_npg_data.py data/raw/npg_original
Needs: pip install pandas
Results are printed and saved in testing/test_results.
"""
import sys
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
SRC = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "data/processed/npg"
T = {p.stem: pd.read_csv(p, dtype=str, keep_default_na=False) for p in SRC.glob("*.csv")}
if not T:
    sys.exit(f"No CSV files found in {SRC}")
emp, prop, jobs = T["employees"], T["properties"], T["jobs"]
E, P = emp.set_index("employee_id"), prop.set_index("property_id")
tr, term, hist = T["transfers"], T["terminations"], T["employment_history"]
pay, comp, audit, onb, integ = (T[k] for k in ("payroll", "compensation", "audit_logs", "onboarding", "integration_logs"))
ok = tr[tr.approval_status == "Approved"]
hire = E.hire_date
gone = term.set_index("employee_id").termination_date
results = []


def rule(name, failures, limit=0):
    n = int(failures)
    results.append((f"DQ-{len(results) + 1:02d}", name, n, "PASS" if n <= limit else "FAIL"))


# structure and links
rule("Duplicate primary keys in any file", sum(d.iloc[:, 0].duplicated().sum() for d in T.values()))
rule("Records pointing to an unknown employee", sum((~d.employee_id.isin(E.index)).sum() for d in T.values() if "employee_id" in d))
rule("Employees at an unknown property", (~emp.property_id.isin(P.index)).sum())
m = emp.merge(jobs, on="job_id", how="left", suffixes=("", "_j"))
rule("Job, title and department disagree", ((m.department_id != m.department_id_j) | (m.job_title != m.job_title_j)).sum())
rule("Status and termination record disagree", len(set(emp[emp.employment_status == "Terminated"].employee_id) ^ set(term.employee_id)))
# chronology
rule("Terminated on or before hire date", (term.termination_date <= term.employee_id.map(hire)).sum())
rule("Transferred on or before hire date", (tr.transfer_date <= tr.employee_id.map(hire)).sum())
left = tr.employee_id.map(gone)
rule("Transferred on or after termination", (tr.transfer_date >= left).sum())
# transfers and history
rule("Approved transfer not on employee record", (ok.new_property_id != ok.employee_id.map(E.property_id)).sum())
no = tr[tr.approval_status != "Approved"]
rule("Pending/rejected transfer changed the record", (no.old_property_id != no.employee_id.map(E.property_id)).sum())
h0 = hist[hist.event_type == "Initial Hire"]
rule("History hire date differs from employee record", (h0.effective_date != h0.employee_id.map(hire)).sum())
last = hist.sort_values(["effective_date", "history_id"]).groupby("employee_id").property_id.last()
rule("Latest history property differs from employee record", (last != E.property_id.reindex(last.index)).sum())
rule("Approved transfers missing from integration log", len(set(ok.transfer_id) - set(integ.transaction_id)))
# managers
w = emp[emp.manager_id != ""]
rule("Employees without a manager (12 department heads allowed)", (emp.manager_id == "").sum(), 12)
rule("Manager has left the company", w.manager_id.map(E.employment_status).eq("Terminated").sum())
site_role = P.site_role if "site_role" in P else pd.Series("Property", index=P.index)
same = w.property_id == w.manager_id.map(E.property_id)
leader = w.job_id.isin(["JOB-013", "JOB-014", "JOB-015", "JOB-035", "JOB-040"]) | (
    w.property_id.map(site_role) != "Property")
rule("Site staff whose manager is at another property", (~same & ~leader).sum())
loops = 0
boss = E.manager_id.to_dict()
for i in boss:
    seen = set()
    while i and i not in seen:
        seen.add(i)
        i = boss.get(i, "")
    loops += bool(i)
rule("Employees in a circular reporting line", loops)
# pay
y = pay.merge(comp[["employee_id", "annual_salary"]], on="employee_id")
n = {c: pd.to_numeric(y[c]) for c in ("gross_pay", "taxes", "deductions", "net_pay", "annual_salary")}
final = y.payment_status == "Final Pay"
rule("Gross pay is not salary / 24 (regular pay)", ((n["gross_pay"] - n["annual_salary"] / 24).abs() > .011)[~final].sum())
rule("Net pay is not gross - taxes - deductions", ((n["gross_pay"] - n["taxes"] - n["deductions"] - n["net_pay"]).abs() > .011).sum())
d = y.employee_id.map(gone)
rule("Leaver paid outside their final pay period", (final & ~((d >= y.pay_period_start) & (d <= y.pay_period_end))).sum())
s = emp.merge(comp, on="employee_id")
med = pd.to_numeric(s.annual_salary).groupby(s.job_id).median()
rule("Supervisor median pay below senior technician", med["JOB-039"] < med["JOB-038"])
# onboarding and audit
rule("Onboarding Completed with steps still open", ((onb.onboarding_status == "Completed") & ((onb.documents_verified != "Yes") | (onb.system_access_status != "Granted"))).sum())
rule("Hired before Oct 2026 but onboarding not Completed", ((onb.start_date < "2026-10-01") & (onb.onboarding_status != "Completed")).sum())
a = audit
at = a[a.action == "Employee Terminated"]
rule("Audit says terminated, but no matching record", (at.employee_id.map(gone) != at.action_date).sum())
aa = a[a.action == "Transfer Approved"].merge(ok, on="employee_id", how="left")
rule("Audit says transfer approved, but no matching record", (aa.transfer_date != aa.action_date).sum())
rule("Approved transfers with no audit entry", len(set(ok.employee_id) - set(aa[aa.transfer_date == aa.action_date].employee_id)))
rule("Audit entry dated before the employee was hired", (a.action_date < a.employee_id.map(hire)).sum())
rule("Audit entry made by someone not yet hired", (a.action_date < a.performed_by.map(hire)).sum())
# demo employee
j = E.loc["E01024"]
rule("Jordan Lee (E01024) not set up as planned", (j.first_name, j.last_name, j.job_title, j.property_id, j.employment_status)
     != ("Jordan", "Lee", "Leasing Consultant", "NPG-0045", "Active"))
rule("NPG-0045 not in CA or NPG-0872 not in FL", (P.at["NPG-0045", "state"], P.at["NPG-0872", "state"]) != ("CA", "FL"))

R = pd.DataFrame(results, columns=["check_id", "business_rule", "failures", "result"])
print(f"Checking {SRC}\n")
for r in R.itertuples(index=False):
    print(f"{r.result}  {r.check_id}  {r.business_rule:<58}{r.failures:>7,}")
good = (R.result == "PASS").sum()
print(f"\n{good} of {len(R)} checks passed.")
out = ROOT / "testing/test_results"
out.mkdir(parents=True, exist_ok=True)
R.to_csv(out / ("validation_original.csv" if "original" in SRC.name else "validation_corrected.csv"), index=False)
sys.exit(0 if good == len(R) else 1)
