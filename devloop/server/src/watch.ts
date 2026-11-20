// Post-publish watch (F3.7, DESKTOP.md gap 6). After a live publish the new
// version is compared with the previous live version: errors per session and
// session length, from the kit's per-version counters. If it is clearly
// worse, the creator gets a notice and the app is asked to put the previous
// build back live; the app shows its usual approval for that publish.
import type { Notifier } from "./alerts.js";
import type { ToolBridge } from "./bridge.js";
import type { Db } from "./db.js";
import { summarize, type MetricDay, type VersionStats } from "./metrics.js";

export const WATCH_RULES = {
  /** How long a new live version is watched. */
  hours: 3,
  /** Sessions on the new version before judging it. */
  minSessions: 20,
  /** Errors per session above this many times the previous version (and above the floor) is worse. */
  errorsFactor: 2,
  errorsFloor: 0.05,
  /** Session length below this share of the previous version is worse. */
  minutesShare: 0.7,
};

export type Verdict = { verdict: "wait" | "ok" | "worse"; reason: string };

/** Compares a new version with the previous one. Pure. */
export function judgeVersion(current: VersionStats | undefined, previous: VersionStats | undefined, rules = WATCH_RULES): Verdict {
  if (!current || current.sessions < rules.minSessions) return { verdict: "wait", reason: `fewer than ${rules.minSessions} sessions on the new version` };
  if (!previous || previous.sessions < rules.minSessions) return { verdict: "ok", reason: "no previous version to compare with" };
  const now = current.errorsPerSession ?? 0;
  const before = previous.errorsPerSession ?? 0;
  if (now > rules.errorsFloor && now > before * rules.errorsFactor) {
    return { verdict: "worse", reason: `errors per session went from ${before} to ${now}` };
  }
  if (current.sessionMinutes !== null && previous.sessionMinutes !== null && current.sessionMinutes < previous.sessionMinutes * rules.minutesShare) {
    return { verdict: "worse", reason: `sessions got shorter: ${previous.sessionMinutes} to ${current.sessionMinutes} minutes` };
  }
  return { verdict: "ok", reason: "no worse than the previous version" };
}

export type WatchDeps = {
  db: Db;
  notifier?: Notifier;
  bridgeFor: (deviceId: string) => Pick<ToolBridge, "call"> | undefined;
  now?: () => Date;
};

export class LiveWatch {
  constructor(private readonly deps: WatchDeps) {}

  /** Opens a watch for a version just published live. */
  async start(accountId: string, deviceId: string, projectId: string | null, version: number): Promise<string | null> {
    if (!projectId || !Number.isInteger(version)) return null;
    const now = (this.deps.now ?? (() => new Date()))();
    const [last] = await this.deps.db.query<{ version: number }>(
      "SELECT version FROM live_watches WHERE account_id = $1 AND project_id = $2 AND status <> 'rolled_back' ORDER BY started_at DESC LIMIT 1",
      [accountId, projectId],
    );
    const [row] = await this.deps.db.query<{ id: string }>(
      "INSERT INTO live_watches (account_id, device_id, project_id, version, previous_version, status, started_at, until_at) VALUES ($1, $2, $3, $4, $5, 'watching', $6, $7) RETURNING id",
      [accountId, deviceId, projectId, version, last?.version ?? null, now.toISOString(), new Date(now.getTime() + WATCH_RULES.hours * 3_600_000).toISOString()],
    );
    return row.id;
  }

  startTimer(everyMs = 10 * 60 * 1000) {
    setInterval(() => void this.tick().catch(() => undefined), everyMs).unref();
  }

  /** Judges every open watch; asks for a rollback when a version is worse. */
  async tick(): Promise<{ id: string; status: string; reason: string }[]> {
    const now = (this.deps.now ?? (() => new Date()))();
    const watches = await this.deps.db.query<{ id: string; account_id: string; device_id: string | null; project_id: string; version: number; previous_version: number | null; until_at: Date }>(
      "SELECT id, account_id, device_id, project_id, version, previous_version, until_at FROM live_watches WHERE status = 'watching'",
    );
    const results = [];
    for (const w of watches) {
      const [game] = await this.deps.db.query<{ id: string; name: string }>("SELECT id, name FROM telemetry_projects WHERE account_id = $1 AND project_id = $2 AND revoked_at IS NULL", [w.account_id, w.project_id]);
      const iso = (t: number) => new Date(t).toISOString().slice(0, 10);
      const days = game
        ? await this.deps.db.query<MetricDay>("SELECT day::text AS day, sums, maxes, errors FROM metric_days WHERE telemetry_id = $1 AND day >= $2 ORDER BY day", [game.id, iso(now.getTime() - 14 * 86_400_000)])
        : [];
      const versions = summarize(days, iso(now.getTime() - 14 * 86_400_000), iso(now.getTime())).versions;
      const judged = judgeVersion(
        versions.find((v) => v.version === w.version),
        versions.find((v) => v.version === w.previous_version),
      );
      const expired = now.getTime() >= new Date(w.until_at).getTime();
      if (judged.verdict === "worse") {
        const outcome = await this.rollback(w, game?.name ?? "game", judged.reason);
        results.push({ id: w.id, status: outcome, reason: judged.reason });
      } else if (expired) {
        // A version that never got enough players is not judged; it just stops being watched.
        await this.set(w.id, "ok", judged.reason);
        results.push({ id: w.id, status: "ok", reason: judged.reason });
      }
    }
    return results;
  }

  private async set(id: string, status: string, reason: string) {
    await this.deps.db.query("UPDATE live_watches SET status = $2, reason = $3, updated_at = now() WHERE id = $1", [id, status, reason.slice(0, 300)]);
  }

  private async rollback(w: { id: string; account_id: string; device_id: string | null; project_id: string; version: number; previous_version: number | null }, game: string, reason: string) {
    const notice = (kind: string, title: string, body: string) =>
      this.deps.notifier?.notify(w.account_id, { kind, title, body, params: { game, version: w.version, previous: w.previous_version ?? "?", reason } });
    const bridge = w.device_id ? this.deps.bridgeFor(w.device_id) : undefined;
    if (!bridge || w.previous_version === null) {
      await this.set(w.id, "worse", reason);
      await notice("version_worse", `${game}: version ${w.version} looks worse`, `${reason}. Open PilotBlox to put version ${w.previous_version ?? "the previous one"} back live.`);
      return "worse";
    }
    const result = await bridge.call("rollback_live", { projectId: w.project_id, version: w.previous_version, reason }, 16 * 60 * 1000, `rollback-${w.id}`);
    if (result.ok) {
      await this.set(w.id, "rolled_back", reason);
      await notice("rolled_back", `${game}: back to the previous version`, `${reason}. The build of version ${w.previous_version} is live again.`);
      return "rolled_back";
    }
    await this.set(w.id, "rollback_failed", `${reason}; rollback: ${result.error.code}`);
    await notice("version_worse", `${game}: version ${w.version} looks worse`, `${reason}. The rollback did not happen (${result.error.code}); open PilotBlox to decide.`);
    return "rollback_failed";
  }
}
