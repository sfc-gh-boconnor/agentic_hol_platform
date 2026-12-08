"use client"

import { useState } from "react"
import { Button } from "@/components/ui/button"
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card"
import { postJson } from "@/components/lab/use-lab-mode"
import { Field } from "@/components/hackathon/team-panel"

type Turn = { role: "user" | "assistant"; text: string }

/** Ask the team mentor. It explains and points to lab steps and Snowflake docs; it doesn't build or judge the project. */
export function MentorChat() {
  const [turns, setTurns] = useState<Turn[]>([])
  const [question, setQuestion] = useState("")
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)

  async function ask(e: React.FormEvent) {
    e.preventDefault()
    const q = question.trim()
    if (!q || busy) return
    setBusy(true)
    setError(null)
    setTurns((t) => [...t, { role: "user", text: q }])
    setQuestion("")
    try {
      const r = await postJson<{ answer: string }>("/api/hackathon/mentor", { question: q, history: turns })
      setTurns((t) => [...t, { role: "assistant", text: r.answer }])
    } catch (err) {
      setError(err instanceof Error ? err.message : String(err))
    } finally {
      setBusy(false)
    }
  }

  return (
    <Card>
      <CardHeader>
        <CardTitle>Team mentor</CardTitle>
        <CardDescription>
          Ask how to do something. It answers from the lab and the Snowflake docs, with the step it came from. It won&apos;t build your project for you.
        </CardDescription>
      </CardHeader>
      <CardContent className="space-y-3">
        {turns.length > 0 && (
          <div className="max-h-96 space-y-3 overflow-y-auto">
            {turns.map((t, i) => (
              <div key={i} className={t.role === "user" ? "text-right" : ""}>
                <p className={t.role === "user" ? "inline-block rounded-md bg-muted px-3 py-2 text-sm" : "whitespace-pre-line text-sm"}>{t.text}</p>
              </div>
            ))}
          </div>
        )}
        {error && <p className="text-sm text-destructive">{error}</p>}
        <form className="flex gap-2" onSubmit={ask}>
          <Field placeholder="How do I make a semantic view my agent can use?" value={question} onChange={(e) => setQuestion(e.target.value)} />
          <Button type="submit" disabled={busy || !question.trim()}>{busy ? "Thinking..." : "Ask"}</Button>
        </form>
      </CardContent>
    </Card>
  )
}
