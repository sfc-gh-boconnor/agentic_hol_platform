-- Telco pack: attendee access. Attendees read the telco data and build everything else
-- themselves (alerts and semantic view in TC-NO1, masking in TC-GOV1): nothing is made for them in advance.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;

GRANT USAGE ON SCHEMA AIHOL.TELCO TO ROLE AIHOL_PARTICIPANT;
GRANT SELECT ON ALL TABLES IN SCHEMA AIHOL.TELCO TO ROLE AIHOL_PARTICIPANT;
GRANT READ ON STAGE AIHOL.TELCO.TC_BILL_PDFS TO ROLE AIHOL_PARTICIPANT;
-- the restricted role sees the same tables; TC-GOV1 masks its view of subscriber personal data
GRANT USAGE ON SCHEMA AIHOL.TELCO TO ROLE AIHOL_RESTRICTED;
GRANT SELECT ON ALL TABLES IN SCHEMA AIHOL.TELCO TO ROLE AIHOL_RESTRICTED;

COMMENT ON TABLE AIHOL.TELCO.TC_CELL_SITES IS 'Telco pack: 400 Brightwave Telecom cell sites across UK regions';
COMMENT ON TABLE AIHOL.TELCO.TC_NETWORK_KPIS IS 'Telco pack: hourly KPIs per cell site, November 2026 (288,000 rows)';
COMMENT ON TABLE AIHOL.TELCO.TC_OUTAGES IS 'Telco pack: one row per site outage, November 2026';
COMMENT ON TABLE AIHOL.TELCO.TC_PLANS IS 'Telco pack: 8 mobile, broadband and bundle plans';
COMMENT ON TABLE AIHOL.TELCO.TC_SUBSCRIBERS IS 'Telco pack: 20,000 synthetic subscribers (generated, not real people); CHURNED = gave notice in November 2026';
COMMENT ON TABLE AIHOL.TELCO.TC_USAGE_MONTHLY IS 'Telco pack: monthly usage per subscriber, June to October 2026';
COMMENT ON TABLE AIHOL.TELCO.TC_BILLS IS 'Telco pack: monthly bills per subscriber, June to October 2026 (price rise from July)';
COMMENT ON TABLE AIHOL.TELCO.TC_SUPPORT_TICKETS IS 'Telco pack: support tickets, June to November 2026';
COMMENT ON TABLE AIHOL.TELCO.TC_CALL_TRANSCRIPTS IS 'Telco pack: 400 call and chat transcripts written by AI at install';
