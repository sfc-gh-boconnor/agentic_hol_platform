-- =====================================================
-- AGENTIC HOL PLATFORM - HACKATHON JUDGING
-- STEP 23: SUBMISSIONS, SCORES AND THE LEADERBOARD
--
--   LAB.SET_JUDGE(USER, ON)               facilitator: make an attendee a judge (judges never join a team)
--   LAB.SUBMIT_PROJECT(USER, TITLE, SUMMARY, DEMO_URL)   a team member records what the team built
--   LAB.SCORE_TEAM(USER, TEAM_ID, CRITERION, SCORE, COMMENT)   a judge scores a submitted team on one criterion
--   LAB.MY_SCORES(USER)                   a judge's own scores, to edit
--   LAB.LEADERBOARD                       weighted score out of 100, from human judges only
--
-- JUDGE_KIND on each score is HUMAN today. An AI judge (a pre-read or a calibration score) writes
-- rows with JUDGE_KIND = 'AI'; the leaderboard ignores them until the facilitator decides otherwise.
--
-- The Lab Companion passes the signed-in user name, as it does for LAB.CLAIM_SPARE.
-- Run as ACCOUNTADMIN after 22_teams.sql. Safe to re-run: criteria, scores and submissions are kept.
-- =====================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE AIHOL_WH;
USE ROLE AIHOL_ADMIN;

EXECUTE IMMEDIATE $$
BEGIN
    ALTER TABLE AIHOL.LAB.ATTENDEES ADD COLUMN IS_JUDGE BOOLEAN DEFAULT FALSE;
EXCEPTION
    WHEN OTHER THEN RETURN 'IS_JUDGE already there';
END;
$$;

CREATE TABLE IF NOT EXISTS AIHOL.LAB.JUDGING_CRITERIA (
    CRITERION   VARCHAR NOT NULL,
    DESCRIPTION VARCHAR,
    MAX_SCORE   NUMBER(4,1) DEFAULT 10,
    WEIGHT      NUMBER(4,2) DEFAULT 1
) COMMENT = 'Hackathon: what judges score, out of MAX_SCORE, and how much each counts';

CREATE TABLE IF NOT EXISTS AIHOL.LAB.SUBMISSIONS (
    TEAM_ID      VARCHAR NOT NULL,
    TITLE        VARCHAR,
    SUMMARY      VARCHAR,
    DEMO_URL     VARCHAR,
    SUBMITTED_BY VARCHAR,
    SUBMITTED_AT TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
) COMMENT = 'Hackathon: what each team built (one row per team, resubmitting replaces it)';

CREATE TABLE IF NOT EXISTS AIHOL.LAB.SCORES (
    TEAM_ID    VARCHAR NOT NULL,
    JUDGE      VARCHAR NOT NULL,
    JUDGE_KIND VARCHAR DEFAULT 'HUMAN',   -- HUMAN, AI
    CRITERION  VARCHAR NOT NULL,
    SCORE      NUMBER(4,1),
    COMMENT    VARCHAR,
    SCORED_AT  TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
) COMMENT = 'Hackathon: one row per judge, team and criterion';

MERGE INTO AIHOL.LAB.JUDGING_CRITERIA t
USING (
    SELECT 'INNOVATION' AS CRITERION, 'Originality of the idea and of how AI is used' AS DESCRIPTION, 10 AS MAX_SCORE, 1.0 AS WEIGHT
    UNION ALL SELECT 'SNOWFLAKE_AI', 'Use of Snowflake AI: agents, Cortex functions, search, semantic views, apps', 10, 1.5
    UNION ALL SELECT 'TECHNICAL', 'Technical quality: it works, the data model is sound', 10, 1.0
    UNION ALL SELECT 'VALUE', 'Business value and clarity of the use case', 10, 1.0
    UNION ALL SELECT 'PRESENTATION', 'Clarity of the demo and the story', 10, 0.5
) s ON t.CRITERION = s.CRITERION
WHEN NOT MATCHED THEN INSERT (CRITERION, DESCRIPTION, MAX_SCORE, WEIGHT) VALUES (s.CRITERION, s.DESCRIPTION, s.MAX_SCORE, s.WEIGHT);

