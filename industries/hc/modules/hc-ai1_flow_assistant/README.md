# HC-AI1: Build a patient flow assistant

| | |
|---|---|
| **Persona** | AI Builder |
| **Time** | ~35 min |
| **Prerequisites** | HC-OPS1 (the semantic view `ANALYTICS.HC_PATIENT_FLOW_SV`), or Fast-forward `hc_patient_flow_sv` |

## Business question
> Can a site manager ask how full the wards are, or what happened in one patient's stay, without waiting for the information team?

## What you'll build
- Function `AGENTS.HC_ADMISSION_LOOKUP`: one admission with its ward, stay, readmission and discharge summary
- Agent `AGENTS.HC_FLOW_ASSISTANT`: flow questions through `HC_PATIENT_FLOW_SV`, single admissions through the lookup

## Steps
### Start from the patient flow semantic view
If you did HC-OPS1, skip this step.
1. At the top of this page, press **Fast-forward**.
2. Choose **Patient flow semantic view**, then **Run**.
**Tip:** Fast-forward builds HC-OPS1's semantic view in your own database, so you can start here.
Expect: **Completed with Fast-forward** on this page

### Give the agent an admission lookup
```prompt
Create the function AIHOL.AGENTS.HC_ADMISSION_LOOKUP(ADMISSION_REF VARCHAR) returning VARIANT (name the argument ADMISSION_REF, so it doesn't clash with the ADMISSION_ID column): one admission from AIHOL.HEALTHCARE.HC_ADMISSIONS with its hospital name (HC_HOSPITALS), ward name (HC_WARDS), specialty, admission method, primary diagnosis, admitted and discharged times, length of stay, discharge destination, READMITTED_WITHIN_30_DAYS and the SUMMARY_TEXT from AIHOL.HEALTHCARE.HC_DISCHARGE_SUMMARIES when there is one, or an error object when there's no such admission. Return PATIENT_ID but no names or contact details. Test it on AD0001083.
```
Expect: a JSON object for AD0001083: Gastroenterology at Ashgrove General Hospital, 6 days, discharged home, not readmitted, with its discharge summary
Check: hc_ai1_lookup

### Build the patient flow assistant
```prompt
Create the Cortex Agent AIHOL.AGENTS.HC_FLOW_ASSISTANT with two tools: PatientFlow, a Cortex Analyst tool on the semantic view AIHOL.ANALYTICS.HC_PATIENT_FLOW_SV, and AdmissionLookup, the function AIHOL.AGENTS.HC_ADMISSION_LOOKUP (input admission_ref), both on warehouse AIHOL_WH. Instructions: answer briefly for hospital site managers, give percentages to one decimal place, never give clinical advice, use PatientFlow for occupancy, length of stay and readmission questions and AdmissionLookup when given an admission ID starting AD.
```
Expect: the agent created
Check: hc_ai1_agent

### Ask it
Where: **AI & ML** > **Agents** > **HC_FLOW_ASSISTANT** > **Preview**
1. Ask: "Which hospital and specialty had the highest bed occupancy over the whole period, and how many days was it over capacity?"
2. Ask: "What happened in admission AD0001083, and was the patient readmitted?"
Expect: Elderly care at Wyndham Royal Infirmary at 99.9% with 284 ward-days over capacity, then the Gastroenterology stay at Ashgrove General Hospital, not readmitted, with what its discharge summary says
**Important:** the agent answers from the semantic view's definitions, so its occupancy figures match HC-OPS1.
