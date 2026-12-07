# PS-GOV1: Share case records on a need-to-know basis

| | |
|---|---|
| **Persona** | Governance |
| **Time** | ~30 min |
| **Prerequisites** | PS-C0 |

## Business question
> Can the taskforce work from one case register while a Trading Standards officer sees only Trading Standards cases, and names stay hidden on sensitive records?

Case records are personal data, and some are marked OFFICIAL-SENSITIVE. Sharing them is lawful only for a defined purpose, and access should follow need to know, not whoever can reach the table.

## What you'll build
- Table `GOVERNANCE.PS_CASE_REGISTER`: your governed copy of the case records with subject names and dates of birth
- Table `GOVERNANCE.PS_AGENCY_ACCESS` and row access policy `GOVERNANCE.PS_NEED_TO_KNOW`: each role sees its agencies' cases
- Masking policies `GOVERNANCE.PS_MASK_SUBJECT` and `GOVERNANCE.PS_MASK_DOB`

## Steps
### Take a governed copy
```prompt
Create the table AIHOL.GOVERNANCE.PS_CASE_REGISTER from AIHOL.PUBLIC_SECTOR.PS_CASES: CASE_ID, AGENCY, CASE_TYPE, SUBJECT_TYPE, SUBJECT_ID, SUBJECT_NAME (the person's FIRST_NAME and LAST_NAME from PS_PERSONS, or the company's ORG_NAME from PS_ORGANISATIONS), SUBJECT_DOB (people only), OPENED_ON, STATUS, PRIORITY and SENSITIVITY. Then tell me which columns identify a person.
```
Expect: 3,630 rows (Border Force 922, HMRC 910, Police 870, Trading Standards 928); SUBJECT_NAME, SUBJECT_DOB and SUBJECT_ID identify a person

### Give each agency its own cases
```prompt
Create the table AIHOL.GOVERNANCE.PS_AGENCY_ACCESS (ROLE_NAME, AGENCY) with two rows: AIHOL_PARTICIPANT with agency ALL, and AIHOL_RESTRICTED with agency Trading Standards. Create the row access policy AIHOL.GOVERNANCE.PS_NEED_TO_KNOW on a VARCHAR agency that lets AIHOL_ADMIN see every row, and any other role the rows whose agency is mapped to a role in its session, or where the mapping says ALL. Add it to PS_CASE_REGISTER on AGENCY.
```
Expect: two rows in the access table and the policy attached

### Mask names and dates of birth
```prompt
Create the masking policy AIHOL.GOVERNANCE.PS_MASK_SUBJECT with a VARCHAR value and the SENSITIVITY column: AIHOL_ADMIN and AIHOL_PARTICIPANT see the value, anyone else sees it only when SENSITIVITY is OFFICIAL, otherwise '*** need to know ***'. Apply it to SUBJECT_NAME using SENSITIVITY. Create AIHOL.GOVERNANCE.PS_MASK_DOB for DATE values that shows the full date to AIHOL_ADMIN and AIHOL_PARTICIPANT and 1 January of the birth year to anyone else, and apply it to SUBJECT_DOB.
```
Expect: two masking policies created and set on the register
Check: ps_gov1_policies

### View as a Trading Standards officer
Where: **Worksheets** or the Cortex Code session, as the restricted role
```prompt
Run USE SECONDARY ROLES NONE, then USE ROLE AIHOL_RESTRICTED, and show cases by agency from AIHOL.GOVERNANCE.PS_CASE_REGISTER with how many SUBJECT_NAME values read '*** need to know ***'. Then show 5 OFFICIAL-SENSITIVE cases with CASE_ID, CASE_TYPE, SUBJECT_NAME, SUBJECT_DOB and SENSITIVITY.
```
Expect: only Trading Standards, 928 cases with 202 names masked. The sensitive cases show masked names and dates of birth as 1 January of the birth year

**Important:** the policies travel with the table. Analyst, agents and dashboards built on it inherit them. Adding an agency is one row in PS_AGENCY_ACCESS, not a new policy. Use `USE SECONDARY ROLES NONE` so you see exactly what the restricted role sees.
