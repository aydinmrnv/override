import { existsSync, mkdtempSync, readFileSync } from "node:fs";
import { mkdir } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { readBatch, writeBatch, type Batch } from "../src/drafts.ts";
import { memoryRecordStore, type RecordFile } from "../src/records.ts";
import { startReviewServer } from "../src/review/server.ts";
import { decide, edit, label, loadReview, moveApproved, type ReviewDeps } from "../src/review/store.ts";
import { offlineLinks, printed } from "./helpers.ts";

const mc = (id: string, answerIndex = 0) => ({
  id,
  type: "multipleChoice",
  unitId: "u99",
  concepts: ["c"],
  difficulty: 1,
  basedOn: [{ label: "Doc", url: "https://example.test/doc" }],
  explanation: "Because it is.",
  payload: { prompt: "Which?", options: ["A", "B", "C"], answerIndex },
});

async function setup(records: Record<string, RecordFile> = {}) {
  const contentDir = mkdtempSync(path.join(tmpdir(), "review-"));
  await mkdir(path.join(contentDir, "exercises", "static"), { recursive: true });
  const batch: Batch = {
    id: "fallbacks-20261218-1",
    createdAt: "2026-12-18T10:00:00Z",
    source: "fallbacks",
    items: [{ ...mc("mc_u99_0001"), _reviewHints: ["source-match: check it"] }, { ...mc("mc_u99_0002"), basedOn: [] }],
    decisions: { mc_u99_0001: { status: "pending" }, mc_u99_0002: { status: "pending" } },
  };
  await writeBatch(contentDir, batch);
  const deps: ReviewDeps = {
    contentDir,
    verify: { run: async () => printed(""), links: offlineLinks() },
    records: memoryRecordStore(records),
    reviewer: "Aydin",
    now: () => new Date("2026-12-18T11:00:00Z"),
  };
  return { contentDir, deps, batchId: batch.id };
}

describe("review store", () => {
  it("shows each item with its verification and review hints", async () => {
    const { deps, batchId } = await setup();
    const view = await loadReview(batchId, deps);
    expect(view.items.map((i) => [i.item.id, i.passed])).toEqual([
      ["mc_u99_0001", true],
      ["mc_u99_0002", false],
    ]);
    expect(view.items[0]!.hints).toEqual(["source-match: check it"]);
  });

  it("refuses to approve an item that fails verification", async () => {
    const { deps, batchId } = await setup();
    await expect(decide(batchId, "mc_u99_0002", "approved", undefined, deps)).rejects.toThrow(/fails verification/);
    const r = await decide(batchId, "mc_u99_0002", "rejected", "no source", deps);
    expect(r.decision).toMatchObject({ status: "rejected", note: "no source", decidedBy: "Aydin", decidedAt: "2026-12-18T11:00:00Z" });
  });

  it("re-runs verification after an edit and puts the item back to pending", async () => {
    const { deps, batchId } = await setup();
    await decide(batchId, "mc_u99_0001", "approved", undefined, deps);
    const broken = { ...mc("mc_u99_0001"), payload: { prompt: "Which?", options: ["A", "A"], answerIndex: 0 } };
    const r = await edit(batchId, "mc_u99_0001", broken, deps);
    expect(r.passed).toBe(false);
    expect(r.decision).toMatchObject({ status: "pending", editedAt: "2026-12-18T11:00:00Z" });
    await expect(edit(batchId, "mc_u99_0001", { ...broken, id: "other" }, deps)).rejects.toThrow(/id/);
  });

  it("moves only approved items into content, stamped and without review fields", async () => {
    const { contentDir, deps, batchId } = await setup();
    await decide(batchId, "mc_u99_0001", "approved", undefined, deps);
    const out = await moveApproved(batchId, deps);
    expect(out).toEqual({ moved: ["mc_u99_0001"], skipped: [] });
    const file = path.join(contentDir, "exercises", "static", "mc_u99_0001.json");
    const saved = JSON.parse(readFileSync(file, "utf8"));
    expect(saved).toMatchObject({ id: "mc_u99_0001", reviewedBy: "Aydin", reviewedAt: "2026-12-18T11:00:00Z" });
    expect(saved).not.toHaveProperty("_reviewHints");
    expect(existsSync(path.join(contentDir, "exercises", "static", "mc_u99_0002.json"))).toBe(false);
    expect((await readBatch(contentDir, batchId)).items.map((i) => i.id)).toEqual(["mc_u99_0002"]);
  });

  it("labels a recorded output in label mode", async () => {
    const records: Record<string, RecordFile> = {
      pws_u99_0001: { exerciseId: "pws_u99_0001", recordedAt: "2026-12-18T10:00:00Z", runs: [{ model: "m", option: "prompt", outputs: [{ text: "a" }, { text: "b" }] }] },
    };
    const { deps } = await setup(records);
    await label("pws_u99_0001", "m", 1, 2, deps);
    await label("pws_u99_0001", "m", 0, null, deps);
    expect(records.pws_u99_0001!.runs[0]!.outputs.map((o) => o.label)).toEqual([null, 2]);
  });
});

describe("review server", () => {
  it("serves the page and API on localhost, and refuses writes without the page's header", async () => {
    const { deps, batchId } = await setup();
    const server = await startReviewServer(deps, 0);
    try {
      expect(server.url).toMatch(/^http:\/\/127\.0\.0\.1:\d+\/$/);
      const page = await fetch(server.url);
      expect(await page.text()).toMatch(/Content review/);
      const list = await (await fetch(server.url + "api/batches")).json();
      expect(list[0]).toMatchObject({ id: batchId, items: 2, pending: 2 });
      const blocked = await fetch(server.url + `api/batch/${batchId}/decide`, { method: "POST", body: "{}" });
      expect(blocked.status).toBe(403);
      const ok = await fetch(server.url + `api/batch/${batchId}/decide`, {
        method: "POST",
        headers: { "x-review": "1", "content-type": "application/json" },
        body: JSON.stringify({ itemId: "mc_u99_0001", status: "approved" }),
      });
      expect(ok.status).toBe(200);
      const bad = await fetch(server.url + `api/batch/${batchId}/decide`, {
        method: "POST",
        headers: { "x-review": "1" },
        body: JSON.stringify({ itemId: "mc_u99_0002", status: "approved" }),
      });
      expect(bad.status).toBe(400);
    } finally {
      await server.close();
    }
  });
});
