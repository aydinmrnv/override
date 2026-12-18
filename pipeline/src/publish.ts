// `pnpm content publish` (issue #38, docs/07-content-pipeline.md "Step 4: Publish"): uploads content
// packs to Supabase Storage and records them in `content_packs`, so apps pick them up from
// GET /content/manifest without an App Store update.
//
// What gets published is exactly the bundled packs (pnpm bundle-packs), which are built only from
// content/exercises: items that were reviewed in a PR or approved in the review tool. Publishing
// refuses stale packs and any item that fails verification. There is no bypass flag.
// A published version is never overwritten: new content gets a new version.
import type { ContentManifest, ManifestEntry } from "./pack.ts";

export const BUCKET = "content-packs";
export const storagePath = (e: { unitId: string; version: number }) => `packs/${e.unitId}/v${e.version}.json`;

export interface SupabaseTarget {
  url: string;
  serviceRoleKey: string;
  fetch?: typeof fetch;
}

interface Row {
  unit_id: string;
  version: number;
  checksum: string;
}

export interface PublishPlanEntry {
  entry: ManifestEntry;
  action: "upload" | "skip";
  reason?: string;
}

class Supabase {
  readonly #t: SupabaseTarget;
  constructor(t: SupabaseTarget) {
    this.#t = { ...t, url: t.url.replace(/\/+$/, "") };
  }
  #headers(extra: Record<string, string> = {}) {
    return { apikey: this.#t.serviceRoleKey, authorization: `Bearer ${this.#t.serviceRoleKey}`, ...extra };
  }
  async #call(path: string, init: RequestInit, what: string): Promise<Response> {
    const res = await (this.#t.fetch ?? fetch)(`${this.#t.url}${path}`, init);
    if (!res.ok) throw new Error(`${what}: HTTP ${res.status} ${(await res.text().catch(() => "")).slice(0, 300)}`);
    return res;
  }
  async rows(): Promise<Row[]> {
    const res = await this.#call("/rest/v1/content_packs?select=unit_id,version,checksum", { headers: this.#headers() }, "read content_packs");
    return (await res.json()) as Row[];
  }
  async upload(path: string, body: string): Promise<void> {
    await this.#call(
      `/storage/v1/object/${BUCKET}/${path}`,
      { method: "POST", headers: this.#headers({ "content-type": "application/json", "x-upsert": "false", "cache-control": "max-age=31536000" }), body },
      `upload ${path}`,
    );
  }
  async insertPack(e: ManifestEntry, path: string): Promise<void> {
    await this.#call(
      "/rest/v1/content_packs",
      {
        method: "POST",
        headers: this.#headers({ "content-type": "application/json", prefer: "return=minimal" }),
        body: JSON.stringify({ unit_id: e.unitId, version: e.version, path, checksum: e.checksum, item_count: e.itemCount, published_at: e.publishedAt }),
      },
      `record ${e.unitId} v${e.version}`,
    );
  }
  async retire(ids: string[]): Promise<void> {
    if (!ids.length) return;
    await this.#call(
      "/rest/v1/content_retired_items",
      {
        method: "POST",
        headers: this.#headers({ "content-type": "application/json", prefer: "resolution=ignore-duplicates,return=minimal" }),
        body: JSON.stringify(ids.map((item_id) => ({ item_id }))),
      },
      "record retired items",
    );
  }
}

/** Decides what to upload. A version already published with other bytes is an error, never an overwrite. */
export function planPublish(manifest: ContentManifest, published: Row[], units?: string[]): PublishPlanEntry[] {
  return manifest.packs
    .filter((e) => !units?.length || units.includes(e.unitId))
    .map((entry) => {
      const same = published.find((r) => r.unit_id === entry.unitId && r.version === entry.version);
      if (!same) return { entry, action: "upload" as const };
      if (same.checksum === entry.checksum) return { entry, action: "skip" as const, reason: "already published" };
      throw new Error(`${entry.unitId} v${entry.version} is already published with different content. Run pnpm bundle-packs so the changed pack gets a new version.`);
    });
}

export async function publish(
  manifest: ContentManifest,
  readPack: (fileName: string) => Promise<string>,
  target: SupabaseTarget,
  opts: { units?: string[]; dryRun?: boolean; log?: (l: string) => void } = {},
): Promise<PublishPlanEntry[]> {
  const log = opts.log ?? (() => {});
  const db = new Supabase(target);
  const plan = planPublish(manifest, await db.rows(), opts.units);
  for (const p of plan) {
    if (p.action === "skip") {
      log(`skip    ${p.entry.unitId} v${p.entry.version} (${p.reason})`);
      continue;
    }
    const path = storagePath(p.entry);
    if (opts.dryRun) {
      log(`would upload ${p.entry.unitId} v${p.entry.version} -> ${BUCKET}/${path}`);
      continue;
    }
    // Upload first, then record: the manifest never lists a pack that isn't there.
    await db.upload(path, await readPack(p.entry.path));
    await db.insertPack(p.entry, path);
    log(`publish ${p.entry.unitId} v${p.entry.version} (${p.entry.itemCount} items) -> ${BUCKET}/${path}`);
  }
  if (!opts.dryRun) await db.retire(manifest.retiredItemIds);
  else if (manifest.retiredItemIds.length) log(`would retire ${manifest.retiredItemIds.length} item(s)`);
  return plan;
}
