-- Manufacturing pack: plants, lines, machines, daily sensor readings, failures, technicians,
-- suppliers, parts, purchase orders and work orders, generated in the account (no data files).
-- Deterministic: every value comes from HASH(seed, row, column), so every install is identical.
-- People are synthetic (AIHOL.LAB.GEN_PEOPLE): example.* emails, Ofcom drama phone numbers.
-- Company names are invented.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
CREATE SCHEMA IF NOT EXISTS AIHOL.MANUFACTURING COMMENT = 'Manufacturing pack (industries/mf): generated at install';
USE SCHEMA AIHOL.MANUFACTURING;

SET SEED = 20261207;

-- 6 plants across the UK (plant names are invented)
CREATE OR REPLACE TABLE MF_PLANTS AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 6)))
SELECT 'PL' || LPAD(N, 2, '0') AS PLANT_ID,
       ARRAY_CONSTRUCT('Harrowgate Works', 'Brindle Cross', 'Tavistow Park', 'Kelmere Forge', 'Ashlow Fields', 'Corran Bay')[N - 1]::VARCHAR AS PLANT_NAME,
       ARRAY_CONSTRUCT('North East', 'Midlands', 'South West', 'Yorkshire', 'North West', 'Scotland')[N - 1]::VARCHAR AS REGION,
       ARRAY_CONSTRUCT('Automotive components', 'Industrial pumps', 'Packaging machinery', 'Automotive components', 'Industrial pumps', 'Packaging machinery')[N - 1]::VARCHAR AS PRODUCT_FAMILY,
       DATEADD(year, -UNIFORM(8, 45, HASH($SEED, N, 'opened')), '2026-01-01'::DATE) AS OPENED_ON
  FROM g;

-- 24 production lines (4 per plant), each with what an hour of downtime costs
CREATE OR REPLACE TABLE MF_LINES AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 24)))
SELECT 'LN' || LPAD(N, 3, '0') AS LINE_ID,
       'PL' || LPAD(1 + FLOOR((N - 1) / 4), 2, '0') AS PLANT_ID,
       'Line ' || CHR(64 + 1 + MOD(N - 1, 4)) AS LINE_NAME,
       UNIFORM(40, 160, HASH($SEED, N, 'units')) * 10 AS UNITS_PER_SHIFT,
       UNIFORM(18, 65, HASH($SEED, N, 'rev')) * 100 AS HOURLY_REVENUE_GBP
  FROM g;

-- 300 machines. Older machines (installed 2014 or earlier) fail far more often: the RE1 signal.
CREATE OR REPLACE TABLE MF_MACHINES AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 300))),
m AS (
    SELECT N,
           ARRAY_CONSTRUCT('CNC mill', 'Hydraulic press', 'Robot welder', 'Conveyor', 'Air compressor', 'Injection moulder')[UNIFORM(0, 5, HASH($SEED, N, 'type'))]::VARCHAR AS MACHINE_TYPE,
           UNIFORM(2004, 2024, HASH($SEED, N, 'year')) AS INSTALLED_YEAR
      FROM g
)
SELECT 'MC' || LPAD(N, 4, '0') AS MACHINE_ID,
       'LN' || LPAD(1 + MOD(N - 1, 24), 3, '0') AS LINE_ID,
       MACHINE_TYPE,
       ARRAY_CONSTRUCT('Ostrava Machine', 'Vellmark', 'Tiernan Engineering', 'Kassel-Brun')[UNIFORM(0, 3, HASH($SEED, N, 'maker'))]::VARCHAR AS MANUFACTURER,
       INSTALLED_YEAR,
       ARRAY_CONSTRUCT('A', 'A', 'B', 'B', 'B', 'C')[UNIFORM(0, 5, HASH($SEED, N, 'crit'))]::VARCHAR AS CRITICALITY,
       -- each machine's normal running level: the baseline the pre-failure drift rises from
       ROUND(UNIFORM(200, 400, HASH($SEED, N, 'vib0')) / 100, 2) AS BASE_VIBRATION_MM_S,
       UNIFORM(55, 70, HASH($SEED, N, 'temp0')) AS BASE_TEMPERATURE_C,
       -- one failure in the 180 days for some machines: 45% of old machines, 15% of the rest
       UNIFORM(0, 99, HASH($SEED, N, 'fails')) < IFF(INSTALLED_YEAR <= 2014, 45, 15) AS WILL_FAIL,
       -- days 180 to 192 fall after the data ends: those machines are drifting now, not yet failed
       UNIFORM(25, 192, HASH($SEED, N, 'failday')) AS FAIL_DAY
  FROM m;

