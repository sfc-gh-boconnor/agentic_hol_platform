# TC-AI1: Build a network assistant

| | |
|---|---|
| **Persona** | AI Builder |
| **Time** | ~35 min |
| **Prerequisites** | TC-NO1 (the semantic view `ANALYTICS.TC_NETWORK_SV`), or Fast-forward `tc_network_sv` |

## Business question
> Can a regional manager ask how the network is doing, or check one mast, without waiting for the network team?

## What you'll build
- Function `AGENTS.TC_SITE_HEALTH`: one cell site's last 24 hours against its November average, and its outages
- Agent `AGENTS.TC_NETWORK_ASSISTANT`: network questions through `TC_NETWORK_SV`, single sites through the health tool

## Steps
### Start from the network semantic view
If you did TC-NO1, skip this step.
1. At the top of this page, press **Fast-forward**.
2. Choose **Network alerts and semantic view**, then **Run**.
**Tip:** Fast-forward builds TC-NO1's alerts and semantic view in your own database, so you can start here.
Expect: **Completed with Fast-forward** on this page

### Give the agent a site health tool
```prompt
Create the function AIHOL.AGENTS.TC_SITE_HEALTH(SITE_CODE VARCHAR) returning VARIANT (name the argument SITE_CODE, so it doesn't clash with the SITE_ID column): one site from AIHOL.TELCO.TC_CELL_SITES with its name, region, technology and vendor; its average DROPPED_CALL_RATE_PCT and DL_THROUGHPUT_MBPS from AIHOL.TELCO.TC_NETWORK_KPIS for the last 24 hours (from 30 November 2026) and for all of November; and its number of outages and the latest outage time and cause from AIHOL.TELCO.TC_OUTAGES. Use joins to grouped subqueries, not correlated subqueries. Return an error object when there's no such site. Test it on CS0196.
```
Expect: a JSON object for CS0196 (BW-SW-0196, South West, 4G): 0.87% dropped calls in the last 24 hours against 1.18% for November, and one outage on 28 November (overheating)
Check: tc_ai1_tool
**Tip:** test the function with a literal site ID. Calling it once per row of a table isn't supported for a function like this.

### Build the network assistant
```prompt
Create the Cortex Agent AIHOL.AGENTS.TC_NETWORK_ASSISTANT with two tools: NetworkHealth, a Cortex Analyst tool on the semantic view AIHOL.ANALYTICS.TC_NETWORK_SV, and SiteHealth, the function AIHOL.AGENTS.TC_SITE_HEALTH (input site_code), both on warehouse AIHOL_WH. Instructions: answer briefly, give dropped-call rates as percentages, use NetworkHealth for network questions by region, technology, vendor, cause or day, and SiteHealth when given a site ID starting CS.
```
Expect: the agent created
Check: tc_ai1_agent

### Ask it
Where: **AI & ML** > **Agents** > **TC_NETWORK_ASSISTANT** > **Preview**
1. Ask: "Which region had the highest average dropped call rate in November 2026?"
2. Ask: "How is cell site CS0196 doing, and has it had an outage?"
Expect: North East at 1.36% from NetworkHealth, then CS0196's last 24 hours against November and its overheating outage on 28 November from SiteHealth
**Important:** the agent answers from the semantic view's definitions, so its numbers match TC-NO1.
