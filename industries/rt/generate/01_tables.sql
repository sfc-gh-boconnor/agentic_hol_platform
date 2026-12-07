-- Retail pack: shoppers, stores, products and baskets, generated in the account (no data files).
-- Deterministic: every value comes from HASH(seed, row, column), so every install is identical.
-- People are synthetic (AIHOL.LAB.GEN_PEOPLE): example.* emails, Ofcom drama phone numbers.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
CREATE SCHEMA IF NOT EXISTS AIHOL.RETAIL_SHOP COMMENT = 'Retail pack (industries/rt): generated at install';
USE SCHEMA AIHOL.RETAIL_SHOP;

SET SEED = 20261207;

-- 60 stores across UK regions (store names are invented)
CREATE OR REPLACE TABLE RT_STORES AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 60)))
SELECT 'ST' || LPAD(N, 3, '0')                                                         AS STORE_ID,
       ARRAY_CONSTRUCT('North West', 'North East', 'Yorkshire', 'Midlands', 'London', 'South East', 'South West', 'Wales', 'Scotland', 'Northern Ireland')[MOD(N, 10)]::VARCHAR AS REGION,
       ARRAY_CONSTRUCT('High street', 'Retail park', 'Shopping centre', 'Express')[UNIFORM(0, 3, HASH($SEED, N, 'format'))]::VARCHAR AS FORMAT,
       'Store ' || ARRAY_CONSTRUCT('Ashby', 'Bramley', 'Carlton', 'Denton', 'Elmswell', 'Fairford', 'Granby', 'Harwood', 'Ilford Park', 'Juniper')[MOD(N, 10)]::VARCHAR || ' ' || N AS STORE_NAME,
       UNIFORM(400, 6500, HASH($SEED, N, 'sqm'))                                         AS FLOOR_AREA_SQM,
       DATEADD(year, -UNIFORM(1, 30, HASH($SEED, N, 'opened')), '2026-01-01'::DATE)      AS OPENED_ON
  FROM g;

-- 800 products in 10 categories, with cost and price
CREATE OR REPLACE TABLE RT_PRODUCTS AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 800))),
cat AS (SELECT N, ARRAY_CONSTRUCT('Grocery', 'Fresh', 'Beauty', 'Home', 'Electronics', 'Clothing', 'Toys', 'Garden', 'Pet', 'Baby')[MOD(N, 10)]::VARCHAR AS CATEGORY FROM g)
SELECT 'PR' || LPAD(N, 4, '0')                                                          AS PRODUCT_ID,
       CATEGORY,
       CATEGORY || ' ' || ARRAY_CONSTRUCT('Essentials', 'Select', 'Premium', 'Value', 'Organic', 'Classic', 'Plus', 'Mini')[UNIFORM(0, 7, HASH($SEED, N, 'line'))]::VARCHAR || ' ' || N AS PRODUCT_NAME,
       ROUND(UNIFORM(50, 9000, HASH($SEED, N, 'price')) / 100, 2)                       AS LIST_PRICE,
       ROUND(UNIFORM(35, 70, HASH($SEED, N, 'margin')) / 100, 2)                        AS COST_RATIO,
       UNIFORM(0, 9, HASH($SEED, N, 'own')) < 4                                          AS OWN_BRAND
  FROM cat;

