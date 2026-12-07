-- RT-AI1 answer key
-- 1. Read the receipt images into a table, once (AI on images)
CREATE OR REPLACE TABLE AIHOL.ANALYTICS.RT_RECEIPT_FIELDS AS
SELECT RELATIVE_PATH AS FILE_NAME,
       AI_EXTRACT(TO_FILE('@AIHOL.RETAIL_SHOP.RT_RECEIPTS', RELATIVE_PATH),
                  {'store': 'store name', 'total': 'basket total in pounds, number only', 'receipt': 'receipt number'}) AS FIELDS
  FROM DIRECTORY(@AIHOL.RETAIL_SHOP.RT_RECEIPTS);

-- compare with the baskets the images were drawn from
SELECT COUNT(*) AS RECEIPTS,
       COUNT_IF(ABS(TRY_TO_NUMBER(f.FIELDS:response:total::VARCHAR, 10, 2) - o.BASKET_VALUE) < 0.01) AS TOTAL_MATCHES
  FROM AIHOL.ANALYTICS.RT_RECEIPT_FIELDS f
  JOIN AIHOL.RETAIL_SHOP.RT_RECEIPT_KEY k USING (FILE_NAME)
  JOIN AIHOL.RETAIL_SHOP.RT_ORDERS o USING (ORDER_ID);

-- 2. A tool that looks up one basket, for receipt queries
CREATE OR REPLACE FUNCTION AIHOL.AGENTS.RT_BASKET_LOOKUP(BASKET_ID VARCHAR)
RETURNS VARIANT
COMMENT = 'Agent tool: one basket with its store, lead product and what the receipt image says'
AS
$$
    SELECT COALESCE(ARRAY_AGG(OBJECT_CONSTRUCT(
               'order_id', o.ORDER_ID, 'ordered_at', o.ORDERED_AT, 'channel', o.CHANNEL, 'store', s.STORE_NAME,
               'basket_value', o.BASKET_VALUE, 'items', o.ITEMS, 'lead_product', p.PRODUCT_NAME,
               'receipt_total_read_by_ai', f.FIELDS:response:total))[0],
             OBJECT_CONSTRUCT('error', 'No basket with ID ' || BASKET_ID))
      FROM AIHOL.RETAIL_SHOP.RT_ORDERS o
      LEFT JOIN AIHOL.RETAIL_SHOP.RT_STORES s USING (STORE_ID)
      LEFT JOIN AIHOL.RETAIL_SHOP.RT_PRODUCTS p ON p.PRODUCT_ID = o.LEAD_PRODUCT_ID
      LEFT JOIN AIHOL.RETAIL_SHOP.RT_RECEIPT_KEY k ON k.ORDER_ID = o.ORDER_ID
      LEFT JOIN AIHOL.ANALYTICS.RT_RECEIPT_FIELDS f ON f.FILE_NAME = k.FILE_NAME
     WHERE o.ORDER_ID = BASKET_ID
$$;

-- 3. The agent: sales questions through the semantic view, single baskets through the tool
CREATE OR REPLACE AGENT AIHOL.AGENTS.RT_STORE_ASSISTANT
  COMMENT = 'Agentic HOL - retail store assistant (RT-AI1)'
  PROFILE = '{"display_name": "Store Assistant", "color": "blue"}'
  FROM SPECIFICATION
  $$
  models:
    orchestration: auto
  instructions:
    response: >
      You help store and regional managers. Be brief, give numbers in pounds, and say which
      region, store or month a figure is for.
    orchestration: >
      For sales, baskets, average basket or members by store, region, channel, category or month, use StoreSales.
      If the user gives a basket or receipt ID (OR followed by digits), call BasketLookup.
  tools:
    - tool_spec:
        type: cortex_analyst_text_to_sql
        name: StoreSales
        description: Retail sales, baskets, average basket and active members by store, region, channel, category, loyalty tier and month.
    - tool_spec:
        type: generic
        name: BasketLookup
        description: Returns one basket by ID with its store, value, lead product and the total read from its receipt image.
        input_schema:
          type: object
          properties:
            basket_id:
              type: string
              description: The basket ID, e.g. OR0000123
          required: [basket_id]
  tool_resources:
    StoreSales:
      semantic_view: AIHOL.ANALYTICS.RT_SALES_SV
      execution_environment:
        type: warehouse
        warehouse: AIHOL_WH
    BasketLookup:
      type: function
      identifier: AIHOL.AGENTS.RT_BASKET_LOOKUP
      execution_environment:
        type: warehouse
        warehouse: AIHOL_WH
  $$;
