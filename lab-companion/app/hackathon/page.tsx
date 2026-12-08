import { PageHeader } from "@/components/page-header"
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card"
import { TeamPanel } from "@/components/hackathon/team-panel"
import { SubmitPanel } from "@/components/hackathon/submit-panel"
import { JudgePanel } from "@/components/hackathon/judge-panel"
import { MentorChat } from "@/components/hackathon/mentor-chat"
import { currentUser } from "@/lib/lab"
import { hackathonView } from "@/lib/hackathon"

export const dynamic = "force-dynamic"

export default async function HackathonPage() {
  const user = await currentUser()
  const view = await hackathonView(user)

  return (
    <main className="mx-auto w-full max-w-7xl space-y-6 px-4 py-6 sm:px-6 sm:py-10 lg:px-8">
      <PageHeader
        eyebrow="Hackathon"
        title={view.isJudge ? "Judge the projects" : view.team ? view.team.name : "Build a working answer in a team"}
        description={view.isJudge
          ? "Score each submitted project on every criterion. You can't score a team you're in, and you aren't in one."
          : "Pick a challenge, build an agent, app or semantic view on real data, and submit it before judging closes."}
      />

      {!view.isJudge && (
        <Card>
          <CardHeader>
            <CardTitle>The brief</CardTitle>
            <CardDescription>What the judges are looking for.</CardDescription>
          </CardHeader>
          <CardContent className="grid gap-3 text-sm md:grid-cols-2">
            {view.criteria.map((c) => (
              <div key={c.criterion}>
                <p className="font-medium">{c.criterion.replace(/_/g, " ").toLowerCase()}</p>
                <p className="text-muted-foreground">{c.description}</p>
              </div>
            ))}
          </CardContent>
        </Card>
      )}

      {view.isJudge ? (
        <section className="space-y-3">
          <h2 className="text-lg font-semibold">Scoring</h2>
          <JudgePanel criteria={view.criteria} submissions={view.submissions} myScores={view.myScores} />
        </section>
      ) : (
        <>
          <section className="space-y-3">
            <h2 className="text-lg font-semibold">Your team</h2>
            <TeamPanel team={view.team} />
          </section>
          {view.team && (
            <section className="space-y-3">
              <h2 className="text-lg font-semibold">Your project</h2>
              <SubmitPanel submission={view.submission} />
            </section>
          )}
          <section className="space-y-3">
            <h2 className="text-lg font-semibold">Ask the mentor</h2>
            <MentorChat />
          </section>
        </>
      )}

      <section className="space-y-3">
        <h2 className="text-lg font-semibold">Projects so far</h2>
        {view.submissions.length === 0 ? (
          <p className="text-sm text-muted-foreground">Nothing submitted yet.</p>
        ) : (
          <div className="grid gap-3 md:grid-cols-2">
            {view.submissions.map((s) => (
              <Card key={s.teamId}>
                <CardHeader>
                  <CardTitle className="text-base">{s.title}</CardTitle>
                  <CardDescription>{s.teamName}</CardDescription>
                </CardHeader>
                <CardContent className="space-y-2 text-sm">
                  <p className="whitespace-pre-line">{s.summary}</p>
                  {s.demoUrl && <a className="underline" href={s.demoUrl} target="_blank" rel="noreferrer">Open the demo</a>}
                </CardContent>
              </Card>
            ))}
          </div>
        )}
      </section>

      {(view.leaderboard.length > 0 || view.isJudge) && (
        <section className="space-y-3">
          <h2 className="text-lg font-semibold">Leaderboard</h2>
          {view.leaderboard.length === 0 ? (
            <p className="text-sm text-muted-foreground">No scores yet.</p>
          ) : (
            <table className="w-full text-sm">
              <thead className="text-left text-muted-foreground">
                <tr><th className="py-1">Team</th><th>Score (out of 100)</th><th>Criteria scored</th><th>Judges</th></tr>
              </thead>
              <tbody>
                {view.leaderboard.map((r) => (
                  <tr key={r.teamId} className="border-t">
                    <td className="py-1">{r.teamName}</td>
                    <td>{r.score}</td>
                    <td>{r.criteriaScored} of {r.criteriaTotal}</td>
                    <td>{r.judges}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </section>
      )}
    </main>
  )
}
