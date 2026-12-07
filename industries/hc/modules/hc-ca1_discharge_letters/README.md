# HC-CA1: Turn letters into follow-up worklists

| | |
|---|---|
| **Persona** | Clinical Analyst |
| **Time** | ~30 min |
| **Prerequisites** | HC-C0 |

## Business question
> After discharge, who needs a district nurse, a falls clinic or a medication review, and which GP referrals are urgent, without anyone reading 500 letters by hand?

## What you'll build
- Table `ANALYTICS.HC_DISCHARGE_INSIGHTS`: the follow-up plan, conditions and actions for every discharge summary, read by AI SQL
- A community follow-up worklist by specialty
- Table `ANALYTICS.HC_REFERRAL_FIELDS`: hospital number, specialty and urgency read from 100 GP referral letters (PDF)

## Steps
### Read every discharge summary once
```prompt
Create the table AIHOL.ANALYTICS.HC_DISCHARGE_INSIGHTS from all 400 rows in AIHOL.HEALTHCARE.HC_DISCHARGE_SUMMARIES, with SUMMARY_ID, ADMISSION_ID, PATIENT_ID, SPECIALTY, SUMMARY_TEXT, FOLLOW_UP from AI_CLASSIFY with these labels: GP review within 2 weeks, Outpatient clinic follow-up, District nurse home visit, Pharmacist medication review, Falls clinic referral, No follow-up needed; and FIELDS from AI_EXTRACT with the main reason for admission, the long-term conditions mentioned, and what must happen after discharge in one short sentence. Don't ask which source to use.
```
**Tip:** read once into a table, then query it as often as you like. Running AI functions again on the same text spends credits again.
Expect: 400 rows, each with one follow-up plan and the extracted fields
Check: hc_ca1_insights

### Check AI against the answer key
```prompt
In AIHOL.ANALYTICS.HC_DISCHARGE_INSIGHTS, compare FOLLOW_UP with GENERATED_FOLLOW_UP in AIHOL.HEALTHCARE.HC_DISCHARGE_SUMMARIES (the plan each summary was written with). Show the share that match overall and by plan.
```
Expect: about 96% match overall (96.0% and 96.3% in two test runs); "No follow-up needed" is the weakest (about 89%), because those summaries often still mention routine GP care
**Tip:** this pack's summaries were written by AI from known facts, so you can measure accuracy. With your own letters you'd sample and label a few hundred by hand.

### Build the community worklist
```prompt
From AIHOL.ANALYTICS.HC_DISCHARGE_INSIGHTS, for FOLLOW_UP in District nurse home visit, Falls clinic referral and Pharmacist medication review, count patients by FOLLOW_UP and SPECIALTY, and add one sentence from AI_AGG over the extracted actions (FIELDS:response:actions) saying what these patients need from community teams. Top 10, largest first.
```
Expect: Falls clinic referrals from Elderly care lead (about 25 patients), each group with a plain-English summary of what community teams must do

### Triage the GP referral letters
```prompt
Create the table AIHOL.ANALYTICS.HC_REFERRAL_FIELDS with one row per PDF on stage @AIHOL.HEALTHCARE.HC_REFERRALS (use DIRECTORY): FILE_NAME (the relative path) and FIELDS from AI_EXTRACT with TO_FILE, pulling the patient hospital number, the specialty referred to and the urgency (Routine, Urgent or Two-week wait). Then join to AIHOL.HEALTHCARE.HC_REFERRAL_KEY on FILE_NAME and show how many urgencies and hospital numbers match.
```
Expect: 100 letters read; all 100 urgencies and hospital numbers match
Check: hc_ca1_referrals
**Important:** AI reads the letter; a clinician still makes the triage decision. Use the extracted urgency to order the queue, not to close referrals.
