-- Telco pack: Brightwave Telecom (an invented operator). Cell sites, hourly network KPIs,
-- subscribers, plans, usage, bills and support tickets, generated in the account (no data files).
-- Deterministic: every value comes from HASH(seed, row, column), so every install is identical.
-- People are synthetic (AIHOL.LAB.GEN_PEOPLE): example.* emails, Ofcom drama phone numbers.
--
-- Planted signals:
--   TC-NO1: about 1 in 16 sites degrade for 72 hours (dropped calls up, throughput down) before an
--           outage; a few more fail suddenly with no warning (power or fibre).
--   TC-DS1: subscribers whose home site has poor coverage AND who had a mid-contract price rise
--           churn far more often than either group alone.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
CREATE SCHEMA IF NOT EXISTS AIHOL.TELCO COMMENT = 'Telco pack (industries/tc): generated at install';
USE SCHEMA AIHOL.TELCO;

SET SEED = 20261207;

-- The site plan (a working table, dropped at the end): coverage quality and planned outages
CREATE OR REPLACE TABLE TC_SITE_PLAN AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 400)))
SELECT N,
       'CS' || LPAD(N, 4, '0') AS SITE_ID,
       UNIFORM(0, 99, HASH($SEED, N, 'poor')) < 15 AS POOR_COVERAGE,
       UNIFORM(0, 99, HASH($SEED, N, 'fail')) < 6 AS DEGRADES,
       UNIFORM(0, 99, HASH($SEED, N, 'fail')) >= 6 AND UNIFORM(0, 99, HASH($SEED, N, 'sudden')) < 3 AS SUDDEN,
       -- outages start between day 18 and day 28 of November (hour 432 to 672)
       432 + UNIFORM(0, 240, HASH($SEED, N, 'start')) AS OUTAGE_HOUR,
       UNIFORM(3, 10, HASH($SEED, N, 'dur')) AS OUTAGE_HOURS
  FROM g;

-- 400 cell sites across UK regions
CREATE OR REPLACE TABLE TC_CELL_SITES AS
WITH r AS (
    SELECT p.*, MOD(N, 10) AS R FROM TC_SITE_PLAN p
)
SELECT SITE_ID,
       'BW-' || ARRAY_CONSTRUCT('NW', 'NE', 'YH', 'MD', 'LN', 'SE', 'SW', 'WA', 'SC', 'NI')[R]::VARCHAR || '-' || LPAD(N, 4, '0') AS SITE_NAME,
       ARRAY_CONSTRUCT('North West', 'North East', 'Yorkshire', 'Midlands', 'London', 'South East', 'South West', 'Wales', 'Scotland', 'Northern Ireland')[R]::VARCHAR AS REGION,
       IFF(UNIFORM(0, 99, HASH($SEED, N, 'tech')) < 45, '5G', '4G')                      AS TECHNOLOGY,
       ARRAY_CONSTRUCT('Macro', 'Macro', 'Rooftop', 'Small cell')[UNIFORM(0, 3, HASH($SEED, N, 'type'))]::VARCHAR AS SITE_TYPE,
       ARRAY_CONSTRUCT('Kestrel Radio', 'Northlight Systems', 'Aurum Networks')[UNIFORM(0, 2, HASH($SEED, N, 'vendor'))]::VARCHAR AS VENDOR,
       ROUND(ARRAY_CONSTRUCT(53.6, 54.9, 53.8, 52.6, 51.5, 51.3, 50.8, 51.9, 56.0, 54.6)[R]::FLOAT + UNIFORM(-40, 40, HASH($SEED, N, 'lat')) / 100, 4) AS LATITUDE,
       ROUND(ARRAY_CONSTRUCT(-2.5, -1.6, -1.3, -1.8, -0.1, 0.5, -3.5, -3.5, -3.8, -6.4)[R]::FLOAT + UNIFORM(-50, 50, HASH($SEED, N, 'lon')) / 100, 4) AS LONGITUDE,
       DATEADD(month, -UNIFORM(6, 180, HASH($SEED, N, 'built')), '2026-11-01'::DATE)     AS COMMISSIONED_ON
  FROM r;

