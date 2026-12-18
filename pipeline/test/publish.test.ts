import { describe, expect, it } from "vitest";
import type { ContentManifest } from "../src/pack.ts";
import { planPublish, publish } from "../src/publish.ts";

const sum = (c: string) => c.repeat(64);
const manifest: ContentManifest = {
  formatVersion: 1,
  packs: [
    { unitId: "u01", version: 3, path: "pack-u01.json", checksum: sum("a"), itemCount: 40, publishedAt: "2026-12-18T10:00:00.000Z" },
    { unitId: "u02", version: 1, path: "pack-u02.json", checksum: sum("b"), itemCount: 30, publishedAt: "2026-12-18T10:00:00.000Z" },
  ],
  retiredItemIds: ["mc_u01_0099"],
};

describe("planPublish", () => {
  it("uploads new versions and skips identical ones", () => {
    const plan = planPublish(manifest, [{ unit_id: "u01", version: 3, checksum: sum("a") }]);
    expect(plan.map((p) => [p.entry.unitId, p.action])).toEqual([
      ["u01", "skip"],
      ["u02", "upload"],
    ]);
    expect(planPublish(manifest, [], ["u02"]).map((p) => p.entry.unitId)).toEqual(["u02"]);
  });
  it("never overwrites a published version", () => {
    expect(() => planPublish(manifest, [{ unit_id: "u01", version: 3, checksum: sum("c") }])).toThrow(/already published with different content/);
  });
});

describe("publish", () => {
  it("uploads to Storage, then records the pack, then the retired ids", async () => {
    const calls: { url: string; method: string; body?: string; headers: Record<string, string> }[] = [];
    const fake = (async (url: string, init: RequestInit = {}) => {
      calls.push({ url, method: init.method ?? "GET", body: init.body as string | undefined, headers: init.headers as Record<string, string> });
      if (url.includes("select=")) return Response.json([{ unit_id: "u01", version: 3, checksum: sum("a") }]);
      return new Response(null, { status: 201 });
    }) as unknown as typeof fetch;
    await publish(manifest, async (f) => `{"file":"${f}"}`, { url: "https://x.supabase.co/", serviceRoleKey: "service", fetch: fake });
    expect(calls.map((c) => `${c.method} ${c.url.replace("https://x.supabase.co", "")}`)).toEqual([
      "GET /rest/v1/content_packs?select=unit_id,version,checksum",
      "POST /storage/v1/object/content-packs/packs/u02/v1.json",
      "POST /rest/v1/content_packs",
      "POST /rest/v1/content_retired_items",
    ]);
    expect(calls[1]!.body).toBe('{"file":"pack-u02.json"}');
    expect(calls[1]!.headers["x-upsert"]).toBe("false");
    expect(JSON.parse(calls[2]!.body!)).toMatchObject({ unit_id: "u02", version: 1, path: "packs/u02/v1.json", item_count: 30 });
    expect(calls[0]!.headers.authorization).toBe("Bearer service");
  });

  it("stops before recording when an upload fails", async () => {
    const calls: string[] = [];
    const fake = (async (url: string, init: RequestInit = {}) => {
      calls.push(`${init.method ?? "GET"} ${url}`);
      if (url.includes("select=")) return Response.json([]);
      return new Response("nope", { status: 400 });
    }) as unknown as typeof fetch;
    await expect(publish(manifest, async () => "{}", { url: "https://x.supabase.co", serviceRoleKey: "k", fetch: fake })).rejects.toThrow(/upload packs\/u01\/v3.json: HTTP 400/);
    expect(calls).toHaveLength(2);
  });

  it("dry run writes nothing", async () => {
    const calls: string[] = [];
    const fake = (async (url: string, init: RequestInit = {}) => {
      calls.push(`${init.method ?? "GET"}`);
      return Response.json([]);
    }) as unknown as typeof fetch;
    const lines: string[] = [];
    await publish(manifest, async () => "{}", { url: "https://x", serviceRoleKey: "k", fetch: fake }, { dryRun: true, log: (l) => lines.push(l) });
    expect(calls).toEqual(["GET"]);
    expect(lines[0]).toMatch(/would upload u01 v3/);
  });
});