-- Failures: one per failing machine, with a mode that depends on the machine type
CREATE OR REPLACE TABLE MF_FAILURES AS
SELECT 'FL' || LPAD(ROW_NUMBER() OVER (ORDER BY m.FAIL_DAY, m.MACHINE_ID), 4, '0') AS FAILURE_ID,
       m.MACHINE_ID,
       DATEADD(hour, UNIFORM(0, 23, HASH($SEED, m.MACHINE_ID, 'failhour')),
               DATEADD(day, m.FAIL_DAY, '2026-06-04'::DATE)::TIMESTAMP_NTZ) AS FAILED_AT,
       IFF(UNIFORM(0, 99, HASH($SEED, m.MACHINE_ID, 'modepick')) < 60,
           DECODE(m.MACHINE_TYPE, 'CNC mill', 'bearing wear', 'Hydraulic press', 'hydraulic leak', 'Robot welder', 'electrical fault',
                  'Conveyor', 'belt misalignment', 'Air compressor', 'overheating', 'Injection moulder', 'overheating'),
           ARRAY_CONSTRUCT('bearing wear', 'overheating', 'hydraulic leak', 'belt misalignment', 'electrical fault', 'lubrication failure')[UNIFORM(0, 5, HASH($SEED, m.MACHINE_ID, 'mode'))]::VARCHAR) AS FAILURE_MODE,
       UNIFORM(3, 36, HASH($SEED, m.MACHINE_ID, 'down')) AS DOWNTIME_HOURS,
       UNIFORM(800, 18000, HASH($SEED, m.MACHINE_ID, 'repair')) AS REPAIR_COST_GBP
  FROM MF_MACHINES m
 WHERE m.WILL_FAIL AND m.FAIL_DAY <= 179;

-- Daily sensor readings, 4 June to 30 November 2026 (300 machines x 180 days = 54,000 rows).
-- Planted signal: in the 14 days before a failure vibration and temperature climb steadily.
CREATE OR REPLACE TABLE MF_SENSOR_READINGS AS
WITH d AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) - 1 AS D FROM TABLE(GENERATOR(ROWCOUNT => 180))),
x AS (
    SELECT m.MACHINE_ID, m.BASE_VIBRATION_MM_S, m.BASE_TEMPERATURE_C, d.D,
           IFF(m.WILL_FAIL AND m.FAIL_DAY - d.D BETWEEN 0 AND 14, 15 - (m.FAIL_DAY - d.D), 0) AS DRIFT
      FROM MF_MACHINES m CROSS JOIN d
)
SELECT MACHINE_ID,
       DATEADD(day, D, '2026-06-04'::DATE) AS READING_DATE,
       ROUND(BASE_VIBRATION_MM_S + UNIFORM(-60, 60, HASH($SEED, MACHINE_ID, D, 'vib')) / 100 + DRIFT * 0.30, 2) AS VIBRATION_MM_S,
       ROUND(BASE_TEMPERATURE_C + UNIFORM(-30, 30, HASH($SEED, MACHINE_ID, D, 'temp')) / 10 + DRIFT * 0.9, 1) AS TEMPERATURE_C,
       ROUND(UNIFORM(55, 75, HASH($SEED, MACHINE_ID, D, 'bar')) / 10, 1) AS PRESSURE_BAR,
       ROUND(UNIFORM(140, 240, HASH($SEED, MACHINE_ID, D, 'hrs')) / 10, 1) AS RUNTIME_HOURS
  FROM x;

-- 60 maintenance technicians (10 per plant), built on synthetic people
CALL AIHOL.LAB.GEN_PEOPLE('AIHOL.MANUFACTURING.MF_PEOPLE', 100, 20261207, 'en_GB');
CREATE OR REPLACE TABLE MF_TECHNICIANS AS
SELECT 'TE' || LPAD(N, 3, '0') AS TECHNICIAN_ID,
       FIRST_NAME, LAST_NAME, EMAIL, PHONE, POSTCODE, DATE_OF_BIRTH,
       'PL' || LPAD(1 + FLOOR((N - 1) / 10), 2, '0') AS PLANT_ID,
       ARRAY_CONSTRUCT('Mechanical', 'Electrical', 'Multi-skilled')[UNIFORM(0, 2, HASH($SEED, N, 'trade'))]::VARCHAR AS TRADE,
       UNIFORM(24, 42, HASH($SEED, N, 'rate')) AS HOURLY_RATE_GBP
  FROM (SELECT p.*, TO_NUMBER(SUBSTR(p.PERSON_ID, 2)) AS N FROM MF_PEOPLE p)
 WHERE N <= 60;

