-- MF-DA1 answer key
CREATE OR REPLACE TABLE AIHOL.ANALYTICS.MF_NOTE_INSIGHTS AS
SELECT NOTE_ID, MACHINE_ID, WO_TYPE, NOTE_DATE, NOTE_TEXT,
       AI_CLASSIFY(NOTE_TEXT, ['bearing wear', 'overheating', 'hydraulic leak', 'belt misalignment',
                               'electrical fault', 'lubrication failure', 'no fault found']):labels[0]::VARCHAR AS ISSUE,
       AI_FILTER(PROMPT('Does this maintenance note report a fault or an early warning sign of one? {0}', NOTE_TEXT)) AS EARLY_WARNING
  FROM AIHOL.MANUFACTURING.MF_TECHNICIAN_NOTES;

-- accuracy against the fault each note was written about
SELECT ROUND(AVG(IFF(i.ISSUE = n.GENERATED_ISSUE, 1, 0)) * 100, 1) AS PCT_MATCH
  FROM AIHOL.ANALYTICS.MF_NOTE_INSIGHTS i JOIN AIHOL.MANUFACTURING.MF_TECHNICIAN_NOTES n USING (NOTE_ID);
SELECT n.GENERATED_ISSUE, COUNT(*) AS NOTES, ROUND(AVG(IFF(i.ISSUE = n.GENERATED_ISSUE, 1, 0)) * 100, 1) AS PCT_MATCH
  FROM AIHOL.ANALYTICS.MF_NOTE_INSIGHTS i JOIN AIHOL.MANUFACTURING.MF_TECHNICIAN_NOTES n USING (NOTE_ID)
 GROUP BY 1 ORDER BY 2 DESC;

-- early warnings caught in planned services: problems found before they became breakdowns
SELECT ISSUE, COUNT(*) AS PLANNED_SERVICE_WARNINGS
  FROM AIHOL.ANALYTICS.MF_NOTE_INSIGHTS
 WHERE WO_TYPE = 'Planned service' AND EARLY_WARNING AND ISSUE <> 'no fault found'
 GROUP BY 1 ORDER BY 2 DESC;

-- what goes wrong by machine type, in the technicians' own words
SELECT m.MACHINE_TYPE, COUNT(*) AS BREAKDOWNS, MODE(i.ISSUE) AS MAIN_ISSUE,
       AI_AGG(i.NOTE_TEXT, 'In one sentence, what goes wrong with these machines and what do technicians do about it?') AS SUMMARY
  FROM AIHOL.ANALYTICS.MF_NOTE_INSIGHTS i JOIN AIHOL.MANUFACTURING.MF_MACHINES m USING (MACHINE_ID)
 WHERE i.WO_TYPE = 'Corrective'
 GROUP BY 1 ORDER BY 2 DESC;
