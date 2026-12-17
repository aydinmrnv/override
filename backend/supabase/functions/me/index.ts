// GET /me: profile, streak, XP total, entitlement, Spark balance.
import { requireUser } from "../_shared/auth.ts";
import { adminClient } from "../_shared/db.ts";
import { createMeHandler } from "./handler.ts";
import { loadMe } from "./load.ts";

Deno.serve(createMeHandler({
  authenticate: (req) => requireUser(req, adminClient()),
  loadMe: (user) => loadMe(adminClient(), user),
}));
