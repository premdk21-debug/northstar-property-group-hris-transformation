# Data Source Register

| | HUD multifamily properties | NPG workforce data |
|---|---|---|
| **Classification** | `PUBLIC_REFERENCE` | `SYNTHETIC_NPG` |
| **Publisher** | US Department of Housing and Urban Development | Created for this project |
| **Source page** | hud.gov, Multifamily Data | Not applicable |
| **Received** | 2026-12-29 | 2026-12-29 |
| **Records** | 23,621 | 12 files |
| **Fields used** | State, city, unit count, category | All |
| **Changes made** | Removed IDs, names, phone numbers, emails and addresses | Repaired by `repair_npg_data.py`; see `correction_log.csv` |
| **File** | `data/reference/ref_hud_property.csv` | `data/processed/npg/` |
| **Table** | `REF_HUD_PROPERTY` | `NPG_*`, `EMPLOYEE_*`, `PAYROLL_*` and others |
| **Usage conditions** | To be confirmed on the HUD site | MIT, as part of this repository |

The original HUD file is not published here because it contains contact details.

Census, O*NET and BLS data were considered but are not used yet.
