-- =====================================================
-- UK PUBLIC SECTOR PACK - CATCH-UP SCRIPT
-- BORDER REVENUE SEMANTIC VIEW (what PS-DA1 builds)
-- Run by the Fast-forward button when an attendee skipped PS-DA1 and needs PS_BORDER_REVENUE_SV (PS-AI1).
-- Safe to re-run. Keep in step with modules/ps-da1_duty_gap/ps-da1.sql.
-- =====================================================
USE ROLE {{ LAB_ROLE }};
USE SECONDARY ROLES NONE;   -- see exactly what an attendee sees
USE WAREHOUSE AIHOL_WH;
USE SCHEMA {{ LAB_DB }}.ANALYTICS;

CALL AIHOL.LAB.CATCHUP_STEP(1, 1, 'Building the border revenue semantic view');
CREATE OR REPLACE SEMANTIC VIEW {{ LAB_DB }}.ANALYTICS.PS_BORDER_REVENUE_SV
  TABLES (
    consignments AS AIHOL.PUBLIC_SECTOR.PS_CONSIGNMENTS PRIMARY KEY (CONSIGNMENT_ID) WITH SYNONYMS = ('loads', 'freight', 'imports') COMMENT = 'One row per freight consignment (synthetic)',
    ports AS AIHOL.PUBLIC_SECTOR.PS_PORTS PRIMARY KEY (PORT_ID) WITH SYNONYMS = ('ports of entry', 'border points') COMMENT = 'One row per port of entry',
    importers AS AIHOL.PUBLIC_SECTOR.PS_ORGANISATIONS PRIMARY KEY (ORG_ID) WITH SYNONYMS = ('companies', 'traders') COMMENT = 'One row per company'
  )
  RELATIONSHIPS (
    consignment_port AS consignments (PORT_ID) REFERENCES ports,
    consignment_importer AS consignments (IMPORTER_ORG_ID) REFERENCES importers
  )
  FACTS (
    consignments.declared_weight_kg AS DECLARED_WEIGHT_KG,
    consignments.scanned_weight_kg AS SCANNED_WEIGHT_KG,
    consignments.excess_duty_gbp AS IFF(WAS_SCANNED AND SCANNED_WEIGHT_KG > DECLARED_WEIGHT_KG, (SCANNED_WEIGHT_KG - DECLARED_WEIGHT_KG) * DUTY_RATE_PER_KG, 0)
      COMMENT = 'Duty on the weight the scanner saw above the declaration (illustrative rates)'
  )
  DIMENSIONS (
    ports.port_name AS PORT_NAME, ports.port_mode AS MODE, ports.port_region AS REGION,
    consignments.commodity AS COMMODITY, consignments.origin_region AS ORIGIN_REGION,
    consignments.arrival_month AS DATE_TRUNC('month', ARRIVED_ON),
    importers.importer_name AS ORG_NAME, importers.importer_id AS ORG_ID
  )
  METRICS (
    consignments.consignment_count AS COUNT(CONSIGNMENT_ID),
    consignments.scanned_consignments AS SUM(IFF(WAS_SCANNED, 1, 0)),
    consignments.declared_duty_gbp AS SUM(DUTY_DECLARED_GBP) WITH SYNONYMS = ('duty declared'),
    consignments.duty_gap_gbp AS SUM(consignments.excess_duty_gbp) WITH SYNONYMS = ('duty gap', 'missing duty', 'revenue at risk'),
    consignments.weight_gap_pct AS 100 * SUM(IFF(WAS_SCANNED, SCANNED_WEIGHT_KG - DECLARED_WEIGHT_KG, 0)) / NULLIF(SUM(IFF(WAS_SCANNED, DECLARED_WEIGHT_KG, 0)), 0)
      WITH SYNONYMS = ('declared against scanned', 'under-declaration') COMMENT = 'Scanned weight above declared, as a percentage of declared, scanned loads only'
  )
  COMMENT = 'Border revenue: one definition of the duty gap, declared against scanned weight (PS-DA1). Synthetic data.';
