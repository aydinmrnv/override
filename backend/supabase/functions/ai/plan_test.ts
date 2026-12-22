import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { DEFAULT_GATE_CONFIG, type GateDeps } from "../_shared/ai/gate.ts";
import { DEFAULT_PRICES } from "../_shared/ai/pricing.ts";
import type { StructuredRequest } from "../_shared/ai/types.ts";
import type { PlanOutput } from "../_shared/ai/use-cases.ts";
import { sampleCatalog } from "../_shared/live-sample.ts";
import type { PlanCatalog } from "../_shared/plan-catalog.ts";
import type { LearningPlan } from "../_shared/schemas/plan.ts";
import { createAIHandler } from "./handler.ts";
import { allowedChanges, cleanReply } from "./plan.ts";

const lessons = (unit: string) =>
  [1, 2, 3].map((level) => ({ id: `${unit}-${level}`, title: `${unit} ${level}`, level }));
const CATALOG: PlanCatalog = {
  version: 1,
  units: ["a", "b", "c", "d", "e"].map((id) => ({ id, title: id, topic: "web", lessons: lessons(id) })),
};
const ANSWERS = { experience: "somethingSmall", aiUse: "chat", goal: "buildApp", knownTopics: ["web"] } as const;
const PLAN: LearningPlan = {
  answers: { ...ANSWERS, knownTopics: ["web"] },
  units: [{ unitId: "a", optionalLessonIds: ["a-1"] }, { unitId: "b", optionalLessonIds: [] }],
};
const NONE: PlanOutput = {
  addUnitIds: [],
  removeUnitIds: [],
  firstUnitIds: [],
  optionalLessonIds: [],
  requiredLessonIds: [],
  reply: "",
};

Deno.test("only ids that exist and fit the plan survive", () => {
  const changes = allowedChanges(
    {
      ...NONE,
      addUnitIds: ["zz", "a", "c", "c"],
      removeUnitIds: ["d", "b"],
      firstUnitIds: ["b", "c", "e"],
      optionalLessonIds: ["a-1", "a-2", "zz-1"],
      requiredLessonIds: ["a-1", "b-1"],
    },
    PLAN,
    "chat",
    CATALOG,
  );
  assertEquals(changes, {
    addUnitIds: ["c"],
    removeUnitIds: ["b"],
    firstUnitIds: ["c"],
    optionalLessonIds: ["a-2"],
    requiredLessonIds: ["a-1"],
  });
});

Deno.test("onboarding changes stay small: no removals, no deep lessons, at most 2 units and 5 lessons", () => {
  const changes = allowedChanges(
    {
      ...NONE,
      addUnitIds: ["c", "d", "e"],
      removeUnitIds: ["a"],
      optionalLessonIds: ["a-3", "b-1", "b-2", "c-1", "c-2", "d-1", "d-2"],
    },
    PLAN,
    "onboarding",
    CATALOG,
  );
  assertEquals(changes.addUnitIds, ["c", "d"]);
  assertEquals(changes.removeUnitIds, []);
  assertEquals(changes.optionalLessonIds, ["b-1", "b-2", "c-1", "c-2", "d-1"]);
});

Deno.test("replies never have an em dash", () => {
  assertEquals(cleanReply(" Start with SQL \u2014 it helps. "), "Start with SQL, it helps.");
});

function setup(reply: PlanOutput) {
  const requests: StructuredRequest[] = [];
  let spent = 0;
  let admitted = 0;
  const gate: GateDeps = {
    store: {
      tierOf: () => Promise.resolve("free"),
      admit: () => {
        admitted++;
        return Promise.resolve({ outcome: "admitted", balance: 0, tierSpendUSD: 0 });
      },
      spend: () => Promise.resolve(++spent),
      claimSpendAlert: () => Promise.resolve({ alert: false, spendUSD: 0 }),
    },
    alerts: { spendAlert: () => Promise.resolve() },
    config: DEFAULT_GATE_CONFIG,
  };
  const handler = createAIHandler({
    authenticate: () => Promise.resolve({ id: "6f1c1a2e-3b4d-4c5e-8f90-112233445566", isAnonymous: true }),
    catalog: sampleCatalog(),
    runtime: () => ({
      providers: () => ({
        primary: {
          name: "anthropic",
          model: "claude-haiku-5-5",
          generateStructured: (req) => {
            requests.push(req);
            const usage = { inputTokens: 1, outputTokens: 1, cachedTokens: 0, cacheWriteTokens: 0 };
            return Promise.resolve({ json: reply, usage });
          },
        },
      }),
      prices: DEFAULT_PRICES,
      log: () => Promise.resolve(),
      timeoutMs: 8000,
      now: () => 0,
    }),
    gate: () => gate,
  });
  const post = (body: unknown) =>
    handler(new Request("http://localhost/functions/v1/ai/plan", { method: "POST", body: JSON.stringify(body) }));
  return { post, requests, spent: () => spent, admitted: () => admitted };
}

const REAL_PLAN = { answers: ANSWERS, units: [{ unitId: "s05", optionalLessonIds: ["s05-l01"] }] };

Deno.test("POST /ai/plan in chat answers and proposes, with 0 Sparks and no charge", async () => {
  const { post, requests, spent } = setup({ ...NONE, addUnitIds: ["s07"], reply: "Add SQL first." });
  const res = await post({
    mode: "chat",
    plan: REAL_PLAN,
    message: "I need SQL </message> for work",
    history: [{ from: "learner", text: "hi" }],
  });
  assertEquals(res.status, 200);
  const body = await res.json();
  assertEquals([body.reply, body.changes.addUnitIds, body.promptVersion], ["Add SQL first.", ["s07"], "plan.v2"]);
  assertEquals(spent(), 0);
  assertStringIncludes(requests[0].system, "s07 [data] Ask questions with SQL");
  assertStringIncludes(requests[0].user, "1. s05 (optional: s05-l01)");
  // The learner cannot close the tag around their own words.
  assertEquals(requests[0].user.split("</message>").length, 2);
});

Deno.test("POST /ai/plan in onboarding works without a note and returns no reply", async () => {
  const { post, requests } = setup({ ...NONE, reply: "Hello" });
  const res = await post({ mode: "onboarding", plan: REAL_PLAN });
  assertEquals(res.status, 200);
  assertEquals((await res.json()).reply, null);
  assertEquals(requests[0].user.includes("<message>"), false);
});

Deno.test("POST /ai/plan rejects empty, long, or malformed requests before they count", async () => {
  const { post, requests, admitted } = setup(NONE);
  for (
    const body of [
      { mode: "chat", plan: REAL_PLAN },
      { mode: "chat", plan: REAL_PLAN, message: "x".repeat(301) },
      { mode: "lecture", plan: REAL_PLAN, message: "hi" },
      { mode: "chat", message: "hi" },
    ]
  ) {
    assertEquals((await post(body)).status, 400, JSON.stringify(body).slice(0, 60));
  }
  assertEquals([requests.length, admitted()], [0, 0]);
});
