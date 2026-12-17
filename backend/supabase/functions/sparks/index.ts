// GET /sparks (balance, allowance, recent entries) and POST /sparks/claim-daily.
import { requireUser } from "../_shared/auth.ts";
import { adminClient } from "../_shared/db.ts";
import { createSparksHandler } from "./handler.ts";
import { claimAllowance, loadSparks } from "./load.ts";

Deno.serve(createSparksHandler({
  authenticate: (req) => requireUser(req, adminClient()),
  loadSparks: (user) => loadSparks(adminClient(), user),
  claimAllowance: (user) => claimAllowance(adminClient(), user),
}));
