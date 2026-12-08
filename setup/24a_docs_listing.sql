-- =====================================================
-- AGENTIC HOL PLATFORM - SNOWFLAKE DOCUMENTATION KNOWLEDGE SERVICE
-- STEP 24a: install the Marketplace listing "Snowflake Documentation" (the mentor's docs source)
--
-- A listing can be imported once per account, under one name (SNOWFLAKE_DOCS_CKE). IF NOT EXISTS makes
-- this safe to re-run. If the listing isn't available in the account's region, or the import fails,
-- the step returns a status and the mentor is built without the docs tool (setup/24).
--
-- Run as ACCOUNTADMIN before 24_team_mentor.sql.
-- =====================================================

USE ROLE ACCOUNTADMIN;

EXECUTE IMMEDIATE $$
BEGIN
    CREATE DATABASE IF NOT EXISTS SNOWFLAKE_DOCS_CKE FROM LISTING 'GZSTZ67BY9OQ4';
    GRANT USAGE ON DATABASE SNOWFLAKE_DOCS_CKE TO ROLE AIHOL_PARTICIPANT;
    RETURN 'Snowflake Documentation listing installed as SNOWFLAKE_DOCS_CKE';
EXCEPTION
    WHEN OTHER THEN RETURN 'Snowflake Documentation not installed (mentor runs without the docs tool): ' || LEFT(SQLERRM, 200);
END;
$$;

USE ROLE AIHOL_ADMIN;
