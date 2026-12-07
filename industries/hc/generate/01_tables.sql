-- Healthcare pack: an invented hospital trust (5 sites, 50 wards), synthetic patients, admissions,
-- daily bed occupancy and outpatient appointments, generated in the account (no data files).
-- Deterministic: every value comes from HASH(seed, row, column), so every install is identical.
-- Patients are synthetic (AIHOL.LAB.GEN_PEOPLE). Hospital numbers use the obviously synthetic
-- format SYN-0000001: nothing here is an NHS number or a real person. No clinical advice is given.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
CREATE SCHEMA IF NOT EXISTS AIHOL.HEALTHCARE COMMENT = 'Healthcare pack (industries/hc): generated at install, all patients synthetic';
USE SCHEMA AIHOL.HEALTHCARE;

SET SEED = 20261207;

-- 10 specialties, each with three common reasons for admission
CREATE OR REPLACE TABLE HC_SPECIALTIES AS
SELECT column1 AS SPEC_NO, column2 AS SPECIALTY, column3 AS WARD_NAME, SPLIT(column4, '|') AS DIAGNOSES
  FROM VALUES
    (0, 'General medicine',         'Rowan',    'Cellulitis|Sepsis|Dehydration'),
    (1, 'Elderly care',             'Hawthorn', 'Fall|Urinary tract infection|Delirium'),
    (2, 'Respiratory',              'Juniper',  'Pneumonia|COPD exacerbation|Asthma attack'),
    (3, 'Cardiology',               'Linden',   'Heart failure|Chest pain|Atrial fibrillation'),
    (4, 'General surgery',          'Alder',    'Appendicitis|Gallstones|Hernia repair'),
    (5, 'Trauma and orthopaedics',  'Hazel',    'Hip fracture|Knee replacement|Hip replacement'),
    (6, 'Stroke',                   'Cedar',    'Stroke|Transient ischaemic attack|Stroke'),
    (7, 'Acute medicine',           'Maple',    'Chest infection|Abdominal pain|Collapse'),
    (8, 'Gastroenterology',         'Willow',   'Gastrointestinal bleed|Liver disease|Colitis flare'),
    (9, 'Renal',                    'Birch',    'Acute kidney injury|Chronic kidney disease|Fluid overload');

-- 5 hospitals of one invented trust
CREATE OR REPLACE TABLE HC_HOSPITALS AS
SELECT column1 AS HOSPITAL_ID, column2 AS HOSPITAL_NAME, column3 AS SITE_TYPE, column4 AS LOCALITY,
       'Ashgrove and Wyndham Hospitals Trust (invented)' AS TRUST_NAME
  FROM VALUES
    ('H01', 'Ashgrove General Hospital',  'Acute',     'Ashgrove'),
    ('H02', 'Wyndham Royal Infirmary',    'Acute',     'Wyndham'),
    ('H03', 'Kestrel Park Hospital',      'Acute',     'Kestrel Vale'),
    ('H04', 'Larkfield General Hospital', 'Acute',     'Larkfield'),
    ('H05', 'Millbrook District Hospital','District',  'Millbrook');

