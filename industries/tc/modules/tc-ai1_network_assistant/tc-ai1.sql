-- TC-AI1 answer key
-- 1. A tool that reports one site's health: last 24 hours against its November average, and its outages
CREATE OR REPLACE FUNCTION AIHOL.AGENTS.TC_SITE_HEALTH(SITE_CODE VARCHAR)
RETURNS VARIANT
COMMENT = 'Agent tool: one cell site, its last 24 hours against its November average, and its outages'
AS
$$
    SELECT COALESCE(ARRAY_AGG(OBJECT_CONSTRUCT(
               'site_id', s.SITE_ID, 'site_name', s.SITE_NAME, 'region', s.REGION, 'technology', s.TECHNOLOGY,
               'vendor', s.VENDOR,
               'dropped_call_rate_last_24h', k.DCR_24H, 'dropped_call_rate_november', k.DCR_MONTH,
               'throughput_mbps_last_24h', k.TP_24H, 'throughput_mbps_november', k.TP_MONTH,
               'outages_in_november', COALESCE(o.OUTAGES, 0), 'last_outage', o.LAST_OUTAGE))[0],
             OBJECT_CONSTRUCT('error', 'No cell site with ID ' || SITE_CODE))
      FROM AIHOL.TELCO.TC_CELL_SITES s
      JOIN (SELECT SITE_ID,
                   ROUND(AVG(IFF(HOUR_TS >= '2026-11-30', DROPPED_CALL_RATE_PCT, NULL)), 2) AS DCR_24H,
                   ROUND(AVG(DROPPED_CALL_RATE_PCT), 2) AS DCR_MONTH,
                   ROUND(AVG(IFF(HOUR_TS >= '2026-11-30', DL_THROUGHPUT_MBPS, NULL)), 1) AS TP_24H,
                   ROUND(AVG(DL_THROUGHPUT_MBPS), 1) AS TP_MONTH
              FROM AIHOL.TELCO.TC_NETWORK_KPIS GROUP BY 1) k USING (SITE_ID)
      LEFT JOIN (SELECT SITE_ID, COUNT(*) AS OUTAGES,
                        MAX(STARTED_AT)::VARCHAR || ' (' || MAX_BY(CAUSE, STARTED_AT) || ')' AS LAST_OUTAGE
                   FROM AIHOL.TELCO.TC_OUTAGES GROUP BY 1) o ON o.SITE_ID = s.SITE_ID
     WHERE s.SITE_ID = UPPER(SITE_CODE)
$$;

-- CS0196 had the latest outage of the month (overheating, 28 November)
SELECT AIHOL.AGENTS.TC_SITE_HEALTH('CS0196') AS HEALTH;

-- 2. The agent: network questions through the semantic view, single sites through the tool
CREATE OR REPLACE AGENT AIHOL.AGENTS.TC_NETWORK_ASSISTANT
  COMMENT = 'Agentic HOL - telco network assistant (TC-AI1)'
  PROFILE = '{"display_name": "Network Assistant", "color": "purple"}'
  FROM SPECIFICATION
  $$
  models:
    orchestration: auto
  instructions:
    response: >
      You help Brightwave Telecom's network operations and regional managers. Be brief, give
      dropped-call rates as percentages, and say which region, site or day a figure is for.
    orchestration: >
      For dropped calls, throughput, latency, availability, call attempts or outages by region,
      technology, vendor, site type, cause or day, use NetworkHealth.
      If the user gives a cell site ID (CS followed by four digits), call SiteHealth.
  tools:
    - tool_spec:
        type: cortex_analyst_text_to_sql
        name: NetworkHealth
        description: Brightwave network KPIs for November 2026 (dropped-call rate, throughput, latency, availability, call attempts) and outages (count, customers affected, cause) by region, technology, vendor, site type and day.
    - tool_spec:
        type: generic
        name: SiteHealth
        description: Returns one cell site by ID with its last 24 hours against its November average, and its outages.
        input_schema:
          type: object
          properties:
            site_code:
              type: string
              description: The cell site ID, e.g. CS0123
          required: [site_code]
  tool_resources:
    NetworkHealth:
      semantic_view: AIHOL.ANALYTICS.TC_NETWORK_SV
      execution_environment:
        type: warehouse
        warehouse: AIHOL_WH
    SiteHealth:
      type: function
      identifier: AIHOL.AGENTS.TC_SITE_HEALTH
      execution_environment:
        type: warehouse
        warehouse: AIHOL_WH
  $$;
