-- Retail pack: 120 receipt images (PNG) drawn at install from sampled baskets, for AI on images
-- (RT-AI1 reads them with AI_EXTRACT). Receipts carry no names, only the member number.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
USE SCHEMA AIHOL.RETAIL_SHOP;

CREATE STAGE IF NOT EXISTS AIHOL.RETAIL_SHOP.RT_RECEIPTS
    DIRECTORY = (ENABLE = TRUE) ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE')
    COMMENT = 'Retail pack: receipt images generated at install (generate/03_assets.sql)';

CREATE OR REPLACE TABLE RT_RECEIPT_SOURCE AS
SELECT o.ORDER_ID,
       s.STORE_NAME || '\n' || s.REGION || '\n'
       || TO_CHAR(o.ORDERED_AT, 'DD/MM/YYYY HH24:MI') || '\n\n'
       || p.PRODUCT_NAME || '   ' || TO_CHAR(p.LIST_PRICE, '999990.00') || '\n'
       || (o.ITEMS - 1) || ' other items\n\n'
       || 'TOTAL  GBP ' || TO_CHAR(o.BASKET_VALUE, '999990.00') || '\n'
       || IFF(o.ON_PROMOTION, 'Promotion applied\n', '')
       || 'Member ' || o.CUSTOMER_ID || '\n'
       || 'Receipt ' || o.ORDER_ID AS RECEIPT_TEXT
  FROM AIHOL.RETAIL_SHOP.RT_ORDERS o
  JOIN AIHOL.RETAIL_SHOP.RT_STORES s USING (STORE_ID)
  JOIN AIHOL.RETAIL_SHOP.RT_PRODUCTS p ON p.PRODUCT_ID = o.LEAD_PRODUCT_ID
 WHERE o.CHANNEL = 'Store'
 ORDER BY o.ORDER_ID
 LIMIT 120;

CALL AIHOL.LAB.GEN_IMAGES('AIHOL.RETAIL_SHOP.RT_RECEIPT_SOURCE', 'ORDER_ID', 'RECEIPT_TEXT', '@AIHOL.RETAIL_SHOP.RT_RECEIPTS', 'receipt', 120);
ALTER STAGE AIHOL.RETAIL_SHOP.RT_RECEIPTS REFRESH;
-- the answer key for receipt extraction: which basket each image shows
CREATE OR REPLACE TABLE RT_RECEIPT_KEY AS SELECT ORDER_ID, ORDER_ID || '.png' AS FILE_NAME FROM RT_RECEIPT_SOURCE;
DROP TABLE IF EXISTS RT_RECEIPT_SOURCE;