-- 30,000 patients, built on synthetic people; long-term conditions rise with age
CALL AIHOL.LAB.GEN_PEOPLE('AIHOL.HEALTHCARE.HC_PEOPLE', 30000, 20261207, 'en_GB');
CREATE OR REPLACE TABLE HC_PATIENTS AS
WITH p AS (
    SELECT p.*, FLOOR(DATEDIFF(day, p.DATE_OF_BIRTH, '2026-11-30'::DATE) / 365.25)::INTEGER AS AGE
      FROM HC_PEOPLE p
)
SELECT 'HCP' || SUBSTR(PERSON_ID, 2)                                             AS PATIENT_ID,
       'SYN-' || SUBSTR(PERSON_ID, 2)                                            AS HOSPITAL_NUMBER,
       FIRST_NAME, LAST_NAME, DATE_OF_BIRTH, AGE,
       IFF(UNIFORM(0, 1, HASH($SEED, PERSON_ID, 'sex')) = 0, 'Female', 'Male')    AS SEX,
       ADDRESS, POSTCODE, PHONE, EMAIL,
       LEAST(6, FLOOR((AGE - 18) / 18) + UNIFORM(0, 2, HASH($SEED, PERSON_ID, 'ltc')))::INTEGER AS CONDITION_COUNT,
       CASE WHEN AGE >= 75 AND UNIFORM(0, 99, HASH($SEED, PERSON_ID, 'team')) < 65 THEN 'Elderly care'
            ELSE ARRAY_CONSTRUCT('General medicine', 'Respiratory', 'Cardiology', 'Surgery', 'Diabetes and renal')
                 [UNIFORM(0, 4, HASH($SEED, PERSON_ID, 'team2'))]::VARCHAR END  AS CARE_TEAM,
       ARRAY_CONSTRUCT('Brookside Surgery', 'Canal Street Practice', 'Elmtree Medical Centre', 'Foxhill Health Centre',
                       'Greenacre Surgery', 'Harbour View Practice', 'Ivybridge Lane Surgery', 'Meadowbank Medical Group')
           [UNIFORM(0, 7, HASH($SEED, PERSON_ID, 'gp'))]::VARCHAR                AS GP_PRACTICE,
       UNIFORM(1, 10, HASH($SEED, PERSON_ID, 'imd'))                              AS DEPRIVATION_DECILE
  FROM p;

-- each patient's long-term conditions (CONDITION_COUNT of them, picked by hash rank)
CREATE OR REPLACE TABLE HC_PATIENT_CONDITIONS AS
WITH c AS (
    SELECT column1 AS CONDITION FROM VALUES ('Hypertension'), ('Type 2 diabetes'), ('COPD'), ('Heart failure'),
        ('Chronic kidney disease'), ('Atrial fibrillation'), ('Dementia'), ('Asthma')
), r AS (
    SELECT p.PATIENT_ID, p.CONDITION_COUNT, c.CONDITION,
           ROW_NUMBER() OVER (PARTITION BY p.PATIENT_ID ORDER BY HASH($SEED, p.PATIENT_ID, c.CONDITION)) AS RN
      FROM HC_PATIENTS p CROSS JOIN c
)
SELECT PATIENT_ID, CONDITION FROM r WHERE RN <= CONDITION_COUNT;

-- 50 wards: every specialty at every site
CREATE OR REPLACE TABLE HC_WARDS_BASE AS
SELECT 'W' || LPAD((h.N - 1) * 10 + s.SPEC_NO + 1, 3, '0') AS WARD_ID, h.HOSPITAL_ID, s.SPEC_NO, s.SPECIALTY,
       s.WARD_NAME || ' Ward' AS WARD_NAME
  FROM (SELECT HOSPITAL_ID, ROW_NUMBER() OVER (ORDER BY HOSPITAL_ID) AS N FROM HC_HOSPITALS) h
 CROSS JOIN HC_SPECIALTIES s;