-- 40 suppliers (invented names). Commercial terms and contacts are the GOV1 data to protect.
CREATE OR REPLACE TABLE MF_SUPPLIERS AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) - 1 AS K FROM TABLE(GENERATOR(ROWCOUNT => 40))),
s AS (
    SELECT K,
           ARRAY_CONSTRUCT('United Kingdom', 'United Kingdom', 'Germany', 'Poland', 'Italy', 'China', 'Vietnam', 'India')[MOD(K, 8)]::VARCHAR AS COUNTRY
      FROM g
)
SELECT 'SU' || LPAD(K + 1, 3, '0') AS SUPPLIER_ID,
       ARRAY_CONSTRUCT('Ashvale', 'Brindlow', 'Corrimere', 'Dunsel', 'Elvanor', 'Farrowby', 'Gilsk', 'Hawtrey', 'Ivrel', 'Jessamor')[MOD(K, 10)]::VARCHAR
         || ' ' || ARRAY_CONSTRUCT('Precision', 'Castings', 'Components', 'Drives')[FLOOR(K / 10)]::VARCHAR || ' Ltd' AS SUPPLIER_NAME,
       COUNTRY,
       IFF(COUNTRY IN ('China', 'Vietnam', 'India'), 'Asia', IFF(COUNTRY = 'United Kingdom', 'UK', 'Europe')) AS SUPPLY_REGION,
       IFF(COUNTRY IN ('China', 'Vietnam', 'India'), 'Sea', IFF(COUNTRY = 'United Kingdom', 'Road', 'Road and ferry')) AS SHIP_MODE,
       ARRAY_CONSTRUCT('Strategic', 'Preferred', 'Preferred', 'Approved', 'Approved')[UNIFORM(0, 4, HASH($SEED, K, 'tier'))]::VARCHAR AS SUPPLIER_TIER,
       p.FIRST_NAME || ' ' || p.LAST_NAME AS CONTACT_NAME,
       p.EMAIL AS CONTACT_EMAIL,
       p.PHONE AS CONTACT_PHONE,
       ARRAY_CONSTRUCT(30, 45, 60, 90)[UNIFORM(0, 3, HASH($SEED, K, 'terms'))]::INTEGER AS PAYMENT_TERMS_DAYS,
       UNIFORM(150, 4800, HASH($SEED, K, 'contract')) * 1000 AS ANNUAL_CONTRACT_GBP,
       UNIFORM(0, 99, HASH($SEED, K, 'nda')) < 30 AS UNDER_NDA
  FROM s JOIN MF_PEOPLE p ON TO_NUMBER(SUBSTR(p.PERSON_ID, 2)) = 61 + K;

-- 600 parts, each bought from one supplier, with a quoted lead time
CREATE OR REPLACE TABLE MF_PARTS AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 600))),
c AS (SELECT N, ARRAY_CONSTRUCT('Bearings', 'Motors', 'Seals', 'Belts', 'Sensors', 'Hydraulics', 'Fasteners', 'Electronics')[MOD(N, 8)]::VARCHAR AS PART_CATEGORY FROM g)
SELECT 'PT' || LPAD(N, 4, '0') AS PART_ID,
       PART_CATEGORY || ' ' || ARRAY_CONSTRUCT('assembly', 'kit', 'unit', 'module', 'set')[UNIFORM(0, 4, HASH($SEED, N, 'form'))]::VARCHAR || ' ' || N AS PART_NAME,
       PART_CATEGORY,
       'SU' || LPAD(1 + MOD(ABS(HASH($SEED, N, 'sup')), 40), 3, '0') AS SUPPLIER_ID,
       ROUND(UNIFORM(150, 120000, HASH($SEED, N, 'cost')) / 100, 2) AS UNIT_COST_GBP,
       UNIFORM(5, 40, HASH($SEED, N, 'lead')) AS LEAD_TIME_DAYS,
       UNIFORM(0, 99, HASH($SEED, N, 'crit')) < 25 AS CRITICAL_SPARE
  FROM c;

