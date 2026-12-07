-- =====================================================
-- AGENTIC HOL PLATFORM - STEP 20: INDUSTRY INSTALLER
-- Installs the industry packs an event chose (SETUP_CONFIG key INDUSTRIES, e.g. 'fs,rt,ps'),
-- one background task per industry so they install side by side. Each pack lists its own
-- install steps in industries/<id>/industry.json ("install": {"steps": [{name, script}]});
-- the scripts generate everything in the account (no data files in the repo).
--
--   CALL AIHOL.LAB.INSTALL_INDUSTRIES();          -- every industry in SETUP_CONFIG INDUSTRIES
--   CALL AIHOL.LAB.INSTALL_INDUSTRY('rt');        -- one industry, in this session (testing)
--   SELECT * FROM AIHOL.LAB.INDUSTRY_STATUS;      -- one row per industry: status, steps, minutes
--
-- Banking ('fs') is installed by the lab provisioning (LOAD_LAB_DATA('PROVISION')) until it moves
-- to industries/fs/generate; its manifest has no install steps.
-- Run as ACCOUNTADMIN or AIHOL_ADMIN after setup/11 (the loader, its log and SETUP_CONFIG).
-- =====================================================
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;

-- -----------------------------------------------------
-- One industry: read its manifest from the repo, run each install step, log each to
-- DATA_LOAD_LOG with SCOPE 'INDUSTRY:<id>' (the Lab Companion progress bar reads it)
-- -----------------------------------------------------
CREATE OR REPLACE PROCEDURE AIHOL.LAB.INSTALL_INDUSTRY(ID VARCHAR)
RETURNS VARCHAR
LANGUAGE SQL
COMMENT = 'Install one industry pack: run the generate/ scripts listed in industries/<id>/industry.json, logged to LAB.DATA_LOAD_LOG'
EXECUTE AS CALLER
AS
$$
DECLARE
    pack       VARCHAR DEFAULT LOWER(TRIM(ID));
    repo       VARCHAR DEFAULT '@AIHOL_SETUP.PUBLIC.HOL_REPO/branches/main/';
    run_id     VARCHAR DEFAULT UUID_STRING();
    scope_u    VARCHAR;
    manifest   VARIANT;
    steps      ARRAY;
    step_total INTEGER;
    step_no    INTEGER DEFAULT 0;
    step_name  VARCHAR;
    script     VARCHAR;
    t0         TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP();
    use_role   VARCHAR DEFAULT 'USE ROLE ' || CURRENT_ROLE();
