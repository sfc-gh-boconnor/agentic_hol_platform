-- =====================================================
-- AGENTIC HOL PLATFORM - HACKATHON TEAM MENTOR
-- STEP 24: a mentor agent for attendees
--
-- The mentor answers "how do I..." questions. It reads these sources, and only these:
--   1. The lab's own content for attendees (AIHOL.AGENTS.HACKATHON_MENTOR_SEARCH): steps, module overviews,
--      clip descriptions and use cases from every installed industry pack. Answer keys and catch-ups are
--      facilitator-only, so they are excluded here.
--   2. The Snowflake documentation knowledge service (SNOWFLAKE_DOCS_CKE, from setup/24a). Added only when
--      the listing is installed; otherwise the mentor runs on the lab content alone.
--   3. Its own instructions. It doesn't read team databases in this version.
-- Attendees' AI use is charged to them under the per-user quotas (task 2).
--
-- Run as ACCOUNTADMIN after 24a_docs_listing.sql and 21_generators.sql. Safe to re-run.
-- Re-run BUILD_HACKATHON_MENTOR() after the docs listing is installed to add its tool.
-- =====================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE AIHOL_WH;
USE ROLE AIHOL_ADMIN;

CREATE OR REPLACE VIEW AIHOL.AGENTS.MENTOR_CHUNKS
    COMMENT = 'Hackathon mentor: attendee-facing lab content (no answer keys, no catch-ups)'
AS
SELECT CHUNK_ID, SOURCE_TYPE, MODULE_CODE, MODULE_TITLE, PERSONA, PATHWAYS, USE_CASES, TITLE, TEXT
FROM AIHOL.CONTENT.SEARCH_CHUNKS
WHERE AUDIENCE = 'attendee'
  AND SOURCE_TYPE <> 'catchup';

CREATE OR REPLACE CORTEX SEARCH SERVICE AIHOL.AGENTS.HACKATHON_MENTOR_SEARCH
    ON TEXT
    ATTRIBUTES SOURCE_TYPE, MODULE_CODE, PERSONA
    WAREHOUSE = AIHOL_WH
    TARGET_LAG = '1 day'
    COMMENT = 'Hackathon mentor: attendee-facing lab content, steps and industry examples'
AS SELECT CHUNK_ID, SOURCE_TYPE, MODULE_CODE, MODULE_TITLE, PERSONA, PATHWAYS, USE_CASES, TITLE, TEXT
   FROM AIHOL.AGENTS.MENTOR_CHUNKS;

-- Builds the mentor agent. The docs tool is included only when the docs service exists in this account.
CREATE OR REPLACE PROCEDURE AIHOL.AGENTS.BUILD_HACKATHON_MENTOR()
RETURNS VARCHAR
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
COMMENT = 'Hackathon mentor: builds AIHOL.AGENTS.HACKATHON_MENTOR, with the Snowflake docs tool when it is installed'
EXECUTE AS OWNER
AS
$$
DOLLAR = "$" + "$"

DOCS_SERVICE = "SNOWFLAKE_DOCS_CKE.SHARED.CKE_SNOWFLAKE_DOCS_SERVICE"

DOCS_TOOL = '''  - tool_spec:
      type: "cortex_search"
      name: "SnowflakeDocs"
      description: "Snowflake product documentation, with links"
'''

DOCS_RESOURCE = '''  SnowflakeDocs:
    search_service: "''' + DOCS_SERVICE + '''"
    id_column: "CHUNK_ID"
    title_column: "DOCUMENT_TITLE"
    max_results: 5
'''

SPEC = '''models:
  orchestration: auto
instructions:
  response: "You are a mentor for a hackathon team building on Snowflake. Explain the idea in plain English, then the steps. Keep answers short: one idea, one example. Cite the Snowflake documentation link (SOURCE_URL) for product facts, and name the lab module or step you took the example from. Only name files, scripts, links and object names that appear in your search results; if a link is not in the results, say which page to search for instead. If you are not sure, say so and suggest asking a facilitator."
  orchestration: "{orchestration}"
  sample_questions:
    - question: "How do I make a semantic view my agent can use?"
    - question: "What is a sensible first agent for a payments team?"
    - question: "How do I stop generating data from using too many AI credits?"
tools:
  - tool_spec:
      type: "cortex_search"
      name: "LabGuide"
      description: "Lab steps, module overviews, use cases and worked examples from every industry pack"
{docs_tool}tool_resources:
  LabGuide:
    search_service: "AIHOL.AGENTS.HACKATHON_MENTOR_SEARCH"
    id_column: "CHUNK_ID"
    title_column: "TITLE"
    max_results: 5
{docs_resource}'''


def run(session):
    rows = session.sql("SHOW CORTEX SEARCH SERVICES LIKE 'CKE_SNOWFLAKE_DOCS_SERVICE' IN DATABASE SNOWFLAKE_DOCS_CKE").collect() if _db_exists(session) else []
    with_docs = len(rows) > 0
    orchestration = "Use LabGuide for how this lab and its industry examples work, and for worked examples of a pattern."
    if with_docs:
        orchestration += " Use SnowflakeDocs for product facts, syntax and limits. Answer from these sources only."
    else:
        orchestration += " Answer from these sources only."
    spec = SPEC.format(
        orchestration=orchestration,
        docs_tool=DOCS_TOOL if with_docs else "",
        docs_resource=DOCS_RESOURCE if with_docs else "",
    )
    session.sql(
        "CREATE OR REPLACE AGENT AIHOL.AGENTS.HACKATHON_MENTOR"
        " COMMENT = 'Hackathon team mentor: explains, points to the right lab step and Snowflake docs, never builds or judges a team project'"
        " PROFILE = '{\"display_name\": \"Hackathon Mentor\", \"color\": \"green\"}'"
        " FROM SPECIFICATION " + DOLLAR + "\n" + spec + DOLLAR
    ).collect()
    session.sql("GRANT USAGE ON AGENT AIHOL.AGENTS.HACKATHON_MENTOR TO ROLE AIHOL_PARTICIPANT").collect()
    return "mentor built with docs tool" if with_docs else "mentor built without docs tool (listing not installed)"


def _db_exists(session):
    try:
        return len(session.sql("SHOW DATABASES LIKE 'SNOWFLAKE_DOCS_CKE'").collect()) > 0
    except Exception:
        return False
$$;

GRANT USAGE ON CORTEX SEARCH SERVICE AIHOL.AGENTS.HACKATHON_MENTOR_SEARCH TO ROLE AIHOL_PARTICIPANT;
GRANT SELECT ON VIEW AIHOL.AGENTS.MENTOR_CHUNKS TO ROLE AIHOL_PARTICIPANT;

CALL AIHOL.AGENTS.BUILD_HACKATHON_MENTOR();
