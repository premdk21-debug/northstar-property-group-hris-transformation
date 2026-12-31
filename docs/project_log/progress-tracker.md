# Progress Tracker

Updated 2026-12-30. **Validated** means the actual output has been reviewed.

| Task | Status | Evidence |
|---|---|---|
| Synthetic data corrected | Validated | 30 of 30 checks |
| Database model | Validated | Screenshot: 16 tables, 22 foreign keys, 2 views |
| Data load | Validated | Screenshot: 18,000 employees, 6,251 audit rows |
| Jordan's transfer | Validated | Screenshot: 6 audit rows |
| Blocked self-approval | Built | Screenshot of the checks still needed |
| Reconciliation | Validated | Screenshot: 41 property and 40 job differences |
| Reporting views | Validated | Screenshot: 6 checks OK. Changed since, so rerun it. |
| Payroll API | Built | Tested during development; not yet run by the project owner |
| Log, fix and retry the payroll error | Not started | |
| Power BI dashboard | In progress | Not yet opened in Power BI |
| UAT and defect log | Not started | |
| SOPs, presentation and demo script | Not started | |

## Decisions

| Decision | Reason |
|---|---|
| Employee IDs use five digits (E01024) | Matches the dataset |
| Jordan moves from West to Southeast | The data has no East region |
| 18,000 records include 300 leavers | Current headcount is 17,700 |
| Dashboard started before Scenario 2 was finished | Project owner's choice |

## Known issues

| Issue | Effect | Plan |
|---|---|---|
| Only 300 leavers in three years | Turnover looks unrealistically low | Add synthetic leavers |
| No vacancy data | Vacancy cannot be reported | Future enhancement |
| No deliberate data errors yet | The brief asks for documented examples | Add with an error inventory |
| Database roles not created | Access design is on paper only | Future enhancement |