-- 20,000 loyalty members, built on synthetic people
CALL AIHOL.LAB.GEN_PEOPLE('AIHOL.RETAIL_SHOP.RT_PEOPLE', 20000, 20261207, 'en_GB');
CREATE OR REPLACE TABLE RT_CUSTOMERS AS
SELECT 'CU' || SUBSTR(p.PERSON_ID, 2)                                                   AS CUSTOMER_ID,
       p.FIRST_NAME, p.LAST_NAME, p.EMAIL, p.PHONE, p.POSTCODE, p.DATE_OF_BIRTH,
       ARRAY_CONSTRUCT('Bronze', 'Silver', 'Gold', 'Platinum')[LEAST(3, FLOOR(UNIFORM(0, 99, HASH($SEED, p.PERSON_ID, 'tier')) / 35))]::VARCHAR AS LOYALTY_TIER,
       'ST' || LPAD(1 + MOD(ABS(HASH($SEED, p.PERSON_ID, 'home')), 60), 3, '0')           AS HOME_STORE_ID,
       ARRAY_CONSTRUCT('Store only', 'Online only', 'Both')[UNIFORM(0, 2, HASH($SEED, p.PERSON_ID, 'channel'))]::VARCHAR AS PREFERRED_CHANNEL,
       DATEADD(day, -UNIFORM(30, 2500, HASH($SEED, p.PERSON_ID, 'joined')), '2026-11-30'::DATE) AS JOINED_ON,
       UNIFORM(0, 99, HASH($SEED, p.PERSON_ID, 'consent')) < 72                          AS MARKETING_CONSENT
  FROM RT_PEOPLE p;

-- 400,000 baskets over 18 months. Some members lapse: their last basket is months ago, the clue
-- RT-DS1 finds (about 18% lapse, weighted to Bronze members who mostly shop online).
CREATE OR REPLACE TABLE RT_ORDERS AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 400000))),
pick AS (
    SELECT g.N, c.CUSTOMER_ID, c.HOME_STORE_ID, c.LOYALTY_TIER, c.PREFERRED_CHANNEL,
           UNIFORM(0, 99, HASH($SEED, c.CUSTOMER_ID, 'lapse')) < IFF(c.LOYALTY_TIER = 'Bronze' AND c.PREFERRED_CHANNEL = 'Online only', 45, 14) AS LAPSED
      FROM g JOIN RT_CUSTOMERS c
        ON c.CUSTOMER_ID = 'CU' || LPAD(1 + MOD(ABS(HASH($SEED, g.N, 'cust')), 20000), 7, '0')
)
SELECT 'OR' || LPAD(N, 7, '0')                                                          AS ORDER_ID,
       CUSTOMER_ID,
       IFF(PREFERRED_CHANNEL = 'Online only' OR (PREFERRED_CHANNEL = 'Both' AND UNIFORM(0, 1, HASH($SEED, N, 'ch')) = 1), 'Online', 'Store') AS CHANNEL,
       IFF(PREFERRED_CHANNEL = 'Online only', NULL, HOME_STORE_ID)                       AS STORE_ID,
       -- lapsed members stop shopping 4 to 9 months before the end of the data
       DATEADD(minute, UNIFORM(0, 1439, HASH($SEED, N, 'min')),
           -- UNIFORM needs constant bounds: draw 0-540 days back, then lapsed members' stay 120+ days back
           DATEADD(day, -IFF(LAPSED, 120 + MOD(UNIFORM(0, 540, HASH($SEED, N, 'day')), 421), UNIFORM(0, 540, HASH($SEED, N, 'day'))), '2026-11-30'::DATE)::TIMESTAMP_NTZ) AS ORDERED_AT,
       UNIFORM(1, 14, HASH($SEED, N, 'items'))                                           AS ITEMS,
       -- Gold and Platinum members spend more per basket (up to 220 GBP, others up to 90 GBP)
       ROUND(IFF(LOYALTY_TIER IN ('Gold', 'Platinum'), UNIFORM(300, 22000, HASH($SEED, N, 'value')), UNIFORM(300, 9000, HASH($SEED, N, 'value'))) / 100, 2) AS BASKET_VALUE,
       'PR' || LPAD(1 + MOD(ABS(HASH($SEED, N, 'lead')), 800), 4, '0')                   AS LEAD_PRODUCT_ID,
       UNIFORM(0, 99, HASH($SEED, N, 'promo')) < 22                                      AS ON_PROMOTION
  FROM pick;

-- The members' people table is an input to RT_CUSTOMERS only
DROP TABLE IF EXISTS RT_PEOPLE;
