# Business Requirements

## Stakeholders

| Stakeholder | What they need |
|---|---|
| HR | One accurate employee record |
| Payroll | Approved changes, on time and complete |
| Property managers | Simple requests and a clear status |
| Regional managers | To approve moves into their properties |
| IT and HRIS | Controlled access and clear error messages |
| Leadership | Headcount, movement and turnover they can trust |

## Functional requirements

| ID | The system must | Where it is met | Status |
|---|---|---|---|
| FR-01 | Hold one record per employee with a valid job, property and manager | `01_create_tables.sql` | Validated |
| FR-02 | Let only the current manager request a transfer | `usp_SubmitTransfer` | Built |
| FR-03 | Let only the receiving Regional Property Manager decide it | `usp_DecideTransfer` | Built |
| FR-04 | Update property, job, manager and pay together, or not at all | `usp_DecideTransfer` | Validated |
| FR-05 | Keep earlier assignments and salaries | History and compensation tables | Validated |
| FR-06 | Record who made each change, with old and new values | `AUDIT_HISTORY` | Validated |
| FR-07 | Send approved changes to payroll | Payroll API | In progress |
| FR-08 | Explain why a payroll change failed | API error codes | Built |
| FR-09 | Never apply the same change twice | API transaction ID check | Built |
| FR-10 | Find differences between HRIS and payroll | Reconciliation query | Validated |
| FR-11 | Report headcount, movement and turnover by property, region and department | Power BI dashboard | In progress |

**Built** means it exists but its evidence has not been reviewed yet.

## Non-functional requirements

| ID | Requirement |
|---|---|
| NFR-01 | Use only synthetic employee data |
| NFR-02 | Give the same dataset every time (fixed random seed) |
| NFR-03 | Keep passwords out of the repository |
| NFR-04 | Leave names, emails and salaries out of the dashboard, except a demo page title |
| NFR-05 | Run without depending on live websites |
