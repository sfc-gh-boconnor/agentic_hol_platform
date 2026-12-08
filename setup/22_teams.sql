-- =====================================================
-- AGENTIC HOL PLATFORM - HACKATHON TEAMS
-- STEP 22: TEAM REGISTRATION
--
-- Hackathon mode: about 150 attendees in one account, in teams of 3 to 6. A team has one shared
-- database LAB_TEAM_<ID> and one role AIHOL_T_<ID>. Every member's own role (AIHOL_U_<USER>) holds the
-- team role, so the team builds together and nobody else sees the work. Personal LAB_<USER> databases
-- stay for scratch.
--
--   LAB.CREATE_TEAM(USER, NAME, CHALLENGE)   leader creates a team and gets the join code
--   LAB.JOIN_TEAM(USER, CODE)                a member joins with the code
--   LAB.LEAVE_TEAM(USER)                     a member leaves (the leader hands over, or the team closes if empty)
--   LAB.ASSIGN_TEAM(USER, TEAM_ID)           facilitator override: put an attendee in a team ('' removes)
--   LAB.DISBAND_TEAM(TEAM_ID, DROP_DB)       facilitator: close a team (keeps its database unless DROP_DB)
--
-- The Lab Companion passes the signed-in user, as it does for LAB.CLAIM_SPARE. Team size limits live in
-- LAB.SETUP_CONFIG (TEAM_MIN_SIZE 3, TEAM_MAX_SIZE 6); only the maximum is enforced.
--
-- Run as ACCOUNTADMIN after 17_multi_user.sql. Safe to re-run.
-- =====================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE AIHOL_WH;
USE ROLE AIHOL_ADMIN;

EXECUTE IMMEDIATE $$
BEGIN
    ALTER TABLE AIHOL.LAB.ATTENDEES ADD COLUMN TEAM_ID VARCHAR;
EXCEPTION
    WHEN OTHER THEN RETURN 'TEAM_ID already there';
END;
$$;

CREATE TABLE IF NOT EXISTS AIHOL.LAB.TEAMS (
    TEAM_ID     VARCHAR NOT NULL,        -- T01, T02, ...
    NAME        VARCHAR NOT NULL,
    JOIN_CODE   VARCHAR NOT NULL,
    LEADER      VARCHAR NOT NULL,        -- USER_NAME of the leader
    CHALLENGE   VARCHAR,
    TEAM_DB     VARCHAR NOT NULL,        -- LAB_TEAM_<ID>
    TEAM_ROLE   VARCHAR NOT NULL,        -- AIHOL_T_<ID>
    TEAM_WH     VARCHAR,                 -- set when team limits are applied (step 23)
    STATUS      VARCHAR DEFAULT 'ACTIVE',   -- ACTIVE, DISBANDED
    CREATED_AT  TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP(),
    UPDATED_AT  TIMESTAMP_LTZ
) COMMENT = 'Hackathon teams: one shared database and role each';

CREATE SEQUENCE IF NOT EXISTS AIHOL.LAB.TEAM_SEQ START = 1 INCREMENT = 1;

CREATE OR REPLACE VIEW AIHOL.LAB.TEAM_ROSTER AS
SELECT t.TEAM_ID, t.NAME, t.CHALLENGE, t.LEADER, t.TEAM_DB, t.STATUS,
       COUNT(a.USER_NAME) AS MEMBERS,
       LISTAGG(TRIM(COALESCE(a.FIRST_NAME, '') || ' ' || COALESCE(a.LAST_NAME, '')), ', ')
           WITHIN GROUP (ORDER BY a.USER_NAME) AS MEMBER_NAMES
FROM AIHOL.LAB.TEAMS t
LEFT JOIN AIHOL.LAB.ATTENDEES a ON a.TEAM_ID = t.TEAM_ID AND a.STATUS = 'ACTIVE'
GROUP BY t.TEAM_ID, t.NAME, t.CHALLENGE, t.LEADER, t.TEAM_DB, t.STATUS;

MERGE INTO AIHOL.LAB.SETUP_CONFIG t
USING (SELECT * FROM VALUES ('TEAM_MIN_SIZE', '3'), ('TEAM_MAX_SIZE', '6') AS v(KEY, VALUE)) s
ON t.KEY = s.KEY
WHEN NOT MATCHED THEN INSERT (KEY, VALUE) VALUES (s.KEY, s.VALUE);

GRANT SELECT ON VIEW AIHOL.LAB.TEAM_ROSTER TO ROLE AIHOL_HELPER;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE AIHOL.LAB.TEAMS TO ROLE AIHOL_LAB_OPS;
GRANT USAGE ON SEQUENCE AIHOL.LAB.TEAM_SEQ TO ROLE AIHOL_LAB_OPS;

