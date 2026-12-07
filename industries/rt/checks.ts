// Check my work for the retail pack (industries/rt). Each check is ONE read-only statement returning
// OK and DETAIL, run as the app (AIHOL_ADMIN). Build-schema names (ANALYTICS, AGENTS, ML, GOVERNANCE)
// are rewritten to the attendee's own LAB_<USER> database in a multi-user lab.
type Check = { id: string; label: string; sql: string; hint: string; asCaller?: boolean; byUser?: boolean }

const rows = (fqn: string, min = 1) => `SELECT COUNT(*) >= ${min} AS OK, COUNT(*) || ' rows' AS DETAIL FROM ${fqn}`
const show = (showSql: string, what: string) =>
  `${showSql} ->> SELECT COUNT(*) > 0 AS OK, IFF(COUNT(*) > 0, '${what} found', '${what} not found') AS DETAIL FROM $1`

export const CHECKS: Record<string, Check[]> = {
  "RT-DA1": [
    {
      id: "rt_da1_insights",
      label: "Every review scored in RT_REVIEW_INSIGHTS",
      sql: `SELECT COUNT(*) >= 600 AND COUNT(TOPIC) >= 600 AS OK, COUNT(*) || ' reviews, ' || COUNT(DISTINCT TOPIC) || ' topics' AS DETAIL
            FROM AIHOL.ANALYTICS.RT_REVIEW_INSIGHTS`,
      hint: "Paste the scoring prompt: the table needs a SENTIMENT and a TOPIC for all 600 reviews.",
    },
  ],
  "RT-DA2": [
    {
      id: "rt_da2_semantic_view",
      label: "Semantic view RT_SALES_SV created",
      sql: show("SHOW SEMANTIC VIEWS LIKE 'RT_SALES_SV' IN SCHEMA AIHOL.ANALYTICS", "RT_SALES_SV"),
      hint: "Paste the semantic view prompt; keep the name RT_SALES_SV in AIHOL.ANALYTICS.",
    },
    {
      id: "rt_da2_semantic_query",
      label: "RT_SALES_SV answers sales by region",
      sql: `SELECT COUNT(*) >= 5 AS OK, COUNT(*) || ' regions returned' AS DETAIL FROM SEMANTIC_VIEW(
              AIHOL.ANALYTICS.RT_SALES_SV DIMENSIONS stores.region METRICS orders.sales)`,
      hint: "Keep the logical names from the prompt: table stores with dimension region, table orders with metric sales.",
    },
  ],
  "RT-AI1": [
    {
      id: "rt_ai1_receipts",
      label: "Receipt images read into RT_RECEIPT_FIELDS",
      sql: rows("AIHOL.ANALYTICS.RT_RECEIPT_FIELDS", 100),
      hint: "Paste the receipt prompt: one row per image on @AIHOL.RETAIL_SHOP.RT_RECEIPTS.",
    },
    {
      id: "rt_ai1_agent",
      label: "Agent RT_STORE_ASSISTANT created",
      sql: show("SHOW AGENTS LIKE 'RT_STORE_ASSISTANT' IN SCHEMA AIHOL.AGENTS", "RT_STORE_ASSISTANT"),
      hint: "Finish RT-DA2 (the semantic view), then paste the agent prompt.",
    },
  ],
  "RT-DS1": [
    {
      id: "rt_ds1_features",
      label: "Member features built, with lapsed members labelled",
      sql: `SELECT COUNT(*) >= 15000 AND COUNT_IF(LAPSED) > 0 AS OK, COUNT(*) || ' members, ' || COUNT_IF(LAPSED) || ' lapsed' AS DETAIL
            FROM AIHOL.ML.RT_MEMBER_FEATURES`,
      hint: "Paste the features prompt; LAPSED is TRUE when a member has no basket on or after 2 August 2026.",
    },
    {
      id: "rt_ds1_scored",
      label: "Every member has a lapse probability",
      sql: `SELECT COUNT(*) >= 15000 AND COUNT(LAPSE_PROBABILITY) = COUNT(*) AS OK, COUNT(*) || ' members scored' AS DETAIL
            FROM AIHOL.ML.RT_LAPSE_SCORES`,
      hint: "Train RT_LAPSE_MODEL, then paste the scoring prompt.",
    },
  ],
  "RT-GOV1": [
    {
      id: "rt_gov1_policies",
      label: "Masking and row access policies protect RT_MEMBERS",
      sql: `SELECT COUNT_IF(POLICY_KIND = 'MASKING_POLICY') >= 2 AND COUNT_IF(POLICY_KIND = 'ROW_ACCESS_POLICY') > 0 AS OK,
                   COALESCE(LISTAGG(DISTINCT POLICY_NAME, ', '), 'no policies') AS DETAIL
            FROM TABLE(AIHOL.INFORMATION_SCHEMA.POLICY_REFERENCES(REF_ENTITY_NAME => 'AIHOL.GOVERNANCE.RT_MEMBERS', REF_ENTITY_DOMAIN => 'TABLE'))`,
      hint: "Paste the masking prompt (email and phone) and the consent prompt.",
    },
  ],
}

export const PREREQS: Record<string, Check[]> = {
  "RT-AI1": [
    {
      id: "rt_ai1_needs_sv",
      label: "RT-DA2's semantic view RT_SALES_SV exists",
      sql: show("SHOW SEMANTIC VIEWS LIKE 'RT_SALES_SV' IN SCHEMA AIHOL.ANALYTICS", "RT_SALES_SV"),
      hint: "Finish RT-DA2 first, or press Fast-forward to build it.",
    },
  ],
}
