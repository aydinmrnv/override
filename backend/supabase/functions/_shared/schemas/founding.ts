import { z } from "npm:zod@3.25.76";

// GET /founding-remaining (docs/13-backend-api.md, Purchases). Public, read by the app and the website.
export const FoundingResponseSchema = z.object({
  total: z.literal(500),
  /** Spots left, 0 to 500. */
  remaining: z.number().int().min(0).max(500),
  /** True while spots remain; the founding card and counter hide when false. */
  live: z.boolean(),
}).strict();
export type FoundingResponse = z.infer<typeof FoundingResponseSchema>;
