-- Healthcare pack: the executive demo's ready-made results (AIHOL_DEMO.HC), read by demo/demo.json.
-- Built by LAB.INSTALL_INDUSTRY_DEMO('hc') after the pack install, from the lab's own tables, so the
-- numbers match what attendees find in HC-OPS1, HC-DS1 and HC-CA1. Read-only for attendees.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;

-- Trust-level KPIs: last 12 months of admissions, full-period readmission rate, and overall bed occupancy
CREATE OR REPLACE TABLE AIHOL_DEMO.HC.DEMO_HEADLINE AS
WITH adm AS (
    SELECT COUNT(*) AS TOTAL_ADMISSIONS,
           ROUND(AVG(LENGTH_OF_STAY_DAYS), 1) AS AVG_LOS_DAYS
      FROM AIHOL.HEALTHCARE.HC_ADMISSIONS
     WHERE ADMITTED_AT >= DATEADD(day, -365, '2026-11-30'::DATE)
       AND DISCHARGED_AT IS NOT NULL
),
readmit AS (
    SELECT ROUND(100.0 * COUNT_IF(READMITTED_WITHIN_30_DAYS)
                       / COUNT(*), 1) AS READMISSION_RATE_PCT
      FROM AIHOL.HEALTHCARE.HC_ADMISSIONS
     WHERE DISCHARGED_AT >= '2026-01-01'::DATE
       AND DISCHARGED_AT <  '2026-11-01'::DATE
       AND READMITTED_WITHIN_30_DAYS IS NOT NULL
),
occ AS (
    SELECT ROUND(AVG(OCCUPANCY_PCT), 1) AS BED_OCCUPANCY_PCT
      FROM AIHOL.HEALTHCARE.HC_BED_OCCUPANCY
)
SELECT a.TOTAL_ADMISSIONS, a.AVG_LOS_DAYS, rm.READMISSION_RATE_PCT, o.BED_OCCUPANCY_PCT
  FROM adm a CROSS JOIN readmit rm CROSS JOIN occ o;

-- Average bed occupancy by specialty, last 90 days (planted signal: Elderly care leads everywhere,
-- and exceeds 100% at Wyndham Royal Infirmary)
CREATE OR REPLACE TABLE AIHOL_DEMO.HC.DEMO_OCCUPANCY_BY_SPECIALTY AS
SELECT SPECIALTY, ROUND(AVG(OCCUPANCY_PCT), 1) AS AVG_OCCUPANCY_PCT
  FROM AIHOL.HEALTHCARE.HC_BED_OCCUPANCY
 WHERE OCCUPANCY_DATE >= DATEADD(day, -90, '2026-11-30'::DATE)
 GROUP BY SPECIALTY
 ORDER BY AVG_OCCUPANCY_PCT DESC;

-- Monthly trust-wide bed occupancy, the full 22 months (planted signal: summer ~85-88%, winter peaks ~95-99%)
CREATE OR REPLACE TABLE AIHOL_DEMO.HC.DEMO_MONTHLY_OCCUPANCY AS
SELECT TO_CHAR(DATE_TRUNC('month', OCCUPANCY_DATE), 'YYYY-MM') AS MONTH,
       ROUND(AVG(OCCUPANCY_PCT), 1) AS AVG_OCCUPANCY_PCT
  FROM AIHOL.HEALTHCARE.HC_BED_OCCUPANCY
 GROUP BY DATE_TRUNC('month', OCCUPANCY_DATE)
 ORDER BY 1;

