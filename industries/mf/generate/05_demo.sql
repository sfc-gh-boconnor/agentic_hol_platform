-- Manufacturing pack: executive demo ready-made results (AIHOL_DEMO.MF), read by demo/demo.json.
-- Built by LAB.INSTALL_INDUSTRY_DEMO('mf') after the pack install, from the lab's own tables, so the
-- numbers match what attendees find in MF-RE1, MF-SC1, MF-DA1 and the data tour. Read-only for attendees.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;

-- ── Stop 1: headline KPIs ──────────────────────────────────────────────────────────────────────────
-- Failures, downtime, lost output and overall supplier late rate in one row.
CREATE OR REPLACE TABLE AIHOL_DEMO.MF.DEMO_HEADLINE AS
WITH maint AS (
    SELECT COUNT(f.FAILURE_ID)                                     AS FAILURES_6M,
           SUM(f.DOWNTIME_HOURS)                                   AS DOWNTIME_HOURS,
           ROUND(SUM(f.DOWNTIME_HOURS * l.HOURLY_REVENUE_GBP), 0) AS LOST_REVENUE_GBP
      FROM AIHOL.MANUFACTURING.MF_FAILURES f
      JOIN AIHOL.MANUFACTURING.MF_MACHINES m  ON m.MACHINE_ID = f.MACHINE_ID
      JOIN AIHOL.MANUFACTURING.MF_LINES   l  ON l.LINE_ID    = m.LINE_ID
),
supply AS (
    SELECT ROUND(COUNT_IF(DELIVERED_ON > PROMISED_ON) /
                 NULLIF(COUNT_IF(DELIVERED_ON IS NOT NULL), 0), 3) AS PART_LATE_RATE
      FROM AIHOL.MANUFACTURING.MF_PURCHASE_ORDERS
)
SELECT maint.FAILURES_6M, maint.DOWNTIME_HOURS, maint.LOST_REVENUE_GBP, supply.PART_LATE_RATE
  FROM maint CROSS JOIN supply;

-- ── Stop 2: failure rate by machine vintage (RE1 signal: old machines break 3× more) ─────────────
CREATE OR REPLACE TABLE AIHOL_DEMO.MF.DEMO_MACHINE_AGE AS
SELECT IFF(m.INSTALLED_YEAR <= 2014, 'Legacy (2014 or earlier)', 'Modern (2015 or later)') AS VINTAGE,
       COUNT(*)                                                         AS MACHINES,
       COUNT(f.MACHINE_ID)                                             AS FAILURES,
       ROUND(COUNT(f.MACHINE_ID) / COUNT(*), 3)                       AS FAILURE_RATE
  FROM AIHOL.MANUFACTURING.MF_MACHINES m
  LEFT JOIN AIHOL.MANUFACTURING.MF_FAILURES f ON f.MACHINE_ID = m.MACHINE_ID
 GROUP BY 1
 ORDER BY FAILURE_RATE DESC;

-- ── Stop 3: monthly average vibration – pre-failure vs normal (RE1 drift signal) ─────────────────
-- A reading is "pre-failure" when the same machine fails within 14 days after the reading date.
CREATE OR REPLACE TABLE AIHOL_DEMO.MF.DEMO_SENSOR_DRIFT AS
WITH fails AS (
    SELECT MACHINE_ID, CAST(FAILED_AT AS DATE) AS FAIL_DATE
      FROM AIHOL.MANUFACTURING.MF_FAILURES
),
tagged AS (
    SELECT sr.MACHINE_ID, sr.READING_DATE, sr.VIBRATION_MM_S,
           MAX(IFF(DATEDIFF('day', sr.READING_DATE, f.FAIL_DATE) BETWEEN 0 AND 14, 1, 0)) AS IS_PRE
      FROM AIHOL.MANUFACTURING.MF_SENSOR_READINGS sr
      LEFT JOIN fails f ON f.MACHINE_ID = sr.MACHINE_ID
     GROUP BY 1, 2, 3
)
SELECT TO_CHAR(DATE_TRUNC('month', READING_DATE), 'YYYY-MM')     AS MONTH,
       IFF(IS_PRE = 1, 'Pre-failure', 'Normal')                  AS READING_TYPE,
       ROUND(AVG(VIBRATION_MM_S), 2)                             AS AVG_VIBRATION
  FROM tagged
 GROUP BY 1, 2
 ORDER BY 1, 2;