-- Hourly KPIs per site for November 2026 (400 sites x 720 hours = 288,000 rows)
CREATE OR REPLACE TABLE TC_NETWORK_KPIS AS
WITH h AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) - 1 AS H FROM TABLE(GENERATOR(ROWCOUNT => 720))),
x AS (
    SELECT p.*, s.TECHNOLOGY, h.H,
           HOUR(DATEADD(hour, h.H, '2026-11-01'::TIMESTAMP_NTZ)) AS HOD,
           -- 0 to 1 over the 72 hours before a degrading site's outage
           IFF(p.DEGRADES AND h.H BETWEEN p.OUTAGE_HOUR - 72 AND p.OUTAGE_HOUR - 1, (h.H - (p.OUTAGE_HOUR - 72)) / 72, 0) AS D,
           (p.DEGRADES OR p.SUDDEN) AND h.H BETWEEN p.OUTAGE_HOUR AND p.OUTAGE_HOUR + p.OUTAGE_HOURS - 1 AS DOWN
      FROM TC_SITE_PLAN p JOIN TC_CELL_SITES s USING (SITE_ID) CROSS JOIN h
),
y AS (
    SELECT x.*,
           -- busy hours 08:00 to 22:00
           IFF(HOD BETWEEN 8 AND 22, 0.55, 0.15) + UNIFORM(0, 25, HASH($SEED, N, H, 'load')) / 100 AS LOAD
      FROM x
)
SELECT SITE_ID,
       DATEADD(hour, H, '2026-11-01'::TIMESTAMP_NTZ)                                        AS HOUR_TS,
       IFF(DOWN, 0, ROUND(UNIFORM(9900, 10000, HASH($SEED, N, H, 'avail')) / 100, 2))      AS AVAILABILITY_PCT,
       IFF(DOWN, 0, ROUND(LOAD * IFF(TECHNOLOGY = '5G', 2400, 1600) + UNIFORM(0, 200, HASH($SEED, N, H, 'calls')))) AS CALL_ATTEMPTS,
       IFF(DOWN, NULL, ROUND(IFF(POOR_COVERAGE, 2.6, 0.6) + UNIFORM(0, 60, HASH($SEED, N, H, 'dcr')) / 100 + D * 5.5, 2)) AS DROPPED_CALL_RATE_PCT,
       IFF(DOWN, NULL, ROUND(UNIFORM(9700, 9960, HASH($SEED, N, H, 'cssr')) / 100 - D * 6, 2))                          AS CALL_SETUP_SUCCESS_PCT,
       IFF(DOWN, NULL, ROUND(IFF(TECHNOLOGY = '5G', 260, 70) * (1.15 - 0.4 * LOAD) * (1 - 0.6 * D)
                             + UNIFORM(0, 1500, HASH($SEED, N, H, 'tp')) / 100, 1))                                     AS DL_THROUGHPUT_MBPS,
       IFF(DOWN, NULL, ROUND(IFF(TECHNOLOGY = '5G', 14, 28) + UNIFORM(0, 80, HASH($SEED, N, H, 'lat')) / 10 + D * 60, 1)) AS LATENCY_MS,
       IFF(DOWN, NULL, ROUND(LEAST(99, LOAD * 100 + D * 15), 1))                                                     AS PRB_UTILISATION_PCT
  FROM y;

