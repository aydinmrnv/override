// End-to-end check of /daily-bug against the local stack (`supabase start`).
// Runs only when SUPABASE_LOCAL_URL and SUPABASE_LOCAL_ANON_KEY are set, see backend/README.md.
import { assertEquals } from "jsr:@std/assert@1";
import { DailyBugResponseSchema, DailyResultResponseSchema } from "../_shared/schemas/daily-bug.ts";

const baseUrl = Deno.env.get("SUPABASE_LOCAL_URL");
const anonKey = Deno.env.get("SUPABASE_LOCAL_ANON_KEY");

async function guest(): Promise<Record<string, string>> {
  const signUp = await fetch(`${baseUrl}/auth/v1/signup`, {
    method: "POST",
    headers: { apikey: anonKey!, "Content-Type": "application/json" },
    body: JSON.stringify({}),
  });
  assertEquals(signUp.status, 200, await signUp.clone().text());
  const session = await signUp.json();
  return { Authorization: `Bearer ${session.access_token}`, apikey: anonKey!, "Content-Type": "application/json" };
}

Deno.test({
  name: "a guest plays today's Daily Catch once and gets a percentile (local stack)",
  ignore: !baseUrl || !anonKey,
  async fn() {
    const a = await guest();
    const b = await guest();

    const today = await fetch(`${baseUrl}/functions/v1/daily-bug`, { headers: a });
    const todayBody = await today.json();
    assertEquals(today.status, 200, JSON.stringify(todayBody));
    assertEquals(DailyBugResponseSchema.safeParse(todayBody).success, true, JSON.stringify(todayBody));
    assertEquals(todayBody.result, null);

    const submit = (headers: Record<string, string>, timeMs: number) =>
      fetch(`${baseUrl}/functions/v1/daily-bug/result`, {
        method: "POST",
        headers,
        body: JSON.stringify({ date: todayBody.date, solved: true, timeMs }),
      });

    const first = await submit(a, 20_000);
    const firstBody = await first.json();
    assertEquals(first.status, 200, JSON.stringify(firstBody));
    assertEquals(DailyResultResponseSchema.safeParse(firstBody).success, true, JSON.stringify(firstBody));
    assertEquals(firstBody.alreadySubmitted, false);

    const faster = await (await submit(b, 5_000)).json();
    assertEquals(faster.alreadySubmitted, false);
    assertEquals(faster.topPercent >= 1 && faster.topPercent <= firstBody.topPercent, true, JSON.stringify(faster));

    const duplicate = await (await submit(a, 1_000)).json();
    assertEquals(duplicate.alreadySubmitted, true);
    assertEquals(duplicate.timeMs, 20_000);

    const after = await (await fetch(`${baseUrl}/functions/v1/daily-bug`, { headers: a })).json();
    assertEquals(after.result.solved, true);
    assertEquals(after.result.timeMs, 20_000);

    const archive = await fetch(`${baseUrl}/functions/v1/daily-bug/archive`, { headers: a });
    assertEquals(archive.status, 403);
    await archive.body?.cancel();
  },
});
