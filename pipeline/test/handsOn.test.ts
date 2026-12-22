import { describe, expect, it } from "vitest";
import { buildQuery, checkRunQuery, combinations, runQuery } from "../src/checks/runQuery.ts";
import { DriveAgentPayloadSchema, PackContextPayloadSchema, RunQueryPayloadSchema, SystemDesignPayloadSchema } from "../src/schemas.ts";

const build = () => ({
  mode: "build",
  prompt: "Product pages are read 1,000 times for every change. Take the load off the database.",
  nodes: [
    { id: "app", kind: "server", label: "App server" },
    { id: "s1", label: "Check first", accepted: ["cache"], ifWrong: "Every read still hits the database.", ifWrongBy: [{ component: "queue", note: "A queue delays work. The page is waiting now." }] },
    { id: "db", kind: "database", label: "Database" },
  ],
  rows: [["app"], ["s1"], ["db"]],
  links: [{ from: "app", to: "s1" }, { from: "s1", to: "db" }],
  components: [
    { id: "cache", kind: "cache", label: "Cache" },
    { id: "queue", kind: "queue", label: "Queue" },
    { id: "lb", kind: "loadBalancer", label: "Load balancer" },
  ],
  path: [{ node: "app", note: "Needs product 42" }, { node: "s1", note: "Found it, no database call" }],
});
const ok = (r: { success: boolean }) => r.success;

describe("systemDesign", () => {
  it("accepts a valid build", () => {
    expect(SystemDesignPayloadSchema.safeParse(build()).error).toBeUndefined();
  });
  it("rejects a run that jumps between unlinked boxes", () => {
    expect(ok(SystemDesignPayloadSchema.safeParse({ ...build(), path: [{ node: "app", note: "a" }, { node: "db", note: "b" }, { node: "s1", note: "c" }] }))).toBe(false);
  });
  it("rejects a run that never reaches a slot, and slots without a consequence", () => {
    const skipped = { ...build(), links: [...build().links, { from: "app", to: "db" }], path: [{ node: "app", note: "a" }, { node: "db", note: "b" }] };
    expect(ok(SystemDesignPayloadSchema.safeParse(skipped))).toBe(false);
    const silent = build();
    delete (silent.nodes[1] as Record<string, unknown>).ifWrong;
    expect(ok(SystemDesignPayloadSchema.safeParse(silent))).toBe(false);
  });
  it("rejects two slots that both need the same component", () => {
    const p = build();
    const nodes = [...p.nodes, { id: "s2", label: "Also", accepted: ["cache"], ifWrong: "No." }];
    const two = { ...p, nodes, rows: [["app"], ["s1", "s2"], ["db"]], links: [...p.links, { from: "s1", to: "s2" }], path: [...p.path, { node: "s2", note: "x" }] };
    expect(SystemDesignPayloadSchema.safeParse(two).error?.issues.map((i) => i.message)).toEqual(["no way to fill every slot, each component is used once"]);
  });
  it("needs every node in exactly one row", () => {
    expect(ok(SystemDesignPayloadSchema.safeParse({ ...build(), rows: [["app"], ["s1"]] }))).toBe(false);
  });
  it("checks trace and find modes", () => {
    const nodes = [
      { id: "a", kind: "client", label: "Browser" },
      { id: "b", kind: "server", label: "Server" },
      { id: "c", kind: "database", label: "Database" },
    ];
    const base = { prompt: "?", nodes, rows: [["a"], ["b"], ["c"]], links: [{ from: "a", to: "b" }, { from: "b", to: "c" }] };
    expect(ok(SystemDesignPayloadSchema.safeParse({ ...base, mode: "trace", path: [{ node: "a", note: "x" }, { node: "b", note: "y" }] }))).toBe(true);
    expect(ok(SystemDesignPayloadSchema.safeParse({ ...base, mode: "trace" }))).toBe(false);
    expect(ok(SystemDesignPayloadSchema.safeParse({ ...base, mode: "find", answerNodeIds: ["c"] }))).toBe(true);
    expect(ok(SystemDesignPayloadSchema.safeParse({ ...base, mode: "find", answerNodeIds: ["zzz"] }))).toBe(false);
  });
});

