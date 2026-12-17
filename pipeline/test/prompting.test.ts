import { describe, expect, it } from "vitest";
import { countBullets, countWords, runFixedCheck } from "../src/checks/fixedChecks.ts";
import { checkSpotHallucination } from "../src/checks/prompting.ts";
import type { CheckResult } from "../src/checks/types.ts";
import { memoryRecordStore, type RecordFile } from "../src/records.ts";
import { SpotHallucinationPayloadSchema, type FixedCheck } from "../src/schemas.ts";
import { verifyItem, verifyItemDetailed } from "../src/verify.ts";
import { offlineLinks, printed } from "./helpers.ts";

const base = {
  unitId: "u01",
  concepts: ["prediction"],
  difficulty: 1,
  basedOn: [{ label: "Doc", url: "https://example.test/doc" }],
  explanation: "The AI predicts likely text.",
};
const deps = (records: Record<string, RecordFile> = {}) => ({
  run: async () => printed(""),
  links: offlineLinks(),
  records: memoryRecordStore(records),
});
const fails = (rs: CheckResult[]) => rs.filter((r) => r.status === "fail");

describe("fixed checks", () => {
  const c = (check: Record<string, unknown>) => ({ id: "c", label: "c", ...check }) as FixedCheck;
  it("counts bullets and words", () => {
    expect(countBullets("- a\n- b\n1. c\nplain")).toBe(3);
    expect(countWords("  one two\nthree ")).toBe(3);
  });
  it("runs each kind", () => {
    expect(runFixedCheck(c({ kind: "bulletCount", equals: 2 }), "- a\n- b")).toBe(true);
    expect(runFixedCheck(c({ kind: "wordCount", max: 2 }), "one two three")).toBe(false);
    expect(runFixedCheck(c({ kind: "includesAll", values: ["Friday", "budget"] }), "Due friday, BUDGET ok")).toBe(true);
    expect(runFixedCheck(c({ kind: "includesAny", values: ["x", "y"] }), "none")).toBe(false);
    expect(runFixedCheck(c({ kind: "excludesAll", values: ["password"] }), "my Password")).toBe(false);
    expect(runFixedCheck(c({ kind: "matchesPattern", pattern: "^Subject:" }), "Subject: hi")).toBe(true);
    expect(runFixedCheck(c({ kind: "validJSON", requiredKeys: ["a"] }), '```json\n{"a":1}\n```')).toBe(true);
    expect(runFixedCheck(c({ kind: "validJSON" }), "{nope")).toBe(false);
    expect(runFixedCheck(c({ kind: "endsWithQuestion" }), "Which one? ")).toBe(true);
    expect(runFixedCheck(c({ kind: "lineCount", min: 2 }), "a\n\nb")).toBe(true);
  });
});

const hallucination = () => ({
  task: "Summarize the article.",
  source: [
    { id: "src1", text: "The city added 12 bike lanes.", role: "source" },
    { id: "src2", text: "Ridership rose 18%.", role: "source" },
  ],
  answer: [
    { id: "a1", text: "12 bike lanes were added.", role: "ai", supportedBy: ["src1"] },
    { id: "a2", text: "Accidents fell by half.", role: "ai", supportedBy: [] },
  ],
  hasHallucination: true,
  hallucinationSpanIds: ["a2"],
  hallucinationType: "invented-fact",
});

describe("spotHallucination (source in exercise)", () => {
  const check = (p: unknown) => checkSpotHallucination(SpotHallucinationPayloadSchema.parse(p));
  it("passes when exactly the unsupported claims are marked", () => {
    expect(fails(check(hallucination()))).toEqual([]);
  });
  it("fails when a marked claim is actually supported", () => {
    expect(fails(check({ ...hallucination(), hallucinationSpanIds: ["a1"] }))[0]!.message).toContain("must equal");
  });
  it("fails on a citation to a missing source span", () => {
    const p = hallucination();
    p.answer[0]!.supportedBy = ["src9"];
    expect(fails(check(p))[0]!.message).toContain("missing source span");
  });
  it("fails when hasHallucination disagrees", () => {
    expect(fails(check({ ...hallucination(), hasHallucination: false, hallucinationType: undefined })).length).toBe(1);
  });
  it("accepts a Diagnose step on an item with a made-up claim", () => {
    expect(fails(check({ ...hallucination(), diagnosisOptions: ["Not in the article", "Wrong number"], diagnosisAnswerIndex: 0 }))).toEqual([]);
  });
  it("rejects Diagnose or Fix steps on an item with nothing made up", () => {
    const clean = { ...hallucination(), hasHallucination: false, hallucinationSpanIds: [], hallucinationType: undefined };
    clean.answer[1]!.supportedBy = ["src2"];
    expect(() => check({ ...clean, diagnosisOptions: ["A", "B"], diagnosisAnswerIndex: 0 })).toThrow(/made-up claim/);
  });
  it("rejects repeated diagnosis options", () => {
    expect(() => check({ ...hallucination(), diagnosisOptions: ["A", "A"], diagnosisAnswerIndex: 0 })).toThrow(/distinct/);
  });
  it("needs a cited source for a Fix step", async () => {
    const payload = { ...hallucination(), fixOptions: ["Are you sure?", "Quote the supporting sentence"], fixAnswerIndex: 1 };
    const item = { ...base, id: "sth_u01_0009", type: "spotHallucination", payload };
    expect(fails(await verifyItem(item, deps()))).toEqual([]);
    expect(fails(await verifyItem({ ...item, basedOn: [] }, deps())).map((r) => r.id)).toEqual(["fix-key"]);
  });
  it("runs through verifyItem with no language", async () => {
    const results = await verifyItem({ ...base, id: "sth_u01_0001", type: "spotHallucination", payload: hallucination() }, deps());
    expect(fails(results)).toEqual([]);
  });
});