-- Submissions are a showcase: every attendee can read them (titles, summaries, demo links)
CREATE OR REPLACE VIEW AIHOL.LAB.PROJECT_SUBMISSIONS
    COMMENT = 'Hackathon: what each team built, for everyone in the room'
AS
SELECT t.NAME AS TEAM_NAME, t.TEAM_ID, s.TITLE, s.SUMMARY, s.DEMO_URL, s.SUBMITTED_BY, s.SUBMITTED_AT, t.TEAM_DB
FROM AIHOL.LAB.SUBMISSIONS s
JOIN AIHOL.LAB.TEAMS t ON t.TEAM_ID = s.TEAM_ID
WHERE t.STATUS = 'ACTIVE';

-- Individual judge comments are for facilitators; judges read their own through LAB.MY_SCORES
CREATE OR REPLACE VIEW AIHOL.LAB.SCORE_DETAIL
    COMMENT = 'Hackathon: every score and comment (facilitators)'
AS
SELECT t.NAME AS TEAM_NAME, s.TEAM_ID, s.JUDGE, s.JUDGE_KIND, s.CRITERION, s.SCORE, c.MAX_SCORE, s.COMMENT, s.SCORED_AT
FROM AIHOL.LAB.SCORES s
JOIN AIHOL.LAB.TEAMS t ON t.TEAM_ID = s.TEAM_ID
JOIN AIHOL.LAB.JUDGING_CRITERIA c ON c.CRITERION = s.CRITERION;

-- Weighted score out of 100: each criterion's average across human judges, as a share of its maximum, weighted.
-- Hidden from attendees until the facilitator sets SETUP_CONFIG LEADERBOARD_VISIBLE = 'TRUE'.
CREATE OR REPLACE VIEW AIHOL.LAB.LEADERBOARD
    COMMENT = 'Hackathon: weighted score out of 100 from human judges. Attendees see it once LEADERBOARD_VISIBLE is TRUE'
AS
WITH vis AS (
    SELECT COALESCE(MAX(VALUE), 'FALSE') = 'TRUE' AS V FROM AIHOL.LAB.SETUP_CONFIG WHERE KEY = 'LEADERBOARD_VISIBLE'
), per AS (
    SELECT TEAM_ID, CRITERION, AVG(SCORE) AS AVG_SCORE, COUNT(DISTINCT JUDGE) AS JUDGES
    FROM AIHOL.LAB.SCORES
    WHERE JUDGE_KIND = 'HUMAN'
    GROUP BY 1, 2
), tot AS (
    SELECT SUM(WEIGHT) AS W, COUNT(*) AS N FROM AIHOL.LAB.JUDGING_CRITERIA
)
SELECT t.NAME AS TEAM_NAME, t.TEAM_ID,
       ROUND(100 * SUM(c.WEIGHT * p.AVG_SCORE / c.MAX_SCORE) / MAX(tot.W), 1) AS SCORE_OUT_OF_100,
       COUNT(DISTINCT p.CRITERION) AS CRITERIA_SCORED,
       MAX(tot.N) AS CRITERIA_TOTAL,
       MAX(p.JUDGES) AS JUDGES
FROM per p
JOIN AIHOL.LAB.JUDGING_CRITERIA c ON c.CRITERION = p.CRITERION
JOIN AIHOL.LAB.TEAMS t ON t.TEAM_ID = p.TEAM_ID
CROSS JOIN tot
CROSS JOIN vis
WHERE vis.V OR IS_ROLE_IN_SESSION('AIHOL_ADMIN') OR IS_ROLE_IN_SESSION('AIHOL_HELPER')
GROUP BY t.NAME, t.TEAM_ID
ORDER BY SCORE_OUT_OF_100 DESC;

