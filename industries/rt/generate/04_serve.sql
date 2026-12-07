-- Retail pack: attendee access. Attendees read the retail data and build everything else
-- themselves (semantic view in RT-DA2, masking in RT-GOV1): nothing is made for them in advance.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;

GRANT USAGE ON SCHEMA AIHOL.RETAIL_SHOP TO ROLE AIHOL_PARTICIPANT;
GRANT SELECT ON ALL TABLES IN SCHEMA AIHOL.RETAIL_SHOP TO ROLE AIHOL_PARTICIPANT;
GRANT READ ON STAGE AIHOL.RETAIL_SHOP.RT_RECEIPTS TO ROLE AIHOL_PARTICIPANT;
-- the restricted role sees the same tables; RT-GOV1 masks its view of shopper contact details
GRANT USAGE ON SCHEMA AIHOL.RETAIL_SHOP TO ROLE AIHOL_RESTRICTED;
GRANT SELECT ON ALL TABLES IN SCHEMA AIHOL.RETAIL_SHOP TO ROLE AIHOL_RESTRICTED;

COMMENT ON TABLE AIHOL.RETAIL_SHOP.RT_CUSTOMERS IS 'Retail pack: 20,000 synthetic loyalty members (generated, not real people)';
COMMENT ON TABLE AIHOL.RETAIL_SHOP.RT_ORDERS IS 'Retail pack: 400,000 baskets over 18 months, store and online';
COMMENT ON TABLE AIHOL.RETAIL_SHOP.RT_STORES IS 'Retail pack: 60 stores across UK regions';
COMMENT ON TABLE AIHOL.RETAIL_SHOP.RT_PRODUCTS IS 'Retail pack: 800 products in 10 categories';
COMMENT ON TABLE AIHOL.RETAIL_SHOP.RT_REVIEWS IS 'Retail pack: 600 product reviews written by AI at install';