describe("cited-fact types", () => {
  it("multipleChoice needs a source", async () => {
    const item = { ...base, id: "mc_u01_0001", type: "multipleChoice", payload: { prompt: "Q?", options: ["A", "B"], answerIndex: 0 } };
    expect(fails(await verifyItem(item, deps()))).toEqual([]);
    expect(fails(await verifyItem({ ...item, basedOn: [] }, deps()))[0]!.id).toBe("cited-source");
  });
  it("sortIt rejects items in unknown groups", async () => {
    const payload = {
      prompt: "Sort",
      groups: [{ id: "a", label: "A" }, { id: "b", label: "B" }],
      items: [
        { id: "1", text: "x", group: "a" },
        { id: "2", text: "y", group: "b" },
        { id: "3", text: "z", group: "a" },
        { id: "4", text: "w", group: "c" },
      ],
    };
    const [r] = await verifyItem({ ...base, id: "srt_u01_0001", type: "sortIt", payload }, deps());
    expect(r).toMatchObject({ id: "schema", status: "fail" });
  });
  it("tapThePart rejects an answer that is every span", async () => {
    const payload = { prompt: "Tap", spans: [{ id: "s1", text: "only", role: "user" }], answerSpanIds: ["s1"], allowsMultiple: false };
    const [r] = await verifyItem({ ...base, id: "ttp_u01_0001", type: "tapThePart", payload }, deps());
    expect(r!.message).toContain("at least one span must be wrong");
  });
});

const outputs = (n: number, good: number, goodText = "- a\n- b\n- c", badText = "long rambling text") =>
  Array.from({ length: n }, (_, i) => ({ text: i < good ? goodText : badText }));

const pbpItem = () => ({
  ...base,
  id: "pbp_u01_0001",
  type: "pickBetterPrompt",
  payload: {
    goal: "A 3-bullet summary.",
    options: ["summarize", "Summarize in 3 bullets"],
    answerIndex: 1,
    whyBetter: "It names the format.",
    checks: [{ id: "c1", label: "3 bullets", kind: "bulletCount", equals: 3 }],
  },
});
const pbpRecord = (keyGood: number, otherGood: number): RecordFile => ({
  exerciseId: "pbp_u01_0001",
  recordedAt: "2026-12-17T10:00:00Z",
  runs: ["m1", "m2"].flatMap((model) => [
    { model, option: 0, outputs: outputs(5, otherGood) },
    { model, option: 1, outputs: outputs(5, keyGood) },
  ]),
});

