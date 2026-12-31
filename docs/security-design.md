# Security Design

**This is a design. Database roles have not been created yet.** What works today is listed at the end.

## Planned roles

| Role | Can see | Can do |
|---|---|---|
| Property manager | Own team, no salaries | Request transfers |
| Regional Property Manager | Properties in their area | Approve or reject |
| HRIS analyst | All employee records | Process approved changes |
| Payroll analyst | Pay and assignment data | Correct and retry payroll errors |
| Leadership | Dashboard totals only | Nothing |
| Auditor | Approval, history and audit | Nothing |

## Working today
- The requester cannot approve their own request.
- Only the current manager can request, and only the receiving regional manager can decide.
- The dashboard views leave out names, emails and salaries.
- HUD contact details are removed before the data is stored.
- The payroll API runs only on the local computer. It has no login, which a real one would need.
- No passwords are stored in the repository.