-- 30,000 purchase orders, June 2025 to November 2026.
-- Planted signal (SC1): suppliers shipping by sea from Asia are late about 4 times as often,
-- and three suppliers (SU008, SU020, SU034) collapse from August 2026.
CREATE OR REPLACE TABLE MF_PURCHASE_ORDERS AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 30000))),
o AS (
    SELECT g.N, p.PART_ID, p.SUPPLIER_ID, p.UNIT_COST_GBP, p.LEAD_TIME_DAYS, s.SHIP_MODE,
           DATEADD(day, -UNIFORM(0, 540, HASH($SEED, g.N, 'day')), '2026-11-30'::DATE) AS ORDERED_ON
      FROM g
      JOIN MF_PARTS p ON p.PART_ID = 'PT' || LPAD(1 + MOD(ABS(HASH($SEED, g.N, 'part')), 600), 4, '0')
      JOIN MF_SUPPLIERS s ON s.SUPPLIER_ID = p.SUPPLIER_ID
),
l AS (
    SELECT o.*, DATEADD(day, LEAD_TIME_DAYS, ORDERED_ON) AS PROMISED_ON,
           UNIFORM(0, 99, HASH($SEED, N, 'late')) <
             CASE WHEN SUPPLIER_ID IN ('SU008', 'SU020', 'SU034') AND ORDERED_ON >= '2026-08-01' THEN 60
                  WHEN SHIP_MODE = 'Sea' THEN 34
                  ELSE 8 END AS IS_LATE
      FROM o
),
dl AS (
    SELECT l.*,
           IFF(IS_LATE, DATEADD(day, UNIFORM(2, 24, HASH($SEED, N, 'dayslate')), PROMISED_ON),
                        DATEADD(day, -UNIFORM(0, 3, HASH($SEED, N, 'early')), PROMISED_ON)) AS ARRIVES_ON
      FROM l
)
SELECT 'PO' || LPAD(N, 6, '0') AS PO_ID,
       PART_ID, SUPPLIER_ID, ORDERED_ON, PROMISED_ON,
       IFF(ARRIVES_ON <= '2026-11-30', ARRIVES_ON, NULL) AS DELIVERED_ON,
       IFF(ARRIVES_ON <= '2026-11-30', 'Delivered', 'Open') AS STATUS,
       UNIFORM(1, 40, HASH($SEED, N, 'qty')) AS QUANTITY,
       ROUND(UNIFORM(1, 40, HASH($SEED, N, 'qty')) * UNIT_COST_GBP, 2) AS ORDER_VALUE_GBP
  FROM dl;

-- Work orders: one corrective per failure, plus three planned services per machine
CREATE OR REPLACE TABLE MF_WORK_ORDERS AS
WITH pm AS (
    SELECT m.MACHINE_ID, k.K,
           DATEADD(hour, 7 + UNIFORM(0, 9, HASH($SEED, m.MACHINE_ID, k.K, 'pmhour')),
                   DATEADD(day, k.K * 60 + UNIFORM(0, 55, HASH($SEED, m.MACHINE_ID, k.K, 'pmday')), '2026-06-04'::DATE)::TIMESTAMP_NTZ) AS OPENED_AT
      FROM MF_MACHINES m CROSS JOIN (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) - 1 AS K FROM TABLE(GENERATOR(ROWCOUNT => 3))) k
),
w AS (
    SELECT f.MACHINE_ID, 'Corrective' AS WO_TYPE, f.FAILED_AT AS OPENED_AT, f.FAILURE_ID, f.DOWNTIME_HOURS AS HOURS, f.FAILURE_ID AS KEY_
      FROM MF_FAILURES f
    UNION ALL
    SELECT MACHINE_ID, 'Planned service', OPENED_AT, NULL, UNIFORM(1, 6, HASH($SEED, MACHINE_ID, K, 'pmhrs')), MACHINE_ID || '-' || K
      FROM pm
)
SELECT 'WO' || LPAD(ROW_NUMBER() OVER (ORDER BY w.OPENED_AT, w.MACHINE_ID), 5, '0') AS WORK_ORDER_ID,
       w.MACHINE_ID, w.WO_TYPE, w.FAILURE_ID, w.OPENED_AT,
       DATEADD(hour, w.HOURS, w.OPENED_AT) AS CLOSED_AT,
       'TE' || LPAD((TO_NUMBER(SUBSTR(l.PLANT_ID, 3)) - 1) * 10 + 1 + MOD(ABS(HASH($SEED, w.KEY_, 'tech')), 10), 3, '0') AS TECHNICIAN_ID,
       ROUND(w.HOURS * UNIFORM(60, 100, HASH($SEED, w.KEY_, 'labour')) / 100, 1) AS LABOUR_HOURS,
       'PT' || LPAD(1 + MOD(ABS(HASH($SEED, w.KEY_, 'part')), 600), 4, '0') AS PART_USED_ID
  FROM w
  JOIN MF_MACHINES m ON m.MACHINE_ID = w.MACHINE_ID
  JOIN MF_LINES l ON l.LINE_ID = m.LINE_ID;

-- The answer-key columns stay off the machines table attendees model from
ALTER TABLE MF_MACHINES DROP COLUMN WILL_FAIL;
ALTER TABLE MF_MACHINES DROP COLUMN FAIL_DAY;
ALTER TABLE MF_MACHINES DROP COLUMN BASE_VIBRATION_MM_S;
ALTER TABLE MF_MACHINES DROP COLUMN BASE_TEMPERATURE_C;
DROP TABLE IF EXISTS MF_PEOPLE;
