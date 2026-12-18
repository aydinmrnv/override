// GET /content/manifest: latest content pack per unit (docs/13-backend-api.md).
import { adminClient } from "../_shared/db.ts";
import { createContentHandler, type PackRow } from "./handler.ts";

const supabaseUrl = (Deno.env.get("SUPABASE_URL") ?? "").replace(/\/+$/, "");

Deno.serve(createContentHandler({
  baseUrl: `${supabaseUrl}/storage/v1/object/public/content-packs/`,
  loadPacks: async () => {
    const { data, error } = await adminClient()
      .from("content_packs")
      .select("unit_id, version, path, checksum, item_count, published_at");
    if (error) throw new Error(`content_packs: ${error.message}`);
    return (data ?? []) as PackRow[];
  },
  loadRetired: async () => {
    const { data, error } = await adminClient().from("content_retired_items").select("item_id");
    if (error) throw new Error(`content_retired_items: ${error.message}`);
    return (data ?? []).map((r: { item_id: string }) => r.item_id);
  },
}));
