"use client"

import { useState } from "react"
import { useRouter } from "next/navigation"
import { Button } from "@/components/ui/button"
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card"
import { postJson } from "@/components/lab/use-lab-mode"
import { cn } from "@/lib/utils"
import type { HackathonView } from "@/lib/hackathon"

export function Field({ className, ...p }: React.InputHTMLAttributes<HTMLInputElement>) {
  return <input {...p} className={cn("h-10 w-full rounded-md border bg-background px-3 text-sm outline-none focus-visible:ring-2 focus-visible:ring-ring", className)} />
}

export function useAction() {
  const router = useRouter()
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)
  async function run(fn: () => Promise<unknown>) {
    setBusy(true)
    setError(null)
    try {
      await fn()
      router.refresh()
    } catch (err) {
      setError(err instanceof Error ? err.message : String(err))
    } finally {
      setBusy(false)
    }
  }
  return { busy, error, run }
}

/** Create a team (the leader gets a join code) or join one with its code. Leaving passes the leader role on. */
export function TeamPanel({ team }: { team: HackathonView["team"] }) {
  const { busy, error, run } = useAction()
  const [name, setName] = useState("")
  const [challenge, setChallenge] = useState("")
  const [code, setCode] = useState("")

  if (team) {
    return (
      <Card>
        <CardHeader>
          <CardTitle>{team.name}</CardTitle>
          <CardDescription>{team.challenge || "No challenge chosen yet"}</CardDescription>
        </CardHeader>
        <CardContent className="space-y-4">
          <div>
            <p className="text-xs uppercase tracking-wider text-muted-foreground">Join code</p>
            <p className="font-mono text-2xl font-semibold tracking-widest">{team.joinCode}</p>
            <p className="text-xs text-muted-foreground">Share it with teammates. Teams have 3 to 6 people.</p>
          </div>
          <div>
            <p className="text-xs uppercase tracking-wider text-muted-foreground">Team ({team.members.length})</p>
            <ul className="mt-1 space-y-1 text-sm">
              {team.members.map((m) => <li key={m.userName}>{m.name}</li>)}
            </ul>
          </div>
          {error && <p className="text-sm text-destructive">{error}</p>}
          <Button variant="outline" disabled={busy} onClick={() => run(() => postJson("/api/hackathon/team", { action: "leave" }))}>
            Leave team
          </Button>
        </CardContent>
      </Card>
    )
  }

  return (
    <div className="grid gap-4 md:grid-cols-2">
      <Card>
        <CardHeader>
          <CardTitle>Start a team</CardTitle>
          <CardDescription>You become the leader. You get a join code for your teammates.</CardDescription>
        </CardHeader>
        <CardContent className="space-y-2">
          <Field placeholder="Team name" value={name} onChange={(e) => setName(e.target.value)} />
          <Field placeholder="The challenge you're picking (optional)" value={challenge} onChange={(e) => setChallenge(e.target.value)} />
          <Button disabled={busy || name.trim().length < 2} onClick={() => run(() => postJson("/api/hackathon/team", { action: "create", name, challenge }))}>
            Create team
          </Button>
        </CardContent>
      </Card>
      <Card>
        <CardHeader>
          <CardTitle>Join a team</CardTitle>
          <CardDescription>Ask your leader for the six-character join code.</CardDescription>
        </CardHeader>
        <CardContent className="space-y-2">
          <Field placeholder="Join code" value={code} onChange={(e) => setCode(e.target.value.toUpperCase())} className="font-mono tracking-widest" />
          <Button variant="outline" disabled={busy || code.trim().length < 4} onClick={() => run(() => postJson("/api/hackathon/team", { action: "join", code }))}>
            Join team
          </Button>
        </CardContent>
      </Card>
      {error && <p className="text-sm text-destructive md:col-span-2">{error}</p>}
    </div>
  )
}
