import { cp, mkdtemp, readFile, writeFile } from "node:fs/promises";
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

const TEACH_CARD = {
  id: "tc_s01_9001",
  type: "teachCard",
  unitId: "s01",
  concepts: ["strings"],
  language: "javascript",
  basedOn: [],
  payload: {
    title: "Strings and numbers",
    body: "Text in quotes is a string. Adding a string and a number joins them.",
    code: ['"2" + 2  // "22"'],
    glossaryTerm: "string",
    highlightLine: 0,
  },
};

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
    (content.lessons[0]!.exercises as unknown[]).push({ kind: "static", id: "po_s01_9999" });
    expect(() => bundle(content, undefined, NOW)).toThrow(/po_s01_9999/);
  });

  it("rejects a live step without a valid static fallback", async () => {
    const content = clone(await readAuthoredContent(CONTENT));
    const lesson = content.lessons[0]!;
    const staticId = String(content.exercises.find((e) => e.unitId === lesson.unitId && e.type !== "teachCard")!.id);
    const withRef = (ref: Record<string, unknown>) => {
      const c = clone(content);
      (c.lessons[0]!.exercises as unknown[]).push(ref);
      return () => bundle(c, undefined, NOW);
    };
    expect(withRef({ kind: "live", type: "promptDuel", goalId: "goal_x" })).toThrow(/without a fallbackId/);
    expect(withRef({ kind: "live", type: "promptDuel", goalId: "goal_x", fallbackId: "btp_nope" })).toThrow(/btp_nope is not a static exercise/);
    expect(withRef({ kind: "live", type: "teachItBack", fallbackId: staticId })).toThrow(/without "exerciseId"/);
    expect(withRef({ kind: "live", type: "buildChallenge", challengeId: "bc", fallbackId: staticId })).toThrow(/unknown type/);
    expect(withRef({ kind: "live", type: "promptDuel", goalId: "goal_x", fallbackId: staticId })).not.toThrow();
  });

  it("reads a teach card from content/exercises and packs it with its lesson", async () => {
    const dir = await mkdtemp(path.join(tmpdir(), "content-"));
    await cp(CONTENT, dir, { recursive: true });
    await writeFile(path.join(dir, "exercises", "static", "tc_s01_9001.json"), JSON.stringify(TEACH_CARD));
    const lessonFile = path.join(dir, "lessons", "s01-l01.json");
    const lesson = JSON.parse(await readFile(lessonFile, "utf8"));
    lesson.exercises.unshift({ kind: "teachCard", id: "tc_s01_9001" });
    await writeFile(lessonFile, JSON.stringify(lesson));

    const content = await readAuthoredContent(dir);
    const { files } = bundle(content, undefined, NOW);
    const pack = JSON.parse(files.get(packFileName("s01"))!) as ContentPack;
    expect(pack.exercises.find((e) => e.id === "tc_s01_9001")).toEqual(TEACH_CARD);
  });

  it("rejects a teach card that breaks the teach card rules", async () => {
    const bad = [
      { ...TEACH_CARD, payload: { ...TEACH_CARD.payload, title: "  " } },
      { ...TEACH_CARD, payload: { ...TEACH_CARD.payload, code: ["1", "2", "3", "4", "5", "6", "7"] } },
      { ...TEACH_CARD, payload: { ...TEACH_CARD.payload, highlightLine: 1 } },
      { ...TEACH_CARD, explanation: "Teach cards have no answer to explain." },
    ];
    for (const card of bad) {
      const dir = await mkdtemp(path.join(tmpdir(), "content-"));
      await cp(CONTENT, dir, { recursive: true });
      await writeFile(path.join(dir, "exercises", "static", "tc_s01_9001.json"), JSON.stringify(card));
      await expect(readAuthoredContent(dir)).rejects.toThrow(/tc_s01_9001/);
    }
  });

  it("rejects a lesson that points at a missing teach card", async () => {
    const content = clone(await readAuthoredContent(CONTENT));
    (content.lessons[0]!.exercises as unknown[]).push({ kind: "teachCard", id: "tc_s01_9999" });
    expect(() => bundle(content, undefined, NOW)).toThrow(/tc_s01_9999/);
    const asStatic = clone(await readAuthoredContent(CONTENT));
    asStatic.exercises.push(structuredClone(TEACH_CARD));
    (asStatic.lessons[0]!.exercises as unknown[]).push({ kind: "static", id: "tc_s01_9001" });
    expect(() => bundle(asStatic, undefined, NOW)).toThrow(/tc_s01_9001/);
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
    content.lessons.push({ ...content.lessons[0]!, id: "s01-l99" });
    expect(() => bundle(content, undefined, NOW)).toThrow(/s01-l99/);
  });

  it("rejects a unit whose first lesson is missing", async () => {
    const content = clone(await readAuthoredContent(CONTENT));
    const unit = content.units.get("s01")!;
    unit.lessonIds = ["s01-typo", ...(unit.lessonIds as string[])];
    expect(() => bundle(content, undefined, NOW)).toThrow(/s01-typo/);
  });

  it("rejects a unit with no place in the path, or a place another unit has", async () => {
    const missing = clone(await readAuthoredContent(CONTENT));
    delete missing.units.get("s01")!.order;
    expect(() => bundle(missing, undefined, NOW)).toThrow(/s01: order/);

    const twice = clone(await readAuthoredContent(CONTENT));
    twice.units.get("s01")!.order = twice.units.get("s02")!.order;
    expect(() => bundle(twice, undefined, NOW)).toThrow(/same order/);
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
