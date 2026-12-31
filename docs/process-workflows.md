# Process Workflows

## Today: a transfer by email

```mermaid
flowchart TD
    A[Manager emails HR] --> B[HR updates a spreadsheet]
    B --> C[HR types the change into the HRIS]
    C --> D[HR emails Payroll]
    D --> E{Did Payroll see it?}
    E -->|Yes| F[Payroll types it again]
    E -->|No| G[Employee is paid with old details]
```

**Weak points:** the same data is typed three times, approval is not recorded, and nobody checks that payroll matches.

## Future: a controlled transfer

```mermaid
flowchart TD
    A[Manager submits the request] --> B{Rules passed?}
    B -->|No| C[Refused with a reason]
    B -->|Yes| D[Regional manager decides]
    D -->|Rejected| E[Decision recorded]
    D -->|Approved| F[HRIS updates property, job, manager and pay]
    F --> G[History and audit written]
    G --> H[Change sent to payroll]
    H --> I{Accepted?}
    I -->|No| J[Error logged, fixed and retried]
    J --> H
    I -->|Yes| K[Reconciliation confirms both match]
```

The request, approval, update, history and audit steps work today. Logging the payroll result and retrying are in progress.