-- One row per outage in November 2026
CREATE OR REPLACE TABLE TC_OUTAGES AS
SELECT 'OU' || LPAD(ROW_NUMBER() OVER (ORDER BY OUTAGE_HOUR, SITE_ID), 4, '0')              AS OUTAGE_ID,
       SITE_ID,
       DATEADD(hour, OUTAGE_HOUR, '2026-11-01'::TIMESTAMP_NTZ)                              AS STARTED_AT,
       DATEADD(hour, OUTAGE_HOUR + OUTAGE_HOURS, '2026-11-01'::TIMESTAMP_NTZ)               AS ENDED_AT,
       IFF(DEGRADES, ARRAY_CONSTRUCT('Radio unit failure', 'Backhaul fault', 'Overheating')[UNIFORM(0, 2, HASH($SEED, N, 'cause'))]::VARCHAR,
                     ARRAY_CONSTRUCT('Mains power loss', 'Fibre cut')[UNIFORM(0, 1, HASH($SEED, N, 'cause'))]::VARCHAR) AS CAUSE,
       ROUND(OUTAGE_HOURS * UNIFORM(300, 1800, HASH($SEED, N, 'subs')))                     AS CUSTOMERS_AFFECTED
  FROM TC_SITE_PLAN WHERE DEGRADES OR SUDDEN;

-- 8 plans
CREATE OR REPLACE TABLE TC_PLANS (PLAN_ID VARCHAR, PLAN_NAME VARCHAR, PRODUCT VARCHAR, MONTHLY_FEE_GBP NUMBER(6,2), DATA_ALLOWANCE VARCHAR, CONTRACT_MONTHS INTEGER) AS
SELECT * FROM VALUES
    ('PL01', 'SIM only 10GB',          'Mobile',    10.00, '10GB',      12),
    ('PL02', 'SIM only Unlimited',     'Mobile',    20.00, 'Unlimited', 12),
    ('PL03', 'Handset 4G 30GB',        'Mobile',    32.00, '30GB',      24),
    ('PL04', 'Handset 5G Unlimited',   'Mobile',    45.00, 'Unlimited', 24),
    ('PL05', 'Fibre 150',              'Broadband', 30.00, 'Unlimited', 18),
    ('PL06', 'Fibre 500',              'Broadband', 42.00, 'Unlimited', 18),
    ('PL07', 'Home and Mobile 150',    'Bundle',    48.00, 'Unlimited', 24),
    ('PL08', 'Home and Mobile 500',    'Bundle',    60.00, 'Unlimited', 24);

-- 20,000 subscribers, built on synthetic people
CALL AIHOL.LAB.GEN_PEOPLE('AIHOL.TELCO.TC_PEOPLE', 20000, 20261207, 'en_GB');
CREATE OR REPLACE TABLE TC_SUBSCRIBER_PLAN AS
SELECT p.*,
       'SB' || SUBSTR(p.PERSON_ID, 2)                                                       AS SUBSCRIBER_ID,
       'CS' || LPAD(1 + MOD(ABS(HASH($SEED, p.PERSON_ID, 'site')), 400), 4, '0')            AS HOME_SITE_ID,
       'PL0' || ARRAY_CONSTRUCT(1, 1, 2, 2, 2, 3, 3, 4, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 2, 4)[UNIFORM(0, 19, HASH($SEED, p.PERSON_ID, 'plan'))]::VARCHAR AS PLAN_ID,
       UNIFORM(0, 99, HASH($SEED, p.PERSON_ID, 'rise')) < 45                                AS PRICE_RISE,
       UNIFORM(3, 6, HASH($SEED, p.PERSON_ID, 'riseamt'))                                   AS RISE_GBP
  FROM TC_PEOPLE p;