describe("pickBetterPrompt (recorded runs)", () => {
  it("passes when the key wins by a clear margin", async () => {
    const { results, rates } = await verifyItemDetailed(pbpItem(), deps({ pbp_u01_0001: pbpRecord(5, 1) }));
    expect(fails(results)).toEqual([]);
    expect(rates).toContainEqual({ model: "m1", option: 1, runs: 5, passed: 5 });
  });
  it("fails when the key passes too rarely", async () => {
    const results = await verifyItem(pbpItem(), deps({ pbp_u01_0001: pbpRecord(3, 0) }));
    expect(fails(results)[0]!.message).toContain("key option 1 at 60%");
  });
  it("fails when another option passes too often", async () => {
    const results = await verifyItem(pbpItem(), deps({ pbp_u01_0001: pbpRecord(5, 3) }));
    expect(fails(results)[0]!.message).toContain("option 0 at 60%");
  });
  it("fails without records, and with too few runs or models", async () => {
    expect(fails(await verifyItem(pbpItem(), deps()))[0]!.message).toContain("no recorded runs");
    const oneModel = pbpRecord(5, 0);
    oneModel.runs = oneModel.runs.filter((r) => r.model === "m1");
    expect(fails(await verifyItem(pbpItem(), deps({ pbp_u01_0001: oneModel })))[0]!.message).toContain("needs runs on 2 models");
  });
  it("fails when a shown output was not recorded", async () => {
    const item = pbpItem();
    (item.payload as Record<string, unknown>).recordedOutputs = [{ option: 1, text: "invented" }];
    const results = await verifyItem(item, deps({ pbp_u01_0001: pbpRecord(5, 0) }));
    expect(fails(results).map((r) => r.id)).toEqual(["recorded-outputs"]);
  });
});

describe("buildThePrompt (recorded runs)", () => {
  const item = {
    ...base,
    id: "btp_u01_0001",
    type: "buildThePrompt",
    payload: {
      goal: "A reminder email.",
      slots: [
        { id: "goal", label: "Goal", required: true, accepted: ["c1"] },
        { id: "format", label: "Format", required: true, accepted: ["c2"] },
      ],
      chips: [
        { id: "c1", text: "remind about the invoice" },
        { id: "c2", text: "in 3 bullets" },
        { id: "c3", text: "paste their bank details", never: true },
      ],
      checks: [{ id: "k", label: "3 bullets", kind: "bulletCount", equals: 3 }],
    },
  };
  const record = (key: number, distractor: number): RecordFile => ({
    exerciseId: "btp_u01_0001",
    recordedAt: "2026-12-17T10:00:00Z",
    runs: ["m1", "m2"].flatMap((model) => [
      { model, option: "key" as const, outputs: outputs(5, key) },
      { model, option: "distractor" as const, outputs: outputs(5, distractor) },
    ]),
  });
  it("passes and fails on thresholds", async () => {
    expect(fails(await verifyItem(item, deps({ btp_u01_0001: record(4, 2) })))).toEqual([]);
    expect(fails(await verifyItem(item, deps({ btp_u01_0001: record(4, 3) }))).length).toBe(1);
  });
  it("rejects a never chip as an accepted answer", async () => {
    const bad = structuredClone(item);
    bad.payload.slots[0]!.accepted = ["c3"];
    const [r] = await verifyItem(bad, deps());
    expect(r!.message).toContain("never chips");
  });
});

describe("predictAISays (recorded runs, reviewer labels)", () => {
  const item = {
    ...base,
    id: "pws_u01_0001",
    type: "predictAISays",
    payload: {
      spans: [{ id: "p1", text: "Give me 3 sources with links.", role: "user" }],
      question: "What will it most likely do?",
      options: ["Make up some links", "Refuse", "Ask a question"],
      answerIndex: 0,
      recordedOutput: { model: "m1", text: "out-0" },
    },
  };
  const record = (keyPerModel: number, distractorPerModel = 0): RecordFile => ({
    exerciseId: "pws_u01_0001",
    recordedAt: "2026-12-17T10:00:00Z",
    runs: ["m1", "m2"].map((model) => ({
      model,
      option: 0,
      outputs: Array.from({ length: 10 }, (_, i) => ({
        text: `out-${i}`,
        label: i < keyPerModel ? 0 : i < keyPerModel + distractorPerModel ? 1 : null,
      })),
    })),
  });
  it("passes at 70% key and at most 10% per distractor", async () => {
    expect(fails(await verifyItem(item, deps({ pws_u01_0001: record(7, 1) })))).toEqual([]);
  });
  it("fails below 70% or with a common distractor", async () => {
    expect(fails(await verifyItem(item, deps({ pws_u01_0001: record(6) })))[0]!.message).toContain("at 60%");
    expect(fails(await verifyItem(item, deps({ pws_u01_0001: record(7, 2) })))[0]!.message).toContain("option 1 at 20%");
  });
  it("fails when the shown output was not recorded", async () => {
    const shown = structuredClone(item);
    shown.payload.recordedOutput.text = "made up";
    expect(fails(await verifyItem(shown, deps({ pws_u01_0001: record(8) })))[0]!.message).toContain("word for word");
  });
  it("fails when an output has no reviewer label", async () => {
    const r = record(8);
    delete r.runs[0]!.outputs[9]!.label;
    expect(fails(await verifyItem(item, deps({ pws_u01_0001: r })))[0]!.message).toContain("reviewer label");
  });
});
