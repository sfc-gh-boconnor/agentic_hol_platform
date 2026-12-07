# HC-GOV1: Protect patient data by care team

| | |
|---|---|
| **Persona** | Information Governance |
| **Time** | ~25 min |
| **Prerequisites** | HC-C0 |

## Business question
> Can analysts work with patient data without seeing who the patients are, and can each care team see only the patients it looks after?

Health data is special category data under UK GDPR: access needs a lawful basis and should be limited to the people caring for the patient.

## What you'll build
- Table `GOVERNANCE.HC_PATIENTS`: your governed copy of the patients
- Masking policies `GOVERNANCE.HC_MASK_IDENTIFIER` (names, address, postcode, phone, email) and `GOVERNANCE.HC_MASK_DOB` (date of birth reduced to the year)
- Table `GOVERNANCE.HC_CARE_TEAM_ACCESS` and row access policy `GOVERNANCE.HC_CARE_TEAM_ONLY`: each role sees only its care team's patients

## Steps
### Take a governed copy
```prompt
Create the table AIHOL.GOVERNANCE.HC_PATIENTS as a copy of AIHOL.HEALTHCARE.HC_PATIENTS, and tell me which columns identify a patient and which hold special category health data.
```
Expect: 30,000 rows; FIRST_NAME, LAST_NAME, DATE_OF_BIRTH, ADDRESS, POSTCODE, PHONE and EMAIL flagged as identifiers, CONDITION_COUNT and CARE_TEAM as health data

### Mask what identifies the patient
```prompt
Create the masking policy AIHOL.GOVERNANCE.HC_MASK_IDENTIFIER for strings that shows the value only when the role AIHOL_ADMIN is in the session and '*** masked ***' otherwise, and apply it to FIRST_NAME, LAST_NAME, ADDRESS, POSTCODE, PHONE and EMAIL on AIHOL.GOVERNANCE.HC_PATIENTS. Then create AIHOL.GOVERNANCE.HC_MASK_DOB for dates that shows the full date to AIHOL_ADMIN and only the first day of the year otherwise, and apply it to DATE_OF_BIRTH.
```
Expect: two policies created, set on seven columns
**Tip:** keeping the year of birth (and AGE) lets analysts still group by age band without seeing the exact date.

### Give each care team only its patients
```prompt
Create the table AIHOL.GOVERNANCE.HC_CARE_TEAM_ACCESS (ROLE_NAME, CARE_TEAM) with one row: AIHOL_RESTRICTED, Elderly care. Create the row access policy AIHOL.GOVERNANCE.HC_CARE_TEAM_ONLY on a VARCHAR that lets AIHOL_ADMIN see every row and any other role only rows whose care team is mapped to a role in its session in HC_CARE_TEAM_ACCESS, and add it to AIHOL.GOVERNANCE.HC_PATIENTS on CARE_TEAM. Then, with secondary roles off, switch to the role AIHOL_RESTRICTED, count the rows and care teams, and show 5 patients with their names, date of birth and postcode.
```
Expect: as AIHOL_RESTRICTED, 4,243 patients in 1 care team (Elderly care), names and postcodes masked and dates of birth shown as 1 January of the birth year
Check: hc_gov1_policies
**Important:** the policies travel with the table: Analyst, agents and dashboards built on it inherit them. Adding a team is one row in HC_CARE_TEAM_ACCESS, not a new policy.
