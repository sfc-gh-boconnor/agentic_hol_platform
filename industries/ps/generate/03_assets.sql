-- UK Public Sector pack: 100 freight examination records as PDFs, drawn at install from examined consignments,
-- for AI on documents (PS-FO1 reads them with AI_EXTRACT). Records name the company, never a person.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
USE SCHEMA AIHOL.PUBLIC_SECTOR;

CREATE STAGE IF NOT EXISTS AIHOL.PUBLIC_SECTOR.PS_EXAMINATION_RECORDS
    DIRECTORY = (ENABLE = TRUE) ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE')
    COMMENT = 'UK Public Sector pack: synthetic freight examination records generated at install (generate/03_assets.sql)';

-- 40 examinations of the AMBER importers' loads and 60 routine ones
CREATE OR REPLACE TABLE PS_EXAM_SOURCE AS
WITH ex AS (
    SELECT c.*, k.NETWORK IS NOT NULL AS AMBER,
           ROW_NUMBER() OVER (PARTITION BY k.NETWORK IS NOT NULL ORDER BY HASH(20261210, c.CONSIGNMENT_ID)) AS RN
      FROM AIHOL.PUBLIC_SECTOR.PS_CONSIGNMENTS c
      LEFT JOIN AIHOL.PUBLIC_SECTOR.PS_NETWORK_KEY k ON k.ENTITY_ID = c.IMPORTER_ORG_ID AND k.NETWORK = 'AMBER'
     WHERE c.WAS_EXAMINED
)
SELECT ex.CONSIGNMENT_ID,
       'Freight examination record ' || ex.CONSIGNMENT_ID AS TITLE,
       'Port of entry: ' || p.PORT_NAME || '\n'
       || 'Date of arrival: ' || TO_CHAR(ex.ARRIVED_ON, 'DD/MM/YYYY') || '\n'
       || 'Importer: ' || o.ORG_NAME || ' (' || o.ORG_ID || ')\n'
       || 'Declared goods: ' || ex.COMMODITY || ', origin ' || ex.ORIGIN_REGION || '\n'
       || 'Declared weight: ' || ex.DECLARED_WEIGHT_KG || ' kg. Declared value: GBP ' || TO_CHAR(ex.DECLARED_VALUE_GBP, '9999990.00') || '\n'
       || 'Weight found at examination: ' || ex.EXAMINED_WEIGHT_KG || ' kg\n'
       || 'Outcome: ' || ex.EXAMINATION_OUTCOME || '\n'
       || IFF(ex.FOUND_NON_COMPLIANT, 'Goods detained pending a decision by the case officer.', 'Goods released to the importer.') || '\n'
       || 'Examining officer: reference BF-' || LPAD(MOD(ABS(HASH(20261210, ex.CONSIGNMENT_ID)), 9000) + 1000, 4, '0') || '\n'
       || 'Any risk score is advisory: the officer decides what action to take.\n'
       || 'Synthetic record: the port, company and consignment are invented for a Snowflake hands-on lab.' AS BODY
  FROM ex
  JOIN AIHOL.PUBLIC_SECTOR.PS_PORTS p USING (PORT_ID)
  JOIN AIHOL.PUBLIC_SECTOR.PS_ORGANISATIONS o ON o.ORG_ID = ex.IMPORTER_ORG_ID
 WHERE (ex.AMBER AND ex.RN <= 40) OR (NOT ex.AMBER AND ex.RN <= 60)
 ORDER BY ex.CONSIGNMENT_ID;

CALL AIHOL.LAB.GEN_PDF_DOCS('AIHOL.PUBLIC_SECTOR.PS_EXAM_SOURCE', 'CONSIGNMENT_ID', 'TITLE', 'BODY', '@AIHOL.PUBLIC_SECTOR.PS_EXAMINATION_RECORDS', 100);
ALTER STAGE AIHOL.PUBLIC_SECTOR.PS_EXAMINATION_RECORDS REFRESH;
-- the answer key for record extraction: which consignment each PDF shows
CREATE OR REPLACE TABLE PS_EXAMINATION_KEY AS SELECT CONSIGNMENT_ID, CONSIGNMENT_ID || '.pdf' AS FILE_NAME FROM PS_EXAM_SOURCE;
DROP TABLE IF EXISTS PS_EXAM_SOURCE;
