import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";

export type Db = SupabaseClient;

function requireEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Missing environment variable ${name}`);
  return value;
}

let admin: Db | undefined;

/**
 * Service role client. Bypasses RLS, so every query must filter by the
 * authenticated user's id. SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are set
 * automatically by the Supabase Edge Runtime (locally and in the cloud).
 */
export function adminClient(): Db {
  admin ??= createClient(
    requireEnv("SUPABASE_URL"),
    requireEnv("SUPABASE_SERVICE_ROLE_KEY"),
    { auth: { persistSession: false, autoRefreshToken: false } },
  );
  return admin;
}
