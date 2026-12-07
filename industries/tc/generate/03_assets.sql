-- Telco pack: 100 October 2026 bills as PDFs, drawn at install from TC_BILLS, for AI on documents
-- (TC-CX1 reads them with AI_EXTRACT). Bills carry the first name and account number only.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
USE SCHEMA AIHOL.TELCO;

CREATE STAGE IF NOT EXISTS AIHOL.TELCO.TC_BILL_PDFS
    DIRECTORY = (ENABLE = TRUE) ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE')
    COMMENT = 'Telco pack: October 2026 bill PDFs generated at install (generate/03_assets.sql)';

-- bills for customers who complained about a price rise or billing, so the PDFs matter to TC-CX1
CREATE OR REPLACE TABLE TC_BILL_SOURCE AS
SELECT b.BILL_ID,
       'Brightwave Telecom: your bill for October 2026' AS TITLE,
       'Account ' || b.SUBSCRIBER_ID || '\n'
       || 'Dear ' || s.FIRST_NAME || ', here is your bill for October 2026.\n'
       || 'Plan: ' || p.PLAN_NAME || '  GBP ' || TO_CHAR(b.PLAN_FEE_GBP, '9990.00') || '\n'
       || IFF(b.PRICE_RISE_GBP > 0, 'Annual price change from July 2026  GBP ' || TO_CHAR(b.PRICE_RISE_GBP, '9990.00') || '\n', '')
       || IFF(b.EXTRAS_GBP > 0, 'Calls, roaming and extras  GBP ' || TO_CHAR(b.EXTRAS_GBP, '9990.00') || '\n', '')
       || 'Total due  GBP ' || TO_CHAR(b.TOTAL_GBP, '9990.00') || '\n'
       || 'Payment will be collected by Direct Debit on 15 November 2026.\n'
       || 'Brightwave Telecom is an invented company for a Snowflake hands-on lab.' AS BODY
  FROM AIHOL.TELCO.TC_BILLS b
  JOIN AIHOL.TELCO.TC_SUBSCRIBERS s USING (SUBSCRIBER_ID)
  JOIN AIHOL.TELCO.TC_PLANS p USING (PLAN_ID)
 WHERE b.BILL_MONTH = '2026-10-01'
   AND b.SUBSCRIBER_ID IN (SELECT SUBSCRIBER_ID FROM AIHOL.TELCO.TC_SUPPORT_TICKETS WHERE CATEGORY IN ('Price rise complaint', 'Billing query'))
 ORDER BY b.BILL_ID
 LIMIT 100;

CALL AIHOL.LAB.GEN_PDF_DOCS('AIHOL.TELCO.TC_BILL_SOURCE', 'BILL_ID', 'TITLE', 'BODY', '@AIHOL.TELCO.TC_BILL_PDFS', 100);
ALTER STAGE AIHOL.TELCO.TC_BILL_PDFS REFRESH;
-- the answer key for bill extraction: which bill each PDF shows
CREATE OR REPLACE TABLE TC_BILL_KEY AS SELECT BILL_ID, BILL_ID || '.pdf' AS FILE_NAME FROM TC_BILL_SOURCE;
DROP TABLE IF EXISTS TC_BILL_SOURCE;
