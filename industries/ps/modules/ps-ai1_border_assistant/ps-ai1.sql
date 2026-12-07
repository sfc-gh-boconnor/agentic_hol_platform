-- PS-AI1 answer key: a border and revenue assistant. Needs PS-DA1's semantic view (or Fast-forward ps_border_sv).
-- 1. A tool that profiles one company across agencies (called with a literal ID by the agent)
CREATE OR REPLACE FUNCTION AIHOL.AGENTS.PS_COMPANY_PROFILE(COMPANY_REF VARCHAR)
RETURNS VARIANT
COMMENT = 'Agent tool: one company with its freight record and the case records each agency holds (synthetic data)'
AS
$$
    WITH o AS (
        SELECT * FROM AIHOL.PUBLIC_SECTOR.PS_ORGANISATIONS
         WHERE ORG_ID = UPPER(COMPANY_REF) OR ORG_NAME ILIKE COMPANY_REF
         ORDER BY ORG_ID LIMIT 1),
    f AS (
        SELECT COUNT(*) AS CONSIGNMENTS,
               ROUND(100 * SUM(IFF(c.WAS_SCANNED, c.SCANNED_WEIGHT_KG - c.DECLARED_WEIGHT_KG, 0))
                     / NULLIF(SUM(IFF(c.WAS_SCANNED, c.DECLARED_WEIGHT_KG, 0)), 0), 1) AS GAP_PCT,
               COUNT_IF(c.FOUND_NON_COMPLIANT) AS NON_COMPLIANT
          FROM AIHOL.PUBLIC_SECTOR.PS_CONSIGNMENTS c JOIN o ON o.ORG_ID = c.IMPORTER_ORG_ID),
    k AS (
        SELECT OBJECT_AGG(AGENCY, N::VARIANT) AS BY_AGENCY
          FROM (SELECT s.AGENCY, COUNT(*) AS N FROM AIHOL.PUBLIC_SECTOR.PS_CASES s JOIN o ON o.ORG_ID = s.SUBJECT_ID GROUP BY s.AGENCY))
    SELECT COALESCE(
        (SELECT OBJECT_CONSTRUCT('org_id', o.ORG_ID, 'name', o.ORG_NAME, 'type', o.ORG_TYPE,
                'incorporated_on', o.INCORPORATED_ON, 'dissolved_on', o.DISSOLVED_ON,
                'consignments', f.CONSIGNMENTS, 'scanned_weight_gap_pct', f.GAP_PCT,
                'examinations_non_compliant', f.NON_COMPLIANT, 'cases_by_agency', k.BY_AGENCY,
                'note', 'Indicators only: an officer decides any action.')
           FROM o CROSS JOIN f CROSS JOIN k),
        OBJECT_CONSTRUCT('error', 'No company with ID or name ' || COMPANY_REF))::VARIANT
$$;

SELECT AIHOL.AGENTS.PS_COMPANY_PROFILE('Greystone Trading Ltd') AS PROFILE;

-- 2. The agent: duty-gap questions through the semantic view, single companies through the tool
CREATE OR REPLACE AGENT AIHOL.AGENTS.PS_BORDER_ASSISTANT
  COMMENT = 'Agentic HOL - UK public sector border and revenue assistant (PS-AI1). Synthetic data.'
  PROFILE = '{"display_name": "Border and Revenue Assistant", "color": "blue"}'
  FROM SPECIFICATION
  $$
  models:
    orchestration: auto
  instructions:
    response: >
      You support officers and analysts in a joint border and revenue taskforce. Be brief and factual, give money in
      pounds and say which port, commodity, company or month a figure is for. Describe findings as indicators for an
      officer to review, never as proof of wrongdoing: AI recommends, the officer decides. All data is synthetic.
    orchestration: >
      For consignments, duty, duty gap, scanned or declared weight, by port, commodity, origin, importer or month, use
      BorderRevenue. When the user names one company or gives an ID starting ORG, call CompanyProfile.
  tools:
    - tool_spec:
        type: cortex_analyst_text_to_sql
        name: BorderRevenue
        description: Freight consignments, declared and illustrative duty, estimated duty gap and declared against scanned weight by port, commodity, origin region, importer and month.
    - tool_spec:
        type: generic
        name: CompanyProfile
        description: Returns one company by ID (ORG followed by digits) or exact name, with its freight record and the number of case records each agency holds.
        input_schema:
          type: object
          properties:
            company_ref:
              type: string
              description: The company ID, e.g. ORG0013, or its exact name
          required: [company_ref]
  tool_resources:
    BorderRevenue:
      semantic_view: AIHOL.ANALYTICS.PS_BORDER_REVENUE_SV
      execution_environment:
        type: warehouse
        warehouse: AIHOL_WH
    CompanyProfile:
      type: function
      identifier: AIHOL.AGENTS.PS_COMPANY_PROFILE
      execution_environment:
        type: warehouse
        warehouse: AIHOL_WH
  $$;
