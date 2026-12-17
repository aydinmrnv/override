import { assertEquals } from "jsr:@std/assert@1";
import { ApiError, ERROR_CODES, errorResponse, statusFor } from "./errors.ts";
import { bearerToken } from "./auth.ts";

Deno.test("ApiError renders the standard error format", async () => {
  const res = errorResponse(new ApiError("OUT_OF_SPARKS", "Not enough Sparks.", { needed: 1 }));
  assertEquals(res.status, 402);
  assertEquals(res.headers.get("Content-Type"), "application/json; charset=utf-8");
  assertEquals(await res.json(), {
    error: { code: "OUT_OF_SPARKS", message: "Not enough Sparks.", details: { needed: 1 } },
  });
});

Deno.test("Every documented error code has an HTTP status", () => {
  assertEquals(ERROR_CODES.length, 10);
  for (const code of ERROR_CODES) {
    const status = statusFor(code);
    assertEquals(status >= 400 && status < 600, true, code);
  }
});

Deno.test("bearerToken reads the Authorization header", () => {
  const req = new Request("http://localhost", { headers: { Authorization: "Bearer abc.def.ghi" } });
  assertEquals(bearerToken(req), "abc.def.ghi");
});

Deno.test("bearerToken rejects a missing or malformed header", () => {
  for (const value of [undefined, "", "Basic abc", "Bearer"]) {
    const headers: HeadersInit = value === undefined ? {} : { Authorization: value };
    try {
      bearerToken(new Request("http://localhost", { headers }));
      throw new Error("expected UNAUTHORIZED");
    } catch (err) {
      assertEquals(err instanceof ApiError && err.code, "UNAUTHORIZED");
    }
  }
});