USE ROLE AIHOL_LAB_OPS;

CREATE OR REPLACE PROCEDURE AIHOL.LAB.CREATE_TEAM(USER_NAME VARCHAR, TEAM_NAME VARCHAR, CHALLENGE VARCHAR)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
COMMENT = 'Hackathon: an attendee creates a team (shared database, role, join code) and becomes its leader'
EXECUTE AS OWNER
AS
$$
import secrets

SCHEMAS = ["ANALYTICS", "AGENTS", "APPS", "GOVERNANCE", "ML", "STAGING"]
CODE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"


def run(session, user_name, team_name, challenge):
    user = (user_name or "").upper()
    name = (team_name or "").strip()[:60]
    challenge = (challenge or "").strip()[:200]
    if len(name) < 2:
        return {"error": "Give the team a name"}
    me = session.sql(
        "SELECT LAB_ROLE, TEAM_ID, COALESCE(IS_JUDGE, FALSE) AS IS_JUDGE FROM AIHOL.LAB.ATTENDEES WHERE USER_NAME = ? AND STATUS = 'ACTIVE' AND NOT COALESCE(IS_SPARE, FALSE)",
        params=[user],
    ).collect()
    if not me:
        return {"error": "Sign in with your own seat to create a team"}
    if me[0]["IS_JUDGE"]:
        return {"error": "Judges can't be in a team"}
    if me[0]["TEAM_ID"]:
        return {"error": "You are already in a team. Leave it first"}
    if session.sql("SELECT 1 FROM AIHOL.LAB.TEAMS WHERE UPPER(NAME) = UPPER(?) AND STATUS = 'ACTIVE'", params=[name]).collect():
        return {"error": "A team with that name exists"}
    n = session.sql("SELECT AIHOL.LAB.TEAM_SEQ.NEXTVAL").collect()[0][0]
    tid = f"T{int(n):02d}"
    db, role = f"LAB_TEAM_{tid}", f"AIHOL_T_{tid}"
    code = "".join(secrets.choice(CODE_CHARS) for _ in range(6))
    lab_role = me[0]["LAB_ROLE"]

    session.sql(f"CREATE ROLE IF NOT EXISTS {role} COMMENT = 'Hackathon team {tid}'").collect()
    session.sql(f"GRANT ROLE {role} TO ROLE AIHOL_LAB_OPS").collect()
    session.sql(f"GRANT ROLE {role} TO ROLE AIHOL_ADMIN").collect()
    session.sql(f"CREATE DATABASE IF NOT EXISTS {db} COMMENT = 'Hackathon team {tid}: shared build space'").collect()
    for s in SCHEMAS:
        session.sql(f"CREATE SCHEMA IF NOT EXISTS {db}.{s}").collect()
    session.sql(f"GRANT OWNERSHIP ON ALL SCHEMAS IN DATABASE {db} TO ROLE {role} COPY CURRENT GRANTS").collect()
    session.sql(f"GRANT OWNERSHIP ON DATABASE {db} TO ROLE {role} COPY CURRENT GRANTS").collect()
    session.sql(f"GRANT USAGE ON WAREHOUSE AIHOL_WH TO ROLE {role}").collect()
    session.sql(f"GRANT ROLE {role} TO ROLE {lab_role}").collect()

    session.sql(
        "INSERT INTO AIHOL.LAB.TEAMS (TEAM_ID, NAME, JOIN_CODE, LEADER, CHALLENGE, TEAM_DB, TEAM_ROLE, UPDATED_AT)"
        " SELECT ?, ?, ?, ?, ?, ?, ?, CURRENT_TIMESTAMP()",
        params=[tid, name, code, user, challenge, db, role],
    ).collect()
    session.sql(
        "UPDATE AIHOL.LAB.ATTENDEES SET TEAM_ID = ?, TEAM = ?, UPDATED_AT = CURRENT_TIMESTAMP() WHERE USER_NAME = ?",
        params=[tid, name, user],
    ).collect()
    return {"team_id": tid, "name": name, "join_code": code, "team_db": db, "team_role": role}
$$;

CREATE OR REPLACE PROCEDURE AIHOL.LAB.JOIN_TEAM(USER_NAME VARCHAR, JOIN_CODE VARCHAR)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
COMMENT = 'Hackathon: an attendee joins a team with its join code'
EXECUTE AS OWNER
AS
$$
def max_size(session):
    rows = session.sql("SELECT MAX(VALUE) FROM AIHOL.LAB.SETUP_CONFIG WHERE KEY = 'TEAM_MAX_SIZE'").collect()
    try:
        return max(1, int(rows[0][0]))
    except Exception:
        return 6


