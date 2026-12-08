-- Retail pack: the executive demo's ready-made results (AIHOL_DEMO.RT), read by demo/demo.json.
-- Built by LAB.INSTALL_INDUSTRY_DEMO('rt') after the pack install, from the lab's own tables, so the
-- numbers match what attendees find in RT-DA2 and RT-DS1. Read-only for attendees.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;

-- The last 90 days at a glance
CREATE OR REPLACE TABLE AIHOL_DEMO.RT.DEMO_HEADLINE AS
SELECT ROUND(SUM(BASKET_VALUE), 0)                              AS SALES_90D,
       COUNT(*)                                                 AS BASKETS_90D,
       COUNT(DISTINCT CUSTOMER_ID)                              AS ACTIVE_MEMBERS_90D,
       ROUND(COUNT_IF(CHANNEL = 'Online') / COUNT(*), 3)        AS ONLINE_SHARE
  FROM AIHOL.RETAIL_SHOP.RT_ORDERS
 WHERE ORDERED_AT >= DATEADD(day, -90, '2026-11-30'::DATE);

-- Sales by region, last 90 days (online baskets have no store: their own row)
CREATE OR REPLACE TABLE AIHOL_DEMO.RT.DEMO_SALES_BY_REGION AS
SELECT COALESCE(s.REGION, 'Online') AS REGION, ROUND(SUM(o.BASKET_VALUE), 0) AS SALES_90D
  FROM AIHOL.RETAIL_SHOP.RT_ORDERS o
  LEFT JOIN AIHOL.RETAIL_SHOP.RT_STORES s ON s.STORE_ID = o.STORE_ID
 WHERE o.ORDERED_AT >= DATEADD(day, -90, '2026-11-30'::DATE)
 GROUP BY 1;

-- Monthly sales by channel, the whole 18 months
CREATE OR REPLACE TABLE AIHOL_DEMO.RT.DEMO_MONTHLY_SALES AS
SELECT TO_CHAR(DATE_TRUNC(month, ORDERED_AT), 'YYYY-MM') AS MONTH, CHANNEL, ROUND(SUM(BASKET_VALUE), 0) AS SALES
  FROM AIHOL.RETAIL_SHOP.RT_ORDERS
 GROUP BY 1, 2;

-- Who has gone quiet: members with no basket in the last 120 days, by tier and channel (RT-DS1's signal)
CREATE OR REPLACE TABLE AIHOL_DEMO.RT.DEMO_LAPSE_BY_SEGMENT AS
WITH last_basket AS (
    SELECT CUSTOMER_ID, MAX(ORDERED_AT) AS LAST_AT FROM AIHOL.RETAIL_SHOP.RT_ORDERS GROUP BY 1
)
SELECT c.LOYALTY_TIER || ', ' || LOWER(c.PREFERRED_CHANNEL) AS SEGMENT,
       COUNT(*)                                                           AS MEMBERS,
       ROUND(COUNT_IF(l.LAST_AT < DATEADD(day, -120, '2026-11-30'::DATE)) / COUNT(*), 3) AS QUIET_SHARE
  FROM AIHOL.RETAIL_SHOP.RT_CUSTOMERS c
  JOIN last_basket l ON l.CUSTOMER_ID = c.CUSTOMER_ID
 GROUP BY 1;
