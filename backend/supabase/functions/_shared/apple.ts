// Sign in with Apple token revocation (Apple REST API), used by DELETE /me.
// Apple requires apps that offer Sign in with Apple and account deletion to revoke the
// user's tokens: https://developer.apple.com/documentation/sign_in_with_apple/revoke_tokens
//
// Native sign-in hands Supabase only an ID token, so the server never holds an Apple
// refresh token. At deletion the app sends a fresh authorization code; we exchange it for
// a refresh token with a client secret signed by the team's Sign in with Apple key, then
// revoke that token.

const APPLE_BASE = "https://appleid.apple.com";

export interface AppleRevokeConfig {
  /** Apple Developer team id (10 characters). */
  teamId: string;
  /** Key id of the Sign in with Apple private key. */
  keyId: string;
  /** The .p8 private key contents (PKCS#8 PEM). */
  privateKey: string;
  /** The app's bundle id (the native client id). */
  clientId: string;
}

/** Reads the APPLE_* secrets. Returns null when any is missing (revocation is skipped). */
export function appleRevokeConfigFromEnv(
  env: (name: string) => string | undefined = (name) => Deno.env.get(name),
): AppleRevokeConfig | null {
  const teamId = env("APPLE_TEAM_ID");
  const keyId = env("APPLE_KEY_ID");
  const privateKey = env("APPLE_PRIVATE_KEY");
  const clientId = env("APPLE_CLIENT_ID");
  if (!teamId || !keyId || !privateKey || !clientId) return null;
  // Secrets set from a shell often carry literal "\n" instead of newlines.
  return { teamId, keyId, privateKey: privateKey.replaceAll("\\n", "\n"), clientId };
}

function base64Url(bytes: Uint8Array): string {
  let binary = "";
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replaceAll("+", "-").replaceAll("/", "_").replace(/=+$/, "");
}

function pemToDer(pem: string): Uint8Array<ArrayBuffer> {
  const body = pem.replace(/-----(BEGIN|END) [A-Z ]+-----/g, "").replace(/\s+/g, "");
  return Uint8Array.from(atob(body), (c) => c.charCodeAt(0));
}

/** The ES256 client secret JWT Apple's token endpoints expect (valid for 5 minutes). */
export async function appleClientSecret(config: AppleRevokeConfig, now: Date = new Date()): Promise<string> {
  const header = { alg: "ES256", kid: config.keyId, typ: "JWT" };
  const iat = Math.floor(now.getTime() / 1000);
  const payload = { iss: config.teamId, iat, exp: iat + 300, aud: APPLE_BASE, sub: config.clientId };
  const encoder = new TextEncoder();
  const signingInput = `${base64Url(encoder.encode(JSON.stringify(header)))}.${
    base64Url(encoder.encode(JSON.stringify(payload)))
  }`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(config.privateKey),
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["sign"],
  );
  // WebCrypto returns the raw r||s signature, which is the JWS format.
  const signature = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, encoder.encode(signingInput));
  return `${signingInput}.${base64Url(new Uint8Array(signature))}`;
}

/**
 * Exchanges `authorizationCode` for a refresh token and revokes it. Returns true on success,
 * false on any failure (never throws): account deletion must not depend on Apple being up.
 */
export async function revokeAppleToken(
  authorizationCode: string,
  config: AppleRevokeConfig,
  fetchFn: typeof fetch = fetch,
  now: Date = new Date(),
): Promise<boolean> {
  try {
    const clientSecret = await appleClientSecret(config, now);
    const tokenRes = await fetchFn(`${APPLE_BASE}/auth/token`, {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        client_id: config.clientId,
        client_secret: clientSecret,
        code: authorizationCode,
        grant_type: "authorization_code",
      }),
    });
    if (!tokenRes.ok) {
      console.error(JSON.stringify({ level: "warn", message: "apple_token_exchange_failed", status: tokenRes.status }));
      return false;
    }
    const tokens = await tokenRes.json() as { refresh_token?: string; access_token?: string };
    const token = tokens.refresh_token ?? tokens.access_token;
    if (!token) return false;
    const revokeRes = await fetchFn(`${APPLE_BASE}/auth/revoke`, {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        client_id: config.clientId,
        client_secret: clientSecret,
        token,
        token_type_hint: tokens.refresh_token ? "refresh_token" : "access_token",
      }),
    });
    if (!revokeRes.ok) {
      console.error(JSON.stringify({ level: "warn", message: "apple_revoke_failed", status: revokeRes.status }));
      return false;
    }
    return true;
  } catch (err) {
    console.error(JSON.stringify({
      level: "warn",
      message: "apple_revoke_error",
      detail: err instanceof Error ? err.message : String(err),
    }));
    return false;
  }
}