GRANT SELECT ON VIEW AIHOL.LAB.PROJECT_SUBMISSIONS TO ROLE AIHOL_PARTICIPANT;
GRANT SELECT ON VIEW AIHOL.LAB.PROJECT_SUBMISSIONS TO ROLE AIHOL_HELPER;
GRANT SELECT ON VIEW AIHOL.LAB.SCORE_DETAIL        TO ROLE AIHOL_ADMIN;
GRANT SELECT ON VIEW AIHOL.LAB.LEADERBOARD         TO ROLE AIHOL_PARTICIPANT;
GRANT SELECT ON VIEW AIHOL.LAB.LEADERBOARD         TO ROLE AIHOL_HELPER;
GRANT SELECT ON TABLE AIHOL.LAB.JUDGING_CRITERIA   TO ROLE AIHOL_PARTICIPANT;
GRANT SELECT ON TABLE AIHOL.LAB.JUDGING_CRITERIA   TO ROLE AIHOL_ADMIN;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE AIHOL.LAB.SUBMISSIONS TO ROLE AIHOL_LAB_OPS;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE AIHOL.LAB.SCORES      TO ROLE AIHOL_LAB_OPS;
GRANT SELECT ON TABLE AIHOL.LAB.JUDGING_CRITERIA TO ROLE AIHOL_LAB_OPS;

USE ROLE AIHOL_LAB_OPS;

-- -----------------------------------------------------
-- LAB.SET_JUDGE(USER_NAME, ON): facilitators make an attendee a judge. A judge can't be in a team.
-- -----------------------------------------------------
CREATE OR REPLACE PROCEDURE AIHOL.LAB.SET_JUDGE(USER_NAME VARCHAR, IS_ON BOOLEAN)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
COMMENT = 'Hackathon facilitator: make an attendee a judge (not in a team) or take the role away'
EXECUTE AS OWNER
AS
$$
def run(session, user_name, is_on):
    user = (user_name or "").upper()
    me = session.sql("SELECT TEAM_ID FROM AIHOL.LAB.ATTENDEES WHERE USER_NAME = ? AND STATUS = 'ACTIVE'", params=[user]).collect()
    if not me:
        return {"error": f"No active attendee {user}"}
    if is_on and me[0]["TEAM_ID"]:
        return {"error": "Take them out of their team first (LAB.ASSIGN_TEAM)"}
    session.sql("UPDATE AIHOL.LAB.ATTENDEES SET IS_JUDGE = ?, UPDATED_AT = CURRENT_TIMESTAMP() WHERE USER_NAME = ?", params=[bool(is_on), user]).collect()
    return {"user": user, "judge": bool(is_on)}
$$;

-- -----------------------------------------------------
-- LAB.SUBMIT_PROJECT(USER_NAME, TITLE, SUMMARY, DEMO_URL): a team member records what the team built
-- -----------------------------------------------------
CREATE OR REPLACE PROCEDURE AIHOL.LAB.SUBMIT_PROJECT(USER_NAME VARCHAR, TITLE VARCHAR, SUMMARY VARCHAR, DEMO_URL VARCHAR)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
COMMENT = 'Hackathon: a team member records what the team built (resubmitting replaces it)'
EXECUTE AS OWNER
AS
$$
import re


def clean(s, n):
    return re.sub(r"[\x00-\x08\x0b-\x1f]", " ", str(s or "")).strip()[:n]


