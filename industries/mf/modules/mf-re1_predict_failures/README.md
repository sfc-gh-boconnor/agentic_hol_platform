# MF-RE1: Find the machines about to fail

| | |
|---|---|
| **Persona** | Reliability Engineer |
| **Time** | ~35 min |
| **Prerequisites** | MF-C0 |

## Business question
> Which machines will break down in the next week, so maintenance can fix them in a planned stop instead of losing a shift?

## What you'll build
- Table `ML.MF_MACHINE_DAY_FEATURES`: each machine's last 7 days of vibration and temperature, how far they have drifted, and whether it then failed
- Classification model `ML.MF_FAILURE_MODEL`, trained in SQL
- Table `ML.MF_FAILURE_RISK`: a failure probability for every machine on 30 November 2026

## Steps
### Build the features
```prompt
Create the table AIHOL.ML.MF_MACHINE_DAY_FEATURES with one row per MACHINE_ID and READING_DATE from AIHOL.MANUFACTURING.MF_SENSOR_READINGS, from 3 July 2026 onwards. Columns: MACHINE_TYPE and CRITICALITY from MF_MACHINES, AGE_YEARS (2026 minus INSTALLED_YEAR), VIB_7D and TEMP_7D (averages over the reading day and the 6 before), VIB_DRIFT and TEMP_DRIFT (the 7-day average minus the 30-day average), and FAILS_NEXT_7D = TRUE when MF_FAILURES has a failure for that machine on the reading day or within the 7 days after. Don't ask which source to use.
```
Expect: 45,300 machine-days, 644 of them in the week before a failure
Check: mf_re1_features

### Train the model
```prompt
Train a Snowflake ML classification model AIHOL.ML.MF_FAILURE_MODEL on the rows of AIHOL.ML.MF_MACHINE_DAY_FEATURES before 1 November 2026, with target FAILS_NEXT_7D and features MACHINE_TYPE, CRITICALITY, AGE_YEARS, VIB_7D, TEMP_7D, VIB_DRIFT and TEMP_DRIFT. Then show its evaluation metrics and feature importance.
```
Expect: the model trained with an AUC of about 0.998; temperature and vibration rank highest, then machine age
**Tip:** the pattern is built into the generated data: in the 14 days before a failure, vibration climbs from about 3 to 7.5 mm/s and temperature from 63 to 77 °C.
**Tip:** machines installed in 2014 or earlier fail far more often: 40% of them failed in six months, against 13% of newer machines.

### Score every machine today
```prompt
Create AIHOL.ML.MF_FAILURE_RISK with MACHINE_ID, MACHINE_TYPE, CRITICALITY, AGE_YEARS, VIB_7D, VIB_DRIFT and FAILURE_PROBABILITY (the probability of TRUE) from AIHOL.ML.MF_FAILURE_MODEL for every machine's row on 30 November 2026 in MF_MACHINE_DAY_FEATURES. Then show the 10 machines most likely to fail.
```
Expect: a score for all 300 machines; 5 are above 0.5 (MC0231, MC0052, MC0188, MC0171 and MC0009), each with vibration drifting up by 1.5 mm/s or more
Check: mf_re1_scored
**Important:** these machines have not failed yet. A planned stop this week costs a few hours; a breakdown on a line costs up to £6,500 an hour in lost output.