describe("packContext", () => {
  const item = (id: string, cost: number, keep: string) => ({ id, title: id, cost, keep, why: "Because." });
  const pack = { prompt: "Fix the login bug.", unit: "tokens", budget: 10, items: [item("a", 4, "must"), item("b", 4, "must"), item("c", 2, "ok"), item("d", 9, "cut")] };
  it("accepts a budget the needed items fit in", () => {
    expect(PackContextPayloadSchema.safeParse(pack).error).toBeUndefined();
  });
  it("rejects a budget that is too small or that fits everything", () => {
    expect(ok(PackContextPayloadSchema.safeParse({ ...pack, budget: 7 }))).toBe(false);
    expect(ok(PackContextPayloadSchema.safeParse({ ...pack, budget: 19 }))).toBe(false);
  });
});

describe("driveAgent", () => {
  const step = { agent: [{ kind: "says", text: "Done." }], choices: [{ text: "Ship it", reply: "It breaks." }, { text: "Run the tests", reply: "2 fail." }], answerIndex: 1 };
  it("accepts a session and rejects a key that points nowhere", () => {
    expect(DriveAgentPayloadSchema.safeParse({ task: "Fix it", steps: [step] }).error).toBeUndefined();
    expect(ok(DriveAgentPayloadSchema.safeParse({ task: "Fix it", steps: [{ ...step, answerIndex: 2 }] }))).toBe(false);
  });
});

describe("runQuery", () => {
  const base = {
    prompt: "Show customers in Oslo.",
    tables: [{ name: "customers", columns: ["id", "name", "city"], rows: [["1", "Ana", "Oslo"], ["2", "Ben", "Rome"], ["3", "Cy", "NULL"]] }],
    query: ["SELECT name FROM customers", "WHERE {{0}};"],
    slots: [{ options: ["city = 'Oslo'", "city IS NULL", "town = 'Oslo'"] }],
    answer: [0],
  };
  const withResults = (p: typeof base) => ({
    ...p,
    results: combinations(p.slots).map((picks) => ({ picks, ...runQuery(p.tables, buildQuery(p, picks)) })),
  });
  const failed = (p: ReturnType<typeof withResults>) => checkRunQuery(p).filter((r) => r.status === "fail").map((r) => r.id);

  it("runs every combination on a real database", () => {
    const item = withResults(base);
    expect(item.results).toEqual([
      { picks: [0], columns: ["name"], rows: [["Ana"]] },
      { picks: [1], columns: ["name"], rows: [["Cy"]] },
      { picks: [2], error: "no such column: town" },
    ]);
    expect(RunQueryPayloadSchema.safeParse(item).error).toBeUndefined();
    expect(failed(item)).toEqual([]);
  });
  it("fails stored rows the database does not return", () => {
    const item = withResults(base);
    item.results[1] = { picks: [1], columns: ["name"], rows: [["Ben"]] };
    expect(failed(item)).toEqual(["query-results"]);
  });
  it("fails when a second combination returns the same rows, or the answer is an error", () => {
    expect(failed(withResults({ ...base, slots: [{ options: ["city = 'Oslo'", "id = 1"] }] }))).toEqual(["query-key"]);
    expect(failed(withResults({ ...base, answer: [2] }))).toEqual(["query-key"]);
  });
  it("rejects a missing result or slot", () => {
    const item = withResults(base);
    expect(ok(RunQueryPayloadSchema.safeParse({ ...item, results: item.results.slice(1) }))).toBe(false);
    expect(ok(RunQueryPayloadSchema.safeParse({ ...item, query: ["SELECT name FROM customers;"] }))).toBe(false);
  });
});
