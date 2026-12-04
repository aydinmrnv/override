// GET /me: profile (with setup answers), streak, XP total, entitlement, Spark balance.
// PATCH /me: setup answers and learner profile, daily goal, timezone, reminder time.
import { requireUser } from "../_shared/auth.ts";
import { adminClient } from "../_shared/db.ts";
import { createMeHandler } from "./handler.ts";
import { loadMe, updateMe } from "./load.ts";

Deno.serve(createMeHandler({
  authenticate: (req) => requireUser(req, adminClient()),
  loadMe: (user) => loadMe(adminClient(), user),
  updateMe: (user, patch) => updateMe(adminClient(), user, patch),
}));
