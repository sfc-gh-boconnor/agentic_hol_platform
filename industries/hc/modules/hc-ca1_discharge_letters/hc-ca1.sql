-- HC-CA1 answer key
-- 1. Read every discharge summary once: the follow-up plan as one label, the conditions and actions as text
CREATE OR REPLACE TABLE AIHOL.ANALYTICS.HC_DISCHARGE_INSIGHTS AS
SELECT SUMMARY_ID, ADMISSION_ID, PATIENT_ID, SPECIALTY, SUMMARY_TEXT,
       AI_CLASSIFY(SUMMARY_TEXT, ['GP review within 2 weeks', 'Outpatient clinic follow-up', 'District nurse home visit',
                                  'Pharmacist medication review', 'Falls clinic referral', 'No follow-up needed']):labels[0]::VARCHAR AS FOLLOW_UP,
       AI_EXTRACT(SUMMARY_TEXT, {'reason': 'the main reason the patient was admitted',
                                 'conditions': 'the long-term conditions mentioned, comma separated',
                                 'actions': 'what must happen after discharge, in one short sentence'}) AS FIELDS
  FROM AIHOL.HEALTHCARE.HC_DISCHARGE_SUMMARIES;

-- accuracy against the follow-up plan each summary was written with
SELECT ROUND(AVG(IFF(i.FOLLOW_UP = s.GENERATED_FOLLOW_UP, 1, 0)) * 100, 1) AS PCT_MATCH
  FROM AIHOL.ANALYTICS.HC_DISCHARGE_INSIGHTS i JOIN AIHOL.HEALTHCARE.HC_DISCHARGE_SUMMARIES s USING (SUMMARY_ID);
SELECT s.GENERATED_FOLLOW_UP, COUNT(*) AS SUMMARIES, ROUND(AVG(IFF(i.FOLLOW_UP = s.GENERATED_FOLLOW_UP, 1, 0)) * 100, 1) AS PCT_MATCH
  FROM AIHOL.ANALYTICS.HC_DISCHARGE_INSIGHTS i JOIN AIHOL.HEALTHCARE.HC_DISCHARGE_SUMMARIES s USING (SUMMARY_ID)
 GROUP BY 1 ORDER BY 3;

-- 2. The community follow-up worklist: who needs a visit or a review, by specialty
SELECT FOLLOW_UP, SPECIALTY, COUNT(*) AS PATIENTS,
       AI_AGG(FIELDS:response:actions::VARCHAR, 'In one sentence, what do these patients need from community teams after discharge?') AS WHAT_THEY_NEED
  FROM AIHOL.ANALYTICS.HC_DISCHARGE_INSIGHTS
 WHERE FOLLOW_UP IN ('District nurse home visit', 'Falls clinic referral', 'Pharmacist medication review')
 GROUP BY 1, 2 ORDER BY PATIENTS DESC LIMIT 10;

-- 3. Read the GP referral letters (PDF) and triage by urgency
CREATE OR REPLACE TABLE AIHOL.ANALYTICS.HC_REFERRAL_FIELDS AS
SELECT RELATIVE_PATH AS FILE_NAME,
       AI_EXTRACT(TO_FILE('@AIHOL.HEALTHCARE.HC_REFERRALS', RELATIVE_PATH),
                  {'hospital_number': 'the patient hospital number', 'specialty': 'the specialty the patient is referred to',
                   'urgency': 'the urgency: Routine, Urgent or Two-week wait'}) AS FIELDS
  FROM DIRECTORY(@AIHOL.HEALTHCARE.HC_REFERRALS);

SELECT COUNT(*) AS LETTERS,
       COUNT_IF(f.FIELDS:response:urgency::VARCHAR = k.URGENCY) AS URGENCY_MATCHES,
       COUNT_IF(f.FIELDS:response:hospital_number::VARCHAR = k.HOSPITAL_NUMBER) AS HOSPITAL_NUMBER_MATCHES
  FROM AIHOL.ANALYTICS.HC_REFERRAL_FIELDS f JOIN AIHOL.HEALTHCARE.HC_REFERRAL_KEY k USING (FILE_NAME);
