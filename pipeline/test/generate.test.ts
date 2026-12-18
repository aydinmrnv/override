import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { generateSpotHallucination } from "../src/generate/run.ts";
import { DraftSchema, generationChecks, GenerationSpecSchema, planGeneration, splitSentences, userMessage } from "../src/generate/spotHallucination.ts";
import { FixtureProvider } from "../src/runs/providers.ts";
import { ExerciseSchema } from "../src/schemas.ts";
import { verifyItem } from "../src/verify.ts";
import { FIXTURES, offlineLinks, printed, REPO_ROOT } from "./helpers.ts";

const spec = GenerationSpecSchema.parse(JSON.parse(readFileSync(path.join(REPO_ROOT, "content", "generation", "specs", "u06.json"), "utf8")));
const drafts = JSON.parse(readFileSync(path.join(FIXTURES, "generation-drafts.json"), "utf8")) as unknown[];
const model = { id: "claude-sonnet-5-5", provider: "anthropic" as const, inputPerMTok: 2, outputPerMTok: 10, batchDiscount: 0.5 };

describe("planning", () => {
  it("splits sources into numbered sentences", () => {
    expect(splitSentences("It opens at 9 a.m. on weekdays. Dr. Lee runs it. Closed Sundays!")).toEqual([
      { id: "s1", text: "It opens at 9 a.m. on weekdays." },
      { id: "s2", text: "Dr. Lee runs it." },
      { id: "s3", text: "Closed Sundays!" },
    ]);
    expect(splitSentences("The bus returns by 6 p.m. Lunch is included.").map((s) => s.text)).toEqual(["The bus returns by 6 p.m.", "Lunch is included."]);
  });
  it("spreads requests over sources and types, about 1 in 5 fully supported", () => {
    const plan = planGeneration(spec, 10);
    expect(plan.filter((p) => p.type === "none")).toHaveLength(2);
    expect(new Set(plan.map((p) => p.sourceId)).size).toBe(3);
    expect(userMessage(plan[0]!)).toMatch(/^Hallucination type: invented-fact\nDifficulty: 2\nVariant: 1\nSource sentences:\ns1: /);
  });
});

describe("generation checks", () => {
  const req = planGeneration(spec, 1)[0]!;
  it("flags a supported claim whose number is not in its sentence", () => {
    const d = DraftSchema.parse({ ...(drafts[0] as object), claims: [{ text: "The library opens at 8 a.m. on weekdays.", status: "supported", sourceSentenceId: "s1" }, { text: "Rooms cost money.", status: "unsupported" }] });
    const r = generationChecks(d, req);
    expect(r.find((c) => c.id === "source-match")?.status).toBe("warn");
    expect(r.find((c) => c.id === "generated-type")?.status).toBe("pass");
  });
  it("fails a draft with the wrong number of unsupported claims", () => {
    const d = DraftSchema.parse(drafts[1]);
    expect(generationChecks(d, req).find((c) => c.id === "generated-type")?.status).toBe("fail");
  });
});

describe("generateSpotHallucination", () => {
  it("produces a u06 batch whose items pass verification", async () => {
    const outputs = Object.fromEntries([0, 1, 2, 3, 4].map((i) => [`g${i}`, { draft: [JSON.stringify(drafts[i === 4 ? 1 : 0])] }]));
    const batch = await generateSpotHallucination(spec, 5, {
      provider: new FixtureProvider(outputs),
      model,
      fixture: true,
      links: offlineLinks(),
      used: new Set(["sth_u06_0001", "sth_u06_0007"]),
      batchId: "gen-sth-u06-test-1",
      now: () => new Date("2026-12-18T10:00:00Z"),
    });
    // Request 5 asks for "none" and gets the all-supported draft; requests 1 to 4 get the one-hallucination draft.
    // Request 0 uses the library source, so its claims cite real sentences; 1 to 3 use other sources and may fail tags.
    const ids = [...batch.items.map((i) => String(i.id)), ...(batch.failed ?? []).map((f) => f.id)].sort();
    expect(ids[0]).toBe("sth_u06_0008");
    expect(batch.items.length).toBeGreaterThan(0);
    for (const item of batch.items) {
      const { _reviewHints, ...clean } = item as Record<string, unknown>;
      const results = await verifyItem(clean, { run: async () => printed(""), links: offlineLinks() });
      expect(results.filter((r) => r.status === "fail")).toEqual([]);
      const parsed = ExerciseSchema.parse(clean);
      if (parsed.type === "spotHallucination" && parsed.payload.hasHallucination) {
        expect(parsed.payload.diagnosisOptions).toHaveLength(4);
        expect(parsed.payload.fixOptions).toBeUndefined();
      }
    }
    expect(Object.values(batch.decisions).every((d) => d.status === "pending")).toBe(true);
  });

  it("logs failed model calls and bad replies, never as reviewable items", async () => {
    const batch = await generateSpotHallucination(spec, 2, {
      provider: new FixtureProvider({ g0: { draft: ["not json"] } }),
      model,
      fixture: true,
      links: offlineLinks(),
      used: new Set(),
      batchId: "x-1",
    });
    expect(batch.items).toEqual([]);
    expect(batch.failed!.map((f) => f.reasons[0])).toEqual([expect.stringMatching(/draft schema/), expect.stringMatching(/model call failed/)]);
  });
});
