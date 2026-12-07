# PS-AI1: Build a border and revenue assistant

| | |
|---|---|
| **Persona** | AI Builder |
| **Time** | ~35 min |
| **Prerequisites** | PS-DA1 (the semantic view `ANALYTICS.PS_BORDER_REVENUE_SV`), or Fast-forward `ps_border_sv` |

## Business question
> Can an officer ask about duty and ports, or profile one company across agencies, without waiting for the analysts?

## What you'll build
- Function `AGENTS.PS_COMPANY_PROFILE`: one company with its freight record and the number of cases each agency holds
- Agent `AGENTS.PS_BORDER_ASSISTANT`: duty-gap questions through `PS_BORDER_REVENUE_SV`, single companies through the profile

## Steps
### Start from the border revenue semantic view
If you did PS-DA1, skip this step.
1. At the top of this page, press **Fast-forward**.
2. Choose **Border revenue semantic view**, then **Run**.
**Tip:** Fast-forward builds PS-DA1's semantic view in your own database, so you can start here.
Expect: **Completed with Fast-forward** on this page

### Give the agent a company profile
```prompt
Create the function AIHOL.AGENTS.PS_COMPANY_PROFILE(COMPANY_REF VARCHAR) returning VARIANT (name the argument COMPANY_REF, so it doesn't clash with a column name): one company from AIHOL.PUBLIC_SECTOR.PS_ORGANISATIONS matched by ORG_ID or by exact name (ignore case), with its type, INCORPORATED_ON and DISSOLVED_ON, its consignment count and the percentage by which scanned weight exceeds declared weight on scanned loads (from PS_CONSIGNMENTS), its non-compliant examinations, and the number of cases each AGENCY holds on it (from PS_CASES), plus the note 'Indicators only: an officer decides any action.' When there is no such company return an error object. Don't list people. Test it on Greystone Trading Ltd. Don't use correlated subqueries inside the function: join pre-aggregated results instead.
```
Expect: a JSON object for ORG0013, Greystone Trading Ltd: 354 consignments, scanned weight about 48.9% over declared, 71 non-compliant examinations and one case each at Border Force and HMRC
Check: ps_ai1_profile

### Build the border and revenue assistant
```prompt
Create the Cortex Agent AIHOL.AGENTS.PS_BORDER_ASSISTANT with two tools: BorderRevenue, a Cortex Analyst tool on the semantic view AIHOL.ANALYTICS.PS_BORDER_REVENUE_SV, and CompanyProfile, the function AIHOL.AGENTS.PS_COMPANY_PROFILE (input company_ref), both on warehouse AIHOL_WH. Instructions: answer briefly for border and revenue officers, give money in pounds and name the port, commodity, company or month, describe findings as indicators for an officer to review and never as proof of wrongdoing, use BorderRevenue for duty and weight questions and CompanyProfile when given one company or an ID starting ORG.
```
Expect: the agent created
Check: ps_ai1_agent

### Ask it
Where: **AI & ML** > **Agents** > **PS_BORDER_ASSISTANT** > **Preview**
1. Ask: "Which port has the largest estimated duty gap, and what is it?"
2. Ask: "Give me the profile for Greystone Trading Ltd."
Expect: Calderford Ferry Terminal at about £25.5m, then Greystone's freight record and the cases each agency holds, described as indicators for an officer
**Important:** the agent answers from the semantic view's definitions, so its figures match PS-DA1. It recommends, the officer decides.
