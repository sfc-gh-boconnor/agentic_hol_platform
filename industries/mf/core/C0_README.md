# MF-C0: Tour the manufacturing data estate

| | |
|---|---|
| **Persona** | Everyone |
| **Time** | ~10 min |
| **Prerequisites** | None. The manufacturing data is generated in this account at install (`AIHOL.MANUFACTURING`) |

## Business question
> What does a manufacturer know about its machines, suppliers and maintenance, and where does it live?

## What you'll build
- A one-page picture of the plant data: plants, lines, machines, sensors, failures, work orders, suppliers and purchase orders
- What breakdowns cost each plant in downtime and lost revenue

## Steps
### Open Cortex Code
Where: the **CoCo** tab, **New session**
1. At the top left of Snowsight, switch the toggle from **Home** to **CoCo**.
2. Press **New session**.
3. Paste each prompt in this module into the **How can I help?** box, and **Allow** the queries.
Expect: the Cortex Code screen with a **How can I help?** box

### See what the plants hold
```prompt
Describe the manufacturing data in AIHOL.MANUFACTURING: MF_PLANTS, MF_LINES, MF_MACHINES, MF_SENSOR_READINGS, MF_FAILURES, MF_WORK_ORDERS, MF_TECHNICIANS, MF_TECHNICIAN_NOTES, MF_SUPPLIERS, MF_PARTS and MF_PURCHASE_ORDERS, plus the inspection report PDFs on stage @AIHOL.MANUFACTURING.MF_INSPECTIONS. Give row counts, the key columns and how the tables join. Don't ask which database to use.
```
Expect: 6 plants, 24 lines, 300 machines, 54,000 daily sensor readings, 83 failures, 983 work orders, 400 technician notes, 40 suppliers, 600 parts, 30,000 purchase orders and 100 inspection reports
**Tip:** every technician and supplier contact is synthetic, generated at install. The emails use reserved example domains and the phone numbers are reserved for drama, so none belongs to a real person. Company names are invented.

### See what breakdowns cost
```prompt
Using AIHOL.MANUFACTURING.MF_FAILURES joined to MF_MACHINES, MF_LINES (on LINE_ID) and MF_PLANTS (on PLANT_ID), show per plant the number of failures, total DOWNTIME_HOURS, lost revenue in pounds (DOWNTIME_HOURS times the line's HOURLY_REVENUE_GBP) and total REPAIR_COST_GBP. Sort by lost revenue, highest first.
```
Expect: one row per plant; Brindle Cross lost the most, about £1.35 million from 296 hours of downtime
**Tip:** lost output costs far more than the repairs: about £6.4 million against £0.8 million across all plants.
