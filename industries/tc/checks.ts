// Check my work for the telco pack (industries/tc). Each check is ONE read-only statement returning
// OK and DETAIL, run as the app (AIHOL_ADMIN). Build-schema names (ANALYTICS, AGENTS, ML, GOVERNANCE)
// are rewritten to the attendee's own LAB_<USER> database in a multi-user lab.
type Check = { id: string; label: string; sql: string; hint: string; asCaller?: boolean; byUser?: boolean }

const show = (showSql: string, what: string) =>
  `${showSql} ->> SELECT COUNT(*) > 0 AS OK, IFF(COUNT(*) > 0, '${what} found', '${what} not found') AS DETAIL FROM $1`

export const CHECKS: Record<string, Check[]> = {
  "TC-NO1": [
    {
      id: "tc_no1_alerts",
      label: "Degrading sites flagged in TC_SITE_ALERTS, ahead of their outages",
      sql: `SELECT COUNT(DISTINCT a.SITE_ID) >= 20 AND COUNT(DISTINCT o.OUTAGE_ID) >= 20 AS OK,
              COUNT(DISTINCT a.SITE_ID) || ' sites flagged, ' || COUNT(DISTINCT o.OUTAGE_ID) || ' outages warned up to 72 hours ahead' AS DETAIL
            FROM AIHOL.ANALYTICS.TC_SITE_ALERTS a
            LEFT JOIN AIHOL.TELCO.TC_OUTAGES o
              ON o.SITE_ID = a.SITE_ID AND a.HOUR_TS BETWEEN DATEADD(hour, -72, o.STARTED_AT) AND o.STARTED_AT`,
      hint: "Paste the alerts prompt: one row per SITE_ID and HOUR_TS where the dropped-call rate is more than 3 standard deviations above that site's previous 7 days.",
    },
    {
      id: "tc_no1_semantic_view",
      label: "Semantic view TC_NETWORK_SV answers dropped calls by region",
      sql: `SELECT COUNT(*) = 10 AS OK, COUNT(*) || ' regions returned' AS DETAIL FROM SEMANTIC_VIEW(
              AIHOL.ANALYTICS.TC_NETWORK_SV DIMENSIONS sites.region METRICS kpis.avg_dropped_call_rate)`,
      hint: "Keep the logical names from the prompt: table sites with dimension region, table kpis with metric avg_dropped_call_rate.",
    },
  ],
  "TC-DS1": [
    {
      id: "tc_ds1_features",
      label: "Subscriber features built, with churners labelled",
      sql: `SELECT COUNT(*) >= 19000 AND COUNT_IF(CHURNED) BETWEEN 1500 AND 3500 AS OK,
              COUNT(*) || ' subscribers, ' || COUNT_IF(CHURNED) || ' churned' AS DETAIL
            FROM AIHOL.ML.TC_SUBSCRIBER_FEATURES`,
      hint: "Paste the features prompt; one row per SUBSCRIBER_ID with CHURNED from AIHOL.TELCO.TC_SUBSCRIBERS.",
    },
    {
      id: "tc_ds1_scored",
      label: "Every subscriber has a churn probability",
      sql: `SELECT COUNT(*) >= 19000 AND COUNT(CHURN_PROBABILITY) = COUNT(*) AS OK, COUNT(*) || ' subscribers scored' AS DETAIL
            FROM AIHOL.ML.TC_CHURN_SCORES`,
      hint: "Train TC_CHURN_MODEL, then paste the scoring prompt.",
    },
  ],
  "TC-CX1": [
    {
      id: "tc_cx1_insights",
      label: "Every call scored in TC_CALL_INSIGHTS",
      sql: `SELECT COUNT(*) >= 400 AND COUNT(REASON) >= 400 AND COUNT_IF(VULNERABLE) > 0 AS OK,
              COUNT(*) || ' calls, ' || COUNT(DISTINCT REASON) || ' reasons, ' || COUNT_IF(VULNERABLE) || ' vulnerable' AS DETAIL
            FROM AIHOL.ANALYTICS.TC_CALL_INSIGHTS`,
      hint: "Paste the scoring prompt: the table needs SENTIMENT, REASON, THINKING_OF_LEAVING and VULNERABLE for all 400 calls.",
    },
    {
      id: "tc_cx1_bills",
      label: "Bill PDFs read into TC_BILL_FIELDS",
      sql: `SELECT COUNT(*) >= 100 AS OK, COUNT(*) || ' bills read' AS DETAIL FROM AIHOL.ANALYTICS.TC_BILL_FIELDS`,
      hint: "Paste the bills prompt: one row per PDF on @AIHOL.TELCO.TC_BILL_PDFS.",
    },
  ],
  "TC-AI1": [
    {
      id: "tc_ai1_tool",
      label: "Function TC_SITE_HEALTH returns a site",
      sql: `SELECT AIHOL.AGENTS.TC_SITE_HEALTH('CS0196'):site_id::VARCHAR = 'CS0196' AS OK,
              COALESCE(AIHOL.AGENTS.TC_SITE_HEALTH('CS0196'):site_name::VARCHAR, 'no site returned') AS DETAIL`,
      hint: "Paste the function prompt; name the argument SITE_CODE so it doesn't clash with the SITE_ID column.",
    },
    {
      id: "tc_ai1_agent",
      label: "Agent TC_NETWORK_ASSISTANT created",
      sql: show("SHOW AGENTS LIKE 'TC_NETWORK_ASSISTANT' IN SCHEMA AIHOL.AGENTS", "TC_NETWORK_ASSISTANT"),
      hint: "Finish TC-NO1 (the semantic view) or press Fast-forward, then paste the agent prompt.",
    },
  ],
  "TC-GOV1": [
    {
      id: "tc_gov1_policies",
      label: "Masking and row access policies protect TC_SUBSCRIBERS",
      sql: `SELECT COUNT_IF(POLICY_KIND = 'MASKING_POLICY') >= 3 AND COUNT_IF(POLICY_KIND = 'ROW_ACCESS_POLICY') > 0 AS OK,
              COALESCE(LISTAGG(DISTINCT POLICY_NAME, ', '), 'no policies') AS DETAIL
            FROM TABLE(AIHOL.INFORMATION_SCHEMA.POLICY_REFERENCES(REF_ENTITY_NAME => 'AIHOL.GOVERNANCE.TC_SUBSCRIBERS', REF_ENTITY_DOMAIN => 'TABLE'))`,
      hint: "Paste the masking prompt (email, phone, address and date of birth) and the consent prompt.",
    },
  ],
}

export const PREREQS: Record<string, Check[]> = {
  "TC-AI1": [
    {
      id: "tc_ai1_needs_sv",
      label: "TC-NO1's semantic view TC_NETWORK_SV exists",
      sql: show("SHOW SEMANTIC VIEWS LIKE 'TC_NETWORK_SV' IN SCHEMA AIHOL.ANALYTICS", "TC_NETWORK_SV"),
      hint: "Finish TC-NO1 first, or press Fast-forward to build it.",
    },
  ],
}
