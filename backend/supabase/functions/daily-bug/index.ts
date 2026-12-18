// The Daily Catch: GET /daily-bug, POST /daily-bug/result, GET /daily-bug/archive (paid).
import { requireUser } from "../_shared/auth.ts";
import { adminClient } from "../_shared/db.ts";
import { createDailyBugHandler } from "./handler.ts";
import { dayRows, learner, results, submit } from "./load.ts";

Deno.serve(createDailyBugHandler({
  authenticate: (req) => requireUser(req, adminClient()),
  learner: (user) => learner(adminClient(), user),
  dayRows: (from, to) => dayRows(adminClient(), from, to),
  results: (user, from, to) => results(adminClient(), user, from, to),
  submit: (user, slot, result) => submit(adminClient(), user, slot, result),
}));