-- 120,000 admissions, 1 January 2025 to 30 November 2026. Older patients are admitted more often
-- (the older of two candidate patients, most of the time). Planted signal for HC-DS1: patients
-- aged 75+ with 3+ long-term conditions who are discharged at a weekend readmit within 30 days
-- far more often (about 40%) than everyone else (about 8%). Winter emergency stays run a day longer.
CREATE OR REPLACE TABLE HC_ADMISSIONS AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 120000))),
pick AS (
    SELECT g.N,
           IFF(b.AGE > a.AGE AND UNIFORM(0, 99, HASH($SEED, g.N, 'older')) < 60, b.PATIENT_ID, a.PATIENT_ID) AS PATIENT_ID,
           IFF(b.AGE > a.AGE AND UNIFORM(0, 99, HASH($SEED, g.N, 'older')) < 60, b.AGE, a.AGE)               AS AGE,
           IFF(b.AGE > a.AGE AND UNIFORM(0, 99, HASH($SEED, g.N, 'older')) < 60, b.CONDITION_COUNT, a.CONDITION_COUNT) AS CONDITION_COUNT
      FROM g
      JOIN HC_PATIENTS a ON a.PATIENT_ID = 'HCP' || LPAD(1 + MOD(ABS(HASH($SEED, g.N, 'pa')), 30000), 7, '0')
      JOIN HC_PATIENTS b ON b.PATIENT_ID = 'HCP' || LPAD(1 + MOD(ABS(HASH($SEED, g.N, 'pb')), 30000), 7, '0')
),
adm AS (
    SELECT N, PATIENT_ID, AGE, CONDITION_COUNT,
           IFF(UNIFORM(0, 99, HASH($SEED, N, 'method')) < 68, 'Emergency', 'Elective') AS ADMISSION_METHOD,
           DATEADD(minute, UNIFORM(0, 1439, HASH($SEED, N, 'min')),
                   DATEADD(day, UNIFORM(0, 698, HASH($SEED, N, 'day')), '2025-01-01'::DATE)::TIMESTAMP_NTZ) AS ADMITTED_AT
      FROM pick
),
spec AS (
    SELECT adm.*,
           CASE WHEN ADMISSION_METHOD = 'Elective'
                    THEN ARRAY_CONSTRUCT(4, 5, 8, 3, 5, 4)[UNIFORM(0, 5, HASH($SEED, N, 'spec'))]::INTEGER
                WHEN AGE >= 75 AND UNIFORM(0, 99, HASH($SEED, N, 'elderly')) < 55 THEN 1
                ELSE ARRAY_CONSTRUCT(0, 2, 3, 6, 7, 8, 9, 0, 7, 2, 5, 4)[UNIFORM(0, 11, HASH($SEED, N, 'spec'))]::INTEGER END AS SPEC_NO,
           UNIFORM(1, 5, HASH($SEED, N, 'site')) AS SITE_NO,
           -- length of stay: elective 0-4 days; emergency 1-9, plus up to 6 for 75+, plus 1 in winter
           IFF(ADMISSION_METHOD = 'Elective', UNIFORM(0, 4, HASH($SEED, N, 'los')),
               UNIFORM(1, 9, HASH($SEED, N, 'los'))
               + IFF(AGE >= 75, UNIFORM(0, 6, HASH($SEED, N, 'los75')), 0)
               + IFF(MONTH(ADMITTED_AT) IN (12, 1, 2), 1, 0)) AS LOS
      FROM adm
),
dis AS (
    SELECT spec.*, s.SPECIALTY, s.DIAGNOSES[UNIFORM(0, 2, HASH($SEED, N, 'diag'))]::VARCHAR AS PRIMARY_DIAGNOSIS,
           'W' || LPAD((SITE_NO - 1) * 10 + SPEC_NO + 1, 3, '0') AS WARD_ID,
           'H0' || SITE_NO AS HOSPITAL_ID,
           DATEADD(minute, UNIFORM(600, 1080, HASH($SEED, N, 'dmin')), DATEADD(day, LOS, ADMITTED_AT::DATE)::TIMESTAMP_NTZ) AS DISCHARGE_TS
      FROM spec JOIN HC_SPECIALTIES s USING (SPEC_NO)
),
fin AS (
    SELECT dis.*,
           IFF(DISCHARGE_TS < '2026-12-01'::TIMESTAMP_NTZ, DISCHARGE_TS, NULL) AS DISCHARGED_AT,
           DAYOFWEEKISO(DISCHARGE_TS) >= 6 AS WEEKEND
      FROM dis
)
SELECT 'AD' || LPAD(N, 7, '0')                                     AS ADMISSION_ID,
       PATIENT_ID, HOSPITAL_ID, WARD_ID, SPECIALTY, ADMISSION_METHOD, PRIMARY_DIAGNOSIS,
       ADMITTED_AT, DISCHARGED_AT,
       IFF(DISCHARGED_AT IS NULL, NULL, LOS)                       AS LENGTH_OF_STAY_DAYS,
       IFF(DISCHARGED_AT IS NULL, NULL, DAYNAME(DISCHARGED_AT))    AS DISCHARGE_DAY,
       IFF(DISCHARGED_AT IS NULL, NULL, WEEKEND)                   AS WEEKEND_DISCHARGE,
       IFF(DISCHARGED_AT IS NULL, NULL,
           CASE WHEN AGE >= 75 AND UNIFORM(0, 99, HASH($SEED, N, 'dest')) < 30
                    THEN ARRAY_CONSTRUCT('Care home', 'Community hospital', 'Home with care package')[UNIFORM(0, 2, HASH($SEED, N, 'dest2'))]::VARCHAR
                ELSE 'Home' END)                                   AS DISCHARGE_DESTINATION,
       -- emergency readmission within 30 days of discharge (only known for discharges up to 31 October 2026)
       IFF(DISCHARGED_AT IS NULL OR DISCHARGED_AT >= '2026-11-01'::TIMESTAMP_NTZ, NULL,
           UNIFORM(0, 999, HASH($SEED, N, 'readmit')) <
               IFF(ADMISSION_METHOD = 'Elective', 0.5, 1) *
               CASE WHEN AGE >= 75 AND CONDITION_COUNT >= 3 AND WEEKEND THEN 420
                    WHEN AGE >= 75 AND CONDITION_COUNT >= 3 THEN 140
                    WHEN AGE >= 75 OR CONDITION_COUNT >= 3 THEN 95
                    ELSE 65 END)                                   AS READMITTED_WITHIN_30_DAYS
  FROM fin;

