-- Telco pack: the executive demo's ready-made results (AIHOL_DEMO.TC), read by demo/demo.json.
-- Built from AIHOL.TELCO.* tables so numbers match what attendees find in TC-NO1, TC-DS1 and TC-GOV1.
-- Read-only for attendees.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;

-- Four headline KPIs: subscribers, churn rate, outages in November, average October bill
CREATE OR REPLACE TABLE AIHOL_DEMO.TC.DEMO_HEADLINE AS
WITH subs AS (
    SELECT COUNT(*)                                       AS SUBSCRIBER_COUNT,
           ROUND(COUNT_IF(CHURNED) / COUNT(*), 3)        AS CHURN_RATE_PCT
      FROM AIHOL.TELCO.TC_SUBSCRIBERS
),
outages AS (
    SELECT COUNT(*) AS OUTAGES_NOV FROM AIHOL.TELCO.TC_OUTAGES
),
bills AS (
    SELECT ROUND(AVG(TOTAL_GBP), 2) AS AVG_MONTHLY_BILL_GBP
      FROM AIHOL.TELCO.TC_BILLS
     WHERE BILL_MONTH = '2026-10-01'
)
SELECT s.SUBSCRIBER_COUNT, s.CHURN_RATE_PCT, o.OUTAGES_NOV, b.AVG_MONTHLY_BILL_GBP
  FROM subs s CROSS JOIN outages o CROSS JOIN bills b;

-- Average dropped-call rate (as a fraction) by UK region, November 2026
CREATE OR REPLACE TABLE AIHOL_DEMO.TC.DEMO_DROPPED_BY_REGION AS
SELECT c.REGION,
       ROUND(AVG(k.DROPPED_CALL_RATE_PCT) / 100, 5)     AS AVG_DROPPED_CALL_RATE
  FROM AIHOL.TELCO.TC_NETWORK_KPIS k
  JOIN AIHOL.TELCO.TC_CELL_SITES c ON c.SITE_ID = k.SITE_ID
 WHERE k.DROPPED_CALL_RATE_PCT IS NOT NULL
 GROUP BY c.REGION
 ORDER BY AVG_DROPPED_CALL_RATE DESC;

-- Daily average dropped-call rate (fraction): degrading sites vs stable sites, November 2026.
-- Degrading sites = those whose outage cause was Radio unit failure, Backhaul fault or Overheating
-- (the causes the KPIs warn about 72 hours ahead; mains and fibre cuts are sudden with no warning).
CREATE OR REPLACE TABLE AIHOL_DEMO.TC.DEMO_SIGNAL_BUILDUP AS
WITH degrading AS (
    SELECT DISTINCT SITE_ID FROM AIHOL.TELCO.TC_OUTAGES
     WHERE CAUSE IN ('Radio unit failure', 'Backhaul fault', 'Overheating')
)
SELECT DATE_TRUNC('day', k.HOUR_TS)::DATE                             AS KPI_DAY,
       IFF(d.SITE_ID IS NOT NULL, 'Degrading sites', 'Stable sites')  AS SITE_TYPE,
       ROUND(AVG(k.DROPPED_CALL_RATE_PCT) / 100, 5)                   AS AVG_DROPPED_CALL_RATE
  FROM AIHOL.TELCO.TC_NETWORK_KPIS k
  LEFT JOIN degrading d ON d.SITE_ID = k.SITE_ID
 WHERE k.DROPPED_CALL_RATE_PCT IS NOT NULL
 GROUP BY 1, 2
 ORDER BY 1, 2;

-- Churn rate (fraction) by coverage and price-rise segment: the planted TC-DS1 signal.
-- Poor coverage proxy: mobile subscriber whose average monthly dropped calls >= 4
-- (matches the threshold the DS1 scoring prompt uses).
CREATE OR REPLACE TABLE AIHOL_DEMO.TC.DEMO_CHURN_MIX AS
WITH u AS (
    SELECT SUBSCRIBER_ID, ROUND(AVG(DROPPED_CALLS), 1) AS AVG_DROPPED_CALLS
      FROM AIHOL.TELCO.TC_USAGE_MONTHLY
     GROUP BY 1
)
SELECT CASE
           WHEN u.AVG_DROPPED_CALLS >= 4 AND s.PRODUCT <> 'Broadband' AND s.PRICE_RISE_JUL_2026 THEN 'Poor coverage + price rise'
           WHEN u.AVG_DROPPED_CALLS >= 4 AND s.PRODUCT <> 'Broadband'                            THEN 'Poor coverage only'
           WHEN s.PRICE_RISE_JUL_2026                                                            THEN 'Price rise only'
           ELSE                                                                                        'Neither'
       END                                                              AS SEGMENT,
       ROUND(COUNT_IF(s.CHURNED) / COUNT(*), 3)                         AS CHURN_RATE,
       COUNT(*)                                                          AS SUBSCRIBER_COUNT
  FROM AIHOL.TELCO.TC_SUBSCRIBERS s
  JOIN u ON u.SUBSCRIBER_ID = s.SUBSCRIBER_ID
 GROUP BY SEGMENT
 ORDER BY CHURN_RATE DESC;

-- Monthly total subscriber revenue, June to October 2026
CREATE OR REPLACE TABLE AIHOL_DEMO.TC.DEMO_BILLING_TREND AS
SELECT TO_CHAR(BILL_MONTH, 'YYYY-MM') AS MONTH,
       ROUND(SUM(TOTAL_GBP), 0)        AS TOTAL_REVENUE_GBP
  FROM AIHOL.TELCO.TC_BILLS
 GROUP BY BILL_MONTH
 ORDER BY BILL_MONTH;

-- Support tickets by category across all channels
CREATE OR REPLACE TABLE AIHOL_DEMO.TC.DEMO_TICKET_REASONS AS
SELECT CATEGORY, COUNT(*) AS TICKET_COUNT
  FROM AIHOL.TELCO.TC_SUPPORT_TICKETS
 GROUP BY CATEGORY
 ORDER BY TICKET_COUNT DESC;

-- Marketing consent breakdown by product (the governance gate)
CREATE OR REPLACE TABLE AIHOL_DEMO.TC.DEMO_CONSENT_GATE AS
SELECT PRODUCT,
       COUNT(*)                                           AS TOTAL_SUBSCRIBERS,
       COUNT_IF(MARKETING_CONSENT)                        AS CONSENTED,
       ROUND(COUNT_IF(MARKETING_CONSENT) / COUNT(*), 3)   AS CONSENTED_PCT
  FROM AIHOL.TELCO.TC_SUBSCRIBERS
 GROUP BY PRODUCT
 ORDER BY TOTAL_SUBSCRIBERS DESC;
