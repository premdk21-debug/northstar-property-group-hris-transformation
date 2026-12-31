"""Repair the synthetic NPG files and cut the HUD file down to safe columns.

Run from the project folder:  python python/data_generation/repair_npg_data.py
Needs: pip install pandas openpyxl

Reads   data/raw/npg_original/*.csv  and  data/raw/HUD_Data.xlsx   (never changed)
Writes  data/processed/npg/*.csv     corrected SYNTHETIC_NPG files
        data/reference/ref_hud_property.csv      PUBLIC_REFERENCE, no contact details
        data/source_metadata/correction_log.csv  what was changed and why

A fixed seed means the same input always gives the same output.
"""
import random
from collections import defaultdict
from pathlib import Path

import numpy as np
import pandas as pd

SEED = 2026
AS_OF = pd.Timestamp("2026-12-15")        # end of the payroll period in the data
AUDIT_START = pd.Timestamp("2025-01-01")
JORDAN, JORDAN_OLD, JORDAN_NEW = "E01024", "NPG-0045", "NPG-0872"

ROOT = Path(__file__).resolve().parents[2]
RAW, OUT = ROOT / "data/raw/npg_original", ROOT / "data/processed/npg"
rng = random.Random(SEED)
log = []


def note(table, record, field, old, new, reason):
    log.append((table, record, field, old, new, reason))


def rand_date(start, end):
    return start + pd.Timedelta(days=rng.randint(0, max((end - start).days, 0)))


# Salary bands (USD) by job. Synthetic: chosen so each step up in a job family
# pays more. They are NOT BLS figures.
BANDS = {
    1: (38, 50), 2: (46, 62), 3: (58, 80), 4: (85, 120), 5: (140, 185),
    6: (38, 50), 7: (48, 66), 8: (60, 82), 9: (85, 118), 10: (130, 170),
    11: (40, 54), 12: (54, 72), 13: (72, 98), 14: (105, 140), 15: (160, 210),
    16: (42, 56), 17: (58, 80), 18: (68, 95), 19: (95, 130), 20: (145, 190),
    21: (45, 64), 22: (68, 95), 23: (65, 90), 24: (80, 108), 25: (110, 150),
    26: (44, 60), 27: (58, 80), 28: (60, 84), 29: (100, 140), 30: (180, 235),
    31: (35, 44), 32: (40, 54), 33: (50, 66), 34: (64, 86), 35: (115, 150),
    36: (35, 45), 37: (43, 60), 38: (55, 74), 39: (68, 90), 40: (115, 150),
    41: (36, 47), 42: (40, 54), 43: (48, 65), 44: (78, 108), 45: (130, 170),
    46: (40, 53), 47: (52, 72), 48: (70, 94), 49: (92, 126), 50: (140, 180),
    51: (42, 56), 52: (54, 76), 53: (72, 98), 54: (95, 130), 55: (140, 180),
    56: (37, 49), 57: (42, 56), 58: (58, 82), 59: (75, 102), 60: (120, 160),
}


def J(n):
    return f"JOB-{n:03d}"


# On-site team, in the order roles are added as a property gets bigger.
ONSITE = [13, 32, 37, 11, 36, 31, 37, 42, 32, 12, 38, 37, 36, 32, 33, 37, 39, 34, 41,
          37, 32, 36, 12, 42, 38, 31]
SUPERVISOR_FROM = 17                      # sites this big get a supervisor
# Office teams: department -> (head job, manager job, {staff job: people})
OFFICE = {
    "HR": (5, 4, {1: 70, 2: 90, 3: 130}),
    "Payroll": (10, 9, {6: 45, 7: 55, 8: 25}),
    "Finance": (20, 19, {16: 150, 17: 180, 18: 90}),
    "IT": (25, 25, {21: 130, 22: 80, 23: 20, 24: 6}),
    "Legal": (30, 29, {26: 45, 27: 40, 28: 20}),
    "CX": (45, 44, {41: 160, 43: 120}),
    "Compliance": (50, 49, {46: 60, 47: 90, 48: 40}),
    "Recruitment": (55, 54, {51: 70, 52: 120, 53: 45}),
    "Admin": (60, 59, {56: 120, 57: 100, 58: 40}),
}
TEAM = 10                                 # people per office manager

# ---------------------------------------------------------------- load
T = {p.stem: pd.read_csv(p, dtype=str, keep_default_na=False)
     for p in sorted(RAW.glob("*.csv"))}
jobs = T["jobs"].set_index("job_id")
prop = T["properties"].set_index("property_id")
before = T["employees"].copy()

