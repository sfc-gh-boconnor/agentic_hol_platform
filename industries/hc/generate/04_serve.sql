-- Healthcare pack: attendee access. Attendees read the trust's data and build everything else
-- themselves (semantic view in HC-OPS1, policies in HC-GOV1): nothing is made for them in advance.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;

GRANT USAGE ON SCHEMA AIHOL.HEALTHCARE TO ROLE AIHOL_PARTICIPANT;
GRANT SELECT ON ALL TABLES IN SCHEMA AIHOL.HEALTHCARE TO ROLE AIHOL_PARTICIPANT;
GRANT READ ON STAGE AIHOL.HEALTHCARE.HC_REFERRALS TO ROLE AIHOL_PARTICIPANT;
-- the restricted role sees the same tables; HC-GOV1 masks and filters its view of patients
GRANT USAGE ON SCHEMA AIHOL.HEALTHCARE TO ROLE AIHOL_RESTRICTED;
GRANT SELECT ON ALL TABLES IN SCHEMA AIHOL.HEALTHCARE TO ROLE AIHOL_RESTRICTED;

COMMENT ON TABLE AIHOL.HEALTHCARE.HC_PATIENTS IS 'Healthcare pack: 30,000 synthetic patients (generated, not real people; SYN- hospital numbers are not NHS numbers)';
COMMENT ON TABLE AIHOL.HEALTHCARE.HC_HOSPITALS IS 'Healthcare pack: 5 hospitals of an invented trust';
COMMENT ON TABLE AIHOL.HEALTHCARE.HC_WARDS IS 'Healthcare pack: 50 wards, one per specialty per hospital, with bed numbers';
COMMENT ON TABLE AIHOL.HEALTHCARE.HC_ADMISSIONS IS 'Healthcare pack: 120,000 admissions, January 2025 to November 2026, with discharge and 30-day readmission';
COMMENT ON TABLE AIHOL.HEALTHCARE.HC_BED_OCCUPANCY IS 'Healthcare pack: midnight bed census, one row per ward per day from February 2025';
COMMENT ON TABLE AIHOL.HEALTHCARE.HC_OUTPATIENT_APPOINTMENTS IS 'Healthcare pack: 150,000 outpatient appointments with did-not-attend';
COMMENT ON TABLE AIHOL.HEALTHCARE.HC_PATIENT_CONDITIONS IS 'Healthcare pack: long-term conditions, one row per patient per condition';
COMMENT ON TABLE AIHOL.HEALTHCARE.HC_DISCHARGE_SUMMARIES IS 'Healthcare pack: 400 discharge summaries written by AI at install (no names, dates of birth or addresses)';
COMMENT ON TABLE AIHOL.HEALTHCARE.HC_SPECIALTIES IS 'Healthcare pack: 10 specialties and their common reasons for admission';
COMMENT ON TABLE AIHOL.HEALTHCARE.HC_REFERRAL_KEY IS 'Healthcare pack: which GP referral letter PDF is which (answer key for HC-CA1)';
