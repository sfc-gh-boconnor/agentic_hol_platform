# HC-C0: Tour the hospital trust's data

| | |
|---|---|
| **Persona** | Everyone |
| **Time** | ~10 min |
| **Prerequisites** | None. The healthcare data is generated in this account at install (`AIHOL.HEALTHCARE`) |

## Business question
> What does a hospital trust know about its beds, patients and clinics, and where does it live?

## What you'll build
- A one-page picture of the trust's data: hospitals, wards, patients, admissions, beds, clinics, discharge summaries and referral letters
- Admissions, length of stay and 30-day readmission by age band

**Important:** every patient in this pack is synthetic, generated at install. Names come from a seeded generator, hospital numbers use the made-up format `SYN-0000001` (not NHS numbers), and the trust, hospitals and GP practices are invented. Nothing here is clinical advice.

## Steps
### Open Cortex Code
Where: the **CoCo** tab, **New session**
1. At the top left of Snowsight, switch the toggle from **Home** to **CoCo**.
2. Press **New session**.
3. Paste each prompt in this module into the **How can I help?** box, and **Allow** the queries.
Expect: the Cortex Code screen with a **How can I help?** box

### See what the trust holds
```prompt
Describe the healthcare data in AIHOL.HEALTHCARE: HC_HOSPITALS, HC_WARDS, HC_PATIENTS, HC_PATIENT_CONDITIONS, HC_ADMISSIONS, HC_BED_OCCUPANCY, HC_OUTPATIENT_APPOINTMENTS and HC_DISCHARGE_SUMMARIES, plus the GP referral letters on stage @AIHOL.HEALTHCARE.HC_REFERRALS. Give row counts, the key columns and how the tables join. Don't ask which database to use.
```
Expect: 5 hospitals, 50 wards, 30,000 patients, 120,000 admissions, 33,400 ward-days of bed census, 150,000 outpatient appointments, 400 discharge summaries and 100 referral letters
**Tip:** the tables join on PATIENT_ID, WARD_ID and HOSPITAL_ID. Discharge summaries join to admissions on ADMISSION_ID.

### See who stays longest and comes back
```prompt
Using AIHOL.HEALTHCARE.HC_ADMISSIONS joined to HC_PATIENTS on PATIENT_ID, show admissions, average LENGTH_OF_STAY_DAYS and the 30-day readmission rate (share of READMITTED_WITHIN_30_DAYS that is TRUE, ignoring NULLs) by age band: 18-49, 50-74 and 75+. Sort by age band.
```
Expect: patients aged 75+ stay about 6.2 days against about 4.2, and are readmitted about 18.9% of the time against 5.9% for 18-49s
