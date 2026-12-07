# HC-OPS1: Find the wards under pressure

| | |
|---|---|
| **Persona** | Operations Manager |
| **Time** | ~30 min |
| **Prerequisites** | HC-C0 |

## Business question
> Which wards are running full, when does the pressure peak, and can a site manager ask "how full was Elderly care last winter?" and get the number the board sees?

## What you'll build
- Semantic view `ANALYTICS.HC_PATIENT_FLOW_SV`: admissions, length of stay, 30-day readmission and bed occupancy by hospital, ward, specialty and month
- Answers in plain English from Cortex Analyst, on that one definition
- A view of missed outpatient appointments, and what drives them

## Steps
### Define patient flow once
```prompt
Create the semantic view AIHOL.ANALYTICS.HC_PATIENT_FLOW_SV over AIHOL.HEALTHCARE: logical tables admissions (HC_ADMISSIONS, key ADMISSION_ID), occupancy (HC_BED_OCCUPANCY, key OCCUPANCY_DATE and WARD_ID), wards (HC_WARDS, key WARD_ID), hospitals (HC_HOSPITALS, key HOSPITAL_ID) and patients (HC_PATIENTS, key PATIENT_ID), with admissions joined to wards on WARD_ID and to patients on PATIENT_ID, occupancy joined to wards on WARD_ID, and wards joined to hospitals on HOSPITAL_ID. Dimensions: hospital_name, ward_name, specialty, admission_method, discharge_day, admission_month (month of ADMITTED_AT), occupancy_date, occupancy_month (month of OCCUPANCY_DATE), care_team, age_band (18-49, 50-74, 75+ from AGE). Metrics: admissions (count of ADMISSION_ID), average_length_of_stay (average LENGTH_OF_STAY_DAYS), readmission_rate (100 times the share of READMITTED_WITHIN_30_DAYS that is TRUE, ignoring NULLs), bed_occupancy_pct (100 times SUM(OCCUPIED_BEDS) divided by SUM(BEDS_AVAILABLE)), occupied_bed_days (SUM(OCCUPIED_BEDS)) and days_over_capacity (count of rows where OCCUPIED_BEDS is greater than BEDS_AVAILABLE). Add synonyms such as ALOS for average_length_of_stay. Don't use patient names or contact details as dimensions. Don't ask which source to use.
```
Expect: the semantic view created, with 5 tables, 10 dimensions and 6 metrics
Check: hc_ops1_semantic_view

### Find the fullest wards
```prompt
Using the semantic view AIHOL.ANALYTICS.HC_PATIENT_FLOW_SV, which hospital and specialty had the highest bed occupancy over the whole period, with days over capacity? Show the top 5, highest first.
```
Expect: Elderly care at Wyndham Royal Infirmary leads at 99.9%, over capacity on 284 ward-days, well ahead of the next (about 93.3%)
Check: hc_ops1_semantic_query

### See when the pressure peaks
```prompt
Using AIHOL.ANALYTICS.HC_PATIENT_FLOW_SV, show bed occupancy by occupancy_month for the whole trust, oldest first, and tell me which months are above 95%.
```
Expect: about 84-88% from spring to autumn, rising to 95.4% in December 2025 and 99.2% in January 2026
**Tip:** winter emergency stays run about a day longer, so the same number of admissions fills more beds.

### Prove it matches the raw census
```prompt
Check that HC_PATIENT_FLOW_SV's bed occupancy for 1 December 2025 to 28 February 2026 equals 100 * SUM(OCCUPIED_BEDS) / SUM(BEDS_AVAILABLE) from AIHOL.HEALTHCARE.HC_BED_OCCUPANCY for the same dates, and show both numbers.
```
Expect: both are 97.6%
**Tip:** this is why a semantic view matters: Analyst, agents and dashboards all use this definition, so nobody's occupancy figures drift.

### Find the missed appointments
```prompt
Using AIHOL.HEALTHCARE.HC_OUTPATIENT_APPOINTMENTS joined to HC_PATIENTS on PATIENT_ID, show appointments and the did-not-attend rate (share of DID_NOT_ATTEND that is TRUE) by SMS_REMINDER_SENT and age group (under 35, 35 and over), highest rate first.
```
Expect: under-35s with no text reminder miss 23.7% of appointments, against 5.0% for over-35s who got a reminder
**Important:** every missed slot is a slot another patient could have used. Text reminders are the cheapest fix the data points to.
