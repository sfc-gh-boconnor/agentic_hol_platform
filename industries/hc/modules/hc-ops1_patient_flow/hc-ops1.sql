-- HC-OPS1 answer key
CREATE OR REPLACE SEMANTIC VIEW AIHOL.ANALYTICS.HC_PATIENT_FLOW_SV
  TABLES (
    admissions AS AIHOL.HEALTHCARE.HC_ADMISSIONS PRIMARY KEY (ADMISSION_ID) WITH SYNONYMS = ('spells', 'inpatient stays') COMMENT = 'One row per admission, with discharge and 30-day readmission',
    occupancy AS AIHOL.HEALTHCARE.HC_BED_OCCUPANCY PRIMARY KEY (OCCUPANCY_DATE, WARD_ID) WITH SYNONYMS = ('bed census', 'beds') COMMENT = 'Midnight bed census, one row per ward per day',
    wards AS AIHOL.HEALTHCARE.HC_WARDS PRIMARY KEY (WARD_ID) COMMENT = 'One row per ward',
    hospitals AS AIHOL.HEALTHCARE.HC_HOSPITALS PRIMARY KEY (HOSPITAL_ID) WITH SYNONYMS = ('sites') COMMENT = 'One row per hospital',
    patients AS AIHOL.HEALTHCARE.HC_PATIENTS PRIMARY KEY (PATIENT_ID) COMMENT = 'One row per synthetic patient'
  )
  RELATIONSHIPS (
    admission_ward AS admissions (WARD_ID) REFERENCES wards,
    admission_patient AS admissions (PATIENT_ID) REFERENCES patients,
    occupancy_ward AS occupancy (WARD_ID) REFERENCES wards,
    ward_hospital AS wards (HOSPITAL_ID) REFERENCES hospitals
  )
  FACTS (
    admissions.length_of_stay AS LENGTH_OF_STAY_DAYS,
    occupancy.occupied_beds AS OCCUPIED_BEDS,
    occupancy.beds_available AS BEDS_AVAILABLE
  )
  DIMENSIONS (
    hospitals.hospital_name AS HOSPITAL_NAME,
    wards.ward_name AS WARD_NAME,
    wards.specialty AS SPECIALTY WITH SYNONYMS = ('department'),
    admissions.admission_method AS ADMISSION_METHOD,
    admissions.discharge_day AS DISCHARGE_DAY,
    admissions.admission_month AS DATE_TRUNC('month', ADMITTED_AT),
    occupancy.occupancy_date AS OCCUPANCY_DATE,
    occupancy.occupancy_month AS DATE_TRUNC('month', OCCUPANCY_DATE),
    patients.care_team AS CARE_TEAM,
    patients.age_band AS CASE WHEN AGE >= 75 THEN '75+' WHEN AGE >= 50 THEN '50-74' ELSE '18-49' END
  )
  METRICS (
    admissions.admissions AS COUNT(ADMISSION_ID),
    admissions.average_length_of_stay AS AVG(LENGTH_OF_STAY_DAYS) WITH SYNONYMS = ('ALOS', 'average stay'),
    admissions.readmission_rate AS 100 * COUNT_IF(READMITTED_WITHIN_30_DAYS) / NULLIF(COUNT(READMITTED_WITHIN_30_DAYS), 0) WITH SYNONYMS = ('30-day readmission rate'),
    occupancy.bed_occupancy_pct AS 100 * SUM(OCCUPIED_BEDS) / NULLIF(SUM(BEDS_AVAILABLE), 0) WITH SYNONYMS = ('occupancy', 'bed occupancy'),
    occupancy.occupied_bed_days AS SUM(OCCUPIED_BEDS),
    occupancy.days_over_capacity AS COUNT_IF(OCCUPIED_BEDS > BEDS_AVAILABLE) WITH SYNONYMS = ('ward days over capacity')
  )
  COMMENT = 'Patient flow: one definition of admissions, length of stay, readmission and bed occupancy (HC-OPS1)';

-- the fullest wards last winter
SELECT * FROM SEMANTIC_VIEW(AIHOL.ANALYTICS.HC_PATIENT_FLOW_SV
    DIMENSIONS hospitals.hospital_name, wards.specialty
    METRICS occupancy.bed_occupancy_pct, occupancy.days_over_capacity
    WHERE occupancy.occupancy_date BETWEEN '2025-12-01' AND '2026-02-28')
 ORDER BY BED_OCCUPANCY_PCT DESC LIMIT 5;

-- the semantic view agrees with the raw census
SELECT (SELECT ROUND(BED_OCCUPANCY_PCT, 1) FROM SEMANTIC_VIEW(AIHOL.ANALYTICS.HC_PATIENT_FLOW_SV
            METRICS occupancy.bed_occupancy_pct WHERE occupancy.occupancy_date BETWEEN '2025-12-01' AND '2026-02-28')) AS SEMANTIC_VIEW_PCT,
       (SELECT ROUND(100 * SUM(OCCUPIED_BEDS) / SUM(BEDS_AVAILABLE), 1) FROM AIHOL.HEALTHCARE.HC_BED_OCCUPANCY
         WHERE OCCUPANCY_DATE BETWEEN '2025-12-01' AND '2026-02-28') AS RAW_PCT;

-- missed outpatient appointments: text reminders and age
SELECT SMS_REMINDER_SENT, IFF(p.AGE < 35, 'Under 35', '35 and over') AS AGE_GROUP, COUNT(*) AS APPOINTMENTS,
       ROUND(100 * AVG(IFF(DID_NOT_ATTEND, 1, 0)), 1) AS DNA_RATE_PCT
  FROM AIHOL.HEALTHCARE.HC_OUTPATIENT_APPOINTMENTS o JOIN AIHOL.HEALTHCARE.HC_PATIENTS p USING (PATIENT_ID)
 GROUP BY 1, 2 ORDER BY DNA_RATE_PCT DESC;