def run(session, user_name, join_code):
    user = (user_name or "").upper()
    code = (join_code or "").strip().upper()
    me = session.sql(
        "SELECT LAB_ROLE, TEAM_ID, COALESCE(IS_JUDGE, FALSE) AS IS_JUDGE FROM AIHOL.LAB.ATTENDEES WHERE USER_NAME = ? AND STATUS = 'ACTIVE' AND NOT COALESCE(IS_SPARE, FALSE)",
        params=[user],
    ).collect()
    if not me:
        return {"error": "Sign in with your own seat to join a team"}
    if me[0]["IS_JUDGE"]:
        return {"error": "Judges can't be in a team"}
    if me[0]["TEAM_ID"]:
        return {"error": "You are already in a team. Leave it first"}
    t = session.sql(
        "SELECT TEAM_ID, NAME, TEAM_DB, TEAM_ROLE FROM AIHOL.LAB.TEAMS WHERE JOIN_CODE = ? AND STATUS = 'ACTIVE'", params=[code]
    ).collect()
    if not t:
        return {"error": "No open team has that code"}
    t = t[0]
    members = session.sql(
        "SELECT COUNT(*) FROM AIHOL.LAB.ATTENDEES WHERE TEAM_ID = ? AND STATUS = 'ACTIVE'", params=[t["TEAM_ID"]]
    ).collect()[0][0]
    if members >= max_size(session):
        return {"error": f"{t['NAME']} is full ({members} members)"}
    session.sql(f"GRANT ROLE {t['TEAM_ROLE']} TO ROLE {me[0]['LAB_ROLE']}").collect()
    session.sql(
        "UPDATE AIHOL.LAB.ATTENDEES SET TEAM_ID = ?, TEAM = ?, UPDATED_AT = CURRENT_TIMESTAMP() WHERE USER_NAME = ?",
        params=[t["TEAM_ID"], t["NAME"], user],
    ).collect()
    return {"team_id": t["TEAM_ID"], "name": t["NAME"], "team_db": t["TEAM_DB"], "members": members + 1}
$$;

CREATE OR REPLACE PROCEDURE AIHOL.LAB.LEAVE_TEAM(USER_NAME VARCHAR)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
COMMENT = 'Hackathon: an attendee leaves their team (the leader role passes on; an empty team closes)'
EXECUTE AS OWNER
AS
$$
def run(session, user_name):
    user = (user_name or "").upper()
    me = session.sql(
        "SELECT LAB_ROLE, TEAM_ID FROM AIHOL.LAB.ATTENDEES WHERE USER_NAME = ? AND STATUS = 'ACTIVE'", params=[user]
    ).collect()
    if not me or not me[0]["TEAM_ID"]:
        return {"error": "You are not in a team"}
    tid = me[0]["TEAM_ID"]
    t = session.sql("SELECT TEAM_ROLE, LEADER FROM AIHOL.LAB.TEAMS WHERE TEAM_ID = ?", params=[tid]).collect()[0]
    session.sql(f"REVOKE ROLE {t['TEAM_ROLE']} FROM ROLE {me[0]['LAB_ROLE']}").collect()
    session.sql("UPDATE AIHOL.LAB.ATTENDEES SET TEAM_ID = NULL, TEAM = NULL, UPDATED_AT = CURRENT_TIMESTAMP() WHERE USER_NAME = ?", params=[user]).collect()
    rest = session.sql(
        "SELECT USER_NAME FROM AIHOL.LAB.ATTENDEES WHERE TEAM_ID = ? AND STATUS = 'ACTIVE' ORDER BY UPDATED_AT, USER_NAME", params=[tid]
    ).collect()
    if not rest:
        session.sql("UPDATE AIHOL.LAB.TEAMS SET STATUS = 'DISBANDED', UPDATED_AT = CURRENT_TIMESTAMP() WHERE TEAM_ID = ?", params=[tid]).collect()
        return {"left": tid, "team_closed": True}
    leader = t["LEADER"]
    if leader == user:
        leader = rest[0]["USER_NAME"]
        session.sql("UPDATE AIHOL.LAB.TEAMS SET LEADER = ?, UPDATED_AT = CURRENT_TIMESTAMP() WHERE TEAM_ID = ?", params=[leader, tid]).collect()
    return {"left": tid, "leader": leader}
$$;

