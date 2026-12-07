-- RT-DA2 answer key
CREATE OR REPLACE SEMANTIC VIEW AIHOL.ANALYTICS.RT_SALES_SV
  TABLES (
    orders AS AIHOL.RETAIL_SHOP.RT_ORDERS PRIMARY KEY (ORDER_ID) WITH SYNONYMS = ('baskets', 'transactions') COMMENT = 'One row per basket, store or online',
    stores AS AIHOL.RETAIL_SHOP.RT_STORES PRIMARY KEY (STORE_ID) WITH SYNONYMS = ('shops') COMMENT = 'One row per store',
    products AS AIHOL.RETAIL_SHOP.RT_PRODUCTS PRIMARY KEY (PRODUCT_ID) COMMENT = 'One row per product',
    members AS AIHOL.RETAIL_SHOP.RT_CUSTOMERS PRIMARY KEY (CUSTOMER_ID) WITH SYNONYMS = ('customers', 'shoppers') COMMENT = 'One row per loyalty member'
  )
  RELATIONSHIPS (
    order_store AS orders (STORE_ID) REFERENCES stores,
    order_product AS orders (LEAD_PRODUCT_ID) REFERENCES products,
    order_member AS orders (CUSTOMER_ID) REFERENCES members
  )
  FACTS (
    orders.basket_value AS BASKET_VALUE
  )
  DIMENSIONS (
    stores.region AS REGION, stores.store_name AS STORE_NAME, stores.format AS FORMAT,
    orders.channel AS CHANNEL, products.category AS CATEGORY, members.loyalty_tier AS LOYALTY_TIER,
    orders.order_month AS DATE_TRUNC('month', ORDERED_AT)
  )
  METRICS (
    orders.sales AS SUM(BASKET_VALUE) WITH SYNONYMS = ('revenue', 'takings'),
    orders.baskets AS COUNT(ORDER_ID),
    orders.average_basket AS SUM(BASKET_VALUE) / NULLIF(COUNT(ORDER_ID), 0) WITH SYNONYMS = ('average basket value', 'ABV'),
    orders.active_members AS COUNT(DISTINCT CUSTOMER_ID)
  )
  COMMENT = 'Retail sales: one definition of sales, baskets and members (RT-DA2)';

SELECT * FROM SEMANTIC_VIEW(AIHOL.ANALYTICS.RT_SALES_SV DIMENSIONS stores.region METRICS orders.sales, orders.average_basket)
 ORDER BY SALES DESC;
