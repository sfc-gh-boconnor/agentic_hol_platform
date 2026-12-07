// Check my work for the healthcare pack (industries/hc). Each check is ONE read-only statement returning
// OK and DETAIL, run as the app (AIHOL_ADMIN). Build-schema names (ANALYTICS, AGENTS, ML, GOVERNANCE)
// are rewritten to the attendee's own LAB_<USER> database in a multi-user lab.
type Check = { id: string; label: string; sql: string; hint: string; asCaller?: boolean; byUser?: boolean }

const rows = (fqn: string, min = 1) => `SELECT COUNT(*) >= ${min} AS OK, COUNT(*) || ' rows' AS DETAIL FROM ${fqn}`
const show = (showSql: string, what: string) =>
  `${showSql} ->> SELECT COUNT(*) > 0 AS OK, IFF(COUNT(*) > 0, '${what} found', '${what} not found') AS DETAIL FROM $1`

export const CHECKS: Record<string, Check[]> = {
  "HC-OPS1": [
    {
      id: "hc_ops1_semantic_view",
      label: "Semantic view HC_PATIENT_FLOW_SV created",
      sql: show("SHOW SEMANTIC VIEWS LIKE 'HC_PATIENT_FLOW_SV' IN SCHEMA AIHOL.ANALYTICS", "HC_PATIENT_FLOW_SV"),
      hint: "Paste the semantic view prompt; keep the name HC_PATIENT_FLOW_SV in AIHOL.ANALYTICS.",
    },
    {
      id: "hc_ops1_semantic_query",
      label: "HC_PATIENT_FLOW_SV answers bed occupancy by specialty",
      sql: `SELECT COUNT(*) >= 10 AND MAX(BED_OCCUPANCY_PCT) > 50 AS OK, COUNT(*) || ' specialties returned' AS DETAIL FROM SEMANTIC_VIEW(
              AIHOL.ANALYTICS.HC_PATIENT_FLOW_SV DIMENSIONS wards.specialty METRICS occupancy.bed_occupancy_pct)`,
      hint: "Keep the logical names from the prompt: table wards with dimension specialty, table occupancy with metric bed_occupancy_pct.",
    },
  ],
  "HC-DS1": [
    {
      id: "hc_ds1_features",
      label: "Discharge features built, with readmissions labelled",
      sql: `SELECT COUNT(*) >= 40000 AND COUNT_IF(READMITTED) > 0 AS OK, COUNT(*) || ' discharges, ' || COUNT_IF(READMITTED) || ' readmitted' AS DETAIL
            FROM AIHOL.ML.HC_READMIT_FEATURES`,
      hint: "Paste the features prompt: discharges from 1 January to 31 October 2026, with READMITTED from READMITTED_WITHIN_30_DAYS.",
    },
    {
      id: "hc_ds1_scored",
      label: "Every discharge has a readmission probability",
      sql: `SELECT COUNT(*) >= 40000 AND COUNT(READMIT_PROBABILITY) = COUNT(*) AS OK, COUNT(*) || ' discharges scored' AS DETAIL
            FROM AIHOL.ML.HC_READMIT_SCORES`,
      hint: "Train HC_READMIT_MODEL, then paste the scoring prompt.",
    },
  ],
  "HC-CA1": [
    {
      id: "hc_ca1_insights",
      label: "Every discharge summary read into HC_DISCHARGE_INSIGHTS",
      sql: `SELECT COUNT(*) >= 400 AND COUNT(FOLLOW_UP) >= 400 AS OK, COUNT(*) || ' summaries, ' || COUNT(DISTINCT FOLLOW_UP) || ' follow-up plans' AS DETAIL
            FROM AIHOL.ANALYTICS.HC_DISCHARGE_INSIGHTS`,
      hint: "Paste the first prompt: the table needs a FOLLOW_UP label for all 400 summaries.",
    },
    {
      id: "hc_ca1_referrals",
      label: "Referral letters read into HC_REFERRAL_FIELDS",
      sql: rows("AIHOL.ANALYTICS.HC_REFERRAL_FIELDS", 100),
      hint: "Paste the referral prompt: one row per PDF on @AIHOL.HEALTHCARE.HC_REFERRALS.",
    },
  ],
  "HC-AI1": [
    {
      id: "hc_ai1_lookup",
      label: "Function HC_ADMISSION_LOOKUP created",
      sql: show("SHOW USER FUNCTIONS LIKE 'HC_ADMISSION_LOOKUP' IN SCHEMA AIHOL.AGENTS", "HC_ADMISSION_LOOKUP"),
      hint: "Paste the lookup prompt; name the function AIHOL.AGENTS.HC_ADMISSION_LOOKUP.",
    },
    {
      id: "hc_ai1_agent",
      label: "Agent HC_FLOW_ASSISTANT created",
      sql: show("SHOW AGENTS LIKE 'HC_FLOW_ASSISTANT' IN SCHEMA AIHOL.AGENTS", "HC_FLOW_ASSISTANT"),
      hint: "Finish HC-OPS1 (the semantic view) or press Fast-forward, then paste the agent prompt.",
    },
  ],
  "HC-GOV1": [
    {
      id: "hc_gov1_policies",
      label: "Masking and care-team row access protect HC_PATIENTS",
      sql: `SELECT COUNT_IF(POLICY_KIND = 'MASKING_POLICY') >= 6 AND COUNT_IF(POLICY_KIND = 'ROW_ACCESS_POLICY') > 0 AS OK,
                   COUNT_IF(POLICY_KIND = 'MASKING_POLICY') || ' masked columns; ' || COALESCE(LISTAGG(DISTINCT POLICY_NAME, ', '), 'no policies') AS DETAIL
            FROM TABLE(AIHOL.INFORMATION_SCHEMA.POLICY_REFERENCES(REF_ENTITY_NAME => 'AIHOL.GOVERNANCE.HC_PATIENTS', REF_ENTITY_DOMAIN => 'TABLE'))`,
      hint: "Paste the masking prompt (names, address, postcode, phone, email, date of birth) and the care-team prompt.",
    },
  ],
}

export const PREREQS: Record<string, Check[]> = {
  "HC-AI1": [
    {
      id: "hc_ai1_needs_sv",
      label: "HC-OPS1's semantic view HC_PATIENT_FLOW_SV exists",
      sql: show("SHOW SEMANTIC VIEWS LIKE 'HC_PATIENT_FLOW_SV' IN SCHEMA AIHOL.ANALYTICS", "HC_PATIENT_FLOW_SV"),
      hint: "Finish HC-OPS1 first, or press Fast-forward to build it.",
    },
  ],
}
