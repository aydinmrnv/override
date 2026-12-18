// Local review tool (issue #26): `pnpm content review`. A tiny HTTP server on 127.0.0.1 with one
// page and a JSON API. No dependencies. Never exposed beyond this machine.
import { createServer, type IncomingMessage, type ServerResponse } from "node:http";
import { readFile } from "node:fs/promises";
import path from "node:path";
import { findJsonFiles } from "../verify.ts";
import { REVIEW_PAGE } from "./page.ts";
import { batchSummaries, decide, edit, label, loadReview, moveApproved, ReviewError, reviewItem, type ReviewDeps } from "./store.ts";

type JSONObject = Record<string, unknown>;
const RECORDED = new Set(["pickBetterPrompt", "buildThePrompt", "predictAISays"]);

async function body(req: IncomingMessage): Promise<JSONObject> {
  const chunks: Buffer[] = [];
  let size = 0;
  for await (const c of req) {
    size += (c as Buffer).length;
    if (size > 1_000_000) throw new ReviewError("request too large");
    chunks.push(c as Buffer);
  }
  return chunks.length ? (JSON.parse(Buffer.concat(chunks).toString("utf8")) as JSONObject) : {};
}

const send = (res: ServerResponse, status: number, data: unknown, type = "application/json") => {
  res.writeHead(status, { "content-type": type, "cache-control": "no-store", "x-content-type-options": "nosniff" });
  res.end(type === "application/json" ? JSON.stringify(data) : String(data));
};

/** Recorded-run items already in content/exercises for one unit: the run view and label mode for authored items. */
async function unitRuns(unitId: string, deps: ReviewDeps) {
  const items = [];
  for (const file of await findJsonFiles(path.join(deps.contentDir, "exercises"))) {
    const raw = JSON.parse(await readFile(file, "utf8")) as JSONObject;
    if (raw.unitId !== unitId || !RECORDED.has(String(raw.type))) continue;
    items.push(await reviewItem(raw, { id: `@${unitId}`, createdAt: "", source: "content", items: [], decisions: {} }, deps));
  }
  return { id: `@${unitId}`, source: "content/exercises (recorded runs)", unitId, failed: [], items, readOnly: true };
}

export function reviewHandler(deps: ReviewDeps) {
  return async (req: IncomingMessage, res: ServerResponse) => {
    try {
      const url = new URL(req.url ?? "/", "http://localhost");
      const parts = url.pathname.split("/").filter(Boolean);
      // Only same-origin requests change files (the page is the only client).
      if (req.method === "POST" && req.headers["x-review"] !== "1") return send(res, 403, { error: "missing x-review header" });
      if (req.method === "GET" && url.pathname === "/") return send(res, 200, REVIEW_PAGE, "text/html; charset=utf-8");
      if (req.method === "GET" && url.pathname === "/api/batches") return send(res, 200, await batchSummaries(deps));
      if (parts[0] === "api" && parts[1] === "batch" && parts[2]) {
        const id = decodeURIComponent(parts[2]);
        if (req.method === "GET" && parts.length === 3) {
          return send(res, 200, id.startsWith("@") ? await unitRuns(id.slice(1), deps) : await loadReview(id, deps));
        }
        if (req.method === "POST" && !id.startsWith("@")) {
          const b = await body(req);
          switch (parts[3]) {
            case "decide": {
              const status = b.status;
              if (status !== "approved" && status !== "rejected" && status !== "pending") throw new ReviewError("status must be approved, rejected, or pending");
              return send(res, 200, await decide(id, String(b.itemId), status, typeof b.note === "string" ? b.note : undefined, deps));
            }
            case "edit":
              if (typeof b.item !== "object" || b.item === null) throw new ReviewError("item must be an object");
              return send(res, 200, await edit(id, String(b.itemId), b.item as JSONObject, deps));
            case "move":
              return send(res, 200, await moveApproved(id, deps));
          }
        }
      }
      if (req.method === "POST" && url.pathname === "/api/label") {
        const b = await body(req);
        const value = b.label === null ? null : Number(b.label);
        if (value !== null && (!Number.isInteger(value) || value < 0)) throw new ReviewError("label must be an option index or null");
        await label(String(b.itemId), String(b.model), Number(b.outputIndex), value, deps);
        return send(res, 200, { ok: true });
      }
      send(res, 404, { error: "not found" });
    } catch (e) {
      const status = e instanceof ReviewError || e instanceof SyntaxError ? 400 : 500;
      send(res, status, { error: e instanceof Error ? e.message : String(e) });
    }
  };
}

export function startReviewServer(deps: ReviewDeps, port: number): Promise<{ url: string; close: () => Promise<void> }> {
  const server = createServer(reviewHandler(deps));
  return new Promise((resolve) => {
    server.listen(port, "127.0.0.1", () => {
      const addr = server.address();
      const p = typeof addr === "object" && addr ? addr.port : port;
      resolve({ url: `http://127.0.0.1:${p}/`, close: () => new Promise((r) => server.close(() => r())) });
    });
  });
}
