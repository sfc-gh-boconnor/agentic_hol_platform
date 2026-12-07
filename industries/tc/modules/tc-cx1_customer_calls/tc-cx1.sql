-- TC-CX1 answer key
-- 1. Score every transcript once with AI SQL
CREATE OR REPLACE TABLE AIHOL.ANALYTICS.TC_CALL_INSIGHTS AS
SELECT CALL_ID, SUBSCRIBER_ID, CHANNEL, TRANSCRIPT,
       AI_SENTIMENT(TRANSCRIPT):categories[0]:sentiment::VARCHAR AS SENTIMENT,
       AI_CLASSIFY(TRANSCRIPT, ['network coverage', 'price rise', 'billing query', 'broadband speed',
                                'device fault', 'roaming charges', 'plan change']):labels[0]::VARCHAR AS REASON,
       AI_FILTER(PROMPT('Does the customer say they are thinking of leaving Brightwave? {0}', TRANSCRIPT)) AS THINKING_OF_LEAVING,
       AI_FILTER(PROMPT('Does the customer mention a vulnerable circumstance such as bereavement, illness, disability, caring responsibilities or money worries? {0}', TRANSCRIPT)) AS VULNERABLE
  FROM AIHOL.TELCO.TC_CALL_TRANSCRIPTS;

-- 2. Accuracy against the facts each transcript was written from
SELECT ROUND(AVG(IFF(i.REASON = t.GENERATED_REASON, 1, 0)) * 100, 1) AS PCT_REASON_MATCH,
       ROUND(AVG(IFF(i.THINKING_OF_LEAVING = t.GENERATED_LEAVING, 1, 0)) * 100, 1) AS PCT_LEAVING_MATCH,
       ROUND(AVG(IFF(i.VULNERABLE = t.GENERATED_VULNERABLE, 1, 0)) * 100, 1) AS PCT_VULNERABLE_MATCH,
       COUNT_IF(i.VULNERABLE) AS VULNERABLE_FOUND, COUNT_IF(t.GENERATED_VULNERABLE) AS VULNERABLE_KEY
  FROM AIHOL.ANALYTICS.TC_CALL_INSIGHTS i JOIN AIHOL.TELCO.TC_CALL_TRANSCRIPTS t USING (CALL_ID);

-- 3. Why do customers who want to leave call, and what do they say?
SELECT REASON, COUNT(*) AS CALLS, COUNT_IF(THINKING_OF_LEAVING) AS THINKING_OF_LEAVING,
       COUNT_IF(SENTIMENT = 'negative') AS NEGATIVE,
       AI_AGG(IFF(THINKING_OF_LEAVING, TRANSCRIPT, NULL), 'In one sentence, why are these customers thinking of leaving?') AS WHY_LEAVING
  FROM AIHOL.ANALYTICS.TC_CALL_INSIGHTS GROUP BY 1 ORDER BY THINKING_OF_LEAVING DESC;

-- 4. Read the bill PDFs and check them against billing
CREATE OR REPLACE TABLE AIHOL.ANALYTICS.TC_BILL_FIELDS AS
SELECT RELATIVE_PATH AS FILE_NAME,
       AI_EXTRACT(TO_FILE('@AIHOL.TELCO.TC_BILL_PDFS', RELATIVE_PATH),
                  {'account': 'account number', 'total': 'total due in pounds, number only',
                   'price_change': 'annual price change in pounds, number only, 0 if none'}) AS FIELDS
  FROM DIRECTORY(@AIHOL.TELCO.TC_BILL_PDFS);

SELECT COUNT(*) AS BILLS,
       COUNT_IF(ABS(TRY_TO_NUMBER(f.FIELDS:response:total::VARCHAR, 10, 2) - b.TOTAL_GBP) < 0.01) AS TOTAL_MATCHES,
       COUNT_IF(ABS(TRY_TO_NUMBER(f.FIELDS:response:price_change::VARCHAR, 10, 2) - b.PRICE_RISE_GBP) < 0.01) AS PRICE_CHANGE_MATCHES
  FROM AIHOL.ANALYTICS.TC_BILL_FIELDS f
  JOIN AIHOL.TELCO.TC_BILL_KEY k USING (FILE_NAME)
  JOIN AIHOL.TELCO.TC_BILLS b USING (BILL_ID);
