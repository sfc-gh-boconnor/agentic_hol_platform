-- =====================================================
-- HEALTHCARE PACK - CATCH-UP SCRIPT
-- PATIENT FLOW SEMANTIC VIEW (what HC-OPS1 builds)
-- Run by the Fast-forward button when an attendee skipped HC-OPS1 and needs HC_PATIENT_FLOW_SV (HC-AI1).
-- Safe to re-run. Keep in step with modules/hc-ops1_patient_flow/hc-ops1.sql.
-- =====================================================
USE ROLE {{ LAB_ROLE }};
USE SECONDARY ROLES NONE;   -- see exactly what an attendee sees
USE WAREHOUSE AIHOL_WH;
USE SCHEMA {{ LAB_DB }}.ANALYTICS;

CALL AIHOL.LAB.CATCHUP_STEP(1, 1, 'Building the patient flow semantic view');
CREATE OR REPLACE SEMANTIC VIEW {{ LAB_DB }}.ANALYTICS.HC_PATIENT_FLOW_SV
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
