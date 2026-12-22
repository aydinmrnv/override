// Run the Query: every combination the learner can build is run on a real SQL engine, so the
// rows on screen and the answer key are facts (docs/05-exercise-types.md).
import { DatabaseSync } from "node:sqlite";
import type { DataTable, RunQueryPayload } from "../schemas.ts";
import { fail, pass, type CheckResult } from "./types.ts";

export type QueryResult = { columns: string[]; rows: string[][] } | { error: string };

const quoted = (name: string) => `"${name.replaceAll('"', '""')}"`;
const isNumber = (cell: string) => /^-?\d+(\.\d+)?$/.test(cell);

/** `NULL` cells are nulls. A column is numeric when all its other cells are numbers. */
function createTable(db: DatabaseSync, table: DataTable): void {
  const numeric = table.columns.map((_, c) => {
    const cells = table.rows.map((r) => r[c]!).filter((v) => v !== "NULL");
    return cells.length > 0 && cells.every(isNumber);
  });
  const columns = table.columns.map((name, c) => `${quoted(name)} ${numeric[c] ? "NUMERIC" : "TEXT"}`);
  db.exec(`CREATE TABLE ${quoted(table.name!)} (${columns.join(", ")})`);
  const insert = db.prepare(`INSERT INTO ${quoted(table.name!)} VALUES (${table.columns.map(() => "?").join(", ")})`);
  for (const row of table.rows) insert.run(...row.map((v, c) => (v === "NULL" ? null : numeric[c] ? Number(v) : v)));
}

/** The query with one option in each slot. */
export function buildQuery(payload: Pick<RunQueryPayload, "query" | "slots">, picks: number[]): string {
  return payload.query.join("\n").replace(/\{\{(\d+)\}\}/g, (_, slot) => payload.slots[Number(slot)]!.options[picks[Number(slot)]!]!);
}

/** Every combination of options, first slot slowest. */
export function combinations(slots: { options: string[] }[]): number[][] {
  return slots.reduce<number[][]>((all, slot) => all.flatMap((picks) => slot.options.map((_, i) => [...picks, i])), [[]]);
}

export function runQuery(tables: DataTable[], sql: string): QueryResult {
  const db = new DatabaseSync(":memory:");
  try {
    for (const table of tables) createTable(db, table);
    const statement = db.prepare(sql);
    statement.setReturnArrays(true);
    const rows = statement.all() as unknown as unknown[][];
    return { columns: statement.columns().map((c) => c.name), rows: rows.map((r) => r.map((v) => (v === null ? "NULL" : String(v)))) };
  } catch (error) {
    return { error: (error as Error).message };
  } finally {
    db.close();
  }
}

const same = (a: unknown, b: unknown) => JSON.stringify(a) === JSON.stringify(b);

export function checkRunQuery(payload: RunQueryPayload): CheckResult[] {
  const wrong: string[] = [];
  const answers: string[] = [];
  const outcomes = combinations(payload.slots).map((picks) => ({ picks, result: runQuery(payload.tables, buildQuery(payload, picks)) }));
  const key = outcomes.find((o) => same(o.picks, payload.answer))!.result;
  for (const { picks, result } of outcomes) {
    const stored = payload.results.find((r) => same(r.picks, picks));
    const matches =
      stored !== undefined &&
      ("error" in result ? stored.error !== undefined : same(stored.columns, result.columns) && same(stored.rows, result.rows));
    if (!matches) wrong.push(`[${picks.join(", ")}] returns ${JSON.stringify(result)}`);
    if (!same(picks, payload.answer) && !("error" in result) && !("error" in key) && same(result.rows, key.rows)) answers.push(`[${picks.join(", ")}]`);
  }
  return [
    wrong.length ? fail("query-results", `stored rows differ from the database: ${wrong.join("; ")}`) : pass("query-results"),
    "error" in key
      ? fail("query-key", `the answer fails: ${key.error}`)
      : answers.length
        ? fail("query-key", `${answers.join(", ")} return the same rows as the answer`)
        : pass("query-key"),
  ];
}
