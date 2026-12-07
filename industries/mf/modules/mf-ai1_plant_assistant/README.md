# MF-AI1: Build a plant assistant that reads inspection reports

| | |
|---|---|
| **Persona** | AI Builder |
| **Time** | ~40 min |
| **Prerequisites** | MF-SC1 (the semantic view `ANALYTICS.MF_SUPPLY_SV`), or Fast-forward `mf_supply_sv` |

## Business question
> Can a plant manager ask about late suppliers, or check how one machine is doing, without waiting for the data team?

## What you'll build
- Table `ANALYTICS.MF_INSPECTION_FIELDS`: machine, condition rating and vibration read from 100 inspection report PDFs with AI_EXTRACT
- Function `AGENTS.MF_MACHINE_LOOKUP`: one machine with its recent readings, failures and inspection rating
- Agent `AGENTS.MF_PLANT_ASSISTANT`: supplier questions through `MF_SUPPLY_SV`, single machines through the lookup

## Steps
### Start from the supply chain semantic view
If you did MF-SC1, skip this step.
1. At the top of this page, press **Fast-forward**.
2. Choose **Supply chain semantic view**, then **Run**.
**Tip:** Fast-forward builds MF-SC1's semantic view in your own database, so you can start here.
Expect: **Completed with Fast-forward** on this page

### Read the inspection reports
```prompt
Create the table AIHOL.ANALYTICS.MF_INSPECTION_FIELDS with one row per PDF on stage @AIHOL.MANUFACTURING.MF_INSPECTIONS (use DIRECTORY): FILE_NAME (the relative path) and FIELDS from AI_EXTRACT with TO_FILE, pulling the machine ID, the condition rating, and the average vibration in mm/s as a number. Then join to AIHOL.MANUFACTURING.MF_INSPECTION_KEY on FILE_NAME and show how many extracted machine IDs and ratings match.
```
Expect: 100 reports read; all 100 machine IDs and ratings match
Check: mf_ai1_inspections

### Give the agent a machine lookup
```prompt
Create the function AIHOL.AGENTS.MF_MACHINE_LOOKUP(ASSET_ID VARCHAR) returning VARIANT (name the argument ASSET_ID, so it doesn't clash with the MACHINE_ID column): one machine from AIHOL.MANUFACTURING.MF_MACHINES with its type, installed year, criticality, line and plant name, average vibration and temperature from MF_SENSOR_READINGS since 24 November 2026, its number of failures in MF_FAILURES, and the rating from AIHOL.ANALYTICS.MF_INSPECTION_FIELDS (via MF_INSPECTION_KEY), or an error object when there's no such machine. Test it on MC0052.
```
Expect: a JSON object for MC0052: a conveyor at Harrowgate Works, vibration 4.67 mm/s, rating **Action required**

### Build the plant assistant
```prompt
Create the Cortex Agent AIHOL.AGENTS.MF_PLANT_ASSISTANT with two tools: SupplyChain, a Cortex Analyst tool on the semantic view AIHOL.ANALYTICS.MF_SUPPLY_SV, and MachineLookup, the function AIHOL.AGENTS.MF_MACHINE_LOOKUP (input asset_id), both on warehouse AIHOL_WH. Instructions: answer briefly, rates as percentages and money in pounds, use SupplyChain for supplier and delivery questions and MachineLookup when given a machine ID starting MC.
```
Expect: the agent created
Check: mf_ai1_agent

### Ask it
Where: **AI & ML** > **Agents** > **MF_PLANT_ASSISTANT** > **Preview**
1. Ask: "Which three suppliers had the worst late delivery rate on orders placed since August 2026?"
2. Ask: "How is machine MC0052 running, and what did its last inspection say?"
Expect: Jessamor Castings, Dunsel Drives and Hawtrey Precision at 63%, 60% and 54% late, then MC0052 with its readings and the rating **Action required**
**Important:** the agent answers from the semantic view's definitions, so its late rates match MF-SC1.
