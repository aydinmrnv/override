// POST /progress/sync: batch upload of lesson completions, attempts, seen items, and XP.
import { requireUser } from "../_shared/auth.ts";
import { adminClient } from "../_shared/db.ts";
import { createProgressHandler } from "./handler.ts";
import { syncProgress } from "./load.ts";

Deno.serve(createProgressHandler({
  authenticate: (req) => requireUser(req, adminClient()),
  sync: (user, body) => syncProgress(adminClient(), user, body),
}));
