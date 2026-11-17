// Pure metrics math, shared by the live reader and the tests. Mirrors
// scripts/metrics.ps1: daily records are summed across shards, then turned
// into per-day rates and a window summary.

import type { DayMetrics, MetricsSummary } from "../shared/types.js";

export interface RawDay {
  sums: Record<string, number>;
  maxes: Record<string, number>;
  errors: Record<string, number>;
}

export function emptyDay(): RawDay {
  return { sums: {}, maxes: {}, errors: {} };
}

// Adds one shard record ({ sums, maxes, errors }) into a day.
export function addShard(day: RawDay, shard: Partial<RawDay>): RawDay {
  for (const [key, value] of Object.entries(shard.sums ?? {})) day.sums[key] = (day.sums[key] ?? 0) + Number(value);
  for (const [key, value] of Object.entries(shard.maxes ?? {}))
    day.maxes[key] = Math.max(day.maxes[key] ?? 0, Number(value));
  for (const [key, value] of Object.entries(shard.errors ?? {}))
    day.errors[key] = (day.errors[key] ?? 0) + Number(value);
  return day;
}

function ratio(numerator: number, denominator: number): number | null {
  return denominator > 0 ? Math.round((numerator / denominator) * 10000) / 10000 : null;
}

export function dayKey(date: Date): string {
  return date.toISOString().slice(0, 10);
}

export function shiftDay(day: string, offset: number): string {
  const date = new Date(`${day}T00:00:00Z`);
  date.setUTCDate(date.getUTCDate() + offset);
  return dayKey(date);
}

// One day's report. `raw` holds that day and the days before it (for the
// D1 and D7 cohorts).
export function dayMetrics(day: string, raw: Map<string, RawDay>): DayMetrics {
  const data = raw.get(day) ?? emptyDay();
  const sum = (name: string, source: RawDay = data) => source.sums[name] ?? 0;
  const sessions = sum("sessions");
  const dau = sum("dau");
  const yesterday = raw.get(shiftDay(day, -1)) ?? emptyDay();
  const weekAgo = raw.get(shiftDay(day, -7)) ?? emptyDay();
  return {
    day,
    players: dau,
    newPlayers: sum("new_players"),
    sessions,
    avgSessionMinutes: sessions > 0 ? Math.round((sum("session_seconds") / sessions / 60) * 100) / 100 : null,
    peakCcu: data.maxes["ccu"] ?? 0,
    d1Retention: ratio(sum("d1_return"), sum("new_players", yesterday)),
    d7Retention: ratio(sum("d7_return"), sum("new_players", weekAgo)),
    robux: sum("robux"),
    robuxPerPlayer: ratio(sum("robux"), dau),
    purchasesPerPlayer: ratio(sum("purchase"), dau),
    errors: sum("errors"),
    topErrors: Object.entries(data.errors)
      .sort((a, b) => b[1] - a[1])
      .slice(0, 10)
      .map(([message, count]) => ({ message, count })),
    events: data.sums,
  };
}

// Window summary over days ordered newest first: totals, and retention
// as returns over the cohort of new players the day before (D1) or a week
// before (D7), for the days whose cohort is inside the window.
export function summarize(days: DayMetrics[]): MetricsSummary {
  let players = 0;
  let sessions = 0;
  let sessionMinutes = 0;
  let peakCcu = 0;
  let robux = 0;
  let purchases = 0;
  let errors = 0;
  let d1Returns = 0;
  let d1Cohort = 0;
  let d7Returns = 0;
  let d7Cohort = 0;
  days.forEach((day, index) => {
    players += day.players;
    sessions += day.sessions;
    sessionMinutes += (day.avgSessionMinutes ?? 0) * day.sessions;
    peakCcu = Math.max(peakCcu, day.peakCcu);
    robux += day.robux;
    purchases += day.events["purchase"] ?? 0;
    errors += day.errors;
    const dayBefore = days[index + 1];
    if (dayBefore && dayBefore.newPlayers > 0) {
      d1Returns += day.events["d1_return"] ?? 0;
      d1Cohort += dayBefore.newPlayers;
    }
    const weekBefore = days[index + 7];
    if (weekBefore && weekBefore.newPlayers > 0) {
      d7Returns += day.events["d7_return"] ?? 0;
      d7Cohort += weekBefore.newPlayers;
    }
  });
  return {
    days: days.length,
    players,
    sessions,
    avgSessionMinutes: sessions > 0 ? Math.round((sessionMinutes / sessions) * 100) / 100 : null,
    d1Retention: ratio(d1Returns, d1Cohort),
    d7Retention: ratio(d7Returns, d7Cohort),
    peakCcu,
    robux,
    payerRate: ratio(purchases, players),
    errorsPerSession: ratio(errors, sessions),
  };
}