def run(session, user_name, title, summary, demo_url):
    user = (user_name or "").upper()
    me = session.sql("SELECT TEAM_ID FROM AIHOL.LAB.ATTENDEES WHERE USER_NAME = ? AND STATUS = 'ACTIVE' AND NOT COALESCE(IS_JUDGE, FALSE)", params=[user]).collect()
    if not me or not me[0]["TEAM_ID"]:
        return {"error": "Only team members can submit a project"}
    title, summary, url = clean(title, 120), clean(summary, 2000), clean(demo_url, 500)
    if not title:
        return {"error": "A project needs a title"}
    if url and not url.lower().startswith("https://"):
        return {"error": "The demo link must start with https://"}
    tid = me[0]["TEAM_ID"]
    session.sql("DELETE FROM AIHOL.LAB.SUBMISSIONS WHERE TEAM_ID = ?", params=[tid]).collect()
    session.sql(
        "INSERT INTO AIHOL.LAB.SUBMISSIONS (TEAM_ID, TITLE, SUMMARY, DEMO_URL, SUBMITTED_BY) VALUES (?, ?, ?, ?, ?)",
        params=[tid, title, summary, url or None, user],
    ).collect()
    return {"status": "SUBMITTED", "team_id": tid}
$$;

-- -----------------------------------------------------
-- LAB.SCORE_TEAM(USER_NAME, TEAM_ID, CRITERION, SCORE, COMMENT): a judge scores a submitted team on one criterion.
-- Judges can't score their own team (none, once judges are out of teams) and can't score a team that hasn't submitted.
-- -----------------------------------------------------
CREATE OR REPLACE PROCEDURE AIHOL.LAB.SCORE_TEAM(USER_NAME VARCHAR, TEAM_ID VARCHAR, CRITERION VARCHAR, SCORE FLOAT, NOTE VARCHAR)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
COMMENT = 'Hackathon judges: score a submitted team on one criterion (rescoring replaces)'
EXECUTE AS OWNER
AS
$$
import re


def run(session, user_name, team_id, criterion, score, note):
    user = (user_name or "").upper()
    tid = (team_id or "").strip().upper()
    ck = (criterion or "").strip().upper()
    j = session.sql("SELECT TEAM_ID FROM AIHOL.LAB.ATTENDEES WHERE USER_NAME = ? AND STATUS = 'ACTIVE' AND IS_JUDGE", params=[user]).collect()
    if not j:
        return {"error": "Only judges can score teams"}
    if j[0]["TEAM_ID"] == tid:
        return {"error": "You can't score your own team"}
    if not session.sql("SELECT 1 FROM AIHOL.LAB.SUBMISSIONS WHERE TEAM_ID = ?", params=[tid]).collect():
        return {"error": f"{tid} hasn't submitted a project yet"}
    c = session.sql("SELECT MAX_SCORE FROM AIHOL.LAB.JUDGING_CRITERIA WHERE CRITERION = ?", params=[ck]).collect()
    if not c:
        names = [r[0] for r in session.sql("SELECT CRITERION FROM AIHOL.LAB.JUDGING_CRITERIA ORDER BY 1").collect()]
        return {"error": f"Unknown criterion {criterion}", "criteria": names}
    mx = float(c[0]["MAX_SCORE"])
    if score is None or not (0 <= float(score) <= mx):
        return {"error": f"Score must be between 0 and {mx:g}"}
    text = re.sub(r"[\x00-\x08\x0b-\x1f]", " ", str(note or "")).strip()[:1000]
    session.sql("DELETE FROM AIHOL.LAB.SCORES WHERE TEAM_ID = ? AND JUDGE = ? AND JUDGE_KIND = 'HUMAN' AND CRITERION = ?", params=[tid, user, ck]).collect()
    session.sql(
        "INSERT INTO AIHOL.LAB.SCORES (TEAM_ID, JUDGE, JUDGE_KIND, CRITERION, SCORE, COMMENT) VALUES (?, ?, 'HUMAN', ?, ?, ?)",
        params=[tid, user, ck, float(score), text or None],
    ).collect()
    return {"status": "SCORED", "team_id": tid, "criterion": ck, "score": float(score)}
$$;

