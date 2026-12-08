import { querySnowflake } from "@/lib/snowflake"
import { currentUser } from "@/lib/lab"
import { cleanText } from "@/lib/hackathon-input"

export const dynamic = "force-dynamic"

type Turn = { role: "user" | "assistant"; text: string }

// The mentor runs with the attendee's own rights (callersRights), so their AI usage is billed to them and counted
// against their per-user quota (setup/24, task 2).
export async function POST(req: Request) {
  const b = (await req.json().catch(() => ({}))) as { question?: unknown; history?: unknown }
  try {
    await currentUser()
    const question = cleanText(b.question, 1000)
    if (!question) return Response.json({ error: "Ask a question first" }, { status: 400 })
    const history: Turn[] = Array.isArray(b.history)
      ? (b.history as Turn[]).slice(-6).filter((t) => (t.role === "user" || t.role === "assistant") && typeof t.text === "string").map((t) => ({ role: t.role, text: cleanText(t.text, 2000) }))
      : []
    const messages = [...history, { role: "user" as const, text: question }].map((t) => ({
      role: t.role,
      content: [{ type: "text", text: t.text }],
    }))
    const body = JSON.stringify({ messages, stream: false })
    const rows = await querySnowflake(
      "SELECT SNOWFLAKE.CORTEX.DATA_AGENT_RUN('AIHOL.AGENTS.HACKATHON_MENTOR', ?) AS R",
      { binds: [body], callersRights: true },
    )
    const raw = rows[0]?.R
    const r = typeof raw === "string" ? JSON.parse(raw) : raw
    const content: any[] = r?.content ?? []
    const text = content.filter((c) => c.type === "text").map((c) => c.text).join("\n").trim()
    return Response.json({ answer: text || "No answer came back. Try rephrasing the question." })
  } catch (e) {
    console.error(new Date().toISOString(), "[hackathon/mentor] failed", e)
    return Response.json({ error: "The mentor is unavailable right now. Ask a facilitator." }, { status: 500 })
  }
}