BEGIN
    -- only an industry id reaches the SQL text below
    IF (NOT REGEXP_LIKE(pack, '[a-z][a-z0-9]{0,15}')) THEN
        RETURN 'Bad industry id ' || ID;
    END IF;
    -- testing a pack before it's published: SETUP_CONFIG INDUSTRY_SOURCE = '@<stage>/' holding the
    -- repo layout (industries/<id>/...), e.g. from setup/tools/stage_local_industries.sh
    SELECT COALESCE(MAX(VALUE), :repo) INTO :repo FROM AIHOL.LAB.SETUP_CONFIG WHERE KEY = 'INDUSTRY_SOURCE';
    IF (NOT REGEXP_LIKE(repo, '@[A-Za-z0-9_."]+/([A-Za-z0-9_./-]*/)?')) THEN
        RETURN 'Bad INDUSTRY_SOURCE ' || repo;
    END IF;
    scope_u := 'INDUSTRY:' || UPPER(pack);
    LET rs RESULTSET := (EXECUTE IMMEDIATE 'SELECT $1 AS M FROM ' || repo || 'industries/' || pack
        || '/industry.json (FILE_FORMAT => ''AIHOL.LAB.JSON_FILE'')');
    LET c CURSOR FOR rs;
    FOR r IN c DO
        manifest := r.M;
    END FOR;
    IF (manifest IS NULL OR manifest:id::VARCHAR <> pack) THEN
        RETURN 'No industry pack ' || pack || ' in the lab repository (industries/' || pack || '/industry.json)';
    END IF;
    steps := COALESCE(manifest:install:steps::ARRAY, ARRAY_CONSTRUCT());
    step_total := ARRAY_SIZE(steps);
    IF (step_total = 0) THEN
        RETURN 'Industry ' || pack || ' has no install steps (banking installs with the lab provisioning)';
    END IF;
    -- every step listed up front, so the progress bar knows the total
    FOR i IN 1 TO step_total DO
        step_name := COALESCE(steps[i - 1]:name::VARCHAR, steps[i - 1]:script::VARCHAR);
        INSERT INTO AIHOL.LAB.DATA_LOAD_LOG (RUN_ID, SCOPE, STEP_NO, STEP_TOTAL, STEP_NAME, STATUS)
        VALUES (:run_id, :scope_u, :i, :step_total, :step_name, 'PENDING');
    END FOR;
    FOR i IN 1 TO step_total DO
        step_no := i;
        script := steps[i - 1]:script::VARCHAR;
        -- a script inside the pack's generate/ folder, nothing else
        IF (script IS NULL OR NOT REGEXP_LIKE(script, 'generate/[a-z0-9_/-]+[.]sql') OR CONTAINS(script, '..')) THEN
            UPDATE AIHOL.LAB.DATA_LOAD_LOG SET STATUS = 'FAILED', FINISHED_AT = CURRENT_TIMESTAMP(),
                   ERROR_MESSAGE = 'Bad script path ' || COALESCE(:script, '(none)') || ': must be generate/<name>.sql'
             WHERE RUN_ID = :run_id AND STEP_NO = :step_no;
            RETURN 'Bad script path in industries/' || pack || '/industry.json step ' || step_no;
        END IF;
        UPDATE AIHOL.LAB.DATA_LOAD_LOG SET STATUS = 'RUNNING', STARTED_AT = CURRENT_TIMESTAMP()
         WHERE RUN_ID = :run_id AND STEP_NO = :step_no;
        EXECUTE IMMEDIATE 'EXECUTE IMMEDIATE FROM ' || repo || 'industries/' || pack || '/' || script;
        EXECUTE IMMEDIATE :use_role;
        UPDATE AIHOL.LAB.DATA_LOAD_LOG SET STATUS = 'DONE', FINISHED_AT = CURRENT_TIMESTAMP()
         WHERE RUN_ID = :run_id AND STEP_NO = :step_no;
    END FOR;
    RETURN 'Installed ' || pack || ': ' || step_total || ' steps in ' || DATEDIFF('second', t0, CURRENT_TIMESTAMP()) || ' s (run ' || run_id || ')';
EXCEPTION
    WHEN OTHER THEN
        LET err VARCHAR := SQLERRM;
        EXECUTE IMMEDIATE :use_role;
        UPDATE AIHOL.LAB.DATA_LOAD_LOG SET STATUS = 'FAILED', FINISHED_AT = CURRENT_TIMESTAMP(), ERROR_MESSAGE = :err
         WHERE RUN_ID = :run_id AND STEP_NO = :step_no;
        RAISE;
END;
$$;

-- -----------------------------------------------------
-- Every chosen industry, side by side: one task each (INSTALL_INDUSTRY_<ID>), started now
-- -----------------------------------------------------
CREATE OR REPLACE PROCEDURE AIHOL.LAB.INSTALL_INDUSTRIES(IDS VARCHAR DEFAULT NULL)
RETURNS VARCHAR
LANGUAGE SQL
COMMENT = 'Install the industries in SETUP_CONFIG INDUSTRIES (or IDS, comma separated), one background task each'
EXECUTE AS CALLER
AS
$$
DECLARE
    list    VARCHAR DEFAULT IDS;
    started VARCHAR DEFAULT '';
    pack    VARCHAR;
