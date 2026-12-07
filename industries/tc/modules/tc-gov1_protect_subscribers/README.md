# TC-GOV1: Protect subscriber data, respect consent

| | |
|---|---|
| **Persona** | Governance |
| **Time** | ~25 min |
| **Prerequisites** | TC-C0 |

## Business question
> Can analysts work with subscriber data without seeing personal details, and can marketing only ever reach customers who said yes?

## What you'll build
- Table `GOVERNANCE.TC_SUBSCRIBERS`: your governed copy of the subscribers
- Masking policies `GOVERNANCE.TC_MASK_CONTACT` (email, phone, address) and `GOVERNANCE.TC_MASK_DOB` (birthday to year)
- Row access policy `GOVERNANCE.TC_CONSENTED_ONLY`: only consenting subscribers are visible outside the admin role

## Steps
### Take a governed copy
```prompt
Create the table AIHOL.GOVERNANCE.TC_SUBSCRIBERS as a copy of AIHOL.TELCO.TC_SUBSCRIBERS, and tell me which columns hold personal data.
```
Expect: 20,000 rows; FIRST_NAME, LAST_NAME, EMAIL, PHONE, ADDRESS, CITY, POSTCODE and DATE_OF_BIRTH flagged as personal data

### Mask personal details
```prompt
Create the masking policy AIHOL.GOVERNANCE.TC_MASK_CONTACT for strings that shows the value only when the role AIHOL_ADMIN is in the session and '*** masked ***' otherwise, and apply it to EMAIL, PHONE and ADDRESS on AIHOL.GOVERNANCE.TC_SUBSCRIBERS. Then create the masking policy AIHOL.GOVERNANCE.TC_MASK_DOB for dates that shows the full date to AIHOL_ADMIN and only 1 January of the birth year to anyone else, and apply it to DATE_OF_BIRTH.
```
Expect: both policies created and set on four columns
**Tip:** masking the birthday to the year keeps age bands useful for analysis without exposing the date.

### Only reach customers who said yes
```prompt
Create the row access policy AIHOL.GOVERNANCE.TC_CONSENTED_ONLY on a BOOLEAN that lets AIHOL_ADMIN see every row and any other role only rows where it's TRUE, and add it to AIHOL.GOVERNANCE.TC_SUBSCRIBERS on MARKETING_CONSENT. Then, with secondary roles off, switch to the role AIHOL_RESTRICTED, count the rows and show 5 subscribers with EMAIL, PHONE and DATE_OF_BIRTH.
```
Expect: as AIHOL_RESTRICTED, 12,848 consenting subscribers (64%), every email and phone masked and birthdays shown as 1 January
Check: tc_gov1_policies
**Important:** the policies travel with the table: Analyst, agents and dashboards built on it inherit them.
