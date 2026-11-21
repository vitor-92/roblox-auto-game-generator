// Scheduled mode (F2.13). The creator picks, per game, a nightly cycle and a
// weekly analysis at a local time. Every minute the server looks for
// schedules that came due; if the creator's computer is connected it asks the
// app to open that game and starts a session there, otherwise the run is
// recorded as missed and the app shows it. Approvals still wait for a click:
// nothing goes live while the creator is away.
import type { Principal } from "./auth.js";
import type { ToolBridge } from "./bridge.js";
import type { Db } from "./db.js";
import { SessionError, type SessionManager } from "./manager.js";
import { PlanError } from "./plans.js";
import { brief } from "./retention.js";

export type ScheduleKind = "cycle" | "analysis";
export type Schedule = {
  id: string;
  accountId: string;
  deviceId: string;
  projectId: string;
  projectName: string;
  kind: ScheduleKind;
  /** 0 = Sunday; null = every day. */
  weekday: number | null;
  hour: number;
  minute: number;
  timezone: string;
  enabled: boolean;
};

export type ScheduleInput = Pick<Schedule, "projectId" | "projectName" | "kind" | "weekday" | "hour" | "minute" | "timezone" | "enabled">;

/** The task each kind gives the agent (the cycle skill does the rest). */
export const SCHEDULED_TASKS: Record<ScheduleKind, string> = {
  cycle: "Scheduled nightly cycle: choose the most important task yourself and do it.",
  analysis:
    "Scheduled weekly analysis: run the checks, read STATE.md and the game's latest metrics if the project has them, and write a short weekly report into STATE.md (what changed, what worked, the next three tasks). Do not change game code in this cycle.",
};

/** A due schedule runs only within this many minutes after its time (no surprise runs hours late). */
export const CATCH_UP_MINUTES = 120;
export const MAX_SCHEDULES = 10;

export function validTimezone(zone: unknown): zone is string {
  if (typeof zone !== "string" || zone.length > 64) return false;
  try {
    new Intl.DateTimeFormat("en", { timeZone: zone });
    return true;
  } catch {
    return false;
  }
}

/** Checks a schedule from the app. A nightly cycle has no weekday; an analysis has one. */
export function validateSchedule(raw: unknown): ScheduleInput | string {
  if (!raw || typeof raw !== "object") return "send a schedule";
  const v = raw as Record<string, unknown>;
  const int = (x: unknown, min: number, max: number) => typeof x === "number" && Number.isInteger(x) && x >= min && x <= max;
  if (typeof v.projectId !== "string" || !/^[0-9a-f]{16,64}$/.test(v.projectId)) return "projectId must be the app's project id";
  if (typeof v.projectName !== "string" || !v.projectName.trim() || v.projectName.length > 100) return "projectName must have 1 to 100 characters";
  if (v.kind !== "cycle" && v.kind !== "analysis") return "kind must be cycle or analysis";
  if (!int(v.hour, 0, 23) || !int(v.minute, 0, 59)) return "hour and minute must be a time of day";
  const weekday = v.weekday ?? null;
  if (v.kind === "analysis" && !int(weekday, 0, 6)) return "an analysis needs a weekday (0 to 6)";
  if (v.kind === "cycle" && weekday !== null) return "a nightly cycle runs every day";
  if (!validTimezone(v.timezone)) return "timezone must be an IANA zone such as America/Sao_Paulo";
  return {
    projectId: v.projectId,
    projectName: v.projectName.trim(),
    kind: v.kind,
    weekday: weekday as number | null,
    hour: v.hour as number,
    minute: v.minute as number,
    timezone: v.timezone,
    enabled: v.enabled !== false,
  };
}

const WEEKDAYS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];

/** Date, time and weekday of `at` on the creator's clock. */
export function localTime(at: Date, timeZone: string) {
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat("en-US", { timeZone, year: "numeric", month: "2-digit", day: "2-digit", hour: "2-digit", minute: "2-digit", weekday: "short", hourCycle: "h23" })
      .formatToParts(at)
      .map((p) => [p.type, p.value]),
  );
  return { date: `${parts.year}-${parts.month}-${parts.day}`, minutes: Number(parts.hour) * 60 + Number(parts.minute), weekday: WEEKDAYS.indexOf(parts.weekday) };
}

/** Whether `schedule` should run at `now`, given when it last came due. Pure. */
export function isDue(schedule: Pick<Schedule, "weekday" | "hour" | "minute" | "timezone" | "enabled">, now: Date, lastRun: Date | null): boolean {
  if (!schedule.enabled) return false;
  const local = localTime(now, schedule.timezone);
  if (schedule.weekday !== null && local.weekday !== schedule.weekday) return false;
  const late = local.minutes - (schedule.hour * 60 + schedule.minute);
  if (late < 0 || late > CATCH_UP_MINUTES) return false;
  return !lastRun || localTime(lastRun, schedule.timezone).date !== local.date;
}

type Row = {
  id: string;
  account_id: string;
  device_id: string;
  project_id: string;
  project_name: string;
  kind: ScheduleKind;
  weekday: number | null;
  hour: number;
  minute: number;
  timezone: string;
  enabled: boolean;
  last_run_at: Date | null;
  last_status: string | null;
  last_code: string | null;
  last_session: string | null;
};

const SELECT = `SELECT s.*, r.created_at AS last_run_at, r.status AS last_status, r.code AS last_code, r.session_id AS last_session
  FROM schedules s LEFT JOIN LATERAL (SELECT created_at, status, code, session_id FROM schedule_runs WHERE schedule_id = s.id ORDER BY created_at DESC LIMIT 1) r ON true`;

