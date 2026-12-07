-- UK Public Sector pack: attendee access. Attendees read the synthetic data and build everything else themselves
-- (semantic view in PS-DA1, model in PS-FO1, policies in PS-GOV1): nothing is made for them in advance.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;

GRANT USAGE ON SCHEMA AIHOL.PUBLIC_SECTOR TO ROLE AIHOL_PARTICIPANT;
GRANT SELECT ON ALL TABLES IN SCHEMA AIHOL.PUBLIC_SECTOR TO ROLE AIHOL_PARTICIPANT;
GRANT READ ON STAGE AIHOL.PUBLIC_SECTOR.PS_EXAMINATION_RECORDS TO ROLE AIHOL_PARTICIPANT;
-- the restricted role sees the same tables; PS-GOV1 limits its view of case records by agency (need to know)
GRANT USAGE ON SCHEMA AIHOL.PUBLIC_SECTOR TO ROLE AIHOL_RESTRICTED;
GRANT SELECT ON ALL TABLES IN SCHEMA AIHOL.PUBLIC_SECTOR TO ROLE AIHOL_RESTRICTED;

COMMENT ON TABLE AIHOL.PUBLIC_SECTOR.PS_PERSONS IS 'UK Public Sector pack: 5,000 synthetic people (generated, not real individuals)';
COMMENT ON TABLE AIHOL.PUBLIC_SECTOR.PS_ORGANISATIONS IS 'UK Public Sector pack: 400 invented companies (importers, hauliers, wholesalers, retailers)';
COMMENT ON TABLE AIHOL.PUBLIC_SECTOR.PS_PORTS IS 'UK Public Sector pack: 8 invented ports of entry';
COMMENT ON TABLE AIHOL.PUBLIC_SECTOR.PS_ADDRESSES IS 'UK Public Sector pack: 2,404 invented addresses';
COMMENT ON TABLE AIHOL.PUBLIC_SECTOR.PS_PHONES IS 'UK Public Sector pack: 5,005 synthetic handsets (references only, no numbers)';
COMMENT ON TABLE AIHOL.PUBLIC_SECTOR.PS_VEHICLES IS 'UK Public Sector pack: 1,503 synthetic vehicles (SYN registrations)';
COMMENT ON TABLE AIHOL.PUBLIC_SECTOR.PS_ENTITY_LINKS IS 'UK Public Sector pack: links between people, companies, handsets, vehicles and addresses';
COMMENT ON TABLE AIHOL.PUBLIC_SECTOR.PS_CONSIGNMENTS IS 'UK Public Sector pack: 200,000 synthetic freight consignments, Dec 2025 to Nov 2026 (illustrative duty rates)';
COMMENT ON TABLE AIHOL.PUBLIC_SECTOR.PS_TRAVEL_APPLICATIONS IS 'UK Public Sector pack: 40,000 synthetic travel authorisation applications, 2026';
COMMENT ON TABLE AIHOL.PUBLIC_SECTOR.PS_CASES IS 'UK Public Sector pack: synthetic case records from HMRC, Border Force, Trading Standards and police';
COMMENT ON TABLE AIHOL.PUBLIC_SECTOR.PS_INTEL_NOTES IS 'UK Public Sector pack: 400 officer intelligence notes written by AI at install';
COMMENT ON TABLE AIHOL.PUBLIC_SECTOR.PS_FLOOD_AREAS IS 'UK Public Sector pack: 1,200 invented neighbourhoods with flood risk and community vulnerability';
COMMENT ON TABLE AIHOL.PUBLIC_SECTOR.PS_FLOOD_WARNINGS IS 'UK Public Sector pack: flood warnings per neighbourhood per month, Dec 2024 to Nov 2026';
