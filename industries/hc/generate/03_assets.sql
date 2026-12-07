-- Healthcare pack: 100 GP referral letters (PDF) drawn at install from synthetic patients, for AI on
-- documents (HC-CA1 reads them with AI_EXTRACT). Letters carry the synthetic hospital number and age
-- only: no names, dates of birth or addresses. Practices and the trust are invented.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
USE SCHEMA AIHOL.HEALTHCARE;
SET SEED = 20261207;

CREATE STAGE IF NOT EXISTS AIHOL.HEALTHCARE.HC_REFERRALS
    DIRECTORY = (ENABLE = TRUE) ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE')
    COMMENT = 'Healthcare pack: GP referral letters generated at install (generate/03_assets.sql)';

CREATE OR REPLACE TABLE HC_REFERRAL_KEY AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 100))),
r AS (
    SELECT g.N, p.PATIENT_ID, p.HOSPITAL_NUMBER, p.AGE, p.SEX, p.GP_PRACTICE, s.SPECIALTY,
           s.DIAGNOSES[UNIFORM(0, 2, HASH($SEED, g.N, 'reason'))]::VARCHAR AS REASON,
           ARRAY_CONSTRUCT('Routine', 'Routine', 'Urgent', 'Urgent', 'Two-week wait')
               [UNIFORM(0, 4, HASH($SEED, g.N, 'urgency'))]::VARCHAR AS URGENCY,
           UNIFORM(2, 26, HASH($SEED, g.N, 'weeks')) AS SYMPTOM_WEEKS
      FROM g
      JOIN AIHOL.HEALTHCARE.HC_PATIENTS p ON p.PATIENT_ID = 'HCP' || LPAD(1 + MOD(ABS(HASH($SEED, g.N, 'pt')), 30000), 7, '0')
      JOIN AIHOL.HEALTHCARE.HC_SPECIALTIES s ON s.SPEC_NO = UNIFORM(0, 9, HASH($SEED, g.N, 'spec'))
)
SELECT 'RF' || LPAD(N, 4, '0') AS REFERRAL_ID, 'RF' || LPAD(N, 4, '0') || '.pdf' AS FILE_NAME,
       PATIENT_ID, HOSPITAL_NUMBER, SPECIALTY, URGENCY, REASON,
       'GP referral to ' || SPECIALTY AS TITLE,
       'From: ' || GP_PRACTICE || ' (invented practice)\n'
       || 'To: ' || SPECIALTY || ' team, Ashgrove and Wyndham Hospitals Trust (invented)\n'
       || 'Patient hospital number: ' || HOSPITAL_NUMBER || ' (synthetic)\n'
       || 'Urgency: ' || URGENCY || '\n'
       || 'Dear Colleague,\n'
       || 'I would be grateful if you could see this ' || AGE || '-year-old ' || LOWER(SEX) || ' patient, who has had symptoms suggesting '
       || LOWER(REASON) || ' for about ' || SYMPTOM_WEEKS || ' weeks.'
       || IFF(URGENCY = 'Routine', ' Symptoms are stable and managed in primary care for now.',
              ' Symptoms are getting worse despite treatment in primary care, and I would value an early opinion.') || '\n'
       || 'Please let me know if you need any further information.\n'
       || 'Yours sincerely,\nThe duty GP' AS BODY
  FROM r;

CALL AIHOL.LAB.GEN_PDF_DOCS('AIHOL.HEALTHCARE.HC_REFERRAL_KEY', 'REFERRAL_ID', 'TITLE', 'BODY', '@AIHOL.HEALTHCARE.HC_REFERRALS', 100);
ALTER STAGE AIHOL.HEALTHCARE.HC_REFERRALS REFRESH;
-- the answer key keeps which referral each letter is; the letter text lives only in the PDFs
ALTER TABLE HC_REFERRAL_KEY DROP COLUMN TITLE, BODY;