BEGIN
    IF (list IS NULL) THEN
        SELECT MAX(VALUE) INTO :list FROM AIHOL.LAB.SETUP_CONFIG WHERE KEY = 'INDUSTRIES';
    END IF;
    IF (list IS NULL OR TRIM(list) = '') THEN
        RETURN 'No industries chosen: set SETUP_CONFIG INDUSTRIES (e.g. ''fs,rt'') or pass IDS';
    END IF;
    LET rs RESULTSET := (SELECT DISTINCT LOWER(TRIM(VALUE::VARCHAR)) AS P FROM TABLE(FLATTEN(SPLIT(:list, ','))) WHERE TRIM(VALUE::VARCHAR) <> '');
    LET c CURSOR FOR rs;
    FOR r IN c DO
        pack := r.P;
        IF (NOT REGEXP_LIKE(pack, '[a-z][a-z0-9]{0,15}')) THEN
            RETURN 'Bad industry id ' || pack;
        END IF;
        IF (pack <> 'fs') THEN
            -- a task per industry: EXECUTE TASK on one task that is already running drops the request
            EXECUTE IMMEDIATE 'CREATE OR REPLACE TASK AIHOL.LAB.INSTALL_INDUSTRY_' || UPPER(pack)
                || ' WAREHOUSE = AIHOL_WH USER_TASK_TIMEOUT_MS = 10800000'
                || ' COMMENT = ''Install industry pack ' || pack || ' in the background (LAB.INSTALL_INDUSTRY)'''
                || ' AS CALL AIHOL.LAB.INSTALL_INDUSTRY(''' || pack || ''')';
            EXECUTE IMMEDIATE 'EXECUTE TASK AIHOL.LAB.INSTALL_INDUSTRY_' || UPPER(pack);
            started := started || IFF(started = '', '', ', ') || pack;
        END IF;
    END FOR;
    RETURN IFF(started = '', 'Nothing to start (banking installs with the lab provisioning)',
        'Installing ' || started || ' in the background: SELECT * FROM AIHOL.LAB.INDUSTRY_STATUS');
END;
$$;

-- -----------------------------------------------------
-- One row per industry: its latest install run
-- -----------------------------------------------------
CREATE OR REPLACE VIEW AIHOL.LAB.INDUSTRY_STATUS
    COMMENT = 'Industry installs: one row per industry, its latest run, status and minutes'
AS
WITH runs AS (
    SELECT LOWER(SPLIT_PART(SCOPE, ':', 2)) AS INDUSTRY, RUN_ID, MIN(STARTED_AT) AS STARTED_AT,
           ROW_NUMBER() OVER (PARTITION BY SCOPE ORDER BY MAX(COALESCE(STARTED_AT, '1970-01-01'::TIMESTAMP_LTZ)) DESC) AS RN
      FROM AIHOL.LAB.DATA_LOAD_LOG WHERE STARTSWITH(SCOPE, 'INDUSTRY:')
     GROUP BY SCOPE, RUN_ID
)
SELECT r.INDUSTRY,
       CASE WHEN COUNT_IF(l.STATUS = 'FAILED') > 0 THEN 'FAILED'
            WHEN COUNT_IF(l.STATUS = 'DONE') = COUNT(*) THEN 'READY'
            ELSE 'RUNNING' END                                         AS STATUS,
       COUNT_IF(l.STATUS = 'DONE')                                     AS STEPS_DONE,
       COUNT(*)                                                        AS STEP_TOTAL,
       MAX(IFF(l.STATUS IN ('RUNNING', 'FAILED'), l.STEP_NAME, NULL))  AS CURRENT_STEP,
       MAX(l.ERROR_MESSAGE)                                            AS ERROR_MESSAGE,
       r.STARTED_AT,
       ROUND(DATEDIFF('second', r.STARTED_AT, COALESCE(MAX(l.FINISHED_AT), CURRENT_TIMESTAMP())) / 60, 1) AS MINUTES,
       r.RUN_ID
  FROM runs r JOIN AIHOL.LAB.DATA_LOAD_LOG l ON l.RUN_ID = r.RUN_ID
 WHERE r.RN = 1
 GROUP BY r.INDUSTRY, r.STARTED_AT, r.RUN_ID;

GRANT SELECT ON VIEW AIHOL.LAB.INDUSTRY_STATUS TO ROLE AIHOL_PARTICIPANT;
