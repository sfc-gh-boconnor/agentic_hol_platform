import { currentUser } from "@/lib/lab"
import { callVariant } from "@/lib/lab-mode"
import { cleanDemoUrl, cleanText } from "@/lib/hackathon-input"

export const dynamic = "force-dynamic"

export async function POST(req: Request) {
  const b = (await req.json().catch(() => ({}))) as Record<string, unknown>
  try {
    const user = await currentUser()
    const title = cleanText(b.title, 120)
    const summary = cleanText(b.summary, 2000)
    const demo = cleanDemoUrl(b.demoUrl)
    if (!title) return Response.json({ error: "Give the project a title" }, { status: 400 })
    if (!demo.ok) return Response.json({ error: demo.error }, { status: 400 })
    const r = await callVariant("CALL AIHOL.LAB.SUBMIT_PROJECT(?, ?, ?, ?)", [user, title, summary, demo.value ?? ""])
    if (r?.error) return Response.json({ error: r.error }, { status: 409 })
    return Response.json(r)
  } catch (e) {
    console.error(new Date().toISOString(), "[hackathon/submit] failed", e)
    return Response.json({ error: "Couldn't save your submission. Try again." }, { status: 500 })
  }
}
