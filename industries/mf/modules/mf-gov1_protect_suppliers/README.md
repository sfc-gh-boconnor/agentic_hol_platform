# MF-GOV1: Protect supplier commercial data

| | |
|---|---|
| **Persona** | Governance |
| **Time** | ~25 min |
| **Prerequisites** | MF-C0 |

## Business question
> Can analysts study supplier performance without seeing contract values or supplier contacts, and can suppliers under NDA stay out of sight altogether?

## What you'll build
- Table `GOVERNANCE.MF_SUPPLIERS`: your governed copy of the suppliers
- Masking policies `GOVERNANCE.MF_MASK_CONTACT` on contact name, email and phone, and `GOVERNANCE.MF_MASK_CONTRACT` on the contract value
- Row access policy `GOVERNANCE.MF_HIDE_NDA`: suppliers under NDA are visible to the admin role only

## Steps
### Take a governed copy
```prompt
Create the table AIHOL.GOVERNANCE.MF_SUPPLIERS as a copy of AIHOL.MANUFACTURING.MF_SUPPLIERS, and tell me which columns hold personal or commercially sensitive data.
```
Expect: 40 rows; CONTACT_NAME, CONTACT_EMAIL and CONTACT_PHONE flagged as personal data, ANNUAL_CONTRACT_GBP and PAYMENT_TERMS_DAYS as commercial

### Mask contacts and contract values
```prompt
Create the masking policy AIHOL.GOVERNANCE.MF_MASK_CONTACT for strings that shows the value only when the role AIHOL_ADMIN is in the session and '*** masked ***' otherwise, and apply it to CONTACT_NAME, CONTACT_EMAIL and CONTACT_PHONE on AIHOL.GOVERNANCE.MF_SUPPLIERS. Then create AIHOL.GOVERNANCE.MF_MASK_CONTRACT for numbers that returns NULL outside AIHOL_ADMIN, and apply it to ANNUAL_CONTRACT_GBP.
```
Expect: both policies created and set on four columns

### Keep NDA suppliers out of sight
```prompt
Create the row access policy AIHOL.GOVERNANCE.MF_HIDE_NDA on a BOOLEAN that lets AIHOL_ADMIN see every row and any other role only rows where it's FALSE, and add it to AIHOL.GOVERNANCE.MF_SUPPLIERS on UNDER_NDA. Then, with secondary roles off, switch to the role AIHOL_RESTRICTED and count the rows and show 5 suppliers with their contacts and contract value.
```
Expect: as AIHOL_RESTRICTED, 27 of the 40 suppliers, every contact masked and every contract value empty
Check: mf_gov1_policies
**Important:** the policies travel with the table: Analyst, agents and dashboards built on it inherit them.
