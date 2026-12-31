# HRIS to Payroll Field Mapping

| HRIS field | JSON field | Payroll field | Rule |
|---|---|---|---|
| `transfer_id` | `transactionId` | Transaction reference | Used once. A repeat is not applied again. |
| `employee_id` | `employeeId` | Employee ID | `E` and five digits |
| `transfer_date` | `effectiveDate` | Effective date | `YYYY-MM-DD` |
| `property_id` | `assignment.propertyId` | Work location | `NPG-` and four digits |
| `state_code` | `assignment.workState` | Work state | Two letters |
| `job_id` | `assignment.jobId` | Payroll job code | Translated by `job_code_map.json`, e.g. `JOB-001` to `PR-1001` |
| `annual_salary` | `compensation.annualSalary` | Salary | A number above zero |

## Answers from the API

| Status | Error code | Meaning |
|---|---|---|
| 200 | | Accepted, or already processed |
| 400 | `INVALID_REQUEST`, `INVALID_JSON` | A field is missing or badly formatted |
| 404 | `NOT_FOUND` | Unknown address or employee |
| 409 | `DUPLICATE_TRANSACTION` | The same ID was sent with different data |
| 422 | `MISSING_JOB_MAPPING` | Payroll has no code for the job |

`JOB-012` (Assistant Property Manager) is left out of the map on purpose. It is the error investigated in Scenario 2.