CREATE OR REPLACE TABLE TC_SUBSCRIBERS AS
WITH s AS (
    SELECT sp.*, pl.PRODUCT, pl.MONTHLY_FEE_GBP, pl.CONTRACT_MONTHS,
           site.POOR_COVERAGE AND pl.PRODUCT <> 'Broadband' AS POOR_MOBILE
      FROM TC_SUBSCRIBER_PLAN sp
      JOIN TC_PLANS pl USING (PLAN_ID)
      JOIN TC_SITE_PLAN site ON site.SITE_ID = sp.HOME_SITE_ID
)
SELECT SUBSCRIBER_ID, FIRST_NAME, LAST_NAME, EMAIL, PHONE, ADDRESS, CITY, POSTCODE, DATE_OF_BIRTH,
       PRODUCT, PLAN_ID, MONTHLY_FEE_GBP, HOME_SITE_ID,
       DATEADD(day, -UNIFORM(60, 2900, HASH($SEED, PERSON_ID, 'joined')), '2026-11-01'::DATE) AS JOINED_ON,
       DATEADD(day, UNIFORM(-120, 600, HASH($SEED, PERSON_ID, 'end')), '2026-11-01'::DATE)    AS CONTRACT_END,
       PRICE_RISE                                                                           AS PRICE_RISE_JUL_2026,
       IFF(PRICE_RISE, RISE_GBP, 0)                                                         AS PRICE_RISE_GBP,
       UNIFORM(0, 99, HASH($SEED, PERSON_ID, 'consent')) < 64                               AS MARKETING_CONSENT,
       -- churn: gave notice in November 2026. Poor coverage plus a price rise is the planted mix.
       UNIFORM(0, 99, HASH($SEED, PERSON_ID, 'churn')) <
           CASE WHEN POOR_MOBILE AND PRICE_RISE THEN 46 WHEN POOR_MOBILE THEN 15 WHEN PRICE_RISE THEN 12 ELSE 6 END AS CHURNED,
       IFF(CHURNED, DATEADD(day, UNIFORM(0, 29, HASH($SEED, PERSON_ID, 'churnday')), '2026-11-01'::DATE), NULL) AS CHURN_DATE
  FROM s;

-- Monthly usage, June to October 2026 (20,000 x 5 = 100,000 rows)
CREATE OR REPLACE TABLE TC_USAGE_MONTHLY AS
WITH m AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) - 1 AS M FROM TABLE(GENERATOR(ROWCOUNT => 5))),
x AS (
    SELECT s.SUBSCRIBER_ID, s.PRODUCT, site.POOR_COVERAGE, m.M, DATEADD(month, m.M, '2026-06-01'::DATE) AS USAGE_MONTH
      FROM TC_SUBSCRIBERS s JOIN TC_SITE_PLAN site ON site.SITE_ID = s.HOME_SITE_ID CROSS JOIN m
)
SELECT SUBSCRIBER_ID, USAGE_MONTH,
       ROUND(UNIFORM(5, 900, HASH($SEED, SUBSCRIBER_ID, M, 'gb')) / 10, 1)                  AS MOBILE_DATA_GB,
       IFF(PRODUCT = 'Broadband', 0, UNIFORM(40, 900, HASH($SEED, SUBSCRIBER_ID, M, 'min'))) AS CALL_MINUTES,
       IFF(PRODUCT = 'Broadband', 0, IFF(POOR_COVERAGE, UNIFORM(4, 14, HASH($SEED, SUBSCRIBER_ID, M, 'drop')), UNIFORM(0, 3, HASH($SEED, SUBSCRIBER_ID, M, 'drop')))) AS DROPPED_CALLS,
       IFF(PRODUCT = 'Mobile', 0, ROUND(UNIFORM(500, 7000, HASH($SEED, SUBSCRIBER_ID, M, 'bb')) / 10, 1)) AS BROADBAND_GB
  FROM x;
UPDATE TC_USAGE_MONTHLY SET MOBILE_DATA_GB = 0 WHERE SUBSCRIBER_ID IN (SELECT SUBSCRIBER_ID FROM TC_SUBSCRIBERS WHERE PRODUCT = 'Broadband');

-- Monthly bills, June to October 2026 (100,000 rows); the price rise lands from July
CREATE OR REPLACE TABLE TC_BILLS AS
SELECT 'BL' || SUBSTR(u.SUBSCRIBER_ID, 3) || TO_CHAR(u.USAGE_MONTH, 'YYMM')                  AS BILL_ID,
       u.SUBSCRIBER_ID, u.USAGE_MONTH AS BILL_MONTH,
       s.MONTHLY_FEE_GBP                                                                    AS PLAN_FEE_GBP,
       IFF(u.USAGE_MONTH >= '2026-07-01', s.PRICE_RISE_GBP, 0)                              AS PRICE_RISE_GBP,
       IFF(UNIFORM(0, 99, HASH($SEED, u.SUBSCRIBER_ID, u.USAGE_MONTH, 'extra')) < 22,
           ROUND(UNIFORM(150, 2500, HASH($SEED, u.SUBSCRIBER_ID, u.USAGE_MONTH, 'extraamt')) / 100, 2), 0) AS EXTRAS_GBP,
       PLAN_FEE_GBP + PRICE_RISE_GBP + EXTRAS_GBP                                           AS TOTAL_GBP,
       UNIFORM(0, 99, HASH($SEED, u.SUBSCRIBER_ID, u.USAGE_MONTH, 'paid')) < 95             AS PAID_ON_TIME
  FROM TC_USAGE_MONTHLY u JOIN TC_SUBSCRIBERS s USING (SUBSCRIBER_ID);

