-- Manufacturing pack: attendee access. Attendees read the manufacturing data and build everything
-- else themselves (semantic view in MF-SC1, masking in MF-GOV1): nothing is made for them in advance.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;

GRANT USAGE ON SCHEMA AIHOL.MANUFACTURING TO ROLE AIHOL_PARTICIPANT;
GRANT SELECT ON ALL TABLES IN SCHEMA AIHOL.MANUFACTURING TO ROLE AIHOL_PARTICIPANT;
GRANT READ ON STAGE AIHOL.MANUFACTURING.MF_INSPECTIONS TO ROLE AIHOL_PARTICIPANT;
-- the restricted role sees the same tables; MF-GOV1 protects its view of supplier commercial data
GRANT USAGE ON SCHEMA AIHOL.MANUFACTURING TO ROLE AIHOL_RESTRICTED;
GRANT SELECT ON ALL TABLES IN SCHEMA AIHOL.MANUFACTURING TO ROLE AIHOL_RESTRICTED;

COMMENT ON TABLE AIHOL.MANUFACTURING.MF_PLANTS IS 'Manufacturing pack: 6 plants across the UK (invented names)';
COMMENT ON TABLE AIHOL.MANUFACTURING.MF_LINES IS 'Manufacturing pack: 24 production lines with hourly revenue';
COMMENT ON TABLE AIHOL.MANUFACTURING.MF_MACHINES IS 'Manufacturing pack: 300 machines on the lines';
COMMENT ON TABLE AIHOL.MANUFACTURING.MF_SENSOR_READINGS IS 'Manufacturing pack: daily vibration, temperature, pressure and runtime per machine, June to November 2026';
COMMENT ON TABLE AIHOL.MANUFACTURING.MF_FAILURES IS 'Manufacturing pack: unplanned machine failures with mode, downtime and repair cost';
COMMENT ON TABLE AIHOL.MANUFACTURING.MF_TECHNICIANS IS 'Manufacturing pack: 60 synthetic maintenance technicians (generated, not real people)';
COMMENT ON TABLE AIHOL.MANUFACTURING.MF_SUPPLIERS IS 'Manufacturing pack: 40 suppliers (invented names) with contacts and commercial terms';
COMMENT ON TABLE AIHOL.MANUFACTURING.MF_PARTS IS 'Manufacturing pack: 600 parts and spares, one supplier each';
COMMENT ON TABLE AIHOL.MANUFACTURING.MF_PURCHASE_ORDERS IS 'Manufacturing pack: 30,000 purchase orders with promised and delivered dates';
COMMENT ON TABLE AIHOL.MANUFACTURING.MF_WORK_ORDERS IS 'Manufacturing pack: corrective and planned maintenance work orders';
COMMENT ON TABLE AIHOL.MANUFACTURING.MF_TECHNICIAN_NOTES IS 'Manufacturing pack: 400 technician notes written by AI at install';
