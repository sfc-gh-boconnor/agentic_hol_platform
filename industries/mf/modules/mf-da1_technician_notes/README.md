# MF-DA1: Read what the technicians found

| | |
|---|---|
| **Persona** | Data Analyst |
| **Time** | ~30 min |
| **Prerequisites** | MF-C0 |

## Business question
> What keeps breaking on each type of machine, and which planned services caught a fault before it became a breakdown?

## What you'll build
- Table `ANALYTICS.MF_NOTE_INSIGHTS`: the issue and an early-warning flag for every technician note, written by AI SQL
- A summary per machine type of what goes wrong, in the technicians' own words

## Steps
### Classify every note once
```prompt
Create the table AIHOL.ANALYTICS.MF_NOTE_INSIGHTS from all 400 notes in AIHOL.MANUFACTURING.MF_TECHNICIAN_NOTES, with NOTE_ID, MACHINE_ID, WO_TYPE, NOTE_DATE, NOTE_TEXT, ISSUE from AI_CLASSIFY with these labels: bearing wear, overheating, hydraulic leak, belt misalignment, electrical fault, lubrication failure, no fault found, and EARLY_WARNING from AI_FILTER (does the note report a fault or an early warning sign of one?). Don't ask which source to use.
```
**Tip:** classify once into a table, then query it as often as you like. Running AI functions again on the same text spends credits again.
Expect: 400 rows, each with one issue and a TRUE or FALSE early warning
Check: mf_da1_insights

### Check AI against the answer key
```prompt
In AIHOL.ANALYTICS.MF_NOTE_INSIGHTS, compare ISSUE with GENERATED_ISSUE in AIHOL.MANUFACTURING.MF_TECHNICIAN_NOTES (the fault each note was written about). Show the share that match overall and by GENERATED_ISSUE.
```
Expect: about 82% match overall; no fault found and hydraulic leak match every time, while electrical faults are often read as overheating and lubrication failures as bearing wear (the symptoms overlap)
**Tip:** this pack's notes were written by AI from known facts, so you can measure accuracy. With your own notes you'd sample and label a few hundred by hand.

### Find the faults caught early
```prompt
From AIHOL.ANALYTICS.MF_NOTE_INSIGHTS, count the planned service notes where EARLY_WARNING is TRUE and ISSUE is not no fault found, by ISSUE, highest first.
```
Expect: 168 of 317 planned services found an early sign of a fault, led by overheating

### Summarise what breaks
```prompt
From AIHOL.ANALYTICS.MF_NOTE_INSIGHTS joined to AIHOL.MANUFACTURING.MF_MACHINES, for corrective notes only, show per MACHINE_TYPE the number of breakdowns, the most common ISSUE, and one sentence from AI_AGG summarising what goes wrong and what technicians do about it.
```
Expect: 6 machine types; conveyors break down most (21), mainly from belt misalignment
