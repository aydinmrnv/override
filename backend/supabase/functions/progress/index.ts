// POST /progress/sync: batch upload of lesson completions, attempts, seen items, and XP.
// GET /progress: completed lessons, streak, and XP for a new device.
// POST /progress/merge-guest: moves a left guest's synced progress into the account.
import { requireUser } from "../_shared/auth.ts";
import { adminClient } from "../_shared/db.ts";
import { createProgressHandler } from "./handler.ts";
import { mergeGuestProgress, restoreProgress, syncProgress } from "./load.ts";

Deno.serve(createProgressHandler({
  authenticate: (req) => requireUser(req, adminClient()),
  restore: (user) => restoreProgress(adminClient(), user),
  sync: (user, body) => syncProgress(adminClient(), user, body),
  userForToken: async (token) => {
    const { data, error } = await adminClient().auth.getUser(token);
    if (error || !data.user) throw new Error("invalid guest token");
    return { id: data.user.id, isAnonymous: data.user.is_anonymous ?? false };
  },
  mergeGuest: (guest, target) => mergeGuestProgress(adminClient(), guest, target),
  deleteUser: async (user) => {
    const { error } = await adminClient().auth.admin.deleteUser(user.id);
    if (error) throw new Error(`deleteUser failed: ${error.message}`);
  },
}));