-- -----------------------------------------------------
-- LAB.MY_SCORES(USER_NAME): a judge's own scores, so they can review or change them
-- -----------------------------------------------------
CREATE OR REPLACE PROCEDURE AIHOL.LAB.MY_SCORES(USER_NAME VARCHAR)
RETURNS TABLE (TEAM_ID VARCHAR, CRITERION VARCHAR, SCORE NUMBER(4,1), NOTE VARCHAR, SCORED_AT TIMESTAMP_LTZ)
LANGUAGE SQL
COMMENT = 'Hackathon judges: the scores this judge has given'
EXECUTE AS OWNER
AS
$$
DECLARE
    res RESULTSET DEFAULT (
        SELECT s.TEAM_ID, s.CRITERION, s.SCORE, s.COMMENT AS NOTE, s.SCORED_AT
        FROM AIHOL.LAB.SCORES s
        JOIN AIHOL.LAB.ATTENDEES a ON a.USER_NAME = s.JUDGE
        WHERE s.JUDGE = UPPER(:USER_NAME) AND s.JUDGE_KIND = 'HUMAN' AND a.IS_JUDGE
        ORDER BY s.TEAM_ID, s.CRITERION
    );
BEGIN
    RETURN TABLE(res);
END;
$$;

GRANT USAGE ON PROCEDURE AIHOL.LAB.SET_JUDGE(VARCHAR, BOOLEAN)    TO ROLE AIHOL_ADMIN;
-- the Lab Companion runs as AIHOL_ADMIN (and the mentor/judge pages call these through it)
GRANT USAGE ON PROCEDURE AIHOL.LAB.SUBMIT_PROJECT(VARCHAR, VARCHAR, VARCHAR, VARCHAR) TO ROLE AIHOL_ADMIN;
GRANT USAGE ON PROCEDURE AIHOL.LAB.SCORE_TEAM(VARCHAR, VARCHAR, VARCHAR, FLOAT, VARCHAR) TO ROLE AIHOL_ADMIN;
GRANT USAGE ON PROCEDURE AIHOL.LAB.MY_SCORES(VARCHAR) TO ROLE AIHOL_ADMIN;

-- LAB.SET_LEADERBOARD_VISIBLE(ON): facilitator shows or hides the leaderboard to attendees
CREATE OR REPLACE PROCEDURE AIHOL.LAB.SET_LEADERBOARD_VISIBLE(IS_ON BOOLEAN)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
COMMENT = 'Hackathon facilitator: show or hide the leaderboard to attendees'
EXECUTE AS OWNER
AS
$$
def run(session, is_on):
    value = "TRUE" if is_on else "FALSE"
    session.sql("DELETE FROM AIHOL.LAB.SETUP_CONFIG WHERE KEY = 'LEADERBOARD_VISIBLE'").collect()
    session.sql("INSERT INTO AIHOL.LAB.SETUP_CONFIG (KEY, VALUE) SELECT 'LEADERBOARD_VISIBLE', ?", params=[value]).collect()
    return {"leaderboard_visible": bool(is_on)}
$$;

GRANT USAGE ON PROCEDURE AIHOL.LAB.SET_LEADERBOARD_VISIBLE(BOOLEAN) TO ROLE AIHOL_ADMIN;

GRANT USAGE ON PROCEDURE AIHOL.LAB.SUBMIT_PROJECT(VARCHAR, VARCHAR, VARCHAR, VARCHAR) TO ROLE AIHOL_PARTICIPANT;
GRANT USAGE ON PROCEDURE AIHOL.LAB.SCORE_TEAM(VARCHAR, VARCHAR, VARCHAR, FLOAT, VARCHAR) TO ROLE AIHOL_PARTICIPANT;
GRANT USAGE ON PROCEDURE AIHOL.LAB.MY_SCORES(VARCHAR) TO ROLE AIHOL_PARTICIPANT;

USE ROLE AIHOL_ADMIN;
