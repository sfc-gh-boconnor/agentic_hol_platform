-- Manufacturing pack: 400 maintenance technician notes written by AI at install, each from facts
-- in the tables (machine, work order type, the fault found, part fitted), so the text matches the data.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
USE SCHEMA AIHOL.MANUFACTURING;
SET SEED = 20261207;

-- every corrective work order, then planned services, to 400 notes
CREATE OR REPLACE TABLE MF_NOTE_FACTS AS
WITH w AS (
    SELECT w.*, ROW_NUMBER() OVER (ORDER BY IFF(w.WO_TYPE = 'Corrective', 0, 1), HASH($SEED, w.WORK_ORDER_ID, 'pick')) AS RN
      FROM AIHOL.MANUFACTURING.MF_WORK_ORDERS w
)
SELECT 'TN' || LPAD(w.RN, 4, '0') AS NOTE_ID,
       w.WORK_ORDER_ID, w.MACHINE_ID, w.WO_TYPE, w.TECHNICIAN_ID, w.OPENED_AT::DATE AS NOTE_DATE,
       t.FIRST_NAME, m.MACHINE_TYPE, p.PART_NAME,
       -- planned services mostly find nothing; some find the early signs of a fault
       COALESCE(f.FAILURE_MODE,
                ARRAY_CONSTRUCT('no fault found', 'no fault found', 'no fault found', 'no fault found',
                                'bearing wear', 'overheating', 'hydraulic leak', 'belt misalignment', 'electrical fault', 'lubrication failure')
                    [UNIFORM(0, 9, HASH($SEED, w.WORK_ORDER_ID, 'finding'))]::VARCHAR) AS ISSUE,
       f.DOWNTIME_HOURS
  FROM w
  JOIN AIHOL.MANUFACTURING.MF_TECHNICIANS t ON t.TECHNICIAN_ID = w.TECHNICIAN_ID
  JOIN AIHOL.MANUFACTURING.MF_MACHINES m ON m.MACHINE_ID = w.MACHINE_ID
  JOIN AIHOL.MANUFACTURING.MF_PARTS p ON p.PART_ID = w.PART_USED_ID
  LEFT JOIN AIHOL.MANUFACTURING.MF_FAILURES f ON f.FAILURE_ID = w.FAILURE_ID
 WHERE w.RN <= 400;

CALL AIHOL.LAB.GEN_AI_TEXT(
    'AIHOL.MANUFACTURING.MF_NOTE_FACTS', 'NOTE_ID',
    '''Write one maintenance technician''''s shift note, 2 to 4 sentences, in UK English, as written by '' || FIRST_NAME
     || '' after a '' || LOWER(WO_TYPE) || '' work order on '' || MACHINE_ID || '' (a '' || MACHINE_TYPE || '').''
     || IFF(WO_TYPE = ''Corrective'', '' The machine had broken down and was off for '' || DOWNTIME_HOURS || '' hours. The cause was '' || ISSUE || ''.'',
            IFF(ISSUE = ''no fault found'', '' It was a routine service and nothing was wrong.'', '' It was a routine service, but they found early signs of '' || ISSUE || ''.''))
     || IFF(ISSUE = ''no fault found'', '''', '' They fitted or ordered a '' || PART_NAME || ''.'')
     || '' Describe the symptoms in plain shop-floor language (noise, heat, smell, readings) without always naming the cause directly, vary the wording,
     and do not include any surname, phone number or email. Reply with the note text only.''',
    'AIHOL.MANUFACTURING.MF_NOTE_TEXT', 'claude-sonnet-4-5');

CREATE OR REPLACE TABLE MF_TECHNICIAN_NOTES AS
SELECT f.NOTE_ID, f.WORK_ORDER_ID, f.MACHINE_ID, f.TECHNICIAN_ID, f.WO_TYPE, f.NOTE_DATE,
       f.ISSUE AS GENERATED_ISSUE, t.TEXT AS NOTE_TEXT
  FROM MF_NOTE_FACTS f JOIN MF_NOTE_TEXT t USING (NOTE_ID);
COMMENT ON COLUMN MF_TECHNICIAN_NOTES.GENERATED_ISSUE IS 'The fault the note was written about: the answer key for MF-DA1 (attendees find it with AI SQL)';
DROP TABLE IF EXISTS MF_NOTE_FACTS;
DROP TABLE IF EXISTS MF_NOTE_TEXT;
