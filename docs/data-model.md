# Data Model

SQL Server database `NPG_HRIS`: 16 tables, 22 foreign keys, 2 views.
Script: `database/schema/01_create_tables.sql`

```mermaid
erDiagram
    NPG_REGION ||--o{ NPG_PROPERTY : contains
    NPG_DEPARTMENT ||--o{ NPG_JOB : groups
    NPG_JOB ||--o{ NPG_EMPLOYEE : "assigned to"
    NPG_PROPERTY ||--o{ NPG_EMPLOYEE : "works at"
    NPG_EMPLOYEE |o--o{ NPG_EMPLOYEE : manages
    NPG_EMPLOYEE ||--o{ NPG_COMPENSATION : "is paid"
    NPG_EMPLOYEE ||--o{ NPG_ONBOARDING : completes
    NPG_EMPLOYEE ||--o{ NPG_TERMINATION : leaves
    NPG_EMPLOYEE ||--o{ EMPLOYEE_LIFECYCLE_TRANSACTION : "has history"
    NPG_EMPLOYEE ||--o{ EMPLOYEE_TRANSFER_HISTORY : requests
    EMPLOYEE_TRANSFER_HISTORY ||--o{ APPROVAL_HISTORY : "decided by"
    NPG_EMPLOYEE ||--o{ PAYROLL_TRANSACTION : "paid in"
    NPG_EMPLOYEE ||--o{ INTEGRATION_LOG : "sent to payroll"
    NPG_EMPLOYEE ||--o{ AUDIT_HISTORY : "audited in"
```

Not shown, because they have no foreign keys on purpose:

- `REF_HUD_PROPERTY`: real public data for market context, never linked to NPG properties.
- `PAYROLL_EMPLOYEE`: the simulated payroll system's own copy of each employee.

## Design decisions

| Decision | Reason |
|---|---|
| Department and job title are not stored on the employee | They come from the job, so they can never disagree |
| A manager is an employee, shown through a view | Avoids keeping the same person in two tables |
| Payroll's employee copy has no foreign keys | A separate system can hold wrong values, and reconciliation must find them |
| Transfers and history are separate tables | A request can be rejected; history records only what happened |
| History and audit rows are added, not overwritten | Past assignments are preserved |
| Terminated employees stay in the table | Turnover, final pay and audit still need them |
