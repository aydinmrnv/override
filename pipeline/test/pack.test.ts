import { mkdtemp, readFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { describe, expect, it } from "vitest";
import {
  bundle,
  bundleContent,
  MANIFEST_FILE,
  packFileName,
  readAuthoredContent,
  sha256,
  type AuthoredContent,
  type ContentPack,
} from "../src/pack.ts";
import { REPO_ROOT } from "./helpers.ts";

const CONTENT = path.join(REPO_ROOT, "content");
const BUNDLED = path.join(REPO_ROOT, "ios", "LearnApp", "Resources", "ContentPacks");
const NOW = new Date("2026-12-03T00:00:00.000Z");

function clone(content: AuthoredContent): AuthoredContent {
  return structuredClone(content);
}

describe("content packs", () => {
  it("packs every unit with its lessons and exercises", async () => {
    const content = await readAuthoredContent(CONTENT);
    const { manifest, files } = bundle(content, undefined, NOW);
    expect(manifest.packs.map((p) => p.unitId)).toEqual([...content.units.keys()].sort());
    for (const entry of manifest.packs) {
      const text = files.get(entry.path)!;
      expect(sha256(text)).toBe(entry.checksum);
      const pack = JSON.parse(text) as ContentPack;
      expect(pack.version).toBe(1);
      expect(pack.units.map((u) => u.id)).toEqual([entry.unitId]);
      expect(pack.exercises.length).toBe(entry.itemCount);
      expect(pack.exercises.every((e) => e.unitId === entry.unitId)).toBe(true);
    }
  });

  it("keeps the version when nothing changed and bumps it when content changes", async () => {
    const content = await readAuthoredContent(CONTENT);
    const first = bundle(content, undefined, NOW);
    const again = bundle(content, first.manifest, new Date("2027-01-01T00:00:00.000Z"));
    expect(again.changed).toEqual([]);
    expect(again.manifest).toEqual(first.manifest);

    const edited = clone(content);
    edited.exercises[0]!.explanation = "Changed.";
    const bumped = bundle(edited, first.manifest, new Date("2027-01-01T00:00:00.000Z"));
    const unitId = String(edited.exercises[0]!.unitId);
    const entry = bumped.manifest.packs.find((p) => p.unitId === unitId)!;
    expect(bumped.changed).toEqual([unitId]);
    expect(entry.version).toBe(2);
    expect(entry.publishedAt).toBe("2027-01-01T00:00:00.000Z");
    expect((JSON.parse(bumped.files.get(packFileName(unitId))!) as ContentPack).version).toBe(2);
  });

  it("rejects a lesson that points at a missing exercise", async () => {
    const content = clone(await readAuthoredContent(CONTENT));
    (content.lessons[0]!.exercises as unknown[]).push({ kind: "static", id: "po_u01_9999" });
    expect(() => bundle(content, undefined, NOW)).toThrow(/po_u01_9999/);
  });

  it("rejects a lesson or exercise whose unit does not exist", async () => {
    const base = await readAuthoredContent(CONTENT);
    const lesson = clone(base);
    lesson.lessons[0]!.unitId = "u99";
    expect(() => bundle(lesson, undefined, NOW)).toThrow(/u99/);
    const exercise = clone(base);
    exercise.exercises[0]!.unitId = "u99";
    expect(() => bundle(exercise, undefined, NOW)).toThrow(/u99/);
  });

  it("rejects a lesson its unit does not list", async () => {
    const content = clone(await readAuthoredContent(CONTENT));
    content.lessons.push({ ...content.lessons[0]!, id: "u01-l99" });
    expect(() => bundle(content, undefined, NOW)).toThrow(/u01-l99/);
  });

  it("rejects a unit whose first lesson is missing", async () => {
    const content = clone(await readAuthoredContent(CONTENT));
    const unit = content.units.get("u01")!;
    unit.lessonIds = ["u01-typo", ...(unit.lessonIds as string[])];
    expect(() => bundle(content, undefined, NOW)).toThrow(/u01-typo/);
  });

  it("the packs bundled in the iOS app are up to date with content/", async () => {
    const { stale } = await bundleContent(CONTENT, BUNDLED, { check: true });
    expect(stale, "run `pnpm bundle-packs` in pipeline/").toEqual([]);
  });

  it("writes the manifest and packs to a folder", async () => {
    const out = await mkdtemp(path.join(tmpdir(), "packs-"));
    const { result } = await bundleContent(CONTENT, out, { now: NOW });
    const manifest = JSON.parse(await readFile(path.join(out, MANIFEST_FILE), "utf8"));
    expect(manifest).toEqual(result.manifest);
    const { stale } = await bundleContent(CONTENT, out, { check: true });
    expect(stale).toEqual([]);
  });
});
