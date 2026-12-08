// Pure input checks for the hackathon routes (shared by the API routes and tests).

export function cleanText(value: unknown, max: number): string {
  if (typeof value !== "string") return ""
  return value.replace(/[\x00-\x08\x0b-\x1f]/g, " ").trim().slice(0, max)
}

export function cleanTeamName(value: unknown): { ok: true; value: string } | { ok: false; error: string } {
  const name = cleanText(value, 60)
  if (name.length < 2) return { ok: false, error: "Give the team a name of at least two characters" }
  return { ok: true, value: name }
}

export function cleanJoinCode(value: unknown): string {
  return cleanText(value, 12).toUpperCase().replace(/[^A-Z0-9]/g, "")
}

export function cleanDemoUrl(value: unknown): { ok: true; value: string | null } | { ok: false; error: string } {
  const url = cleanText(value, 500)
  if (!url) return { ok: true, value: null }
  if (!url.toLowerCase().startsWith("https://")) return { ok: false, error: "The demo link must start with https://" }
  return { ok: true, value: url }
}

export function cleanScore(value: unknown, max: number): { ok: true; value: number } | { ok: false; error: string } {
  const n = typeof value === "number" ? value : Number(value)
  if (!Number.isFinite(n) || n < 0 || n > max) return { ok: false, error: `Score must be between 0 and ${max}` }
  return { ok: true, value: n }
}
