import { ApiError, errorResponse, jsonResponse } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import { addDays, type DailySlot, dailySlot, dayIndex } from "../_shared/daily-catch.ts";
import { localPeriod } from "../_shared/sparks.ts";
import {
  type DailyArchiveResponse,
  DailyArchiveResponseSchema,
  type DailyBugResponse,
  DailyBugResponseSchema,
  DailyQuerySchema,
  type DailyResultRequest,
  DailyResultRequestSchema,
  DailyResultResponseSchema,
} from "../_shared/schemas/daily-bug.ts";

/** A stored result for one date. */
export interface StoredResult {
  date: string;
  solved: boolean;
  timeMs: number | null;
  topPercent: number | null;
}

export interface SubmitOutcome {
  solved: boolean;
  timeMs: number | null;
  topPercent: number | null;
  alreadySubmitted: boolean;
}

export interface DailyBugDeps {
  authenticate(req: Request): Promise<AuthUser>;
  /** The learner's timezone and plan. */
  learner(user: AuthUser): Promise<{ timezone: string; isPaid: boolean }>;
  /** `daily_bugs` rows (overrides and days already played) for dates in [from, to]. */
  dayRows(from: string, to: string): Promise<DailySlot[]>;
  /** The learner's results for dates in [from, to], with percentiles. */
  results(user: AuthUser, from: string, to: string): Promise<StoredResult[]>;
  submit(user: AuthUser, slot: DailySlot, result: DailyResultRequest): Promise<SubmitOutcome>;
  now?: () => Date;
}

/** Days kept in the archive. */
export const ARCHIVE_DAYS = 365;

/** A stored row wins over the computed schedule for its date. */
export function slotFor(date: string, rows: DailySlot[]): DailySlot | null {
  return rows.find((r) => r.date === date) ?? dailySlot(date);
}

function toResponse(slot: DailySlot, result: StoredResult | undefined): DailyBugResponse {
  return {
    ...slot,
    result: result ? { solved: result.solved, timeMs: result.timeMs, topPercent: result.topPercent } : null,
  };
}

/**
 * A result may be posted for the learner's today, yesterday (played offline, posted later), or
 * tomorrow (a clock or timezone a little ahead). Anything else is refused.
 */
export function acceptsResultDate(date: string, today: string): boolean {
  const a = dayIndex(date);
  const b = dayIndex(today);
  return a !== null && b !== null && Math.abs(a - b) <= 1;
}

/** `/daily-bug` group: GET /daily-bug, POST /daily-bug/result, GET /daily-bug/archive. */
export function createDailyBugHandler(deps: DailyBugDeps): (req: Request) => Promise<Response> {
  const now = deps.now ?? (() => new Date());
  return async (req: Request): Promise<Response> => {
    try {
      const url = new URL(req.url);
      const path = url.pathname.replace(/\/+$/, "");
      const route = path.endsWith("/daily-bug/result")
        ? "result"
        : path.endsWith("/daily-bug/archive")
        ? "archive"
        : path.endsWith("/daily-bug")
        ? "today"
        : null;
      if (!route) throw new ApiError("NOT_FOUND", "Not found.");
      const expected = route === "result" ? "POST" : "GET";
      if (req.method !== expected) throw new ApiError("NOT_FOUND", "Not found.", { method: req.method }, 405);

      const user = await deps.authenticate(req);
      const query = DailyQuerySchema.safeParse(Object.fromEntries(url.searchParams));
      if (!query.success) throw new ApiError("VALIDATION_ERROR", "Unexpected query parameters.");

      const learner = await deps.learner(user);
      const today = localPeriod(now(), learner.timezone).day;

      if (route === "today") {
        const slot = slotFor(today, await deps.dayRows(today, today));
        if (!slot) throw new ApiError("NOT_FOUND", "No puzzle today.");
        const [result] = await deps.results(user, today, today);
        return jsonResponse(DailyBugResponseSchema.parse(toResponse(slot, result)));
      }

      if (route === "archive") {
        if (!learner.isPaid) throw new ApiError("NOT_ENTITLED", "The archive is part of the paid plan.");
        const to = addDays(today, -1);
        const from = addDays(today, -ARCHIVE_DAYS);
        const [rows, results] = await Promise.all([deps.dayRows(from, to), deps.results(user, from, to)]);
        const entries: DailyArchiveResponse["entries"] = [];
        for (let i = 1; i <= ARCHIVE_DAYS; i++) {
          const date = addDays(today, -i);
          const slot = slotFor(date, rows);
          if (!slot) break;
          entries.push(toResponse(slot, results.find((r) => r.date === date)));
        }
        return jsonResponse(DailyArchiveResponseSchema.parse({ entries }));
      }

      let raw: unknown;
      try {
        raw = await req.json();
      } catch {
        throw new ApiError("VALIDATION_ERROR", "Body must be JSON.");
      }
      const body = DailyResultRequestSchema.safeParse(raw);
      if (!body.success) {
        throw new ApiError("VALIDATION_ERROR", "Invalid result.", {
          issues: body.error.issues.map((i) => i.message),
        });
      }
      if (!acceptsResultDate(body.data.date, today)) {
        throw new ApiError("VALIDATION_ERROR", "That puzzle is closed.", { date: body.data.date, today });
      }
      const slot = slotFor(body.data.date, await deps.dayRows(body.data.date, body.data.date));
      if (!slot) throw new ApiError("NOT_FOUND", "No puzzle that day.");
      const outcome = await deps.submit(user, slot, body.data);
      return jsonResponse(DailyResultResponseSchema.parse({
        date: slot.date,
        number: slot.number,
        kind: slot.kind,
        ...outcome,
      }));
    } catch (err) {
      return errorResponse(err);
    }
  };
}
