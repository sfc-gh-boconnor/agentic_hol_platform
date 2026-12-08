import { currentUser } from "@/lib/lab"
import { callVariant } from "@/lib/lab-mode"
import { cleanScore, cleanText } from "@/lib/hackathon-input"

export const dynamic = "force-dynamic"

// A judge scores one team on one criterion (setup/23 SCORE_TEAM checks the judge role and the conflict rules).
export async function POST(req: Request) {
  const b = (await req.json().catch(() => ({}))) as Record<string, unknown>
  try {
    const user = await currentUser()
    const team = cleanText(b.teamId, 10).toUpperCase()
    const criterion = cleanText(b.criterion, 60).toUpperCase()
    const note = cleanText(b.note, 1000)
    if (!team || !criterion) return Response.json({ error: "Pick a team and a criterion" }, { status: 400 })
    // the procedure rejects an out-of-range score; the range check here just gives a clear message early
    const score = cleanScore(b.score, 100)
    if (!score.ok) return Response.json({ error: score.error }, { status: 400 })
    const r = await callVariant("CALL AIHOL.LAB.SCORE_TEAM(?, ?, ?, ?, ?)", [user, team, criterion, score.value, note])
    if (r?.error) return Response.json({ error: r.error }, { status: 409 })
    return Response.json(r)
  } catch (e) {
    console.error(new Date().toISOString(), "[hackathon/score] failed", e)
    return Response.json({ error: "Couldn't save that score. Try again." }, { status: 500 })
  }
}
