import { assert, assertEquals } from "jsr:@std/assert@1";
import { appleClientSecret, type AppleRevokeConfig, appleRevokeConfigFromEnv, revokeAppleToken } from "./apple.ts";

async function testConfig(): Promise<{ config: AppleRevokeConfig; publicKey: CryptoKey }> {
  const pair = await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
  const der = new Uint8Array(await crypto.subtle.exportKey("pkcs8", pair.privateKey));
  let binary = "";
  for (const b of der) binary += String.fromCharCode(b);
  const pem = `-----BEGIN PRIVATE KEY-----\n${btoa(binary)}\n-----END PRIVATE KEY-----`;
  return {
    config: { teamId: "TEAM123456", keyId: "KEY1234567", privateKey: pem, clientId: "one.nullstack.learn" },
    publicKey: pair.publicKey,
  };
}

function decodeSegment(segment: string): Uint8Array<ArrayBuffer> {
  const b64 = segment.replaceAll("-", "+").replaceAll("_", "/");
  return Uint8Array.from(atob(b64 + "=".repeat((4 - b64.length % 4) % 4)), (c) => c.charCodeAt(0));
}

Deno.test("Client secret is a valid ES256 JWT with Apple's claims", async () => {
  const { config, publicKey } = await testConfig();
  const now = new Date("2026-12-17T12:00:00Z");
  const jwt = await appleClientSecret(config, now);
  const [h, p, s] = jwt.split(".");
  const header = JSON.parse(new TextDecoder().decode(decodeSegment(h)));
  const payload = JSON.parse(new TextDecoder().decode(decodeSegment(p)));
  assertEquals(header, { alg: "ES256", kid: "KEY1234567", typ: "JWT" });
  assertEquals(payload, {
    iss: "TEAM123456",
    iat: 1797508800,
    exp: 1797509100,
    aud: "https://appleid.apple.com",
    sub: "one.nullstack.learn",
  });
  const valid = await crypto.subtle.verify(
    { name: "ECDSA", hash: "SHA-256" },
    publicKey,
    decodeSegment(s),
    new TextEncoder().encode(`${h}.${p}`),
  );
  assert(valid);
});

Deno.test("Revocation exchanges the code, then revokes the refresh token", async () => {
  const { config } = await testConfig();
  const seen: { url: string; body: URLSearchParams }[] = [];
  const fakeFetch = ((input: string | URL | Request, init?: RequestInit) => {
    const body = new URLSearchParams(init?.body as URLSearchParams);
    seen.push({ url: String(input), body });
    if (String(input).endsWith("/auth/token")) {
      return Promise.resolve(Response.json({ refresh_token: "r-tok", access_token: "a-tok" }));
    }
    return Promise.resolve(new Response(null, { status: 200 }));
  }) as typeof fetch;

  assertEquals(await revokeAppleToken("code-1", config, fakeFetch), true);
  assertEquals(seen.map((s) => s.url), [
    "https://appleid.apple.com/auth/token",
    "https://appleid.apple.com/auth/revoke",
  ]);
  assertEquals(seen[0].body.get("code"), "code-1");
  assertEquals(seen[0].body.get("grant_type"), "authorization_code");
  assertEquals(seen[1].body.get("token"), "r-tok");
  assertEquals(seen[1].body.get("token_type_hint"), "refresh_token");
  assertEquals(seen[1].body.get("client_id"), "one.nullstack.learn");
});

Deno.test("Revocation returns false when Apple rejects the code", async () => {
  const { config } = await testConfig();
  const original = console.error;
  console.error = () => {};
  try {
    const fakeFetch = (() =>
      Promise.resolve(Response.json({ error: "invalid_grant" }, { status: 400 }))) as typeof fetch;
    assertEquals(await revokeAppleToken("expired", config, fakeFetch), false);
    const throwing = (() => Promise.reject(new Error("offline"))) as typeof fetch;
    assertEquals(await revokeAppleToken("code", config, throwing), false);
  } finally {
    console.error = original;
  }
});

Deno.test("Config needs every APPLE_* secret and unescapes newlines", () => {
  const env: Record<string, string> = {
    APPLE_TEAM_ID: "T",
    APPLE_KEY_ID: "K",
    APPLE_PRIVATE_KEY: "line1\\nline2",
    APPLE_CLIENT_ID: "C",
  };
  assertEquals(appleRevokeConfigFromEnv((n) => env[n])?.privateKey, "line1\nline2");
  delete env.APPLE_KEY_ID;
  assertEquals(appleRevokeConfigFromEnv((n) => env[n]), null);
});