-- 30-day readmission rate by risk group: 75+ with 3+ conditions and weekend discharge readmit at ~36%,
-- five times the standard-risk rate. Matches the planted signal in HC-DS1.
CREATE OR REPLACE TABLE AIHOL_DEMO.HC.DEMO_READMISSION_BY_RISK AS
WITH base AS (
    SELECT a.ADMISSION_ID,
           a.READMITTED_WITHIN_30_DAYS,
           CASE WHEN p.AGE >= 75 AND p.CONDITION_COUNT >= 3 AND a.WEEKEND_DISCHARGE
                    THEN '75+ and 3+ conditions, weekend discharge'
                WHEN p.AGE >= 75 AND p.CONDITION_COUNT >= 3
                    THEN '75+ and 3+ conditions, weekday discharge'
                ELSE 'All other patients' END AS RISK_GROUP
      FROM AIHOL.HEALTHCARE.HC_ADMISSIONS a
      JOIN AIHOL.HEALTHCARE.HC_PATIENTS p ON p.PATIENT_ID = a.PATIENT_ID
     WHERE a.DISCHARGED_AT >= '2026-01-01'::DATE
       AND a.DISCHARGED_AT <  '2026-11-01'::DATE
       AND a.READMITTED_WITHIN_30_DAYS IS NOT NULL
)
SELECT RISK_GROUP,
       COUNT(*) AS DISCHARGES,
       ROUND(100.0 * COUNT_IF(READMITTED_WITHIN_30_DAYS) / COUNT(*), 1) AS READMISSION_RATE_PCT
  FROM base
 GROUP BY RISK_GROUP
 ORDER BY READMISSION_RATE_PCT DESC;

-- Did-not-attend rate by SMS reminder sent and age group (planted signal: no reminder, under 35 → ~24%;
-- reminder sent, 35+ → ~5%). Matches the OPS1 README signal.
CREATE OR REPLACE TABLE AIHOL_DEMO.HC.DEMO_DNA_BY_SEGMENT AS
SELECT IFF(a.SMS_REMINDER_SENT, 'Text reminder sent', 'No text reminder') || ', '
       || IFF(p.AGE < 35, 'under 35', '35 and over') AS SEGMENT,
       COUNT(*) AS APPOINTMENTS,
       ROUND(100.0 * COUNT_IF(a.DID_NOT_ATTEND) / COUNT(*), 1) AS DNA_RATE_PCT
  FROM AIHOL.HEALTHCARE.HC_OUTPATIENT_APPOINTMENTS a
  JOIN AIHOL.HEALTHCARE.HC_PATIENTS p ON p.PATIENT_ID = a.PATIENT_ID
 GROUP BY 1
 ORDER BY DNA_RATE_PCT DESC;

-- Follow-up plan distribution from the 400 AI-written discharge summaries (the answer key column,
-- GENERATED_FOLLOW_UP, is what attendees find with AI SQL in HC-CA1)
CREATE OR REPLACE TABLE AIHOL_DEMO.HC.DEMO_FOLLOW_UP_PLANS AS
SELECT GENERATED_FOLLOW_UP AS FOLLOW_UP, COUNT(*) AS SUMMARIES
  FROM AIHOL.HEALTHCARE.HC_DISCHARGE_SUMMARIES
 GROUP BY GENERATED_FOLLOW_UP
 ORDER BY SUMMARIES DESC;

-- Readmission rate by specialty: Elderly care leads because its patients are older and frailer,
-- which makes the case for community wrap-around support after discharge
CREATE OR REPLACE TABLE AIHOL_DEMO.HC.DEMO_READMISSION_BY_SPECIALTY AS
SELECT a.SPECIALTY,
       COUNT(*) AS ADMISSIONS,
       COUNT_IF(a.READMITTED_WITHIN_30_DAYS) AS READMITTED,
       ROUND(100.0 * COUNT_IF(a.READMITTED_WITHIN_30_DAYS) / COUNT(*), 1) AS READMISSION_RATE_PCT
  FROM AIHOL.HEALTHCARE.HC_ADMISSIONS a
 WHERE a.DISCHARGED_AT >= '2026-01-01'::DATE
   AND a.DISCHARGED_AT <  '2026-11-01'::DATE
   AND a.READMITTED_WITHIN_30_DAYS IS NOT NULL
 GROUP BY a.SPECIALTY
 ORDER BY READMISSION_RATE_PCT DESC;
