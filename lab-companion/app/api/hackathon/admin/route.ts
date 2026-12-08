import { callVariant, isLabAdmin } from "@/lib/lab-mode"
import { cleanJoinCode, cleanText } from "@/lib/hackathon-input"

export const dynamic = "force-dynamic"

// Facilitator actions: judges, leaderboard visibility, closing a team. Gated to AIHOL_ADMIN.
export async function POST(req: Request) {
  const b = (await req.json().catch(() => ({}))) as Record<string, unknown>
  try {
    if (!(await isLabAdmin())) return Response.json({ error: "Only facilitators can do this" }, { status: 403 })
    const action = b.action
    if (action === "judge") {
      const user = cleanText(b.user, 120).toUpperCase()
      if (!user) return Response.json({ error: "Enter the attendee's user name" }, { status: 400 })
      const r = await callVariant("CALL AIHOL.LAB.SET_JUDGE(?, ?)", [user, b.on === true])
      if (r?.error) return Response.json({ error: r.error }, { status: 409 })
      return Response.json(r)
    }
    if (action === "visibility") {
      const r = await callVariant("CALL AIHOL.LAB.SET_LEADERBOARD_VISIBLE(?)", [b.on === true])
      return Response.json(r)
    }
    if (action === "disband") {
      const team = cleanJoinCode(b.teamId)
      if (!team) return Response.json({ error: "Pick a team" }, { status: 400 })
      const r = await callVariant("CALL AIHOL.LAB.DISBAND_TEAM(?, ?)", [team, b.dropDatabase === true])
      if (r?.error) return Response.json({ error: r.error }, { status: 409 })
      return Response.json(r)
    }
    return Response.json({ error: "Unknown action" }, { status: 400 })
  } catch (e) {
    console.error(new Date().toISOString(), "[hackathon/admin] failed", e)
    return Response.json({ error: "Couldn't make that change. Try again." }, { status: 500 })
  }
}
