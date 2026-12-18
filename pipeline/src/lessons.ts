// Lesson checks for `pnpm content verify` (issue #75): every live step needs a static fallback in
// the same unit, and its definition must exist in content/live. Packs enforce the same fallback rule
// (pack.ts), so a lesson that fails here can't ship either way.
import { readFile } from "node:fs/promises";
import { LIVE_REF_ID_FIELDS } from "./pack.ts";
import { fail, pass, type CheckResult } from "./checks/types.ts";
import type { ExerciseIndexEntry, LiveKind } from "./live.ts";

type JSONObject = Record<string, unknown>;

/** A lesson file holds an object with `unitId` and an `exercises` array, and no `type`. */
export function isLesson(raw: unknown): raw is JSONObject {
  return typeof raw === "object" && raw !== null && !Array.isArray(raw) && !("type" in raw) && Array.isArray((raw as JSONObject).exercises) && typeof (raw as JSONObject).unitId === "string";
}

export async function readLessonFile(file: string): Promise<JSONObject | undefined> {
  try {
    const raw: unknown = JSON.parse(await readFile(file, "utf8"));
    return isLesson(raw) ? raw : undefined;
  } catch {
    return undefined;
  }
}

export function checkLesson(lesson: JSONObject, exercises: Map<string, ExerciseIndexEntry>, liveIds: Map<LiveKind, Set<string>>): CheckResult[] {
  const unitId = String(lesson.unitId);
  const problems: string[] = [];
  for (const ref of lesson.exercises as JSONObject[]) {
    if (ref.kind !== "live") continue;
    const type = String(ref.type);
    if (!Object.hasOwn(LIVE_REF_ID_FIELDS, type)) {
      problems.push(`live step of unknown type "${type}"`);
      continue;
    }
    const idField = LIVE_REF_ID_FIELDS[type as keyof typeof LIVE_REF_ID_FIELDS];
    const liveId = ref[idField];
    if (typeof liveId !== "string" || !liveId) problems.push(`live ${type} step without "${idField}"`);
    else if (!liveIds.get(type as LiveKind)?.has(liveId)) problems.push(`live ${type} ${liveId} has no definition in content/live`);
    const fb = ref.fallbackId;
    if (typeof fb !== "string" || !fb) problems.push(`live ${type} step without a fallbackId`);
    else if (exercises.get(fb)?.unitId !== unitId || exercises.get(fb)?.type === "teachCard") problems.push(`live ${type} fallback ${fb} is not a static exercise in unit ${unitId}`);
  }
  return [problems.length ? fail("live-fallbacks", problems.join("; ")) : pass("live-fallbacks")];
}
