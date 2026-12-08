"use client"

import { useState } from "react"
import { Button } from "@/components/ui/button"
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card"
import { postJson } from "@/components/lab/use-lab-mode"
import { Field, useAction } from "@/components/hackathon/team-panel"
import type { Criterion, HackathonView } from "@/lib/hackathon"

type Sub = HackathonView["submissions"][number]

/** A judge scores each submitted team on each criterion. Judges can't score their own team (not in a team at all). */
export function JudgePanel({ criteria, submissions, myScores }: { criteria: Criterion[]; submissions: Sub[]; myScores: HackathonView["myScores"] }) {
  return (
    <div className="space-y-4">
      {submissions.length === 0 && <p className="text-sm text-muted-foreground">No submissions yet.</p>}
      {submissions.map((s) => (
        <TeamScoring key={s.teamId} sub={s} criteria={criteria} myScores={myScores.filter((m) => m.teamId === s.teamId)} />
      ))}
    </div>
  )
}

function TeamScoring({ sub, criteria, myScores }: { sub: Sub; criteria: Criterion[]; myScores: HackathonView["myScores"] }) {
  const { busy, error, run } = useAction()
  const [values, setValues] = useState<Record<string, string>>({})
  const saved = (c: string) => myScores.find((m) => m.criterion === c)
  return (
    <Card>
      <CardHeader>
        <CardTitle className="text-base">{sub.title}</CardTitle>
        <CardDescription>{sub.teamName}{sub.demoUrl ? " · " : ""}{sub.demoUrl && <a className="underline" href={sub.demoUrl} target="_blank" rel="noreferrer">demo</a>}</CardDescription>
      </CardHeader>
      <CardContent className="space-y-3">
        <p className="text-sm whitespace-pre-line">{sub.summary}</p>
        <div className="grid gap-2 md:grid-cols-2">
          {criteria.map((c) => (
            <div key={c.criterion} className="flex items-center gap-2">
              <span className="w-40 shrink-0 text-xs" title={c.description}>{c.criterion.replace(/_/g, " ").toLowerCase()} (max {c.maxScore})</span>
              <Field
                type="number"
                min={0}
                max={c.maxScore}
                step="0.5"
                placeholder={saved(c.criterion) ? String(saved(c.criterion)!.score) : "score"}
                value={values[c.criterion] ?? ""}
                onChange={(e) => setValues({ ...values, [c.criterion]: e.target.value })}
                className="w-24"
              />
              <Button
                size="sm"
                variant="outline"
                disabled={busy || values[c.criterion] === undefined || values[c.criterion] === ""}
                onClick={() => run(() => postJson("/api/hackathon/score", { teamId: sub.teamId, criterion: c.criterion, score: Number(values[c.criterion]) }))}
              >
                Save
              </Button>
            </div>
          ))}
        </div>
        {error && <p className="text-sm text-destructive">{error}</p>}
      </CardContent>
    </Card>
  )
}
