// Check my work for the UK Public Sector pack (industries/ps). Each check is ONE read-only statement returning
// OK and DETAIL, run as the app (AIHOL_ADMIN). Build-schema names (ANALYTICS, AGENTS, ML, GOVERNANCE)
// are rewritten to the attendee's own LAB_<USER> database in a multi-user lab.
type Check = { id: string; label: string; sql: string; hint: string; asCaller?: boolean; byUser?: boolean }

const rows = (fqn: string, min = 1) => `SELECT COUNT(*) >= ${min} AS OK, COUNT(*) || ' rows' AS DETAIL FROM ${fqn}`
const show = (showSql: string, what: string) =>
  `${showSql} ->> SELECT COUNT(*) > 0 AS OK, IFF(COUNT(*) > 0, '${what} found', '${what} not found') AS DETAIL FROM $1`

export const CHECKS: Record<string, Check[]> = {
  "PS-DA1": [
    {
      id: "ps_da1_semantic_view",
      label: "Semantic view PS_BORDER_REVENUE_SV created",
      sql: show("SHOW SEMANTIC VIEWS LIKE 'PS_BORDER_REVENUE_SV' IN SCHEMA AIHOL.ANALYTICS", "PS_BORDER_REVENUE_SV"),
      hint: "Paste the semantic view prompt; keep the name PS_BORDER_REVENUE_SV in AIHOL.ANALYTICS.",
    },
    {
      id: "ps_da1_semantic_query",
      label: "PS_BORDER_REVENUE_SV answers the duty gap by port",
      sql: `SELECT COUNT(*) = 8 AND MAX(DUTY_GAP_GBP) > 10000000 AS OK, COUNT(*) || ' ports returned' AS DETAIL FROM SEMANTIC_VIEW(
        AIHOL.ANALYTICS.PS_BORDER_REVENUE_SV DIMENSIONS ports.port_name METRICS consignments.duty_gap_gbp)`,
      hint: "Keep the logical names from the prompt: table ports with dimension port_name, table consignments with metric duty_gap_gbp.",
    },
  ],
  "PS-INV1": [
    {
      id: "ps_inv1_search",
      label: "Cortex Search service PS_INTEL_SEARCH created",
      sql: show("SHOW CORTEX SEARCH SERVICES LIKE 'PS_INTEL_SEARCH' IN SCHEMA AIHOL.ANALYTICS", "PS_INTEL_SEARCH"),
      hint: "Paste the search prompt; name the service AIHOL.ANALYTICS.PS_INTEL_SEARCH.",
    },
    {
      id: "ps_inv1_network",
      label: "The network around the van is in PS_NETWORK_ENTITIES",
      sql: `SELECT COUNT(DISTINCT IFF(k.NETWORK = 'KESTREL', n.ENTITY_ID, NULL)) >= 20 AND COUNT_IF(k.NETWORK = 'DECOY') = 0 AS OK,
        COUNT(*) || ' entities, ' || COUNT(DISTINCT IFF(k.NETWORK = 'KESTREL', n.ENTITY_ID, NULL)) || ' in the planted network' AS DETAIL
        FROM AIHOL.ANALYTICS.PS_NETWORK_ENTITIES n LEFT JOIN AIHOL.PUBLIC_SECTOR.PS_NETWORK_KEY k ON k.ENTITY_ID = n.ENTITY_ID`,
      hint: "Start the walk at the vehicle with registration SYN 0827, follow links both ways up to 6 hops and ignore 'Lives at' links.",
    },
  ],
  "PS-FO1": [
    {
      id: "ps_fo1_features",
      label: "Consignment features built, with examination outcomes",
      sql: `SELECT COUNT(*) >= 190000 AND COUNT_IF(FOUND_NON_COMPLIANT) > 0 AS OK, COUNT(*) || ' consignments, ' || COUNT_IF(FOUND_NON_COMPLIANT) || ' non-compliant' AS DETAIL
        FROM AIHOL.ML.PS_CONSIGNMENT_FEATURES`,
      hint: "Paste the features prompt: one row per consignment with IMPORTER_AGE_DAYS and VALUE_PER_KG.",
    },
    {
      id: "ps_fo1_scored",
      label: "November's unexamined loads scored, decisions left empty",
      sql: `SELECT COUNT(*) >= 10000 AND COUNT(RISK_SCORE) = COUNT(*) AND COUNT(OFFICER_DECISION) = 0 AS OK,
        COUNT(*) || ' loads scored, ' || COUNT(OFFICER_DECISION) || ' decisions recorded' AS DETAIL FROM AIHOL.ML.PS_CONSIGNMENT_RISK`,
      hint: "Train PS_RISK_MODEL on examined loads before 1 November 2026, then paste the scoring prompt. Leave OFFICER_DECISION empty.",
    },
    {
      id: "ps_fo1_records",
      label: "Examination records read into PS_EXAMINATION_FIELDS",
      sql: rows("AIHOL.ANALYTICS.PS_EXAMINATION_FIELDS", 100),
      hint: "Paste the records prompt: one row per PDF on @AIHOL.PUBLIC_SECTOR.PS_EXAMINATION_RECORDS.",
    },
  ],
  "PS-AI1": [
    {
      id: "ps_ai1_profile",
      label: "Function PS_COMPANY_PROFILE created",
      sql: show("SHOW USER FUNCTIONS LIKE 'PS_COMPANY_PROFILE' IN SCHEMA AIHOL.AGENTS", "PS_COMPANY_PROFILE"),
      hint: "Paste the profile prompt; name the function AIHOL.AGENTS.PS_COMPANY_PROFILE.",
    },
    {
      id: "ps_ai1_agent",
      label: "Agent PS_BORDER_ASSISTANT created",
      sql: show("SHOW AGENTS LIKE 'PS_BORDER_ASSISTANT' IN SCHEMA AIHOL.AGENTS", "PS_BORDER_ASSISTANT"),
      hint: "Finish PS-DA1 (the semantic view) or press Fast-forward, then paste the agent prompt.",
    },
  ],
  "PS-GOV1": [
    {
      id: "ps_gov1_policies",
      label: "Row access and masking protect PS_CASE_REGISTER",
      sql: `SELECT COUNT_IF(POLICY_KIND = 'MASKING_POLICY') >= 2 AND COUNT_IF(POLICY_KIND = 'ROW_ACCESS_POLICY') > 0 AS OK,
        COUNT_IF(POLICY_KIND = 'MASKING_POLICY') || ' masked columns; ' || COALESCE(LISTAGG(DISTINCT POLICY_NAME, ', '), 'no policies') AS DETAIL
        FROM TABLE(AIHOL.INFORMATION_SCHEMA.POLICY_REFERENCES(REF_ENTITY_NAME => 'AIHOL.GOVERNANCE.PS_CASE_REGISTER', REF_ENTITY_DOMAIN => 'TABLE'))`,
      hint: "Paste the row access prompt (by agency) and the masking prompt (SUBJECT_NAME and SUBJECT_DOB).",
    },
  ],
  "PS-DG1": [
    {
      id: "ps_dg1_priority",
      label: "Flood priority list built with planning gaps flagged",
      sql: `SELECT COUNT(*) >= 400 AND COUNT_IF(PLANNING_GAP) BETWEEN 50 AND 200 AS OK,
        COUNT(*) || ' areas, ' || COUNT_IF(PLANNING_GAP) || ' planning gaps' AS DETAIL FROM AIHOL.ANALYTICS.PS_FLOOD_PRIORITY`,
      hint: "Paste the priority prompt: High and Medium risk areas, with PLANNING_GAP for high risk, undefended, no plan and vulnerability of 60 or more.",
    },
  ],
}

export const PREREQS: Record<string, Check[]> = {
  "PS-AI1": [
    {
      id: "ps_ai1_needs_sv",
      label: "PS-DA1's semantic view PS_BORDER_REVENUE_SV exists",
      sql: show("SHOW SEMANTIC VIEWS LIKE 'PS_BORDER_REVENUE_SV' IN SCHEMA AIHOL.ANALYTICS", "PS_BORDER_REVENUE_SV"),
      hint: "Finish PS-DA1 first, or press Fast-forward to build it.",
    },
  ],
}
