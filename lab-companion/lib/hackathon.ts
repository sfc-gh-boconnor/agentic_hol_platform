// Server-only: the hackathon's data for one attendee, judges and facilitators (AIHOL.LAB, setup/22 and 23).
import { querySnowflake } from "@/lib/snowflake"

export type Criterion = { criterion: string; description: string; maxScore: number; weight: number }

export type HackathonView = {
  user: string
  team: null | {
    teamId: string
    name: string
    challenge: string
    joinCode: string
    members: { userName: string; name: string }[]
  }
  submission: null | { title: string; summary: string; demoUrl: string | null; submittedBy: string; submittedAt: string }
  isJudge: boolean
  criteria: Criterion[]
  submissions: { teamId: string; teamName: string; title: string; summary: string; demoUrl: string | null }[]
  leaderboardVisible: boolean
  leaderboard: { teamName: string; teamId: string; score: number; criteriaScored: number; criteriaTotal: number; judges: number }[]
  myScores: { teamId: string; criterion: string; score: number; note: string | null }[]
}

const str = (v: unknown) => (v == null ? "" : String(v))
const num = (v: unknown) => (v == null ? 0 : Number(v))

export async function hackathonView(user: string): Promise<HackathonView> {
  const u = user.toUpperCase()
  const [meRow] = await querySnowflake(
    "SELECT TEAM_ID, COALESCE(IS_JUDGE, FALSE) AS IS_JUDGE FROM AIHOL.LAB.ATTENDEES WHERE USER_NAME = ? AND STATUS = 'ACTIVE'",
    { binds: [u] },
  )
  const teamId = meRow?.TEAM_ID ? String(meRow.TEAM_ID) : null
  const isJudge = meRow?.IS_JUDGE === true

  const [criteriaRows, visRows, boardRows, subRows] = await Promise.all([
    querySnowflake("SELECT CRITERION, DESCRIPTION, MAX_SCORE, WEIGHT FROM AIHOL.LAB.JUDGING_CRITERIA ORDER BY WEIGHT DESC, CRITERION"),
    querySnowflake("SELECT COALESCE(MAX(VALUE), 'FALSE') = 'TRUE' AS V FROM AIHOL.LAB.SETUP_CONFIG WHERE KEY = 'LEADERBOARD_VISIBLE'"),
    querySnowflake("SELECT TEAM_NAME, TEAM_ID, SCORE_OUT_OF_100, CRITERIA_SCORED, CRITERIA_TOTAL, JUDGES FROM AIHOL.LAB.LEADERBOARD ORDER BY SCORE_OUT_OF_100 DESC"),
    querySnowflake("SELECT TEAM_NAME, TEAM_ID, TITLE, SUMMARY, DEMO_URL FROM AIHOL.LAB.PROJECT_SUBMISSIONS ORDER BY SUBMITTED_AT"),
  ])

  let team: HackathonView["team"] = null
  let submission: HackathonView["submission"] = null
  if (teamId) {
    const [t] = await querySnowflake(
      "SELECT TEAM_ID, NAME, CHALLENGE, JOIN_CODE FROM AIHOL.LAB.TEAMS WHERE TEAM_ID = ? AND STATUS = 'ACTIVE'",
      { binds: [teamId] },
    )
    if (t) {
      const members = await querySnowflake(
        "SELECT USER_NAME, FIRST_NAME, LAST_NAME FROM AIHOL.LAB.ATTENDEES WHERE TEAM_ID = ? AND STATUS = 'ACTIVE' ORDER BY USER_NAME",
        { binds: [teamId] },
      )
      team = {
        teamId,
        name: str(t.NAME),
        challenge: str(t.CHALLENGE),
        joinCode: str(t.JOIN_CODE),
        members: members.map((m) => ({
          userName: str(m.USER_NAME),
          name: `${str(m.FIRST_NAME)} ${str(m.LAST_NAME)}`.trim() || str(m.USER_NAME),
        })),
      }
      const [s] = await querySnowflake(
        "SELECT TITLE, SUMMARY, DEMO_URL, SUBMITTED_BY, SUBMITTED_AT FROM AIHOL.LAB.SUBMISSIONS WHERE TEAM_ID = ?",
        { binds: [teamId] },
      )
      if (s) {
        submission = {
          title: str(s.TITLE),
          summary: str(s.SUMMARY),
          demoUrl: s.DEMO_URL ? str(s.DEMO_URL) : null,
          submittedBy: str(s.SUBMITTED_BY),
          submittedAt: str(s.SUBMITTED_AT),
        }
      }
    }
  }

  const myScores = isJudge
    ? (
        await querySnowflake(
          "SELECT TEAM_ID, CRITERION, SCORE, COMMENT FROM AIHOL.LAB.SCORES WHERE JUDGE = ? AND JUDGE_KIND = 'HUMAN' ORDER BY TEAM_ID, CRITERION",
          { binds: [u] },
        )
      ).map((r) => ({ teamId: str(r.TEAM_ID), criterion: str(r.CRITERION), score: num(r.SCORE), note: r.COMMENT ? str(r.COMMENT) : null }))
    : []

  const leaderboardVisible = visRows[0]?.V === true
  return {
    user: u,
    team,
    submission,
    isJudge,
    criteria: criteriaRows.map((c) => ({ criterion: str(c.CRITERION), description: str(c.DESCRIPTION), maxScore: num(c.MAX_SCORE), weight: num(c.WEIGHT) })),
    submissions: subRows.map((r) => ({ teamId: str(r.TEAM_ID), teamName: str(r.TEAM_NAME), title: str(r.TITLE), summary: str(r.SUMMARY), demoUrl: r.DEMO_URL ? str(r.DEMO_URL) : null })),
    leaderboardVisible,
    // judges see the board at any time; attendees only once the facilitator shows it
    leaderboard: isJudge || leaderboardVisible
      ? boardRows.map((r) => ({ teamName: str(r.TEAM_NAME), teamId: str(r.TEAM_ID), score: num(r.SCORE_OUT_OF_100), criteriaScored: num(r.CRITERIA_SCORED), criteriaTotal: num(r.CRITERIA_TOTAL), judges: num(r.JUDGES) }))
      : [],
    myScores,
  }
}

export async function facilitatorView() {
  const [teams, judges, vis] = await Promise.all([
    querySnowflake(
      "SELECT TEAM_ID, NAME, LEADER, MEMBERS, MEMBER_NAMES, STATUS FROM AIHOL.LAB.TEAM_ROSTER WHERE STATUS = 'ACTIVE' ORDER BY TEAM_ID",
    ),
    querySnowflake("SELECT USER_NAME FROM AIHOL.LAB.ATTENDEES WHERE IS_JUDGE AND STATUS = 'ACTIVE' ORDER BY USER_NAME"),
    querySnowflake("SELECT COALESCE(MAX(VALUE), 'FALSE') = 'TRUE' AS V FROM AIHOL.LAB.SETUP_CONFIG WHERE KEY = 'LEADERBOARD_VISIBLE'"),
  ])
  return {
    teams: teams.map((t) => ({ teamId: str(t.TEAM_ID), teamName: str(t.NAME), leader: str(t.LEADER), members: num(t.MEMBERS), challenge: "" })),
    judges: judges.map((j) => str(j.USER_NAME)),
    leaderboardVisible: vis[0]?.V === true,
  }
}