# ---------------------------------------------------------------- 1. Jordan Lee
# Swap IDs with an existing Jordan Lee so no employee is added or lost.
busy = set().union(*(T[t]["employee_id"] for t in
                     ("transfers", "terminations", "onboarding", "integration_logs")))
e = T["employees"]
pool = e[(e.first_name == "Jordan") & (e.last_name == "Lee")
         & (e.employment_status == "Active")
         & e.hire_date.between("2020-01-01", "2024-06-30")
         & ~e.employee_id.isin(busy)]
other = pool.employee_id.iloc[0]
swap = {JORDAN: other, other: JORDAN}
for name, d in T.items():
    for col in ("employee_id", "manager_id", "performed_by"):
        if col in d:
            d[col] = d[col].replace(swap)
who = before.set_index("employee_id").loc[JORDAN]
note("all tables", JORDAN, "employee_id", f"{who.first_name} {who.last_name}", "Jordan Lee",
     f"IDs {JORDAN} and {other} swapped so the demo employee has the planned ID")
for pid, city, state, region in ((JORDAN_OLD, "San Diego", "CA", "West"),
                                 (JORDAN_NEW, "Tampa", "FL", "Southeast")):
    new = dict(property_name=f"{city} Residential Property {pid[-4:]}", city=city,
               state=state, region=region, property_type="Multifamily")
    for col, val in new.items():
        note("properties", pid, col, prop.at[pid, col], val, "Match the Jordan Lee scenario")
        prop.at[pid, col] = val

emp = T["employees"].sort_values("employee_id").set_index("employee_id")
tr = T["transfers"].set_index("employee_id")
term = T["terminations"].set_index("employee_id")
for d, col in ((emp, "hire_date"), (tr, "transfer_date"), (term, "termination_date")):
    d[col] = pd.to_datetime(d[col])

# ---------------------------------------------------------------- 2. dates
for i in term.index.intersection(tr.index):       # transfer must precede leaving
    if tr.at[i, "transfer_date"] >= term.at[i, "termination_date"]:
        new = min(tr.at[i, "transfer_date"] + pd.Timedelta(days=rng.randint(30, 120)),
                  pd.Timestamp("2026-11-30"))
        note("terminations", term.at[i, "termination_id"], "termination_date",
             term.at[i, "termination_date"].date(), new.date(), "Transfer was dated after termination")
        term.at[i, "termination_date"] = new
for i in emp.index.intersection(tr.index.union(term.index)):
    first = min(d for d in (tr.transfer_date.get(i), term.termination_date.get(i)) if d is not None)
    if emp.at[i, "hire_date"] >= first:
        new = max(first - pd.Timedelta(days=rng.randint(90, 1500)), pd.Timestamp("2018-01-01"))
        note("employees", i, "hire_date", emp.at[i, "hire_date"].date(), new.date(),
             "Hire date was on or after the transfer or termination")
        emp.at[i, "hire_date"] = new

# ---------------------------------------------------------------- 3. offices
units = prop.total_units.astype(int)
prop["site_role"] = "Property"
usable = prop[(prop.property_type == "Commercial")].index.difference([JORDAN_OLD, JORDAN_NEW])
office = {r: units[[p for p in usable if prop.at[p, "region"] == r]].idxmax()
          for r in sorted(prop.region.unique())}
hq_region = "South Central"
prop.loc[list(office.values()), "site_role"] = "Regional Office"
prop.loc[office[hq_region], "site_role"] = "Headquarters"
regions = sorted(office)

# ---------------------------------------------------------------- 4. staffing
orig_job = emp.job_id.to_dict()
status = emp.employment_status.to_dict()
hired = emp.hire_date.to_dict()
place, role, boss = {}, {}, {}            # employee -> property, job, manager
fixed = {i: (r.new_property_id if r.approval_status == "Approved" else r.old_property_id)
         for i, r in tr.iterrows()}       # transferred staff stay on their record
fixed[JORDAN] = JORDAN_OLD
current = [i for i in emp.index if status[i] != "Terminated"]
free = {i for i in current if i not in fixed}


def ranked(people, job, lead=False):
    """Best fits first: same original job, then longer service (with some noise)."""
    return sorted(people, key=lambda i: (
        lead and status[i] != "Active", orig_job[i] != J(job),
        hired[i].toordinal() + rng.gauss(0, 700)))


def take(job, n, lead=False):
    chosen = ranked(sorted(free), job, lead)[:n]
    free.difference_update(chosen)
    for i in chosen:
        role[i] = J(job)
    return chosen


