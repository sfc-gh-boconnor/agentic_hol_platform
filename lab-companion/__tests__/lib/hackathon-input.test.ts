import { describe, expect, it } from "vitest"
import { cleanDemoUrl, cleanJoinCode, cleanScore, cleanTeamName, cleanText } from "@/lib/hackathon-input"

describe("hackathon input checks", () => {
  it("trims and caps free text, dropping control characters", () => {
    expect(cleanText("  hello\u0001 world  ", 8)).toBe("hello  w")
    expect(cleanText(42, 10)).toBe("")
  })

  it("needs a team name of at least two characters", () => {
    expect(cleanTeamName(" A ")).toEqual({ ok: false, error: expect.any(String) })
    expect(cleanTeamName("Blue Owls")).toEqual({ ok: true, value: "Blue Owls" })
  })

  it("upper-cases and strips a join code", () => {
    expect(cleanJoinCode(" ab-c2 d9 ")).toBe("ABC2D9")
  })

  it("accepts an empty demo link and only https links", () => {
    expect(cleanDemoUrl("")).toEqual({ ok: true, value: null })
    expect(cleanDemoUrl("http://example.com")).toEqual({ ok: false, error: expect.any(String) })
    expect(cleanDemoUrl("https://example.com/demo")).toEqual({ ok: true, value: "https://example.com/demo" })
  })

  it("keeps scores inside the criterion's range", () => {
    expect(cleanScore(7.5, 10)).toEqual({ ok: true, value: 7.5 })
    expect(cleanScore("12", 10)).toEqual({ ok: false, error: "Score must be between 0 and 10" })
    expect(cleanScore("x", 10).ok).toBe(false)
  })
})
