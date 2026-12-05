// Sort It and Pick the File: schema, verification, and pack bundling (issue #112).
import { cp, mkdtemp, readFile, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { bundle, packFileName, readAuthoredContent, type ContentPack } from "../src/pack.ts";
import { filePathProblems } from "../src/schemas.ts";
import { verifyItem, verifyPath } from "../src/verify.ts";
import { FIXTURES, offlineLinks, REPO_ROOT } from "./helpers.ts";

const CONCEPT = path.join(FIXTURES, "concept");
const CONTENT = path.join(REPO_ROOT, "content");
const NOW = new Date("2026-12-04T00:00:00.000Z");

type Item = Record<string, unknown> & { payload: Record<string, unknown> };
const load = async (name: string): Promise<Item> => JSON.parse(await readFile(path.join(CONCEPT, `${name}.json`), "utf8"));
const sortIt = () => load("sort-it-valid");
const pickTheFile = () => load("pick-the-file-valid");

const deps = {
  run: async () => {
    throw new Error("Sort It and Pick the File must never run code");
  },
  links: offlineLinks(),
};

const failuresOf = async (item: unknown) => (await verifyItem(item, deps)).filter((r) => r.status === "fail");

/** The schema failure message for `item`. Fails the test if the item passes. */
async function schemaError(item: unknown): Promise<string> {
  const failures = await failuresOf(item);
  expect(failures.map((f) => f.id)).toContain("schema");
  return failures.find((f) => f.id === "schema")!.message!;
}

function withPayload(item: Item, patch: Record<string, unknown>): Item {
  return { ...item, payload: { ...item.payload, ...patch } };
}

describe("valid samples", () => {
  it("passes the Sort It sample from docs/12-data-models.md", async () => {
    expect(await failuresOf(await sortIt())).toEqual([]);
  });

  it("passes the Pick the File sample from docs/12-data-models.md", async () => {
    expect(await failuresOf(await pickTheFile())).toEqual([]);
  });

  it("accepts up to 3 answer files and no rootName", async () => {
    const item = await pickTheFile();
    delete item.payload.rootName;
    expect(await failuresOf(withPayload(item, { answerFiles: [2, 3, 4] }))).toEqual([]);
  });

  it("records the structural checks when writing verification metadata", async () => {
    const dir = await mkdtemp(path.join(tmpdir(), "verify-concept-"));
    await cp(CONCEPT, dir, { recursive: true });
    const reports = await verifyPath(dir, { ...deps, write: true, pipelineVersion: "t", now: () => NOW });
    expect(reports.every((r) => r.passed)).toBe(true);
    const written = JSON.parse(await readFile(path.join(dir, "sort-it-valid.json"), "utf8"));
    expect(written.verification).toMatchObject({ passed: true, checks: ["schema", "explanation-length", "links"] });
  });
});

describe("envelope", () => {
  it("rejects a language on types with no code", async () => {
    expect(await schemaError({ ...(await sortIt()), language: "javascript" })).toContain("language");
    expect(await schemaError({ ...(await pickTheFile()), language: "javascript" })).toContain("language");
  });

  it("still requires a language on types that show code", async () => {
    const item = {
      id: "po_x",
      type: "predictOutput",
      unitId: "u01",
      concepts: ["c"],
      difficulty: 1,
      basedOn: [],
      explanation: "x",
      payload: { code: ["console.log(1);"], options: ["1", "2", "3"], answerIndex: 0 },
    };
    expect(await schemaError(item)).toContain("language");
  });

  it("requires an explanation", async () => {
    const item = await sortIt();
    delete item.explanation;
    expect(await schemaError(item)).toContain("explanation");
  });
});

describe("Sort It rules", () => {
  const items = (groups: number[]) => groups.map((group, i) => ({ text: `Item ${i + 1}`, group }));

  it.each([
    ["an item in a group that does not exist", { items: items([0, 1, 2, 3]) }, "payload.items.3.group: group 3 does not exist (there are 3 groups)"],
    ["a group with no items", { items: items([0, 1, 1, 0]) }, 'payload.groups.2: group "Database" has no items'],
    ["repeated group labels", { groups: ["Frontend", "Backend", "Frontend "], items: items([0, 1, 2, 0]) }, 'group label "Frontend" is used more than once'],
    ["a blank group label", { groups: ["Frontend", " ", "Database"] }, "payload.groups.1: must not be blank"],
    ["repeated item texts", { items: [...items([0, 1, 2]), { text: "Item 1", group: 0 }] }, 'item text "Item 1" is used more than once'],
    ["a blank item", { items: [...items([0, 1, 2]), { text: "", group: 0 }] }, "payload.items.3.text: must not be blank"],
    ["an item over 40 characters", { items: [...items([0, 1, 2]), { text: "x".repeat(41), group: 0 }] }, "payload.items.3.text: must be at most 40 characters"],
    ["one group", { groups: ["Frontend"], items: items([0, 0, 0, 0]) }, "payload.groups"],
    ["five groups", { groups: ["A", "B", "C", "D", "E"], items: items([0, 1, 2, 3, 4]) }, "payload.groups"],
    ["three items", { items: items([0, 1, 2]) }, "payload.items"],
    ["nine items", { items: items([0, 1, 2, 0, 1, 2, 0, 1, 2]) }, "payload.items"],
    ["an unknown item field", { items: [...items([0, 1, 2]), { text: "Item 4", group: 0, hint: "x" }] }, "payload.items.3"],
    ["a blank prompt", { prompt: "  " }, "payload.prompt: must not be blank"],
  ])("fails %s with a clear message", async (_name, patch, message) => {
    expect(await schemaError(withPayload(await sortIt(), patch))).toContain(message);
  });

  it("counts emoji and accents as one character", async () => {
    const text = "é".repeat(39) + "👍";
    expect(await failuresOf(withPayload(await sortIt(), { items: [...items([0, 1, 2]), { text, group: 0 }] }))).toEqual([]);
  });
});

describe("Pick the File rules", () => {
  const files = ["package.json", "src/App.jsx", "src/Button.jsx", "README.md"];

  it.each([
    ["an answer that is not in the tree", { answerFiles: [7] }, "payload.answerFiles.0: answer file 7 does not exist (there are 7 files)"],
    ["repeated answers", { answerFiles: [4, 4] }, "answerFiles must not repeat"],
    ["no answers", { answerFiles: [] }, "payload.answerFiles"],
    ["four answers", { answerFiles: [0, 1, 2, 3] }, "payload.answerFiles"],
    ["fewer than 2 wrong files", { files, answerFiles: [0, 1, 2] }, "at least 2 files must not be answers (found 1)"],
    ["a leading slash", { files: [...files, "/etc/hosts"] }, '"/etc/hosts" must be relative (no leading /)'],
    ["a .. segment", { files: [...files, "src/../secret.txt"] }, '"src/../secret.txt" must not use "." or ".." segments'],
    ["an empty segment", { files: [...files, "src//App.jsx"] }, '"src//App.jsx" must not have empty segments'],
    ["a trailing slash", { files: [...files, "src/"] }, '"src/" must not have empty segments'],
    ["more than 4 folders deep", { files: [...files, "a/b/c/d/e/file.js"] }, '"a/b/c/d/e/file.js" is 5 folders deep (max 4)'],
    ["a segment over 32 characters", { files: [...files, `src/${"x".repeat(33)}.js`] }, "chars (max 32)"],
    ["repeated files", { files: [...files, "src/App.jsx"] }, 'file "src/App.jsx" is listed more than once'],
    ["a file used as a folder", { files: [...files, "src/App.jsx/index.js"] }, '"src/App.jsx" is a file but "src/App.jsx/index.js" uses it as a folder'],
    ["more than 15 files", { files: Array.from({ length: 16 }, (_, i) => `f${i}.js`) }, "payload.files"],
    ["a rootName with a slash", { rootName: "my/app" }, "payload.rootName"],
    ["a rootName of ..", { rootName: ".." }, "payload.rootName"],
    ["a rootName with a trailing space", { rootName: "my-app " }, "payload.rootName"],
    ["a blank goal", { goal: "" }, "payload.goal: must not be blank"],
  ])("fails %s with a clear message", async (_name, patch, message) => {
    expect(await schemaError(withPayload(await pickTheFile(), patch))).toContain(message);
  });

  it("allows exactly 4 folders deep", () => {
    expect(filePathProblems("a/b/c/d/file.js")).toEqual([]);
  });
});

describe("pack bundling", () => {
  it("packs Sort It and Pick the File items from content/exercises with their lesson", async () => {
    const dir = await mkdtemp(path.join(tmpdir(), "content-"));
    await cp(CONTENT, dir, { recursive: true });
    const samples = [await sortIt(), await pickTheFile()];
    for (const s of samples) await writeFile(path.join(dir, "exercises", "static", `${String(s.id)}.json`), JSON.stringify(s));
    const lessonFile = path.join(dir, "lessons", "u01-l01.json");
    const lesson = JSON.parse(await readFile(lessonFile, "utf8"));
    lesson.exercises.push(...samples.map((s) => ({ kind: "static", id: s.id })));
    await writeFile(lessonFile, JSON.stringify(lesson));

    const { files } = bundle(await readAuthoredContent(dir), undefined, NOW);
    const pack = JSON.parse(files.get(packFileName("u01"))!) as ContentPack;
    for (const s of samples) expect(pack.exercises.find((e) => e.id === s.id)).toEqual(s);
  });

  it("refuses to bundle an invalid item and names the file", async () => {
    const dir = await mkdtemp(path.join(tmpdir(), "content-"));
    await cp(CONTENT, dir, { recursive: true });
    const bad = withPayload(await pickTheFile(), { answerFiles: [99] });
    await writeFile(path.join(dir, "exercises", "static", "ptf_u01_9001.json"), JSON.stringify(bad));
    await expect(readAuthoredContent(dir)).rejects.toThrow(/ptf_u01_9001[\s\S]*answer file 99 does not exist/);
  });
});
