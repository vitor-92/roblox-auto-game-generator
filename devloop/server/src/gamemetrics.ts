// What the agent sees of a game's numbers (F3.5): the telemetry summary of
// the last 14 days, compact, with each key number checked against the
// decision thresholds in knowledge/rules.json (kept on the server, like the
// skills). The creator's app never gets the thresholds.
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import type { Db } from "./db.js";
import { summarize, type MetricDay, type Summary } from "./metrics.js";

type Rules = {
  windowDays: number;
  minSessions: number;
  minimum: { d1: number; d7: number; sessionMinutes: number };
  goal: { d1: number; d7: number; sessionMinutes: number };
  maxErrorsPerSession: number;
};

export function loadRules(): Rules {
  return JSON.parse(readFileSync(resolve(import.meta.dirname, "../knowledge/rules.json"), "utf8")) as Rules;
}

export type Check = { metric: string; value: number | null; minimum: number | null; goal: number | null; status: "no_data" | "below_minimum" | "ok" | "goal_met" | "too_high" };

/** Each key number against the thresholds. Pure. */
export function checks(summary: Summary, rules: Rules): { enoughData: boolean; checks: Check[] } {
  const grade = (metric: string, value: number | null, min: number, goal: number): Check => ({
    metric,
    value,
    minimum: min,
    goal,
    status: value === null ? "no_data" : value >= goal ? "goal_met" : value >= min ? "ok" : "below_minimum",
  });
  const sessions = summary.totals.sessions;
  const errorRate = sessions > 0 ? Math.round((summary.totals.errors / sessions) * 1000) / 1000 : null;
  return {
    enoughData: sessions >= rules.minSessions,
    checks: [
      grade("d1_retention", summary.retention.d1, rules.minimum.d1, rules.goal.d1),
      grade("d7_retention", summary.retention.d7, rules.minimum.d7, rules.goal.d7),
      grade("session_minutes", summary.totals.sessionMinutes, rules.minimum.sessionMinutes, rules.goal.sessionMinutes),
      {
        metric: "errors_per_session",
        value: errorRate,
        minimum: null,
        goal: rules.maxErrorsPerSession,
        status: errorRate === null ? "no_data" : errorRate > rules.maxErrorsPerSession ? "too_high" : "ok",
      },
    ],
  };
}

const iso = (t: number) => new Date(t).toISOString().slice(0, 10);

/** The agent's view of a game's numbers, or why there are none. */
export async function gameMetrics(db: Db, accountId: string, projectId: string | null, now = Date.now()) {
  if (!projectId) return { available: false, reason: "this session is not tied to a game" };
  const [game] = await db.query<{ id: string }>("SELECT id FROM telemetry_projects WHERE account_id = $1 AND project_id = $2 AND revoked_at IS NULL", [accountId, projectId]);
  if (!game) return { available: false, reason: "telemetry is off for this game: the creator can turn it on in the game's Telemetry card" };
  const to = iso(now);
  const from = iso(now - 13 * 86_400_000);
  const days = await db.query<MetricDay>(
    "SELECT day::text AS day, sums, maxes, errors FROM metric_days WHERE telemetry_id = $1 AND day BETWEEN $2 AND $3 ORDER BY day",
    [game.id, iso(now - 20 * 86_400_000), to],
  );
  const summary = summarize(days, from, to);
  if (summary.days.length === 0) return { available: false, reason: "telemetry is on but no data arrived in the last 14 days" };
  const rules = loadRules();
  return {
    available: true,
    from,
    to,
    totals: summary.totals,
    retention: summary.retention,
    days: summary.days.map((d) => ({ day: d.day, players: d.players, newPlayers: d.newPlayers, sessions: d.sessions, sessionMinutes: d.sessionMinutes, d1: d.d1, robux: d.robux, errors: d.errors })),
    funnels: summary.funnels,
    robuxByProduct: summary.robuxByProduct,
    errorsByVersion: summary.errorsByVersion,
    topErrors: summary.topErrors.slice(0, 5),
    events: summary.events.slice(0, 15),
    ...checks(summary, rules),
    note: summary.totals.sessions < rules.minSessions ? `fewer than ${rules.minSessions} sessions: treat the numbers as early signals, not conclusions` : undefined,
  };
}