function fromRow(row: Row) {
  const schedule: Schedule = {
    id: row.id,
    accountId: row.account_id,
    deviceId: row.device_id,
    projectId: row.project_id,
    projectName: row.project_name,
    kind: row.kind,
    weekday: row.weekday,
    hour: row.hour,
    minute: row.minute,
    timezone: row.timezone,
    enabled: row.enabled,
  };
  const lastRun = row.last_run_at
    ? { at: new Date(row.last_run_at).toISOString(), status: row.last_status as "started" | "missed" | "refused", code: row.last_code, sessionId: row.last_session }
    : null;
  return { schedule, lastRun };
}

export class ScheduleStore {
  constructor(private readonly db: Db) {}

  async list(accountId: string) {
    const rows = await this.db.query<Row>(`${SELECT} WHERE s.account_id = $1 ORDER BY s.project_name, s.kind`, [accountId]);
    return rows.map(fromRow).map(({ schedule, lastRun }) => ({ ...schedule, accountId: undefined, lastRun }));
  }

  /** Creates or replaces the account's schedule of that kind for that game, on this computer. */
  async save(principal: Principal, input: ScheduleInput): Promise<string> {
    const [{ n }] = await this.db.query<{ n: number }>("SELECT count(*)::int AS n FROM schedules WHERE account_id = $1 AND NOT (project_id = $2 AND kind = $3)", [
      principal.accountId,
      input.projectId,
      input.kind,
    ]);
    if (n >= MAX_SCHEDULES) throw new SessionError("too_many_schedules", `an account can have up to ${MAX_SCHEDULES} schedules`);
    const [row] = await this.db.query<{ id: string }>(
      `INSERT INTO schedules (account_id, device_id, project_id, project_name, kind, weekday, hour, minute, timezone, enabled)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
       ON CONFLICT (account_id, project_id, kind) DO UPDATE SET device_id = $2, project_name = $4, weekday = $6, hour = $7, minute = $8, timezone = $9, enabled = $10
       RETURNING id`,
      [principal.accountId, principal.deviceId, input.projectId, input.projectName, input.kind, input.weekday, input.hour, input.minute, input.timezone, input.enabled],
    );
    return row.id;
  }

  async remove(principal: Principal, id: string): Promise<boolean> {
    const rows = await this.db.query("DELETE FROM schedules WHERE id = $1 AND account_id = $2 RETURNING id", [id, principal.accountId]);
    return rows.length > 0;
  }

  async enabled() {
    const rows = await this.db.query<Row>(`${SELECT} WHERE s.enabled`);
    return rows.map(fromRow);
  }

  /** `at` is the scheduler's clock, so "already ran today" compares like with like. */
  async recordRun(scheduleId: string, status: "started" | "missed" | "refused", code: string | null, sessionId: string | null, at: Date = new Date()) {
    await this.db.query("INSERT INTO schedule_runs (schedule_id, status, code, session_id, created_at) VALUES ($1, $2, $3, $4, $5)", [scheduleId, status, code, sessionId, at]);
  }
}

export type SchedulerDeps = {
  store: ScheduleStore;
  manager: Pick<SessionManager, "start">;
  bridgeFor: (deviceId: string) => Pick<ToolBridge, "call"> | undefined;
  now?: () => Date;
};

/** Looks for due schedules; `tick` is called every minute by the server. */
export class Scheduler {
  private busy = false;
  private timer: ReturnType<typeof setInterval> | undefined;

  constructor(private readonly deps: SchedulerDeps) {}

  start(everyMs = 60_000) {
    this.timer = setInterval(() => void this.tick().catch((e) => console.error("scheduler:", brief(e))), everyMs);
  }

  stop() {
    if (this.timer) clearInterval(this.timer);
  }

  /** Runs every due schedule once. Returns what happened to each, for logs and tests. */
  async tick(): Promise<{ id: string; status: string; code: string | null }[]> {
    if (this.busy) return [];
    this.busy = true;
    try {
      const now = (this.deps.now ?? (() => new Date()))();
      const results = [];
      for (const { schedule, lastRun } of await this.deps.store.enabled()) {
        if (!isDue(schedule, now, lastRun ? new Date(lastRun.at) : null)) continue;
        const outcome = await this.fire(schedule);
        await this.deps.store.recordRun(schedule.id, outcome.status, outcome.code, outcome.sessionId, now);
        results.push({ id: schedule.id, status: outcome.status, code: outcome.code });
      }
      return results;
    } finally {
      this.busy = false;
    }
  }

  private async fire(schedule: Schedule): Promise<{ status: "started" | "missed" | "refused"; code: string | null; sessionId: string | null }> {
    const bridge = this.deps.bridgeFor(schedule.deviceId);
    if (!bridge) return { status: "missed", code: "app_not_connected", sessionId: null };
    try {
      // The app opens the game whose id matches (it never tells us the path).
      const opened = await bridge.call("select_project", { projectId: schedule.projectId }, 30_000, `select-${schedule.id}-${Date.now()}`);
      if (!opened.ok) return { status: "refused", code: opened.error.code, sessionId: null };
      const principal = { accountId: schedule.accountId, deviceId: schedule.deviceId } as Principal;
      const sessionId = await this.deps.manager.start(principal, SCHEDULED_TASKS[schedule.kind], schedule.projectId);
      return { status: "started", code: null, sessionId };
    } catch (error) {
      if (error instanceof SessionError) return { status: error.code === "app_not_connected" ? "missed" : "refused", code: error.code, sessionId: null };
      if (error instanceof PlanError) return { status: "refused", code: error.code, sessionId: null };
      return { status: "refused", code: "error", sessionId: null };
    }
  }
}
