// GET /founding-remaining: founding lifetime spots left (public, cached 5 minutes).
import { adminClient } from "../_shared/db.ts";
import { createFoundingHandler } from "./handler.ts";

Deno.serve(createFoundingHandler({
  countRemaining: async () => {
    const { data, error } = await adminClient().rpc("founding_spots_remaining");
    if (error) throw new Error(`founding_spots_remaining failed: ${error.message}`);
    return Number(data);
  },
}));
