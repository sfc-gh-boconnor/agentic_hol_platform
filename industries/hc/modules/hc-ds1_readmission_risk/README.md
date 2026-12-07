# HC-DS1: Find the patients likely to come back

| | |
|---|---|
| **Persona** | Data Scientist |
| **Time** | ~35 min |
| **Prerequisites** | HC-C0 |

## Business question
> Which discharges are most likely to return as an emergency within 30 days, and what gives them away, so the ward can plan extra support before the patient goes home?

## What you'll build
- Table `ML.HC_READMIT_FEATURES`: one row per discharge in 2026, with the patient, the stay and whether they were readmitted
- Classification model `ML.HC_READMIT_MODEL`, trained in SQL
- Table `ML.HC_READMIT_SCORES`: a readmission probability for every discharge

## Steps
### Build the features
```prompt
Create the table AIHOL.ML.HC_READMIT_FEATURES from AIHOL.HEALTHCARE.HC_ADMISSIONS joined to HC_PATIENTS on PATIENT_ID: one row per admission discharged from 1 January 2026 up to (not including) 1 November 2026 where READMITTED_WITHIN_30_DAYS is not NULL. Columns: ADMISSION_ID, PATIENT_ID, AGE, SEX, CONDITION_COUNT, DEPRIVATION_DECILE, ADMISSION_METHOD, SPECIALTY, LENGTH_OF_STAY_DAYS, WEEKEND_DISCHARGE, DISCHARGE_DESTINATION, PRIOR_ADMISSIONS_12M (the patient's admissions in the 365 days before this one) and READMITTED (= READMITTED_WITHIN_30_DAYS). Don't use names or contact details. Don't ask which source to use.
```
Expect: 52,075 discharges, 5,519 readmitted (10.6%)
Check: hc_ds1_features

### Train the model
```prompt
Train a Snowflake ML classification model AIHOL.ML.HC_READMIT_MODEL on AIHOL.ML.HC_READMIT_FEATURES with target READMITTED, using AGE, SEX, CONDITION_COUNT, DEPRIVATION_DECILE, ADMISSION_METHOD, SPECIALTY, LENGTH_OF_STAY_DAYS, WEEKEND_DISCHARGE, DISCHARGE_DESTINATION and PRIOR_ADMISSIONS_12M. Then show its evaluation metrics and feature importance.
```
Expect: the model trained in under a minute with an AUC of about 0.7 (0.69 and 0.71 in two test runs). AGE ranks highest; WEEKEND_DISCHARGE ranks near the bottom on its own
**Tip:** the pattern is built into the generated data as a mix of three features (age, conditions and weekend discharge), so no single feature importance shows it. The next step finds it.

### Score every discharge
```prompt
Create AIHOL.ML.HC_READMIT_SCORES with ADMISSION_ID, PATIENT_ID, AGE, CONDITION_COUNT, WEEKEND_DISCHARGE, SPECIALTY, READMITTED and READMIT_PROBABILITY (the probability of TRUE) from AIHOL.ML.HC_READMIT_MODEL for every row in HC_READMIT_FEATURES. Then compare the average READMIT_PROBABILITY and the actual readmission rate for three groups: aged 75+ with 3+ conditions discharged at a weekend, aged 75+ with 3+ conditions discharged on a weekday, and everyone else.
```
Expect: a score for every discharge. Patients aged 75+ with 3 or more conditions sent home at a weekend score 0.35 (actual 35.6%), against 0.12 on a weekday and 0.07 for everyone else
Check: hc_ds1_scored
**Important:** the model supports discharge planning; it does not make clinical decisions. A high score is a prompt to check the patient's support at home, not a reason to keep them in.
