import { currentUser } from "@/lib/lab"
import { callVariant } from "@/lib/lab-mode"
import { cleanJoinCode, cleanTeamName, cleanText } from "@/lib/hackathon-input"

export const dynamic = "force-dynamic"

export async function POST(req: Request) {
  const b = (await req.json().catch(() => ({}))) as Record<string, unknown>
  try {
    const user = await currentUser()
    const action = b.action
    if (action === "create") {
      const name = cleanTeamName(b.name)
      if (!name.ok) return Response.json({ error: name.error }, { status: 400 })
      const r = await callVariant("CALL AIHOL.LAB.CREATE_TEAM(?, ?, ?)", [user, name.value, cleanText(b.challenge, 200)])
      if (r?.error) return Response.json({ error: r.error }, { status: 409 })
      return Response.json(r)
    }
    if (action === "join") {
      const code = cleanJoinCode(b.code)
      if (code.length < 4) return Response.json({ error: "Enter the team's join code" }, { status: 400 })
      const r = await callVariant("CALL AIHOL.LAB.JOIN_TEAM(?, ?)", [user, code])
      if (r?.error) return Response.json({ error: r.error }, { status: 409 })
      return Response.json(r)
    }
    if (action === "leave") {
      const r = await callVariant("CALL AIHOL.LAB.LEAVE_TEAM(?)", [user])
      if (r?.error) return Response.json({ error: r.error }, { status: 409 })
      return Response.json(r)
    }
    return Response.json({ error: "Unknown action" }, { status: 400 })
  } catch (e) {
    console.error(new Date().toISOString(), "[hackathon/team] failed", e)
    return Response.json({ error: "Couldn't update your team. Try again or ask a facilitator." }, { status: 500 })
  }
}
