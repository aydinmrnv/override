// GET /me: profile, streak, XP total, entitlement, Spark balance.
// PATCH /me: onboarding answers, daily goal, timezone, reminder settings.
// DELETE /me: deletes the account and all server data, revoking Sign in with Apple.
import { appleRevokeConfigFromEnv, revokeAppleToken } from "../_shared/apple.ts";
import { requireUser } from "../_shared/auth.ts";
import { deleteRevenueCatCustomer, revenueCatConfigFromEnv } from "../_shared/revenuecat.ts";
import { adminClient } from "../_shared/db.ts";
import { createMeHandler } from "./handler.ts";
import { loadMe, updateProfile } from "./load.ts";

Deno.serve(createMeHandler({
  authenticate: (req) => requireUser(req, adminClient()),
  loadMe: (user) => loadMe(adminClient(), user),
  updateProfile: (user, patch) => updateProfile(adminClient(), user, patch),
  revokeApple: (code) => {
    const config = appleRevokeConfigFromEnv();
    if (!config) {
      console.error(JSON.stringify({ level: "warn", message: "apple_revoke_not_configured" }));
      return Promise.resolve(false);
    }
    return revokeAppleToken(code, config);
  },
  deleteRevenueCatCustomer: (user) => {
    const config = revenueCatConfigFromEnv();
    if (!config) return Promise.resolve(false);
    return deleteRevenueCatCustomer(user.id, config);
  },
  deleteUser: async (user) => {
    const { error } = await adminClient().auth.admin.deleteUser(user.id);
    if (error) throw new Error(`deleteUser failed: ${error.message}`);
  },
}));
