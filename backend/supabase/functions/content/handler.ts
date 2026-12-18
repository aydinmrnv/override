// GET /content/manifest: the latest published pack per unit, with checksums, and retired item ids.
// Public (no sign-in needed), so a fresh install can update content before the learner signs in.
import { ApiError, errorResponse } from "../_shared/errors.ts";
import { type ManifestResponse, ManifestResponseSchema } from "../_shared/schemas/content.ts";

export interface PackRow {
  unit_id: string;
  version: number;
  path: string;
  checksum: string;
  item_count: number;
  published_at: string;
}

export interface ContentDeps {
  /** Every published pack row (any version). */
  loadPacks(): Promise<PackRow[]>;
  loadRetired(): Promise<string[]>;
  /** Public URL of the content-packs bucket, ending in "/". */
  baseUrl: string;
}

/** The highest version per unit, sorted by unit id. */
export function latestPacks(rows: PackRow[]): ManifestResponse["packs"] {
  const best = new Map<string, PackRow>();
  for (const r of rows) {
    const cur = best.get(r.unit_id);
    if (!cur || r.version > cur.version) best.set(r.unit_id, r);
  }
  return [...best.values()]
    .sort((a, b) => (a.unit_id < b.unit_id ? -1 : 1))
    .map((r) => ({
      unitId: r.unit_id,
      version: r.version,
      path: r.path,
      checksum: r.checksum,
      itemCount: r.item_count,
      publishedAt: new Date(r.published_at).toISOString(),
    }));
}

export function createContentHandler(deps: ContentDeps): (req: Request) => Promise<Response> {
  return async (req: Request): Promise<Response> => {
    try {
      const path = new URL(req.url).pathname.replace(/\/+$/, "");
      if (!path.endsWith("/content/manifest")) throw new ApiError("NOT_FOUND", "Not found.", {}, 404);
      if (req.method !== "GET") throw new ApiError("NOT_FOUND", "Not found.", { method: req.method }, 405);
      const [rows, retired] = await Promise.all([deps.loadPacks(), deps.loadRetired()]);
      const body = ManifestResponseSchema.parse({
        formatVersion: 1,
        baseUrl: deps.baseUrl,
        packs: latestPacks(rows),
        retiredItemIds: [...retired].sort(),
      });
      // Short cache: a new pack reaches apps within minutes, and the endpoint stays cheap.
      return new Response(JSON.stringify(body), {
        status: 200,
        headers: { "content-type": "application/json; charset=utf-8", "cache-control": "public, max-age=300" },
      });
    } catch (err) {
      return errorResponse(err);
    }
  };
}