-- ── Stop 4: breakdown count by failure mode (DA1 signal: what keeps breaking) ────────────────────
CREATE OR REPLACE TABLE AIHOL_DEMO.MF.DEMO_FAULT_MIX AS
SELECT FAILURE_MODE,
       COUNT(*)                      AS FAILURES,
       SUM(DOWNTIME_HOURS)           AS TOTAL_DOWNTIME_HOURS,
       ROUND(AVG(REPAIR_COST_GBP), 0) AS AVG_REPAIR_COST_GBP
  FROM AIHOL.MANUFACTURING.MF_FAILURES
 GROUP BY 1
 ORDER BY FAILURES DESC;

-- ── Stop 5: late-delivery rate by ship mode (SC1 signal: sea freight 4× worse) ───────────────────
CREATE OR REPLACE TABLE AIHOL_DEMO.MF.DEMO_LATE_BY_SHIP AS
SELECT s.SHIP_MODE,
       COUNT_IF(po.DELIVERED_ON IS NOT NULL)                                    AS DELIVERED_ORDERS,
       COUNT_IF(po.DELIVERED_ON > po.PROMISED_ON)                              AS LATE_ORDERS,
       ROUND(COUNT_IF(po.DELIVERED_ON > po.PROMISED_ON) /
             NULLIF(COUNT_IF(po.DELIVERED_ON IS NOT NULL), 0), 3)              AS LATE_RATE
  FROM AIHOL.MANUFACTURING.MF_PURCHASE_ORDERS po
  JOIN AIHOL.MANUFACTURING.MF_PARTS    p ON p.PART_ID     = po.PART_ID
  JOIN AIHOL.MANUFACTURING.MF_SUPPLIERS s ON s.SUPPLIER_ID = po.SUPPLIER_ID
 GROUP BY 1
 ORDER BY LATE_RATE DESC;

-- ── Stop 6: monthly late rate – three collapsed suppliers vs the rest (SC1 signal) ───────────────
CREATE OR REPLACE TABLE AIHOL_DEMO.MF.DEMO_SUPPLIER_COLLAPSE AS
SELECT TO_CHAR(DATE_TRUNC('month', ORDERED_ON), 'YYYY-MM')                       AS ORDER_MONTH,
       IFF(SUPPLIER_ID IN ('SU008', 'SU020', 'SU034'), 'At-risk suppliers', 'Others') AS SUPPLIER_GROUP,
       ROUND(COUNT_IF(DELIVERED_ON > PROMISED_ON) /
             NULLIF(COUNT_IF(DELIVERED_ON IS NOT NULL), 0), 3)                  AS LATE_RATE,
       COUNT_IF(DELIVERED_ON IS NOT NULL)                                       AS DELIVERED_ORDERS
  FROM AIHOL.MANUFACTURING.MF_PURCHASE_ORDERS
 GROUP BY 1, 2
HAVING DELIVERED_ORDERS >= 10
 ORDER BY 1, 2;

-- ── Stop 7: lost output and repair cost by plant (C0 + RE1 combined view) ────────────────────────
CREATE OR REPLACE TABLE AIHOL_DEMO.MF.DEMO_LOST_BY_PLANT AS
SELECT pl.PLANT_NAME,
       pl.REGION,
       pl.PRODUCT_FAMILY,
       COUNT(f.FAILURE_ID)                                      AS FAILURES,
       SUM(f.DOWNTIME_HOURS)                                    AS DOWNTIME_HOURS,
       ROUND(SUM(f.DOWNTIME_HOURS * l.HOURLY_REVENUE_GBP), 0)  AS LOST_REVENUE_GBP,
       ROUND(SUM(f.REPAIR_COST_GBP), 0)                        AS REPAIR_COST_GBP
  FROM AIHOL.MANUFACTURING.MF_FAILURES f
  JOIN AIHOL.MANUFACTURING.MF_MACHINES m  ON m.MACHINE_ID = f.MACHINE_ID
  JOIN AIHOL.MANUFACTURING.MF_LINES   l  ON l.LINE_ID    = m.LINE_ID
  JOIN AIHOL.MANUFACTURING.MF_PLANTS  pl ON pl.PLANT_ID   = l.PLANT_ID
 GROUP BY 1, 2, 3
 ORDER BY LOST_REVENUE_GBP DESC;
