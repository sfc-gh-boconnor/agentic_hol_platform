-- UK Public Sector pack: the executive demo's ready-made results (AIHOL_DEMO.PS), read by demo/demo.json.
-- Built by LAB.INSTALL_INDUSTRY_DEMO('ps') after the pack install, from the lab's own tables, so the
-- numbers match what attendees find in PS-DA1, PS-FO1, PS-INV1, PS-GOV1 and PS-DG1. Read-only for attendees.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;

-- Duty-gap formula used throughout: for scanned loads, the weight above the declaration times the duty rate.
-- Tobacco products: £150 per kg. Alcohol: £3 per kg. All other commodities: £0 duty rate.
-- These are illustrative rates, not HMRC rates.

-- One year at a glance: consignments, duty declared, estimated duty gap, non-compliant examinations
CREATE OR REPLACE TABLE AIHOL_DEMO.PS.DEMO_HEADLINE AS
SELECT COUNT(*)                                                                                                 AS TOTAL_CONSIGNMENTS,
       ROUND(SUM(DUTY_DECLARED_GBP), 0)                                                                        AS DUTY_DECLARED_GBP,
       ROUND(SUM(IFF(WAS_SCANNED AND SCANNED_WEIGHT_KG > DECLARED_WEIGHT_KG,
                     (SCANNED_WEIGHT_KG - DECLARED_WEIGHT_KG) * DUTY_RATE_PER_KG, 0)), 0)                      AS DUTY_GAP_GBP,
       COUNT_IF(WAS_EXAMINED AND FOUND_NON_COMPLIANT)                                                           AS NON_COMPLIANT_EXAMS
  FROM AIHOL.PUBLIC_SECTOR.PS_CONSIGNMENTS;

-- Estimated duty gap by port of entry (all commodities), highest first (PS-DA1 signal)
CREATE OR REPLACE TABLE AIHOL_DEMO.PS.DEMO_DUTY_BY_PORT AS
SELECT p.PORT_NAME,
       ROUND(SUM(IFF(c.WAS_SCANNED AND c.SCANNED_WEIGHT_KG > c.DECLARED_WEIGHT_KG,
                     (c.SCANNED_WEIGHT_KG - c.DECLARED_WEIGHT_KG) * c.DUTY_RATE_PER_KG, 0)), 0) AS DUTY_GAP_GBP
  FROM AIHOL.PUBLIC_SECTOR.PS_CONSIGNMENTS c
  JOIN AIHOL.PUBLIC_SECTOR.PS_PORTS p ON p.PORT_ID = c.PORT_ID
 GROUP BY 1
 ORDER BY 2 DESC;

-- Monthly tobacco consignments: the two hotspot ports vs all others, December 2025 to November 2026
CREATE OR REPLACE TABLE AIHOL_DEMO.PS.DEMO_TOBACCO_MONTHLY AS
SELECT TO_CHAR(DATE_TRUNC('month', ARRIVED_ON), 'YYYY-MM')                                AS MONTH,
       IFF(PORT_ID IN ('PT03', 'PT06'), 'Calderford & Fallowmouth', 'Other ports')         AS PORT_GROUP,
       COUNT(*)                                                                            AS CONSIGNMENTS
  FROM AIHOL.PUBLIC_SECTOR.PS_CONSIGNMENTS
 WHERE COMMODITY = 'Tobacco products'
 GROUP BY 1, 2
 ORDER BY 1, 2;

-- Top 10 tobacco importers by estimated duty gap: the planted AMBER importers dominate (PS-DA1, PS-FO1)
CREATE OR REPLACE TABLE AIHOL_DEMO.PS.DEMO_TOP_IMPORTERS AS
SELECT o.ORG_NAME                                                                              AS IMPORTER_NAME,
       COUNT(*)                                                                                AS CONSIGNMENTS,
       ROUND(SUM(IFF(c.WAS_SCANNED AND c.SCANNED_WEIGHT_KG > c.DECLARED_WEIGHT_KG,
                     (c.SCANNED_WEIGHT_KG - c.DECLARED_WEIGHT_KG) * c.DUTY_RATE_PER_KG, 0)), 0) AS DUTY_GAP_GBP,
       COUNT_IF(c.WAS_EXAMINED AND c.FOUND_NON_COMPLIANT)                                     AS NON_COMPLIANT_EXAMS
  FROM AIHOL.PUBLIC_SECTOR.PS_CONSIGNMENTS c
  JOIN AIHOL.PUBLIC_SECTOR.PS_ORGANISATIONS o ON o.ORG_ID = c.IMPORTER_ORG_ID
 WHERE c.COMMODITY = 'Tobacco products'
 GROUP BY 1
 ORDER BY 3 DESC
 LIMIT 10;

-- Agency case counts for entities in the KESTREL logistics network (PS-INV1):
-- joins PS_CASES to the planted answer key so the chart shows cross-agency coverage
CREATE OR REPLACE TABLE AIHOL_DEMO.PS.DEMO_NETWORK AS
SELECT c.AGENCY,
       COUNT(*) AS CASES
  FROM AIHOL.PUBLIC_SECTOR.PS_CASES c
  JOIN AIHOL.PUBLIC_SECTOR.PS_NETWORK_KEY k
    ON k.ENTITY_ID = c.SUBJECT_ID
   AND k.NETWORK = 'KESTREL'
 GROUP BY 1
 ORDER BY 2 DESC;

-- Councils with high-risk, undefended, vulnerable neighbourhoods and no community flood plan (PS-DG1 signal)
CREATE OR REPLACE TABLE AIHOL_DEMO.PS.DEMO_FLOOD_GAPS AS
SELECT LOCAL_AUTHORITY,
       COUNT_IF(RISK_BAND = 'High'
                AND NOT DEFENDED
                AND NOT HAS_COMMUNITY_FLOOD_PLAN
                AND VULNERABILITY_INDEX >= 60)                                                AS PLANNING_GAPS,
       ROUND(SUM(IFF(RISK_BAND = 'High'
                     AND NOT DEFENDED
                     AND NOT HAS_COMMUNITY_FLOOD_PLAN
                     AND VULNERABILITY_INDEX >= 60,
                     PROPERTIES_AT_RISK, 0)))                                                 AS PROPERTIES_AT_RISK_IN_GAPS
  FROM AIHOL.PUBLIC_SECTOR.PS_FLOOD_AREAS
 GROUP BY 1
 HAVING PLANNING_GAPS > 0
 ORDER BY 2 DESC;

-- Agency case register at a glance: total records, sensitive cases and open cases (PS-GOV1)
CREATE OR REPLACE TABLE AIHOL_DEMO.PS.DEMO_CASE_REGISTER AS
SELECT COUNT(*)                                        AS TOTAL_CASES,
       COUNT(DISTINCT AGENCY)                           AS AGENCIES,
       COUNT_IF(SENSITIVITY = 'OFFICIAL-SENSITIVE')    AS SENSITIVE_CASES,
       COUNT_IF(STATUS = 'Open')                        AS OPEN_CASES
  FROM AIHOL.PUBLIC_SECTOR.PS_CASES;
