# PS-DG1: Protect the most vulnerable flood communities first

| | |
|---|---|
| **Persona** | Local Resilience (Data for Good) |
| **Time** | ~30 min |
| **Prerequisites** | PS-C0 |

## Business question
> Which neighbourhoods face high flood risk with no defences, many vulnerable residents and no community flood plan, and where should the forum act first?

Risk alone sends help to the wealthiest riverside streets. Combining risk with who can least cope puts people first.

## What you'll build
- Table `ANALYTICS.PS_FLOOD_PRIORITY`: high and medium risk neighbourhoods with a priority score and a planning-gap flag
- A ranked list, a council summary and a briefing written by AI

## Steps
### Build the priority list
```prompt
Create the table AIHOL.ANALYTICS.PS_FLOOD_PRIORITY from AIHOL.PUBLIC_SECTOR.PS_FLOOD_AREAS for neighbourhoods whose RISK_BAND is High or Medium. Keep AREA_ID, AREA_NAME, LOCAL_AUTHORITY, FLOOD_SOURCE, RISK_BAND, DEFENDED, HAS_COMMUNITY_FLOOD_PLAN, PROPERTIES_AT_RISK, POPULATION and VULNERABILITY_INDEX. Add PRIORITY_SCORE as PROPERTIES_AT_RISK times VULNERABILITY_INDEX divided by 100, rounded, and PLANNING_GAP as true where RISK_BAND is High, the area is not defended, has no community flood plan and VULNERABILITY_INDEX is at least 60. Then count the areas and the planning gaps.
```
Expect: 482 areas and 106 planning gaps
Check: ps_dg1_priority

### List the first ten to act on
```prompt
From AIHOL.ANALYTICS.PS_FLOOD_PRIORITY, show the 10 planning-gap neighbourhoods with the highest PRIORITY_SCORE: area, council, properties at risk, vulnerability index and score.
```
Expect: all ten in Marshby District Council and Fenwick Vale Council, led by West Brookside 766 (1,464 properties at risk, vulnerability 99)

### See where the gaps are
```prompt
Show planning gaps, properties at risk in those gaps and residents in those gaps for each LOCAL_AUTHORITY in AIHOL.ANALYTICS.PS_FLOOD_PRIORITY, most gaps first.
```
Expect: Fenwick Vale Council with 57 gaps (about 34,000 properties and 181,000 residents) and Marshby District Council with 41 (about 25,800 properties and 132,000 residents). Every other council has three gaps or fewer

### Check that older housing carries more risk
```prompt
Using AIHOL.PUBLIC_SECTOR.PS_FLOOD_AREAS, compare the percentage of properties at risk (PROPERTIES_AT_RISK over PROPERTIES_TOTAL) for neighbourhoods with PRE_1960_PCT of 40 or more against the rest.
```
Expect: about 17.2% of properties at risk where housing is mostly pre-1960, against about 11.1% elsewhere

### Brief the forum
```prompt
For the council with the most planning gaps in AIHOL.ANALYTICS.PS_FLOOD_PRIORITY, use AI_COMPLETE with model claude-sonnet-4-5 to write a five-sentence briefing in UK English for the local resilience forum on flood preparedness, using only the counts of planning gaps, properties at risk and residents from the table, and recommending practical next steps such as flood wardens, priority registers and warnings sign-up without inventing other numbers.
```
Expect: a short briefing for Fenwick Vale Council that quotes 57 gaps, about 34,000 properties and about 181,000 residents

**Important:** the neighbourhoods and councils are invented. The index is a way to order a list for people to review, not an assessment of any real community.