leavers = [i for i in emp.index if status[i] == "Terminated"]
office_leavers = [i for i in leavers if i not in fixed]
office_leavers = rng.sample(office_leavers, 42)
teams = []                                # (site, manager, staff jobs)
for head_job, mgr_job, staff in OFFICE.values():
    head = take(head_job, 1, True)[0]
    place[head], boss[head] = office[hq_region], ""
    people = [i for job, n in staff.items() for i in take(job, n)]
    rng.shuffle(people)
    groups = [people[k:k + TEAM] for k in range(0, len(people), TEAM)]
    for k, (mgr, group) in enumerate(zip(take(mgr_job, len(groups), True), groups)):
        site = office[hq_region] if k % 2 == 0 else office[regions[(k // 2) % len(regions)]]
        place[mgr], boss[mgr] = site, head
        for i in group:
            place[i], boss[i] = site, mgr
        teams.append((site, mgr, list(staff)))
for i in office_leavers:
    site, mgr, staff = rng.choice(teams)
    place[i], boss[i], role[i] = site, mgr, J(rng.choice(staff))

# Field leadership: one national head plus one leader per region.
vp = {}
for job in (15, 35, 40):
    people = take(job, 1 + len(regions), True)
    place[people[0]], boss[people[0]] = office[hq_region], ""
    for r, i in zip(regions, people[1:]):
        place[i], boss[i] = office[r], people[0]
        if job == 15:
            vp[r] = i
rpm_of = {}                               # property -> Regional Property Manager
for r in regions:
    sites = sorted(prop.index[prop.region == r], key=lambda p: (prop.at[p, "state"], prop.at[p, "city"], p))
    for k in range(0, len(sites), 12):
        rpm = take(14, 1, True)[0]
        place[rpm], boss[rpm] = office[r], vp[r]
        rpm_of.update(dict.fromkeys(sites[k:k + 12], rpm))

# On-site headcount: a base team plus more people as unit count rises.
onsite = [i for i in current if i in free or i in fixed]
weight = 5 + 0.0385 * units
want = weight * len(onsite) / weight.sum()
size = np.floor(want).astype(int)
short = len(onsite) - size.sum()
size[(want - size).sort_values(ascending=False, kind="stable").index[:short]] += 1
site_staff = defaultdict(list)
for i in current:
    if i in fixed:
        site_staff[fixed[i]].append(i)
rest = sorted(free)
rng.shuffle(rest)
moved = []
for i in rest:                            # keep people where they were if there is room
    p = emp.at[i, "property_id"]
    (site_staff[p] if len(site_staff[p]) < size[p] else moved).append(i)
for p in prop.index:
    while len(site_staff[p]) < size[p]:
        site_staff[p].append(moved.pop())
assert not moved

for p in prop.index:
    people, n = set(site_staff[p]), len(site_staff[p])
    slots = ONSITE[:n] + [37] * max(0, n - len(ONSITE))
    if p == JORDAN_OLD:
        people.remove(JORDAN)
        slots.remove(32)
        role[JORDAN] = J(32)
    slots.sort(key=lambda s: s not in (13, 39, 34))   # fill the leaders first
    for job in slots:
        i = ranked(sorted(people), job, job in (13, 39))[0]
        people.remove(i)
        role[i] = J(job)
    crew = site_staff[p] + [i for i in leavers if i not in place
                            and fixed.get(i, emp.at[i, "property_id"]) == p]
    for i in crew:
        if i not in role:                 # leavers: a typical on-site role
            role[i] = J(rng.choice([32, 32, 37, 37, 36, 31, 11, 42, 12, 38]))
        place[i] = p
    pm = next(i for i in crew if role[i] == J(13))
    sup = next((i for i in crew if role[i] == J(39)), None)
    for i in crew:
        boss[i] = sup if sup and role[i] in (J(36), J(37), J(38)) else pm
    boss[pm] = rpm_of[p]

emp["job_id"] = pd.Series(role)
emp["department_id"] = emp.job_id.map(jobs.department_id)
emp["job_title"] = emp.job_id.map(jobs.job_title)
emp["manager_id"] = pd.Series(boss)
emp["property_id"] = pd.Series(place)

# ---------------------------------------------------------------- 5. history, onboarding
start_site = emp.property_id.copy()
approved = tr[tr.approval_status == "Approved"]
start_site.update(approved.old_property_id)
hist = T["employment_history"]
for ev, site, date in (("Initial Hire", start_site, emp.hire_date),
                       ("Approved Transfer", approved.new_property_id, approved.transfer_date),
                       ("Termination", emp.property_id, term.termination_date)):
    m = hist.event_type == ev
    hist.loc[m, "property_id"] = hist.loc[m, "employee_id"].map(site)
    hist.loc[m, "effective_date"] = hist.loc[m, "employee_id"].map(date).dt.strftime("%Y-%m-%d")

onb = T["onboarding"]
for k, r in onb.iterrows():
    start = emp.at[r.employee_id, "hire_date"]
    if start <= AS_OF - pd.Timedelta(days=60):
        new = ("Completed", "Yes", "Granted")
    elif r.onboarding_status == "Completed":
        new = ("Completed", "Yes", "Granted")
    else:
        new = (r.onboarding_status, r.documents_verified, r.system_access_status)
    old = (r.onboarding_status, r.documents_verified, r.system_access_status)
    if new != old:
        note("onboarding", r.onboarding_id, "status/documents/access", "/".join(old), "/".join(new),
             "Hired over 60 days ago, or marked Completed with steps still open")
    onb.loc[k, ["start_date", "onboarding_status", "documents_verified", "system_access_status"]] = [
        start.strftime("%Y-%m-%d"), *new]

# ---------------------------------------------------------------- 6. audit log
everyone = emp.join(term.termination_date)
HR = [J(n) for n in (2, 3, 4)]
pools = {k: [i for i in emp.index if role[i] in js and status[i] == "Active"]
         for k, js in {"hr": HR, "pay": [J(8), J(9)], "hris": [J(23), J(24)], "rpm": [J(14)]}.items()}


def actor(kind, date, subject, first=None):
    if first and hired[first] <= date and first != subject:
        return first
    return rng.choice([i for i in pools[kind] if hired[i] <= date and i != subject])


hired = emp.hire_date.to_dict()
rows = []
for i, d in emp.hire_date.items():
    if d >= AUDIT_START:
        rows.append((i, "Employee Created", actor("hr", d, i), d, "HRIS"))
for i, d in term.termination_date.items():
    if d >= AUDIT_START:
        rows.append((i, "Employee Terminated", actor("hr", d, i), d, "HRIS"))
ilog = T["integration_logs"]
sent = set(ilog[ilog.integration_status == "Success"].transaction_id)
for i, r in approved.iterrows():
    d = r.transfer_date
    rows.append((i, "Transfer Approved", actor("rpm", d, i, rpm_of[r.new_property_id]), d, "HR Operations"))
    rows.append((i, "Property Assignment Changed", actor("hr", d, i), d, "HRIS"))
    if r.transfer_id in sent:
        rows.append((i, "Payroll Synchronized", actor("hris", d, i), d + pd.Timedelta(days=1), "Integration"))
raise_date = {}
dropped = 0
for r in T["audit_logs"].itertuples():    # events with no matching table: keep, fix the date
    if r.action not in ("Employee Updated", "Manager Updated", "Compensation Updated"):
        continue
    i, d = r.employee_id, pd.Timestamp(r.action_date)
    lo = max(emp.at[i, "hire_date"], AUDIT_START)
    hi = min(term.termination_date.get(i, AS_OF), AS_OF)
    if lo > hi:
        dropped += 1
        continue
    if not lo <= d <= hi:
        d = rand_date(lo, hi)
    pay = r.action == "Compensation Updated"
    rows.append((i, r.action, actor("pay" if pay else "hr", d, i), d, "Payroll" if pay else "HRIS"))
    if pay:
        raise_date[i] = max(d, raise_date.get(i, d))
audit = pd.DataFrame(rows, columns=["employee_id", "action", "performed_by", "action_date", "source_system"])
audit = audit.sort_values("action_date", kind="stable").reset_index(drop=True)
audit.insert(0, "audit_id", [f"AUD-{k:06d}" for k in range(1, len(audit) + 1)])

# ---------------------------------------------------------------- 7. pay
salary = {}
for i in emp.index:
    lo, hi = BANDS[int(role[i][-3:])]
    service = min((AS_OF - emp.at[i, "hire_date"]).days / 3285, 1)
    point = min(max(0.15 + 0.55 * service + rng.gauss(0, 0.15), 0), 1)
    salary[i] = int(round((lo + point * (hi - lo)) * 10) * 100)
salary[JORDAN] = 48000
comp = pd.DataFrame({
    "compensation_id": "COMP-" + emp.index, "employee_id": emp.index,
    "annual_salary": [salary[i] for i in emp.index], "pay_frequency": "Semi-Monthly", "currency": "USD",
    "effective_date": [raise_date.get(i, emp.at[i, "hire_date"]) for i in emp.index]})

pay = T["payroll"].sort_values("employee_id").reset_index(drop=True)
pay["payroll_id"] = sorted(pay.payroll_id)
money = []
for k, r in pay.iterrows():
    i, share = r.employee_id, 1.0
    if i in term.index:                   # final pay: own period, days worked only
        d = term.at[i, "termination_date"]
        a = d.replace(day=1 if d.day <= 15 else 16)
        b = d.replace(day=15) if d.day <= 15 else d + pd.offsets.MonthEnd(0)
        share = max(len(pd.bdate_range(a, d)), 1) / len(pd.bdate_range(a, b))
        note("payroll", r.payroll_id, "pay period and gross_pay",
             f"{r.pay_period_start} full pay", f"{a.date()} at {share:.0%}",
             "Final pay moved to the period the employee left, for working days up to the leaving date")
        pay.loc[k, ["pay_period_start", "pay_period_end"]] = [f"{a.date()}", f"{b.date()}"]
    g = round(salary[i] / 24 * share, 2)
    t, x = round(g * .18, 2), round(g * .05, 2)
    money.append((g, t, x, round(g - t - x, 2)))
pay[["gross_pay", "taxes", "deductions", "net_pay"]] = [[f"{v:.2f}" for v in m] for m in money]
pay["payment_status"] = ["Final Pay" if i in term.index else "Paid" for i in pay.employee_id]

# ---------------------------------------------------------------- 8. save
old = before.set_index("employee_id")
now = emp.copy()
for col, why in (("department_id", "Realistic staffing mix"), ("job_id", "Realistic staffing mix"),
                 ("property_id", "Headcount now follows property size"),
                 ("manager_id", "Managers now sit in the employee's own team")):
    n = int((now[col] != old[col]).sum())
    note("employees", f"{n:,} records", col, "random", "rebuilt by rule", why)
note("compensation", "18,000 records", "annual_salary", "random range", "salary band by job", "Senior roles now earn more")
note("payroll", "18,000 records", "gross_pay/taxes/deductions/net_pay", "", "recalculated", "Follows the corrected salaries")
note("employment_history", "18,700 records", "property_id/effective_date", "", "recalculated", "Follows corrected assignments and dates")
note("audit_logs", f"{len(audit):,} records", "all", "3,000 random events", "rebuilt from real events",
     f"One entry per actual event from 2025; {dropped} impossible entries removed")
note("properties", "1,200 records", "site_role", "", "new column", "Marks 1 headquarters and 9 regional offices, one site per region")


def save(name, d):
    d = d.copy()
    for c in d.columns:
        if pd.api.types.is_datetime64_any_dtype(d[c]):
            d[c] = d[c].dt.strftime("%Y-%m-%d")
    d.to_csv(OUT / f"{name}.csv", index=False, encoding="utf-8")


OUT.mkdir(parents=True, exist_ok=True)
emp = emp.reset_index()
emp["work_email"] = emp.employee_id.str.lower() + "@northstar-example.com"
save("employees", emp[list(before.columns)])
save("properties", prop.reset_index())
save("departments", T["departments"])
save("jobs", T["jobs"])
save("compensation", comp)
save("payroll", pay)
save("employment_history", hist)
save("onboarding", onb)
save("transfers", tr.reset_index()[list(T["transfers"].columns)])
save("terminations", term.reset_index()[list(T["terminations"].columns)])
save("integration_logs", ilog)
save("audit_logs", audit)

hud = pd.read_excel(ROOT / "data/raw/HUD_Data.xlsx", dtype=str)
ref = pd.DataFrame({
    "hud_ref_id": range(1, len(hud) + 1),
    "state_code": hud.state_code.str.strip(),
    "city_name": hud.city_name_text.str.strip().str.title(),
    "total_units": pd.to_numeric(hud.property_total_unit_count).astype("Int64"),
    "property_category": hud.property_category_name.str.strip(),
    "data_classification": "PUBLIC_REFERENCE"})
(ROOT / "data/reference").mkdir(parents=True, exist_ok=True)
ref.to_csv(ROOT / "data/reference/ref_hud_property.csv", index=False)

meta = ROOT / "data/source_metadata"
meta.mkdir(parents=True, exist_ok=True)
L = pd.DataFrame(log, columns=["table_name", "record_id", "field", "old_value", "new_value", "reason"])
L.insert(0, "correction_id", [f"COR-{k:04d}" for k in range(1, len(L) + 1)])
L.to_csv(meta / "correction_log.csv", index=False)
print(f"Done. {len(L):,} log entries. Jordan Lee is {JORDAN} at {JORDAN_OLD}.")
