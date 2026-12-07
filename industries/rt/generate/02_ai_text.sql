-- Retail pack: 600 product reviews written by AI at install, each from facts in the tables, so the
-- text matches the data (rating, product, channel, the issue the reviewer had).
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
USE SCHEMA AIHOL.RETAIL_SHOP;
SET SEED = 20261207;

CREATE OR REPLACE TABLE RT_REVIEW_FACTS AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 600)))
SELECT 'RV' || LPAD(g.N, 5, '0')                                                         AS REVIEW_ID,
       c.CUSTOMER_ID, c.FIRST_NAME, c.LOYALTY_TIER, c.PREFERRED_CHANNEL,
       p.PRODUCT_ID, p.PRODUCT_NAME, p.CATEGORY,
       -- skewed like real reviews: mostly 4-5, a long tail of 1-2
       ARRAY_CONSTRUCT(1, 1, 2, 3, 4, 4, 5, 5, 5, 5)[UNIFORM(0, 9, HASH($SEED, g.N, 'stars'))]::INTEGER AS STARS,
       ARRAY_CONSTRUCT('quality', 'value for money', 'delivery', 'size or fit', 'packaging', 'availability in store', 'staff help', 'returns')[UNIFORM(0, 7, HASH($SEED, g.N, 'topic'))]::VARCHAR AS TOPIC,
       DATEADD(day, -UNIFORM(0, 365, HASH($SEED, g.N, 'day')), '2026-11-30'::DATE)          AS REVIEWED_ON
  FROM g
  JOIN AIHOL.RETAIL_SHOP.RT_CUSTOMERS c ON c.CUSTOMER_ID = 'CU' || LPAD(1 + MOD(ABS(HASH($SEED, g.N, 'who')), 20000), 7, '0')
  JOIN AIHOL.RETAIL_SHOP.RT_PRODUCTS p  ON p.PRODUCT_ID  = 'PR' || LPAD(1 + MOD(ABS(HASH($SEED, g.N, 'what')), 800), 4, '0');

CALL AIHOL.LAB.GEN_AI_TEXT(
    'AIHOL.RETAIL_SHOP.RT_REVIEW_FACTS', 'REVIEW_ID',
    '''Write one product review, 2 to 4 sentences, in UK English, by a shopper called '' || FIRST_NAME
     || '' (a '' || LOYALTY_TIER || '' loyalty member who shops '' || LOWER(PREFERRED_CHANNEL) || '') about "'' || PRODUCT_NAME
     || ''" ('' || CATEGORY || ''). They gave it '' || STARS || '' out of 5 stars and mainly talk about '' || TOPIC
     || ''. Sound like a real person, vary the wording, and do not mention the star count, any surname, address, phone number or email. Reply with the review text only.''',
    'AIHOL.RETAIL_SHOP.RT_REVIEW_TEXT', 'claude-sonnet-4-5');

CREATE OR REPLACE TABLE RT_REVIEWS AS
SELECT f.REVIEW_ID, f.CUSTOMER_ID, f.PRODUCT_ID, f.STARS, f.REVIEWED_ON, f.TOPIC AS GENERATED_TOPIC, t.TEXT AS REVIEW_TEXT
  FROM RT_REVIEW_FACTS f JOIN RT_REVIEW_TEXT t USING (REVIEW_ID);
COMMENT ON COLUMN RT_REVIEWS.GENERATED_TOPIC IS 'The topic the review was written about: the answer key for RT-DA1 (attendees find it with AI SQL)';
DROP TABLE IF EXISTS RT_REVIEW_FACTS;
DROP TABLE IF EXISTS RT_REVIEW_TEXT;
