// End-to-end check of /progress/sync against the local stack (`supabase start`).
// Runs only when SUPABASE_LOCAL_URL and SUPABASE_LOCAL_ANON_KEY are set, see backend/README.md.
import { assertEquals } from "jsr:@std/assert@1";
import { RestoreResponseSchema, SyncResponseSchema } from "../_shared/schemas/progress.ts";

const baseUrl = Deno.env.get("SUPABASE_LOCAL_URL");
const anonKey = Deno.env.get("SUPABASE_LOCAL_ANON_KEY");

Deno.test({
  name: "a guest syncs a lesson once, even when the batch is sent twice (local stack)",
  ignore: !baseUrl || !anonKey,
  async fn() {
    const signUp = await fetch(`${baseUrl}/auth/v1/signup`, {
      method: "POST",
      headers: { apikey: anonKey!, "Content-Type": "application/json" },
      body: JSON.stringify({}),
    });
    assertEquals(signUp.status, 200, await signUp.clone().text());
    const session = await signUp.json();
    const headers = {
      Authorization: `Bearer ${session.access_token}`,
      apikey: anonKey!,
      "Content-Type": "application/json",
    };

    const batch = JSON.stringify({
      events: [
        {
          kind: "lesson_complete",
          clientEventId: crypto.randomUUID(),
          occurredAt: new Date().toISOString(),
          lessonId: "u1-l1",
          xp: 60,
          accuracy: 1,
          isReplay: false,
        },
        { kind: "seen_item", clientEventId: crypto.randomUUID(), occurredAt: new Date().toISOString(), itemId: "h-1" },
      ],
    });
    for (let i = 0; i < 2; i++) {
      const res = await fetch(`${baseUrl}/functions/v1/progress/sync`, { method: "POST", headers, body: batch });
      const body = await res.json();
      assertEquals(res.status, 200, JSON.stringify(body));
      assertEquals(SyncResponseSchema.safeParse(body).success, true, JSON.stringify(body));
      assertEquals(body.xp.total, 60, "the retry does not count twice");
      assertEquals(body.streak.current, 1);
      assertEquals(body.streak.longest, 1);
    }

    const restored = await (await fetch(`${baseUrl}/functions/v1/progress`, { headers })).json();
    assertEquals(RestoreResponseSchema.safeParse(restored).success, true, JSON.stringify(restored));
    assertEquals(restored.lessons.map((l: { lessonId: string }) => l.lessonId), ["u1-l1"]);
    assertEquals(restored.xp, { total: 60 });
    assertEquals(restored.streak.current, 1);

    const me = await (await fetch(`${baseUrl}/functions/v1/me`, { headers })).json();
    assertEquals(me.xp, { total: 60 });
    assertEquals(me.streak.current, 1);
  },
});