-- daily midnight bed census per ward, to 30 November 2026
CREATE OR REPLACE TABLE HC_CENSUS AS
WITH d AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) - 1 AS K FROM TABLE(GENERATOR(ROWCOUNT => 40))),
occ AS (
    SELECT a.WARD_ID, DATEADD(day, d.K, a.ADMITTED_AT::DATE) AS CENSUS_DATE
      FROM HC_ADMISSIONS a JOIN d
        ON DATEADD(day, d.K, a.ADMITTED_AT::DATE) < COALESCE(a.DISCHARGED_AT::DATE, '2026-12-01'::DATE)
     WHERE DATEADD(day, d.K, a.ADMITTED_AT::DATE) <= '2026-11-30'::DATE
)
SELECT WARD_ID, CENSUS_DATE, COUNT(*) AS OCCUPIED FROM occ GROUP BY 1, 2;

-- beds per ward, sized so spring-to-autumn demand fills about 85-90% of them. Planted signal for
-- HC-OPS1: Elderly care wards run hot everywhere, and at or over capacity at Wyndham Royal
-- Infirmary (H02); every ward runs hotter in winter, when emergency stays are a day longer
CREATE OR REPLACE TABLE HC_WARDS AS
SELECT w.WARD_ID, w.HOSPITAL_ID, w.WARD_NAME, w.SPECIALTY,
       CEIL(AVG(IFF(MONTH(c.CENSUS_DATE) BETWEEN 3 AND 10, c.OCCUPIED, NULL))
            / CASE WHEN w.SPECIALTY = 'Elderly care' AND w.HOSPITAL_ID = 'H02' THEN 1.0
                   WHEN w.SPECIALTY = 'Elderly care' THEN 0.92
                   ELSE UNIFORM(84, 90, HASH($SEED, w.WARD_ID, 'util')) / 100 END)::INTEGER AS BEDS
  FROM HC_WARDS_BASE w LEFT JOIN HC_CENSUS c ON c.WARD_ID = w.WARD_ID AND c.CENSUS_DATE >= '2025-02-01'::DATE
 GROUP BY w.WARD_ID, w.HOSPITAL_ID, w.WARD_NAME, w.SPECIALTY, w.SPEC_NO
 ORDER BY w.WARD_ID;

