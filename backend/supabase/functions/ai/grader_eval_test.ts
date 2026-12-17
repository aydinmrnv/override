// Grader check against the real model (issue #73: "tested on a small set of known pass/partial/fail
// answers"). Skipped unless ANTHROPIC_API_KEY is set, so CI never spends money. Run it with:
//   ANTHROPIC_API_KEY=... deno test --allow-env --allow-net supabase/functions/ai/grader_eval_test.ts
// Each case costs about $0.0002 with Claude Haiku 5.5.
import { assertEquals } from "jsr:@std/assert@1";
import { AnthropicProvider } from "../_shared/ai/anthropic.ts";
import { DEFAULT_PRICES } from "../_shared/ai/pricing.ts";
import type { AIRuntime } from "../_shared/ai/run.ts";
import { DEFAULT_PRIMARY_MODEL } from "../_shared/ai/runtime.ts";
import { TEACH_BACK } from "../_shared/ai/use-cases.ts";
import { bundledCatalog } from "../_shared/live-content.ts";
import { runRubric } from "./teach-back.ts";

const key = Deno.env.get("ANTHROPIC_API_KEY");

const CASES: Array<[string, "pass" | "partial" | "fail"]> = [
  [
    "The AI can only use what's in your prompt. If you leave out who it's for, why, and what shape you want, it fills those gaps with the most generic option.",
    "pass",
  ],
  ["It only knows what you put in the prompt.", "partial"],
  ["The AI is lazy and doesn't try hard unless you make the prompt really long.", "fail"],
  ["I like turtles.", "fail"],
];

Deno.test({
  name: "Teach It Back grader agrees with known pass, partial, and fail answers",
  ignore: !key,
  async fn() {
    const rt: AIRuntime = {
      providers: () => ({ primary: new AnthropicProvider({ apiKey: key!, model: DEFAULT_PRIMARY_MODEL }) }),
      prices: DEFAULT_PRICES,
      log: () => Promise.resolve(),
      timeoutMs: 15_000,
      now: () => performance.now(),
    };
    const item = bundledCatalog().teachItBack("tib_u01_0001")!;
    for (const [answer, expected] of CASES) {
      const out = await runRubric(rt, TEACH_BACK, item, answer, { userId: "eval", tier: "free" });
      assertEquals(out.result, expected, answer);
    }
  },
});
