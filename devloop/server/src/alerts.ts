// Alerts and notices (F3.6). Pure rules decide when a game's numbers deserve
// a notice; the notifier stores notices for the app's Notifications area
// (no e-mail or Discord for now, user's decision 2026-11-20). A dedupe key
// keeps the same alert from repeating in a day.
import type { Db } from "./db.js";
import type { Summary } from "./metrics.js";

export type AlertKind = "errors_rising" | "retention_falling" | "no_data";
export type Alert = { kind: AlertKind; detail: string; params: Record<string, string | number> };

export const ALERT_RULES = {
  /** Errors per session today above this many times the earlier average (and above the floor). */
  errorsFactor: 2,
  errorsFloor: 0.05,
  /** Latest D1 below this share of the earlier average. */
  retentionDrop: 0.7,
  /** Hours without a batch, for a game that had data before. */
  silentHours: 6,
};

const rate = (errors: number, sessions: number) => (sessions > 0 ? errors / sessions : 0);
const pct = (n: number) => `${Math.round(n * 100)}%`;

/** The alerts for a game's recent days. `lastBatchAt` is when its last batch arrived. Pure. */
export function evaluateAlerts(summary: Summary, lastBatchAt: Date | null, now: Date, rules = ALERT_RULES): Alert[] {
  const alerts: Alert[] = [];
  const days = summary.days;
  const latest = days.at(-1);
  const earlier = days.slice(0, -1);

  if (latest && earlier.length >= 2) {
    const before = earlier.reduce((s, d) => s + d.errors, 0);
    const beforeSessions = earlier.reduce((s, d) => s + d.sessions, 0);
    const today = rate(latest.errors, latest.sessions);
    const usual = rate(before, beforeSessions);
    if (latest.sessions >= 10 && today > rules.errorsFloor && today > usual * rules.errorsFactor) {
      alerts.push({
        kind: "errors_rising",
        detail: `${latest.errors} script errors in ${latest.sessions} sessions on ${latest.day} (${today.toFixed(2)} per session, usually ${usual.toFixed(2)})`,
        params: { errors: latest.errors, sessions: latest.sessions, day: latest.day, rate: today.toFixed(2), usual: usual.toFixed(2) },
      });
    }
    const withD1 = earlier.filter((d) => d.d1 !== null);
    if (latest.d1 !== null && withD1.length >= 2) {
      const average = withD1.reduce((s, d) => s + (d.d1 ?? 0), 0) / withD1.length;
      if (average > 0 && latest.d1 < average * rules.retentionDrop) {
        alerts.push({
          kind: "retention_falling",
          detail: `day-1 retention was ${pct(latest.d1)} on ${latest.day}, against ${pct(average)} on the days before`,
          params: { d1: pct(latest.d1), average: pct(average), day: latest.day },
        });
      }
    }
  }
  if (lastBatchAt && now.getTime() - lastBatchAt.getTime() > rules.silentHours * 3_600_000) {
    const hours = Math.floor((now.getTime() - lastBatchAt.getTime()) / 3_600_000);
    alerts.push({ kind: "no_data", detail: `no telemetry for ${hours} hours: the game may be down or the token may have changed`, params: { hours } });
  }
  return alerts;
}

export type Notice = { kind: string; title: string; body: string; dedupeKey?: string; params?: Record<string, string | number | boolean> };

/** Notices live in PilotBlox only: the app shows them in its Notifications area. */
export class Notifier {
  constructor(private readonly db: Db) {}

  /** Stores a notice; false when the same dedupe key was already stored. */
  async notify(accountId: string, notice: Notice): Promise<boolean> {
    const rows = await this.db.query(
      "INSERT INTO notifications (account_id, kind, title, body, dedupe_key, params) VALUES ($1, $2, $3, $4, $5, $6) ON CONFLICT DO NOTHING RETURNING id",
      [accountId, notice.kind, notice.title.slice(0, 200), notice.body.slice(0, 2000), notice.dedupeKey ?? null, JSON.stringify(notice.params ?? {})],
    );
    return rows.length > 0;
  }

  /** The latest notices and how many are unread. */
  async list(accountId: string) {
    const rows = await this.db.query<{ id: string; kind: string; title: string; body: string; params: Record<string, string | number | boolean>; read_at: Date | null; created_at: Date }>(
      "SELECT id::text, kind, title, body, params, read_at, created_at FROM notifications WHERE account_id = $1 ORDER BY created_at DESC, id DESC LIMIT 50",
      [accountId],
    );
    const [unread] = await this.db.query<{ n: number }>("SELECT count(*)::int AS n FROM notifications WHERE account_id = $1 AND read_at IS NULL", [accountId]);
    return {
      unread: unread?.n ?? 0,
      notifications: rows.map((r) => ({ id: r.id, kind: r.kind, title: r.title, body: r.body, params: r.params ?? {}, read: r.read_at !== null, createdAt: new Date(r.created_at).toISOString() })),
    };
  }

  /** Marks all the account's notices as read. */
  async markRead(accountId: string): Promise<void> {
    await this.db.query("UPDATE notifications SET read_at = now() WHERE account_id = $1 AND read_at IS NULL", [accountId]);
  }
}

/** Every hour: checks each game with telemetry and sends the new alerts. */
export class AlertWatcher {
  constructor(
    private readonly db: Db,
    private readonly notifier: Notifier,
    private readonly summarizeDays: (days: { day: string; sums: Record<string, number>; maxes: Record<string, number>; errors: Record<string, number> }[], from: string, to: string) => Summary,
    private readonly now: () => Date = () => new Date(),
  ) {}

  start(everyMs = 60 * 60 * 1000) {
    setInterval(() => void this.tick().catch(() => undefined), everyMs).unref();
  }

  async tick(): Promise<{ game: string; kind: AlertKind; sent: boolean }[]> {
    const now = this.now();
    const iso = (t: number) => new Date(t).toISOString().slice(0, 10);
    const today = iso(now.getTime());
    const games = await this.db.query<{ id: string; account_id: string; name: string; last_at: Date | null }>(
      "SELECT t.id, t.account_id, t.name, (SELECT max(updated_at) FROM metric_days WHERE telemetry_id = t.id) AS last_at FROM telemetry_projects t WHERE t.revoked_at IS NULL",
    );
    const results = [];
    for (const game of games) {
      if (!game.last_at) continue; // never sent anything: nothing to watch yet
      const days = await this.db.query<{ day: string; sums: Record<string, number>; maxes: Record<string, number>; errors: Record<string, number> }>(
        "SELECT day::text AS day, sums, maxes, errors FROM metric_days WHERE telemetry_id = $1 AND day >= $2 ORDER BY day",
        [game.id, iso(now.getTime() - 14 * 86_400_000)],
      );
      const summary = this.summarizeDays(days, iso(now.getTime() - 7 * 86_400_000), today);
      for (const alert of evaluateAlerts(summary, new Date(game.last_at), now)) {
        const sent = await this.notifier.notify(game.account_id, {
          kind: alert.kind,
          title: `${game.name}: ${TITLES[alert.kind]}`,
          body: alert.detail,
          dedupeKey: `${alert.kind}:${game.id}:${today}`,
          params: { game: game.name, ...alert.params },
        });
        results.push({ game: game.name, kind: alert.kind, sent });
      }
    }
    return results;
  }
}

const TITLES: Record<AlertKind, string> = {
  errors_rising: "script errors are going up",
  retention_falling: "day-1 retention dropped",
  no_data: "no telemetry is arriving",
};
