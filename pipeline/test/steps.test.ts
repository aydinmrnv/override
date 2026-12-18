import { describe, expect, it } from "vitest";
import type { CheckResult } from "../src/checks/types.ts";
import { blankPlaceholders } from "../src/schemas.ts";
import { verifyItem } from "../src/verify.ts";
import { offlineLinks, printed } from "./helpers.ts";

const base = {
  unitId: "u02",
  concepts: ["clear-prompts"],
  difficulty: 1,
  basedOn: [{ label: "Doc", url: "https://example.test/doc" }],
  explanation: "Saying the format gets a usable answer.",
};
const deps = { run: async () => printed(""), links: offlineLinks() };
const fails = (rs: CheckResult[]) => rs.filter((r) => r.status === "fail");
const messages = (rs: CheckResult[]) => fails(rs).map((r) => r.message ?? r.id).join("; ");

const fillBlank = (payload: Record<string, unknown>) => ({ ...base, id: "fb_u02_0001", type: "fillBlank", payload });
const textBlank = () => ({
  text: "Summarize this {{0}}, {{1}}.",
  blanks: [{ accepted: ["in 3 bullets"] }, { accepted: ["under 60 words"] }],
  wordBank: ["in 3 bullets", "under 60 words", "nicely"],
});

describe("fillBlank (cited fact)", () => {
  it("finds placeholders", () => {
    expect(blankPlaceholders("a {{0}} b {{12}} {{x}}")).toEqual([0, 12]);
  });
  it("passes a text item and a code item", async () => {
    expect(fails(await verifyItem(fillBlank(textBlank()), deps))).toEqual([]);
    const code = { code: ["for (let i = 0; i {{0}} n; i++) {}"], blanks: [{ accepted: ["<"] }], wordBank: ["<", "<="] };
    expect(fails(await verifyItem({ ...fillBlank(code), language: "javascript" }, deps))).toEqual([]);
  });
  it("needs a source", async () => {
    expect(fails(await verifyItem({ ...fillBlank(textBlank()), basedOn: [] }, deps))[0]!.id).toBe("cited-source");
  });
  it("needs exactly one of text or code", async () => {
    expect(messages(await verifyItem(fillBlank({ ...textBlank(), code: ["x {{0}}"] }), deps))).toContain("exactly one of text or code");
    const { text: _, ...noText } = textBlank();
    expect(messages(await verifyItem(fillBlank(noText), deps))).toContain("exactly one of text or code");
  });
  it("matches placeholders to blanks", async () => {
    expect(messages(await verifyItem(fillBlank({ ...textBlank(), text: "Only {{0}}." }), deps))).toContain("placeholders");
    expect(messages(await verifyItem(fillBlank({ ...textBlank(), text: "{{0}} {{0}}" }), deps))).toContain("placeholders");
    expect(messages(await verifyItem(fillBlank({ ...textBlank(), text: "{{1}} {{2}}" }), deps))).toContain("placeholders");
  });
  it("keeps accepted tokens in the bank, with a distractor", async () => {
    expect(messages(await verifyItem(fillBlank({ ...textBlank(), wordBank: ["in 3 bullets", "nicely"] }), deps))).toContain("must be in the word bank");
    expect(messages(await verifyItem(fillBlank({ ...textBlank(), wordBank: ["in 3 bullets", "under 60 words"] }), deps))).toContain("distractor");
  });
});

const orderSteps = (payload: Record<string, unknown>) => ({ ...base, id: "ord_u02_0001", type: "orderSteps", payload });
const steps = () => ({ prompt: "Put these in order.", items: ["Compare", "Ask for the source", "Open the link"], correctOrder: [1, 2, 0] });

describe("orderSteps (cited fact)", () => {
  it("passes a shuffled item, with an accepted alternative", async () => {
    expect(fails(await verifyItem(orderSteps(steps()), deps))).toEqual([]);
    expect(fails(await verifyItem(orderSteps({ ...steps(), acceptedOrders: [[2, 1, 0]] }), deps))).toEqual([]);
  });
  it("rejects orders that are not a permutation", async () => {
    expect(messages(await verifyItem(orderSteps({ ...steps(), correctOrder: [1, 1, 0] }), deps))).toContain("every step index once");
    expect(messages(await verifyItem(orderSteps({ ...steps(), correctOrder: [1, 2] }), deps))).toContain("every step index once");
    expect(messages(await verifyItem(orderSteps({ ...steps(), acceptedOrders: [[0, 3, 1]] }), deps))).toContain("every step index once");
  });
  it("rejects an unshuffled pool", async () => {
    expect(messages(await verifyItem(orderSteps({ ...steps(), correctOrder: [0, 1, 2] }), deps))).toContain("shuffle");
    expect(messages(await verifyItem(orderSteps({ ...steps(), acceptedOrders: [[0, 1, 2]] }), deps))).toContain("shuffle");
  });
  it("needs a source", async () => {
    expect(fails(await verifyItem({ ...orderSteps(steps()), basedOn: [] }, deps))[0]!.id).toBe("cited-source");
  });
});
