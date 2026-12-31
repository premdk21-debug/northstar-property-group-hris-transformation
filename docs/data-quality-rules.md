# Data Quality Rules

The synthetic NPG data was tested against 30 business rules before loading. Each number is how many times the problem was found.

**Result: 12 of 30 rules passed before correction, 30 of 30 after.**

Run the checks again with `python python/validation/validate_npg_data.py`.

## Structure and links

| ID | Problem checked for | Before | After |
|---|---|---:|---:|
| DQ-01 | Duplicate primary keys in any file | 0 | 0 |
| DQ-02 | Records pointing to an unknown employee | 0 | 0 |
| DQ-03 | Employees at an unknown property | 0 | 0 |
| DQ-04 | Job, title and department disagree | 0 | 0 |
| DQ-05 | Status and termination record disagree | 0 | 0 |

## Dates

| ID | Problem checked for | Before | After |
|---|---|---:|---:|
| DQ-06 | Terminated on or before hire date | 53 | 0 |
| DQ-07 | Transferred on or before hire date | 54 | 0 |
| DQ-08 | Transferred on or after termination | 4 | 0 |

## Transfers and history

| ID | Problem checked for | Before | After |
|---|---|---:|---:|
| DQ-09 | Approved transfer not on employee record | 0 | 0 |
| DQ-10 | Pending/rejected transfer changed the record | 0 | 0 |
| DQ-11 | History hire date differs from employee record | 0 | 0 |
| DQ-12 | Latest history property differs from employee record | 42 | 0 |
| DQ-13 | Approved transfers missing from integration log | 0 | 0 |

## Managers

| ID | Problem checked for | Before | After |
|---|---|---:|---:|
| DQ-14 | Employees without a manager (12 department heads allowed) | 100 | 12 |
| DQ-15 | Manager has left the company | 263 | 0 |
| DQ-16 | Site staff whose manager is at another property | 17,339 | 0 |
| DQ-17 | Employees in a circular reporting line | 0 | 0 |

## Pay

| ID | Problem checked for | Before | After |
|---|---|---:|---:|
| DQ-18 | Gross pay is not salary / 24 (regular pay) | 0 | 0 |
| DQ-19 | Net pay is not gross - taxes - deductions | 0 | 0 |
| DQ-20 | Leaver paid outside their final pay period | 299 | 0 |
| DQ-21 | Supervisor median pay below senior technician | 1 | 0 |

## Onboarding

| ID | Problem checked for | Before | After |
|---|---|---:|---:|
| DQ-22 | Onboarding Completed with steps still open | 136 | 0 |
| DQ-23 | Hired before Oct 2026 but onboarding not Completed | 411 | 0 |

## Audit

| ID | Problem checked for | Before | After |
|---|---|---:|---:|
| DQ-24 | Audit says terminated, but no matching record | 395 | 0 |
| DQ-25 | Audit says transfer approved, but no matching record | 374 | 0 |
| DQ-26 | Approved transfers with no audit entry | 400 | 0 |
| DQ-27 | Audit entry dated before the employee was hired | 304 | 0 |
| DQ-28 | Audit entry made by someone not yet hired | 307 | 0 |

## Demonstration employee

| ID | Problem checked for | Before | After |
|---|---|---:|---:|
| DQ-29 | Jordan Lee (E01024) not set up as planned | 1 | 0 |
| DQ-30 | NPG-0045 not in CA or NPG-0872 not in FL | 1 | 0 |

DQ-14 allows the 12 department heads, who have no manager in the data.

Every individual correction is listed in `data/source_metadata/correction_log.csv`.
