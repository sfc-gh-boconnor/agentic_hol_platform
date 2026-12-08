"use client"

import { useState } from "react"
import { Button } from "@/components/ui/button"
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card"
import { postJson } from "@/components/lab/use-lab-mode"
import { Field, useAction } from "@/components/hackathon/team-panel"

type Team = { teamId: string; teamName: string; challenge: string; members: number; leader: string }

/** Facilitators: judges, the leaderboard, and closing a team. Server checks the AIHOL_ADMIN role on every call. */
export function FacilitatorActions({ visible, judges }: { visible: boolean; judges: string[] }) {
  const { busy, error, run } = useAction()
  const [user, setUser] = useState("")
  return (
    <Card>
      <CardHeader>
        <CardTitle>Judging</CardTitle>
        <CardDescription>Judges can&apos;t be in a team. Judges see the leaderboard at any time; attendees see it when you show it.</CardDescription>
      </CardHeader>
      <CardContent className="space-y-4">
        <div className="flex flex-wrap items-center gap-2">
          <Button variant={visible ? "outline" : "default"} disabled={busy} onClick={() => run(() => postJson("/api/hackathon/admin", { action: "visibility", on: !visible }))}>
            {visible ? "Hide leaderboard from attendees" : "Show leaderboard to attendees"}
          </Button>
          <span className="text-xs text-muted-foreground">Currently {visible ? "shown" : "hidden"}</span>
        </div>
        <div className="space-y-2">
          <p className="text-sm font-medium">Judges ({judges.length})</p>
          <p className="text-sm text-muted-foreground">{judges.length ? judges.join(", ") : "None yet"}</p>
          <div className="flex gap-2">
            <Field placeholder="Attendee user name" value={user} onChange={(e) => setUser(e.target.value.toUpperCase())} className="font-mono" />
            <Button variant="outline" disabled={busy || !user.trim()} onClick={() => run(() => postJson("/api/hackathon/admin", { action: "judge", user, on: true }))}>Make judge</Button>
            <Button variant="outline" disabled={busy || !user.trim()} onClick={() => run(() => postJson("/api/hackathon/admin", { action: "judge", user, on: false }))}>Remove judge</Button>
          </div>
        </div>
        {error && <p className="text-sm text-destructive">{error}</p>}
      </CardContent>
    </Card>
  )
}

export function TeamList({ teams }: { teams: Team[] }) {
  const { busy, error, run } = useAction()
  return (
    <div className="space-y-2">
      {teams.length === 0 && <p className="text-sm text-muted-foreground">No teams yet.</p>}
      {teams.map((t) => (
        <div key={t.teamId} className="flex flex-wrap items-center justify-between gap-2 rounded-md border px-3 py-2 text-sm">
          <span><span className="font-mono">{t.teamId}</span> {t.teamName} · {t.members} members · leader {t.leader}</span>
          <Button size="sm" variant="outline" disabled={busy} onClick={() => run(() => postJson("/api/hackathon/admin", { action: "disband", teamId: t.teamId }))}>
            Close team
          </Button>
        </div>
      ))}
      {error && <p className="text-sm text-destructive">{error}</p>}
    </div>
  )
}
