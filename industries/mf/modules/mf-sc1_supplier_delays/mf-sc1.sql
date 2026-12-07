-- MF-SC1 answer key
CREATE OR REPLACE SEMANTIC VIEW AIHOL.ANALYTICS.MF_SUPPLY_SV
  TABLES (
    purchase_orders AS AIHOL.MANUFACTURING.MF_PURCHASE_ORDERS PRIMARY KEY (PO_ID) WITH SYNONYMS = ('POs', 'orders', 'deliveries') COMMENT = 'One row per purchase order',
    parts AS AIHOL.MANUFACTURING.MF_PARTS PRIMARY KEY (PART_ID) WITH SYNONYMS = ('spares', 'components') COMMENT = 'One row per part',
    suppliers AS AIHOL.MANUFACTURING.MF_SUPPLIERS PRIMARY KEY (SUPPLIER_ID) WITH SYNONYMS = ('vendors') COMMENT = 'One row per supplier'
  )
  RELATIONSHIPS (
    po_part AS purchase_orders (PART_ID) REFERENCES parts,
    po_supplier AS purchase_orders (SUPPLIER_ID) REFERENCES suppliers
  )
  FACTS (
    purchase_orders.order_value AS ORDER_VALUE_GBP,
    purchase_orders.days_late AS GREATEST(DATEDIFF(day, PROMISED_ON, DELIVERED_ON), 0)
  )
  DIMENSIONS (
    suppliers.supplier_name AS SUPPLIER_NAME, suppliers.country AS COUNTRY, suppliers.supply_region AS SUPPLY_REGION,
    suppliers.ship_mode AS SHIP_MODE, suppliers.supplier_tier AS SUPPLIER_TIER,
    parts.part_category AS PART_CATEGORY,
    purchase_orders.status AS STATUS,
    purchase_orders.order_month AS DATE_TRUNC('month', ORDERED_ON)
  )
  METRICS (
    purchase_orders.orders AS COUNT(PO_ID),
    purchase_orders.late_orders AS SUM(IFF(DELIVERED_ON > PROMISED_ON, 1, 0)) WITH SYNONYMS = ('late deliveries'),
    purchase_orders.late_rate AS SUM(IFF(DELIVERED_ON > PROMISED_ON, 1, 0)) / NULLIF(COUNT(DELIVERED_ON), 0) WITH SYNONYMS = ('late delivery rate', 'share late'),
    purchase_orders.on_time_rate AS SUM(IFF(DELIVERED_ON <= PROMISED_ON, 1, 0)) / NULLIF(COUNT(DELIVERED_ON), 0) WITH SYNONYMS = ('OTD', 'on-time delivery'),
    purchase_orders.average_days_late AS AVG(IFF(DELIVERED_ON > PROMISED_ON, DATEDIFF(day, PROMISED_ON, DELIVERED_ON), NULL)),
    purchase_orders.spend AS SUM(ORDER_VALUE_GBP) WITH SYNONYMS = ('order value', 'purchase spend')
  )
  COMMENT = 'Manufacturing supply chain: one definition of late deliveries and supplier spend (MF-SC1)';

SELECT * FROM SEMANTIC_VIEW(AIHOL.ANALYTICS.MF_SUPPLY_SV DIMENSIONS suppliers.ship_mode METRICS purchase_orders.orders, purchase_orders.late_rate)
 ORDER BY LATE_RATE DESC;

-- the suppliers that went wrong from August 2026
SELECT * FROM SEMANTIC_VIEW(AIHOL.ANALYTICS.MF_SUPPLY_SV
         DIMENSIONS suppliers.supplier_name, suppliers.country
         METRICS purchase_orders.orders, purchase_orders.late_rate, purchase_orders.average_days_late
         WHERE purchase_orders.order_month >= '2026-08-01')
 ORDER BY LATE_RATE DESC LIMIT 5;

-- prove it matches the raw table
SELECT COUNT_IF(DELIVERED_ON > PROMISED_ON) / COUNT(DELIVERED_ON) AS RAW_LATE_RATE FROM AIHOL.MANUFACTURING.MF_PURCHASE_ORDERS;
SELECT * FROM SEMANTIC_VIEW(AIHOL.ANALYTICS.MF_SUPPLY_SV METRICS purchase_orders.late_rate);
