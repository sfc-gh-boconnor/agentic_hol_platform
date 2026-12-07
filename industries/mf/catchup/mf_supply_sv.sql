-- =====================================================
-- MANUFACTURING PACK - CATCH-UP SCRIPT
-- SUPPLY CHAIN SEMANTIC VIEW (what MF-SC1 builds)
-- Run by the Fast-forward button when an attendee skipped MF-SC1 and needs MF_SUPPLY_SV (MF-AI1).
-- Safe to re-run. Keep in step with modules/mf-sc1_supplier_delays/mf-sc1.sql.
-- =====================================================
USE ROLE {{ LAB_ROLE }};
USE SECONDARY ROLES NONE;   -- see exactly what an attendee sees
USE WAREHOUSE AIHOL_WH;
USE SCHEMA {{ LAB_DB }}.ANALYTICS;

CALL AIHOL.LAB.CATCHUP_STEP(1, 1, 'Building the supply chain semantic view');
CREATE OR REPLACE SEMANTIC VIEW {{ LAB_DB }}.ANALYTICS.MF_SUPPLY_SV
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