CREATE OR REPLACE PROCEDURE AIHOL.LAB.ASSIGN_TEAM(USER_NAME VARCHAR, TEAM_ID VARCHAR)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
COMMENT = 'Hackathon facilitator: put an attendee in a team, or take them out (empty team id). Ignores the size limit'
EXECUTE AS OWNER
AS
$$
def run(session, user_name, team_id):
    user = (user_name or "").upper()
    tid = (team_id or "").strip().upper()
    me = session.sql(
        "SELECT LAB_ROLE, TEAM_ID FROM AIHOL.LAB.ATTENDEES WHERE USER_NAME = ? AND STATUS = 'ACTIVE'", params=[user]
    ).collect()
    if not me:
        return {"error": f"No active attendee {user}"}
    old = me[0]["TEAM_ID"]
    if old:
        r = session.sql("SELECT TEAM_ROLE FROM AIHOL.LAB.TEAMS WHERE TEAM_ID = ?", params=[old]).collect()
        if r:
            session.sql(f"REVOKE ROLE {r[0]['TEAM_ROLE']} FROM ROLE {me[0]['LAB_ROLE']}").collect()
    if not tid:
        session.sql("UPDATE AIHOL.LAB.ATTENDEES SET TEAM_ID = NULL, TEAM = NULL, UPDATED_AT = CURRENT_TIMESTAMP() WHERE USER_NAME = ?", params=[user]).collect()
        return {"user": user, "team_id": None}
    t = session.sql("SELECT NAME, TEAM_ROLE FROM AIHOL.LAB.TEAMS WHERE TEAM_ID = ? AND STATUS = 'ACTIVE'", params=[tid]).collect()
    if not t:
        return {"error": f"No active team {tid}"}
    session.sql(f"GRANT ROLE {t[0]['TEAM_ROLE']} TO ROLE {me[0]['LAB_ROLE']}").collect()
    session.sql(
        "UPDATE AIHOL.LAB.ATTENDEES SET TEAM_ID = ?, TEAM = ?, UPDATED_AT = CURRENT_TIMESTAMP() WHERE USER_NAME = ?",
        params=[tid, t[0]["NAME"], user],
    ).collect()
    return {"user": user, "team_id": tid}
$$;

CREATE OR REPLACE PROCEDURE AIHOL.LAB.DISBAND_TEAM(TEAM_ID VARCHAR, DROP_DB BOOLEAN DEFAULT FALSE)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
COMMENT = 'Hackathon facilitator: close a team, take its role from every member; the database is kept unless DROP_DB'
EXECUTE AS OWNER
AS
$$
def run(session, team_id, drop_db):
    tid = (team_id or "").strip().upper()
    t = session.sql("SELECT TEAM_DB, TEAM_ROLE FROM AIHOL.LAB.TEAMS WHERE TEAM_ID = ?", params=[tid]).collect()
    if not t:
        return {"error": f"No team {tid}"}
    members = session.sql(
        "SELECT USER_NAME, LAB_ROLE FROM AIHOL.LAB.ATTENDEES WHERE TEAM_ID = ?", params=[tid]
    ).collect()
    for m in members:
        session.sql(f"REVOKE ROLE {t[0]['TEAM_ROLE']} FROM ROLE {m['LAB_ROLE']}").collect()
    session.sql("UPDATE AIHOL.LAB.ATTENDEES SET TEAM_ID = NULL, TEAM = NULL, UPDATED_AT = CURRENT_TIMESTAMP() WHERE TEAM_ID = ?", params=[tid]).collect()
    session.sql("UPDATE AIHOL.LAB.TEAMS SET STATUS = 'DISBANDED', UPDATED_AT = CURRENT_TIMESTAMP() WHERE TEAM_ID = ?", params=[tid]).collect()
    if drop_db:
        session.sql(f"DROP DATABASE IF EXISTS {t[0]['TEAM_DB']}").collect()
    return {"team_id": tid, "members_removed": len(members), "database_dropped": bool(drop_db)}
$$;

GRANT USAGE ON PROCEDURE AIHOL.LAB.CREATE_TEAM(VARCHAR, VARCHAR, VARCHAR) TO ROLE AIHOL_ADMIN;
GRANT USAGE ON PROCEDURE AIHOL.LAB.JOIN_TEAM(VARCHAR, VARCHAR) TO ROLE AIHOL_ADMIN;
GRANT USAGE ON PROCEDURE AIHOL.LAB.LEAVE_TEAM(VARCHAR) TO ROLE AIHOL_ADMIN;
GRANT USAGE ON PROCEDURE AIHOL.LAB.ASSIGN_TEAM(VARCHAR, VARCHAR) TO ROLE AIHOL_ADMIN;
GRANT USAGE ON PROCEDURE AIHOL.LAB.DISBAND_TEAM(VARCHAR, BOOLEAN) TO ROLE AIHOL_ADMIN;

USE ROLE AIHOL_ADMIN;
