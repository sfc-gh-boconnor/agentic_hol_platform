-- RT-DA1 answer key
CREATE OR REPLACE TABLE AIHOL.ANALYTICS.RT_REVIEW_INSIGHTS AS
SELECT REVIEW_ID, PRODUCT_ID, STARS, REVIEW_TEXT,
       AI_SENTIMENT(REVIEW_TEXT):categories[0]:sentiment::VARCHAR AS SENTIMENT,
       AI_CLASSIFY(REVIEW_TEXT, ['quality', 'value for money', 'delivery', 'size or fit', 'packaging',
                                 'availability in store', 'staff help', 'returns']):labels[0]::VARCHAR AS TOPIC
  FROM AIHOL.RETAIL_SHOP.RT_REVIEWS;

-- accuracy against the topic each review was written about
SELECT ROUND(AVG(IFF(i.TOPIC = r.GENERATED_TOPIC, 1, 0)) * 100, 1) AS PCT_MATCH
  FROM AIHOL.ANALYTICS.RT_REVIEW_INSIGHTS i JOIN AIHOL.RETAIL_SHOP.RT_REVIEWS r USING (REVIEW_ID);

-- products to fix first
SELECT p.PRODUCT_NAME, p.CATEGORY, COUNT(*) AS NEGATIVE_REVIEWS, MODE(i.TOPIC) AS MAIN_TOPIC,
       AI_AGG(i.REVIEW_TEXT, 'In one sentence, what do shoppers say is wrong with this product?') AS WHAT_IS_WRONG
  FROM AIHOL.ANALYTICS.RT_REVIEW_INSIGHTS i JOIN AIHOL.RETAIL_SHOP.RT_PRODUCTS p USING (PRODUCT_ID)
 WHERE i.SENTIMENT = 'negative'
 GROUP BY 1, 2 ORDER BY NEGATIVE_REVIEWS DESC LIMIT 10;
