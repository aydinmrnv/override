import { assertEquals } from "jsr:@std/assert@1";
import { ManifestResponseSchema } from "../_shared/schemas/content.ts";
import { createContentHandler, latestPacks, type PackRow } from "./handler.ts";

const sum = (c: string) => c.repeat(64);
const row = (unit: string, version: number, c = "a"): PackRow => ({
  unit_id: unit,
  version,
  path: `packs/${unit}/v${version}.json`,
  checksum: sum(c),
  item_count: 10,
  published_at: "2026-12-18T10:00:00+00:00",
});

const handler = (rows: PackRow[], retired: string[] = []) =>
  createContentHandler({
    loadPacks: () => Promise.resolve(rows),
    loadRetired: () => Promise.resolve(retired),
    baseUrl: "https://example.supabase.co/storage/v1/object/public/content-packs/",
  });

Deno.test("the manifest lists the latest version of each unit", async () => {
  const res = await handler([row("u02", 1), row("u01", 2, "b"), row("u01", 1)], ["mc_u01_0003"])(
    new Request("http://localhost/content/manifest"),
  );
  assertEquals(res.status, 200);
  assertEquals(res.headers.get("cache-control"), "public, max-age=300");
  const body = await res.json();
  assertEquals(ManifestResponseSchema.safeParse(body).success, true);
  assertEquals(body.packs.map((p: { unitId: string; version: number }) => [p.unitId, p.version]), [["u01", 2], [
    "u02",
    1,
  ]]);
  assertEquals(body.packs[0].publishedAt, "2026-12-18T10:00:00.000Z");
  assertEquals(body.retiredItemIds, ["mc_u01_0003"]);
});

Deno.test("an empty catalog is a valid manifest", async () => {
  const body = await (await handler([])(new Request("http://localhost/functions/v1/content/manifest"))).json();
  assertEquals(body.packs, []);
});

Deno.test("other paths and methods are refused", async () => {
  assertEquals((await handler([])(new Request("http://localhost/content/other"))).status, 404);
  assertEquals((await handler([])(new Request("http://localhost/content/manifest", { method: "POST" }))).status, 405);
});

Deno.test("latestPacks keeps the highest version", () => {
  assertEquals(latestPacks([row("u01", 1), row("u01", 3), row("u01", 2)])[0].version, 3);
});
