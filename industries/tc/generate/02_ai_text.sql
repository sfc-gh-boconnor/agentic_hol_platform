-- Telco pack: 400 call-centre and chat transcripts written by AI at install, each from facts in
-- the tables (the ticket's reason, the customer's plan, whether they want to leave, and whether
-- they mention a vulnerable circumstance), so the text matches the data.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
USE SCHEMA AIHOL.TELCO;
SET SEED = 20261207;

CREATE OR REPLACE TABLE TC_CALL_FACTS AS
WITH t AS (
    SELECT t.*, ROW_NUMBER() OVER (ORDER BY HASH($SEED, t.TICKET_ID, 'pick')) AS RN
      FROM AIHOL.TELCO.TC_SUPPORT_TICKETS t WHERE t.CHANNEL IN ('Phone', 'Chat')
)
SELECT 'CL' || LPAD(t.RN, 5, '0')                                                            AS CALL_ID,
       t.TICKET_ID, t.SUBSCRIBER_ID, t.CHANNEL, t.OPENED_AT AS CALLED_AT,
       s.FIRST_NAME, p.PLAN_NAME, s.PRICE_RISE_GBP,
       CASE t.CATEGORY WHEN 'Dropped calls' THEN 'network coverage' WHEN 'No signal' THEN 'network coverage'
                       WHEN 'Price rise complaint' THEN 'price rise' WHEN 'Billing query' THEN 'billing query'
                       WHEN 'Broadband speed' THEN 'broadband speed' WHEN 'Device fault' THEN 'device fault'
                       WHEN 'Roaming' THEN 'roaming charges' ELSE 'plan change' END            AS REASON,
       s.CHURNED                                                                             AS WANTS_TO_LEAVE,
       UNIFORM(0, 99, HASH($SEED, t.TICKET_ID, 'vuln')) < 12                                 AS VULNERABLE,
       ARRAY_CONSTRUCT('a recent bereavement', 'hearing loss', 'money worries after losing their job',
                       'a long-term illness', 'caring for an elderly parent')[UNIFORM(0, 4, HASH($SEED, t.TICKET_ID, 'circ'))]::VARCHAR AS CIRCUMSTANCE,
       ARRAY_CONSTRUCT('calm', 'frustrated', 'angry', 'polite but tired')[UNIFORM(0, 3, HASH($SEED, t.TICKET_ID, 'mood'))]::VARCHAR AS MOOD
  FROM t
  JOIN AIHOL.TELCO.TC_SUBSCRIBERS s USING (SUBSCRIBER_ID)
  JOIN AIHOL.TELCO.TC_PLANS p USING (PLAN_ID)
 WHERE t.RN <= 400;

CALL AIHOL.LAB.GEN_AI_TEXT(
    'AIHOL.TELCO.TC_CALL_FACTS', 'CALL_ID',
    '''Write a short customer service '' || IFF(CHANNEL = ''Chat'', ''chat log'', ''phone call transcript'')
     || '' (8 to 12 lines, each starting "Agent:" or "Customer:") between an agent at Brightwave Telecom, a UK mobile and broadband provider, and a customer called ''
     || FIRST_NAME || '' on the '' || PLAN_NAME || '' plan. The customer is '' || MOOD || '' and is contacting them about '' || REASON
     || IFF(REASON = ''price rise'', '' (their bill went up by '' || PRICE_RISE_GBP || '' pounds a month in July)'', '''')
     || ''. '' || IFF(WANTS_TO_LEAVE, ''The customer says clearly they are thinking of leaving for another provider. '', ''The customer does not mention leaving. '')
     || IFF(VULNERABLE, ''During the conversation the customer mentions '' || CIRCUMSTANCE || ''. '', '''')
     || ''Use UK English. Do not include any surname, account number, address, phone number or email. Reply with the transcript only.''',
    'AIHOL.TELCO.TC_CALL_TEXT', 'claude-sonnet-4-5');

CREATE OR REPLACE TABLE TC_CALL_TRANSCRIPTS AS
SELECT f.CALL_ID, f.TICKET_ID, f.SUBSCRIBER_ID, f.CHANNEL, f.CALLED_AT, t.TEXT AS TRANSCRIPT,
       f.REASON AS GENERATED_REASON, f.WANTS_TO_LEAVE AS GENERATED_LEAVING, f.VULNERABLE AS GENERATED_VULNERABLE
  FROM TC_CALL_FACTS f JOIN TC_CALL_TEXT t USING (CALL_ID);
COMMENT ON COLUMN TC_CALL_TRANSCRIPTS.GENERATED_REASON IS 'The reason the transcript was written about: the answer key for TC-CX1';
COMMENT ON COLUMN TC_CALL_TRANSCRIPTS.GENERATED_LEAVING IS 'Whether the customer was written as thinking of leaving: answer key for TC-CX1';
COMMENT ON COLUMN TC_CALL_TRANSCRIPTS.GENERATED_VULNERABLE IS 'Whether the customer was written as mentioning a vulnerable circumstance: answer key for TC-CX1';
DROP TABLE IF EXISTS TC_CALL_FACTS;
DROP TABLE IF EXISTS TC_CALL_TEXT;