-- Support tickets, June to November 2026: more from poor-coverage, price-rise and churning customers
CREATE OR REPLACE TABLE TC_SUPPORT_TICKETS AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 40000))),
x AS (
    SELECT g.N, s.SUBSCRIBER_ID, s.PRODUCT, s.CHURNED, s.PRICE_RISE_JUL_2026 AS RISE,
           site.POOR_COVERAGE AND s.PRODUCT <> 'Broadband' AS POOR,
           UNIFORM(0, 99, HASH($SEED, g.N, 'cat')) AS C
      FROM g
      JOIN TC_SUBSCRIBERS s ON s.SUBSCRIBER_ID = 'SB' || LPAD(1 + MOD(ABS(HASH($SEED, g.N, 'who')), 20000), 7, '0')
      JOIN TC_SITE_PLAN site ON site.SITE_ID = s.HOME_SITE_ID
     WHERE UNIFORM(0, 99, HASH($SEED, g.N, 'keep')) < IFF(s.CHURNED, 60, IFF(POOR OR s.PRICE_RISE_JUL_2026, 35, 22))
)
SELECT 'TK' || LPAD(N, 6, '0')                                                              AS TICKET_ID,
       SUBSCRIBER_ID,
       DATEADD(minute, UNIFORM(0, 260000, HASH($SEED, N, 'when')), '2026-06-01'::TIMESTAMP_NTZ) AS OPENED_AT,
       CASE WHEN POOR AND C < 55 THEN IFF(C < 30, 'Dropped calls', 'No signal')
            WHEN RISE AND C < 45 THEN IFF(C < 25, 'Price rise complaint', 'Billing query')
            ELSE ARRAY_CONSTRUCT('Billing query', 'Broadband speed', 'Device fault', 'Roaming', 'Dropped calls', 'Plan change', 'Broadband speed', 'Billing query')[MOD(C, 8)]::VARCHAR END AS CATEGORY,
       ARRAY_CONSTRUCT('Phone', 'Phone', 'Chat', 'Chat', 'App', 'Store')[UNIFORM(0, 5, HASH($SEED, N, 'ch'))]::VARCHAR AS CHANNEL,
       UNIFORM(1, 120, HASH($SEED, N, 'hrs'))                                               AS HOURS_TO_RESOLVE,
       IFF(UNIFORM(0, 99, HASH($SEED, N, 'res')) < 88, 'Resolved', 'Escalated')             AS STATUS
  FROM x;
UPDATE TC_SUPPORT_TICKETS SET CATEGORY = 'Plan change' WHERE CATEGORY IN ('Dropped calls', 'No signal', 'Roaming')
   AND SUBSCRIBER_ID IN (SELECT SUBSCRIBER_ID FROM TC_SUBSCRIBERS WHERE PRODUCT = 'Broadband');
UPDATE TC_SUPPORT_TICKETS SET CATEGORY = 'Plan change' WHERE CATEGORY = 'Broadband speed'
   AND SUBSCRIBER_ID IN (SELECT SUBSCRIBER_ID FROM TC_SUBSCRIBERS WHERE PRODUCT = 'Mobile');

-- Working tables are inputs only
DROP TABLE IF EXISTS TC_PEOPLE;
DROP TABLE IF EXISTS TC_SUBSCRIBER_PLAN;
DROP TABLE IF EXISTS TC_SITE_PLAN;
