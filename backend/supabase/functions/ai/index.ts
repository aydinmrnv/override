// POST /ai/prompt-duel, /ai/teach-back, /ai/explain-bug, /ai/plan. Every call passes the AI gate (auth, Sparks, limits, caps).
import { requireUser } from "../_shared/auth.ts";
import { adminClient } from "../_shared/db.ts";
import { createGateDeps } from "../_shared/ai/gate-store.ts";
import { createAIRuntime } from "../_shared/ai/runtime.ts";
import { bundledCatalog } from "../_shared/live-content.ts";
import { createAIHandler } from "./handler.ts";

import type { GateDeps } from "../_shared/ai/gate.ts";
import type { AIRuntime } from "../_shared/ai/run.ts";

let runtime: AIRuntime | undefined;
let gate: GateDeps | undefined;

Deno.serve(createAIHandler({
  authenticate: (req) => requireUser(req, adminClient()),
  catalog: bundledCatalog(),
  runtime: () => (runtime ??= createAIRuntime(adminClient())),
  gate: () => (gate ??= createGateDeps(adminClient())),
}));
