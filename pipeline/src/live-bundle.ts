// Builds backend/supabase/functions/_shared/content/live.json from content/live (issue #171).
import path from "node:path";
import { buildLiveContent, readLiveDefinitions, serializeLive, verifyLive, type ExerciseIndexEntry, type LiveReport } from "./live.ts";
import { readAuthoredContent } from "./pack.ts";
import { fileRecordStore } from "./records.ts";
import { loadPinnedModels } from "./runs/models.ts";

export async function exerciseIndex(contentDir: string): Promise<Map<string, ExerciseIndexEntry>> {
  const content = await readAuthoredContent(contentDir);
  const index = new Map<string, ExerciseIndexEntry>();
  for (const e of content.exercises) {
    const payload = e.payload as { hasHallucination?: boolean } | undefined;
    index.set(String(e.id), { type: String(e.type), unitId: String(e.unitId), hasHallucination: payload?.hasHallucination });
  }
  return index;
}

export async function buildLiveFile(repoRoot: string): Promise<{ text: string; reports: LiveReport[] }> {
  const contentDir = path.join(repoRoot, "content");
  const reports = await verifyLive(await readLiveDefinitions(contentDir), {
    exercises: await exerciseIndex(contentDir),
    records: fileRecordStore(path.join(contentDir, "records"), repoRoot),
    pinnedModels: loadPinnedModels().map((m) => m.id),
  });
  return { text: serializeLive(buildLiveContent(reports)), reports };
}