CREATE OR REPLACE TABLE HC_BED_OCCUPANCY AS
WITH days AS (
    -- from 1 February 2025, once the census has filled (admissions start on 1 January 2025)
    SELECT DATEADD(day, ROW_NUMBER() OVER (ORDER BY SEQ4()) - 1, '2025-02-01'::DATE) AS OCCUPANCY_DATE
      FROM TABLE(GENERATOR(ROWCOUNT => 668))
)
SELECT d.OCCUPANCY_DATE, w.WARD_ID, w.HOSPITAL_ID, w.SPECIALTY,
       COALESCE(c.OCCUPIED, 0)                                AS OCCUPIED_BEDS,
       w.BEDS                                                 AS BEDS_AVAILABLE,
       ROUND(100 * COALESCE(c.OCCUPIED, 0) / w.BEDS, 1)       AS OCCUPANCY_PCT
  FROM days d CROSS JOIN HC_WARDS w
  LEFT JOIN HC_CENSUS c ON c.WARD_ID = w.WARD_ID AND c.CENSUS_DATE = d.OCCUPANCY_DATE;

-- 150,000 outpatient appointments. Planted signal: no text reminder, and younger patients,
-- mean far more missed appointments (did not attend)
CREATE OR REPLACE TABLE HC_OUTPATIENT_APPOINTMENTS AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 150000))),
a AS (
    SELECT g.N, p.PATIENT_ID, p.AGE,
           UNIFORM(0, 99, HASH($SEED, g.N, 'sms')) < 70 AS SMS_REMINDER_SENT
      FROM g JOIN HC_PATIENTS p ON p.PATIENT_ID = 'HCP' || LPAD(1 + MOD(ABS(HASH($SEED, g.N, 'opp')), 30000), 7, '0')
)
SELECT 'OP' || LPAD(N, 7, '0')                                                 AS APPOINTMENT_ID,
       PATIENT_ID,
       'H0' || UNIFORM(1, 5, HASH($SEED, N, 'site'))                           AS HOSPITAL_ID,
       s.SPECIALTY                                                             AS CLINIC_SPECIALTY,
       DATEADD(minute, 15 * UNIFORM(32, 67, HASH($SEED, N, 'slot')),
               DATEADD(day, UNIFORM(0, 698, HASH($SEED, N, 'day')), '2025-01-01'::DATE)::TIMESTAMP_NTZ) AS APPOINTMENT_AT,
       IFF(UNIFORM(0, 99, HASH($SEED, N, 'first')) < 35, 'First', 'Follow-up') AS APPOINTMENT_TYPE,
       ARRAY_CONSTRUCT('Face to face', 'Face to face', 'Face to face', 'Telephone', 'Video')
           [UNIFORM(0, 4, HASH($SEED, N, 'contact'))]::VARCHAR                 AS CONTACT_TYPE,
       UNIFORM(3, 120, HASH($SEED, N, 'lead'))                                 AS BOOKING_LEAD_DAYS,
       SMS_REMINDER_SENT,
       UNIFORM(0, 99, HASH($SEED, N, 'dna')) <
           CASE WHEN NOT SMS_REMINDER_SENT AND AGE < 35 THEN 24
                WHEN NOT SMS_REMINDER_SENT THEN 11
                WHEN AGE < 35 THEN 8
                ELSE 5 END                                                     AS DID_NOT_ATTEND
  FROM a JOIN HC_SPECIALTIES s ON s.SPEC_NO = UNIFORM(0, 9, HASH($SEED, a.N, 'clinic'));

-- inputs only
DROP TABLE IF EXISTS HC_PEOPLE;
DROP TABLE IF EXISTS HC_CENSUS;
DROP TABLE IF EXISTS HC_WARDS_BASE;
