-- Manufacturing pack: 100 machine inspection reports (PDF) drawn at install from the latest sensor
-- readings, for AI on documents (MF-AI1 reads them with AI_EXTRACT). Reports name no people.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
USE SCHEMA AIHOL.MANUFACTURING;

CREATE STAGE IF NOT EXISTS AIHOL.MANUFACTURING.MF_INSPECTIONS
    DIRECTORY = (ENABLE = TRUE) ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE')
    COMMENT = 'Manufacturing pack: inspection report PDFs generated at install (generate/03_assets.sql)';

CREATE OR REPLACE TABLE MF_INSPECTION_SOURCE AS
WITH r AS (
    SELECT MACHINE_ID, ROUND(AVG(VIBRATION_MM_S), 2) AS VIB, ROUND(AVG(TEMPERATURE_C), 1) AS TEMP
      FROM AIHOL.MANUFACTURING.MF_SENSOR_READINGS
     WHERE READING_DATE >= '2026-11-24'
     GROUP BY MACHINE_ID
)
SELECT 'IR-' || m.MACHINE_ID AS REPORT_ID, m.MACHINE_ID,
       CASE WHEN r.VIB > 4.5 THEN 'Action required' WHEN r.VIB > 3.6 THEN 'Monitor' ELSE 'Good' END AS CONDITION_RATING,
       'Machine inspection report ' || m.MACHINE_ID AS TITLE,
       'Plant: ' || p.PLANT_NAME || ' (' || p.REGION || ')\n'
       || 'Line: ' || l.LINE_NAME || ' (' || l.LINE_ID || ')\n'
       || 'Machine: ' || m.MACHINE_ID || ', ' || m.MACHINE_TYPE || ' by ' || m.MANUFACTURER || ', installed ' || m.INSTALLED_YEAR || '\n'
       || 'Inspection date: 30/11/2026\n'
       || 'Average vibration over the last 7 days: ' || r.VIB || ' mm/s\n'
       || 'Average bearing temperature over the last 7 days: ' || r.TEMP || ' C\n'
       || 'Condition rating: ' || CASE WHEN r.VIB > 4.5 THEN 'Action required' WHEN r.VIB > 3.6 THEN 'Monitor' ELSE 'Good' END || '\n'
       || CASE WHEN r.VIB > 4.5 THEN 'Recommendation: schedule an intervention within 7 days and check spares are on site.'
               WHEN r.VIB > 3.6 THEN 'Recommendation: increase inspection frequency and review at the next planned service.'
               ELSE 'Recommendation: no action beyond the planned service schedule.' END AS BODY
  FROM AIHOL.MANUFACTURING.MF_MACHINES m
  JOIN r USING (MACHINE_ID)
  JOIN AIHOL.MANUFACTURING.MF_LINES l ON l.LINE_ID = m.LINE_ID
  JOIN AIHOL.MANUFACTURING.MF_PLANTS p ON p.PLANT_ID = l.PLANT_ID
 ORDER BY m.MACHINE_ID
 LIMIT 100;

CALL AIHOL.LAB.GEN_PDF_DOCS('AIHOL.MANUFACTURING.MF_INSPECTION_SOURCE', 'REPORT_ID', 'TITLE', 'BODY', '@AIHOL.MANUFACTURING.MF_INSPECTIONS', 100);
ALTER STAGE AIHOL.MANUFACTURING.MF_INSPECTIONS REFRESH;
-- the answer key for report extraction: which machine and rating each PDF shows
CREATE OR REPLACE TABLE MF_INSPECTION_KEY AS
SELECT MACHINE_ID, REPORT_ID || '.pdf' AS FILE_NAME, CONDITION_RATING FROM MF_INSPECTION_SOURCE;
DROP TABLE IF EXISTS MF_INSPECTION_SOURCE;
