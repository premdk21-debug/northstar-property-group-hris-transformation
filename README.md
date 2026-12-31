# Northstar Property Group: HRIS Transformation

**ONE WORKFORCE. ONE SYSTEM. BETTER DECISIONS.**

An independent portfolio project that simulates an end-to-end HRIS transformation with a Dayforce-inspired design. It is not a Dayforce implementation and was not done for a real client.

> This project combines publicly available geographic and occupational reference information with entirely synthetic employee, property, and payroll records. Northstar Property Group is fictional. No real employee personal information is used.

## The problem

Northstar Property Group (NPG) is a fictional company with 1,200 properties, 18,000 employee records, 25 states and 10 regions. HR, Payroll, IT and Operations each hold their own version of employee data. Transfers are handled by email, payroll is not always told, and leaders do not trust the reports.

> How can a growing multi-property organization improve the accuracy, consistency, and flow of workforce information across HR, Payroll, IT, and Operations?

## Three connected scenarios

| Scenario | What it shows | Status |
|---|---|---|
| 1. Employee lifecycle | A transfer from request to approval, record update, history and audit | Working |
| 2. Payroll integration | A payroll API, a deliberate mapping error, and reconciliation in SQL | In progress |
| 3. Workforce analytics | Reporting views and a four-page Power BI dashboard | Built, being tested |

All three follow one fictional employee, **Jordan Lee (E01024)**, who moves from San Diego, CA to Tampa, FL and is promoted from Leasing Consultant to Assistant Property Manager.

## Architecture

```mermaid
flowchart LR
    A[HUD property data<br/>PUBLIC_REFERENCE] --> C[Python<br/>clean and validate]
    B[NPG HRIS data<br/>SYNTHETIC_NPG] --> C
    C --> D[(SQL Server<br/>simulated HRIS)]
    D -->|approved change, JSON| E[Payroll API<br/>simulated]
    E -->|response| D
    D --> F[Power BI<br/>dashboard]
```

Details: [solution architecture](docs/solution-architecture.md) and [data model](docs/data-model.md).

## Results so far

| Evidence | Result |
|---|---|
| Data quality rules passed before correction | 12 of 30 |
| Data quality rules passed after correction | 30 of 30 |
| Employees loaded into SQL Server | 18,000 |
| Audit entries written by Jordan's transfer | 6 |
| HRIS and payroll differences found | 81 (41 property, 40 job) |

These are results from a simulation, not measured business outcomes.

## Technology

SQL Server 2025, Python, REST and JSON, Postman, Power BI, Git and GitHub.

## Repository

| Folder | Contents |
|---|---|
| `data/` | Corrected synthetic files, a HUD extract without contact details, and the correction log |
| `database/schema` | Create the database and load the data |
| `database/workflow` | Transfer request, approval and update |
| `database/reporting` | Views used by Power BI |
| `integrations/` | Simulated payroll API, sample request and Postman tests |
| `powerbi/` | Dashboard: open `NPG_Workforce_Dashboard.pbit`. The same report is in `dashboard/` as readable text files |
| `python/` | Data repair and validation scripts |
| `testing/` | Validation results before and after correction |
| `docs/` | Charter, requirements, workflows, security and logs |

## Run it

You need SQL Server 2019 or later, a query tool such as VS Code with the SQL Server extension, and Power BI Desktop.

1. Copy this repository to `C:\NPG`, or change `@root` in `02_load_data.sql`.
2. Run `database/schema/01_create_tables.sql`, then `02_load_data.sql`. Every row of the final check should say **OK**.
3. Run `database/workflow/01_transfer_procedures.sql`, then `02_run_jordan_transfer.sql`.
4. Run `database/reporting/01_reporting_views.sql`.
5. Open `powerbi/NPG_Workforce_Dashboard.pbit`. It loads the data by itself.
6. To see the payroll error, run `python integrations/api/payroll_api.py` and send the Postman requests.

To check the data: `pip install -r requirements.txt`, then `python python/validation/validate_npg_data.py`.

## Data

| Classification | What it covers |
|---|---|
| `PUBLIC_REFERENCE` | State, city, unit count and category from a HUD multifamily file |
| `SYNTHETIC_NPG` | Every employee, property, salary, payroll and event record |

HUD properties are never presented as NPG properties, and the two are not linked. See the [data source register](docs/data-source-register.md).

## Testing

- 30 automated [data quality rules](docs/data-quality-rules.md), run before and after correction
- Checks built into the SQL scripts, including a blocked self-approval
- Postman tests for accepted, refused and repeated requests

## Limitations

- Payroll and the API are simulations. No tax rules are applied beyond flat example rates.
- Turnover is far lower than a real property company would see.
- Promotions exist only for the demonstration employee, and vacancies are not modelled.
- Salary bands are project assumptions, not market data.

## Future enhancements

- Role-based database access
- O*NET job codes and BLS wage benchmarks
- Position control and vacancy reporting
- Scheduled integration with automatic retries

## How it was built

Designed and built with help from Claude, an AI assistant. I ran the database scripts and checked their results on my own SQL Server.
