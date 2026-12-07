# PS-C0: Tour the border, revenue and resilience data

| | |
|---|---|
| **Persona** | Everyone |
| **Time** | ~10 min |
| **Prerequisites** | None. The public sector data is generated in this account at install (`AIHOL.PUBLIC_SECTOR`) |

## Business question
> What do a joint border and revenue taskforce and a local resilience forum each know, and why does no single agency see the whole picture?

## What you'll build
- A one-page picture of the data: freight, companies, travel applications, case records, officer notes and flood areas
- Case records by agency, to show who holds what

**Important:** everything in this pack is synthetic. People come from a seeded generator, companies, ports, vehicles, addresses and neighbourhoods are invented, and handsets are references with no numbers. Agency names are role labels only. Duty rates are illustrative, not HMRC rates. Nothing here describes a real person, company or investigation.

## Steps
### Open Cortex Code
Where: the **CoCo** tab, **New session**
1. At the top left of Snowsight, switch the toggle from **Home** to **CoCo**.
2. Press **New session**.
3. Paste each prompt in this module into the **How can I help?** box, and **Allow** the queries.
Expect: the Cortex Code screen with a **How can I help?** box

### See what the taskforce holds
```prompt
Describe the public sector data in AIHOL.PUBLIC_SECTOR: PS_PERSONS, PS_ORGANISATIONS, PS_PORTS, PS_CONSIGNMENTS, PS_TRAVEL_APPLICATIONS, PS_ENTITY_LINKS, PS_CASES, PS_INTEL_NOTES, PS_FLOOD_AREAS and PS_FLOOD_WARNINGS, plus the examination record PDFs on stage @AIHOL.PUBLIC_SECTOR.PS_EXAMINATION_RECORDS. Give row counts, the key columns and how the tables join. Don't ask which database to use.
```
Expect: 5,000 people, 400 companies, 8 ports, 200,000 consignments, 40,000 travel applications, 12,523 entity links, 3,630 case records, 400 officer notes, 1,200 flood neighbourhoods with 28,800 monthly warning rows, and 100 examination record PDFs

**Tip:** companies, people, handsets, vehicles and addresses all join through `PS_ENTITY_LINKS`. Consignments join to companies on `IMPORTER_ORG_ID` and to ports on `PORT_ID`.

### See who holds which case records
```prompt
Using AIHOL.PUBLIC_SECTOR.PS_CASES, show for each AGENCY the number of cases, how many are on people and how many on companies (SUBJECT_TYPE), and how many are still open. Sort by cases.
```
Expect: four agencies with between about 870 and 930 cases each, none holding more than a quarter of the whole

**Important:** each agency holds a slice of the same story. The later modules show what the whole picture looks like, and how to share it only with those who need to know.
