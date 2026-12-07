-- Healthcare pack: 400 discharge summaries written by AI at install, each from facts in the tables
-- (reason for admission, long-term conditions, length of stay, destination, the follow-up plan), so
-- the text matches the data. The model is told not to write names, dates of birth, addresses or
-- NHS numbers: the summaries carry only the synthetic hospital number, outside the text.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
USE SCHEMA AIHOL.HEALTHCARE;
SET SEED = 20261207;

CREATE OR REPLACE TABLE HC_SUMMARY_FACTS AS
WITH s AS (
    SELECT a.*, ROW_NUMBER() OVER (ORDER BY HASH($SEED, a.ADMISSION_ID, 'sample')) AS N
      FROM AIHOL.HEALTHCARE.HC_ADMISSIONS a
     WHERE a.DISCHARGED_AT IS NOT NULL AND a.ADMISSION_METHOD = 'Emergency'
     QUALIFY N <= 400
), c AS (
    SELECT PATIENT_ID, LISTAGG(CONDITION, ', ') WITHIN GROUP (ORDER BY CONDITION) AS CONDITIONS
      FROM AIHOL.HEALTHCARE.HC_PATIENT_CONDITIONS GROUP BY PATIENT_ID
)
SELECT 'DS' || LPAD(s.N, 5, '0')                                   AS SUMMARY_ID,
       s.ADMISSION_ID, s.PATIENT_ID, p.AGE, p.SEX, s.SPECIALTY, s.PRIMARY_DIAGNOSIS,
       COALESCE(c.CONDITIONS, 'none')                               AS CONDITIONS,
       s.LENGTH_OF_STAY_DAYS, s.DISCHARGE_DESTINATION,
       ARRAY_CONSTRUCT('GP review within 2 weeks', 'Outpatient clinic follow-up', 'District nurse home visit',
                       'Pharmacist medication review', 'Falls clinic referral', 'No follow-up needed')
           [IFF(p.AGE >= 75 AND UNIFORM(0, 99, HASH($SEED, s.ADMISSION_ID, 'falls')) < 30, 4,
                UNIFORM(0, 5, HASH($SEED, s.ADMISSION_ID, 'fu')))]::VARCHAR AS FOLLOW_UP,
       s.DISCHARGED_AT::DATE                                        AS DISCHARGED_ON
  FROM s
  JOIN AIHOL.HEALTHCARE.HC_PATIENTS p USING (PATIENT_ID)
  LEFT JOIN c USING (PATIENT_ID);

CALL AIHOL.LAB.GEN_AI_TEXT(
    'AIHOL.HEALTHCARE.HC_SUMMARY_FACTS', 'SUMMARY_ID',
    '''Write a short hospital discharge summary in UK English, 90 to 150 words, plain text with no markdown, for a fictional patient in a training dataset. Facts: a '' || AGE || ''-year-old '' || LOWER(SEX)
     || '' admitted as an emergency under '' || SPECIALTY || '' with '' || PRIMARY_DIAGNOSIS
     || ''. Long-term conditions: '' || CONDITIONS || ''. Length of stay: '' || LENGTH_OF_STAY_DAYS
     || '' days. Discharged to: '' || DISCHARGE_DESTINATION || ''. Follow-up plan: '' || FOLLOW_UP
     || ''. Cover the reason for admission, treatment in broad terms, condition on discharge and the follow-up plan, and vary the wording. Refer to the person only as the patient. Do not include any name, date of birth, address, phone number, NHS number or calendar date. Reply with the summary text only.''',
    'AIHOL.HEALTHCARE.HC_SUMMARY_TEXT', 'claude-sonnet-4-5');

CREATE OR REPLACE TABLE HC_DISCHARGE_SUMMARIES AS
SELECT f.SUMMARY_ID, f.ADMISSION_ID, f.PATIENT_ID, f.DISCHARGED_ON, f.SPECIALTY,
       f.PRIMARY_DIAGNOSIS AS GENERATED_DIAGNOSIS, f.FOLLOW_UP AS GENERATED_FOLLOW_UP,
       t.TEXT AS SUMMARY_TEXT
  FROM HC_SUMMARY_FACTS f JOIN HC_SUMMARY_TEXT t USING (SUMMARY_ID);
COMMENT ON COLUMN HC_DISCHARGE_SUMMARIES.GENERATED_FOLLOW_UP IS 'The follow-up plan the summary was written with: the answer key for HC-CA1 (attendees find it with AI SQL)';
COMMENT ON COLUMN HC_DISCHARGE_SUMMARIES.GENERATED_DIAGNOSIS IS 'The reason for admission the summary was written with (answer key)';
DROP TABLE IF EXISTS HC_SUMMARY_FACTS;
DROP TABLE IF EXISTS HC_SUMMARY_TEXT;
