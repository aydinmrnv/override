// GET /content/manifest (docs/13-backend-api.md, Content). Same shape as the bundled
// content-manifest.json the app already reads (pipeline/src/pack.ts), plus `baseUrl`: each pack
// downloads from `baseUrl + path`.
import { z } from "npm:zod@3.25.76";

export const ManifestEntrySchema = z.object({
  unitId: z.string().min(1),
  version: z.number().int().positive(),
  path: z.string().regex(/^packs\/[a-z0-9-]+\/v\d+\.json$/),
  checksum: z.string().regex(/^[0-9a-f]{64}$/),
  itemCount: z.number().int().nonnegative(),
  publishedAt: z.string().min(1),
}).strict();

export const ManifestResponseSchema = z.object({
  formatVersion: z.literal(1),
  baseUrl: z.string().url(),
  packs: z.array(ManifestEntrySchema),
  retiredItemIds: z.array(z.string().min(1)),
}).strict();
export type ManifestResponse = z.infer<typeof ManifestResponseSchema>;
