"use client"

import { useState } from "react"
import { Button } from "@/components/ui/button"
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card"
import { postJson } from "@/components/lab/use-lab-mode"
import { Field, useAction } from "@/components/hackathon/team-panel"
import type { HackathonView } from "@/lib/hackathon"

/** A team member records what the team built. Resubmitting replaces the earlier entry. */
export function SubmitPanel({ submission }: { submission: HackathonView["submission"] }) {
  const { busy, error, run } = useAction()
  const [title, setTitle] = useState(submission?.title ?? "")
  const [summary, setSummary] = useState(submission?.summary ?? "")
  const [demoUrl, setDemoUrl] = useState(submission?.demoUrl ?? "")
  return (
    <Card>
      <CardHeader>
        <CardTitle>{submission ? "Your submission" : "Submit your project"}</CardTitle>
        <CardDescription>
          {submission ? `Last saved by ${submission.submittedBy}. You can change it until judging closes.` : "One entry per team. Say what it does, for whom, and what Snowflake AI it uses."}
        </CardDescription>
      </CardHeader>
      <CardContent className="space-y-2">
        <Field placeholder="Project title" value={title} onChange={(e) => setTitle(e.target.value)} />
        <textarea
          className="min-h-28 w-full rounded-md border bg-background px-3 py-2 text-sm outline-none focus-visible:ring-2 focus-visible:ring-ring"
          placeholder="What it does, who it helps, and the Snowflake features it uses"
          value={summary}
          onChange={(e) => setSummary(e.target.value)}
        />
        <Field placeholder="Demo link (https://, optional)" value={demoUrl} onChange={(e) => setDemoUrl(e.target.value)} />
        {error && <p className="text-sm text-destructive">{error}</p>}
        <Button disabled={busy || !title.trim()} onClick={() => run(() => postJson("/api/hackathon/submit", { title, summary, demoUrl }))}>
          {submission ? "Save changes" : "Submit project"}
        </Button>
      </CardContent>
    </Card>
  )
}
