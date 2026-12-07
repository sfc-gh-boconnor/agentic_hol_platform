// Check my work for the manufacturing pack (industries/mf). Each check is ONE read-only statement returning
// OK and DETAIL, run as the app (AIHOL_ADMIN). Build-schema names (ANALYTICS, AGENTS, ML, GOVERNANCE)
// are rewritten to the attendee's own LAB_<USER> database in a multi-user lab.
type Check = { id: string; label: string; sql: string; hint: string; asCaller?: boolean; byUser?: boolean }

const rows = (fqn: string, min = 1) => `SELECT COUNT(*) >= ${min} AS OK, COUNT(*) || ' rows' AS DETAIL FROM ${fqn}`
const show = (showSql: string, what: string) =>
  `${showSql} ->> SELECT COUNT(*) > 0 AS OK, IFF(COUNT(*) > 0, '${what} found', '${what} not found') AS DETAIL FROM $1`

export const CHECKS: Record<string, Check[]> = {
  "MF-RE1": [
    {
      id: "mf_re1_features",
      label: "Machine-day features built, with failures labelled",
      sql: `SELECT COUNT(*) >= 40000 AND COUNT_IF(FAILS_NEXT_7D) > 0 AS OK, COUNT(*) || ' machine-days, ' || COUNT_IF(FAILS_NEXT_7D) || ' before a failure' AS DETAIL
            FROM AIHOL.ML.MF_MACHINE_DAY_FEATURES`,
      hint: "Paste the features prompt; FAILS_NEXT_7D is TRUE when the machine fails on the reading day or within the 7 days after.",
    },
    {
      id: "mf_re1_scored",
      label: "Every machine has a failure probability",
      sql: `SELECT COUNT(*) >= 300 AND COUNT(FAILURE_PROBABILITY) = COUNT(*) AS OK,
                   COUNT(*) || ' machines scored, ' || COUNT_IF(FAILURE_PROBABILITY >= 0.5) || ' at risk' AS DETAIL
            FROM AIHOL.ML.MF_FAILURE_RISK`,
      hint: "Train MF_FAILURE_MODEL, then paste the scoring prompt for 30 November 2026.",
    },
  ],
  "MF-SC1": [
    {
      id: "mf_sc1_semantic_view",
      label: "Semantic view MF_SUPPLY_SV created",
      sql: show("SHOW SEMANTIC VIEWS LIKE 'MF_SUPPLY_SV' IN SCHEMA AIHOL.ANALYTICS", "MF_SUPPLY_SV"),
      hint: "Paste the semantic view prompt; keep the name MF_SUPPLY_SV in AIHOL.ANALYTICS.",
    },
    {
      id: "mf_sc1_semantic_query",
      label: "MF_SUPPLY_SV answers late rate by ship mode",
      sql: `SELECT COUNT(*) >= 3 AND MAX(LATE_RATE) > 0 AS OK, COUNT(*) || ' ship modes returned' AS DETAIL FROM SEMANTIC_VIEW(
              AIHOL.ANALYTICS.MF_SUPPLY_SV DIMENSIONS suppliers.ship_mode METRICS purchase_orders.late_rate)`,
      hint: "Keep the logical names from the prompt: table suppliers with dimension ship_mode, table purchase_orders with metric late_rate.",
    },
  ],
  "MF-AI1": [
    {
      id: "mf_ai1_inspections",
      label: "Inspection reports read into MF_INSPECTION_FIELDS",
      sql: rows("AIHOL.ANALYTICS.MF_INSPECTION_FIELDS", 100),
      hint: "Paste the inspection prompt: one row per PDF on @AIHOL.MANUFACTURING.MF_INSPECTIONS.",
    },
    {
      id: "mf_ai1_agent",
      label: "Agent MF_PLANT_ASSISTANT created",
      sql: show("SHOW AGENTS LIKE 'MF_PLANT_ASSISTANT' IN SCHEMA AIHOL.AGENTS", "MF_PLANT_ASSISTANT"),
      hint: "Finish MF-SC1 (the semantic view), then paste the agent prompt.",
    },
  ],
  "MF-DA1": [
    {
      id: "mf_da1_insights",
      label: "Every technician note classified in MF_NOTE_INSIGHTS",
      sql: `SELECT COUNT(*) >= 400 AND COUNT(ISSUE) >= 400 AS OK, COUNT(*) || ' notes, ' || COUNT(DISTINCT ISSUE) || ' issues' AS DETAIL
            FROM AIHOL.ANALYTICS.MF_NOTE_INSIGHTS`,
      hint: "Paste the classification prompt: the table needs an ISSUE and EARLY_WARNING for all 400 notes.",
    },
  ],
  "MF-GOV1": [
    {
      id: "mf_gov1_policies",
      label: "Masking and row access policies protect MF_SUPPLIERS",
      sql: `SELECT COUNT_IF(POLICY_KIND = 'MASKING_POLICY') >= 3 AND COUNT_IF(POLICY_KIND = 'ROW_ACCESS_POLICY') > 0 AS OK,
                   COALESCE(LISTAGG(DISTINCT POLICY_NAME, ', '), 'no policies') AS DETAIL
            FROM TABLE(AIHOL.INFORMATION_SCHEMA.POLICY_REFERENCES(REF_ENTITY_NAME => 'AIHOL.GOVERNANCE.MF_SUPPLIERS', REF_ENTITY_DOMAIN => 'TABLE'))`,
      hint: "Paste the masking prompt (contact name, email, phone and contract value) and the NDA prompt.",
    },
  ],
}

export const PREREQS: Record<string, Check[]> = {
  "MF-AI1": [
    {
      id: "mf_ai1_needs_sv",
      label: "MF-SC1's semantic view MF_SUPPLY_SV exists",
      sql: show("SHOW SEMANTIC VIEWS LIKE 'MF_SUPPLY_SV' IN SCHEMA AIHOL.ANALYTICS", "MF_SUPPLY_SV"),
      hint: "Finish MF-SC1 first, or press Fast-forward to build it.",
    },
  ],
}
