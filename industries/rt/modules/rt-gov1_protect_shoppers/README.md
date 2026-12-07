# RT-GOV1: Protect shopper data, respect consent

| | |
|---|---|
| **Persona** | Governance |
| **Time** | ~25 min |
| **Prerequisites** | RT-C0 |

## Business question
> Can analysts work with shopper data without seeing contact details, and can marketing only ever reach members who said yes?

## What you'll build
- Table `GOVERNANCE.RT_MEMBERS`: your governed copy of the loyalty members
- Masking policy `GOVERNANCE.RT_MASK_CONTACT` on email and phone
- Row access policy `GOVERNANCE.RT_CONSENTED_ONLY`: only consenting members are visible outside the admin role

## Steps
### Take a governed copy
```prompt
Create the table AIHOL.GOVERNANCE.RT_MEMBERS as a copy of AIHOL.RETAIL_SHOP.RT_CUSTOMERS, and tell me which columns hold personal contact details.
```
Expect: 20,000 rows; EMAIL, PHONE, POSTCODE and DATE_OF_BIRTH flagged as personal data

### Mask contact details
```prompt
Create the masking policy AIHOL.GOVERNANCE.RT_MASK_CONTACT for strings that shows the value only when the role AIHOL_ADMIN is in the session and '*** masked ***' otherwise, and apply it to EMAIL and PHONE on AIHOL.GOVERNANCE.RT_MEMBERS.
```
Expect: the policy created and set on both columns

### Only reach members who said yes
```prompt
Create the row access policy AIHOL.GOVERNANCE.RT_CONSENTED_ONLY on a BOOLEAN that lets AIHOL_ADMIN see every row and any other role only rows where it's TRUE, and add it to AIHOL.GOVERNANCE.RT_MEMBERS on MARKETING_CONSENT. Then, with secondary roles off, switch to the role AIHOL_RESTRICTED and count the rows and show 5 emails.
```
Expect: as AIHOL_RESTRICTED, only consenting members (about 72%) and every email masked
Check: rt_gov1_policies
**Important:** the policies travel with the table: Analyst, agents and dashboards built on it inherit them.
