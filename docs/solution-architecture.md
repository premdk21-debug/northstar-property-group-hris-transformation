# Solution Architecture

```mermaid
flowchart LR
    A[HUD Excel<br/>PUBLIC_REFERENCE] --> C[Python<br/>clean and validate]
    B[NPG HRIS data<br/>SYNTHETIC_NPG] --> C
    C --> D[(SQL Server<br/>simulated HRIS)]
    D -->|approved change, JSON| E[Payroll API<br/>simulated]
    E -->|response| D
    D --> F[Power BI<br/>workforce analytics]
```

| Part | Job |
|---|---|
| Python | Repairs the synthetic files, removes HUD contact details, runs 30 checks |
| SQL Server `stg` | Receives the files as plain text |
| SQL Server `dbo` | The simulated HRIS, where every rule is enforced |
| SQL Server `rpt` | Clean views for reporting, without names or salaries |
| Payroll API | Accepts or refuses a change and says why |
| Power BI | Reads only the `rpt` views |

## Key decisions

| Decision | Why |
|---|---|
| SQL Server, not Snowflake | The HRIS must refuse invalid links; Snowflake's standard tables do not enforce them |
| Load through staging tables | Bad files are caught before they reach live tables |
| One transaction per transfer | A failure can never leave a half-changed employee |
| Payroll keeps its own copy | Differences can happen, so reconciliation has something real to find |
| Star schema for reporting | Simple, predictable totals in Power BI |
